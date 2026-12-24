# #6971 波形分析 · PASS

本报告使用 **wavekit 0.8.3（VcdReader）** 解析并查询完整 VCD 波形，按 `TOP.clock` 上升沿采样，完成目标指令的逐周期因果追踪和 bug 一致性判定。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80002204`
- 目标指令：`7b02b073 csrrc zero,dcsr,t0`（`case/programs/disasm/cetrig_critical.disasm`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 目标程序：`cetrig_critical.bin`
- 匹配配置：RTL commit `1fd6f257469ba99a00004595c92a3e5d482e9619`，`KunminghuV2Config`，1 core，trace-enabled EMU
- 完整波形：`run/wave_full/cetrig_critical.bin-selfcheck.vcd`（9,433,747,539 bytes，SHA256 `1335ce72e42145d15294c6ac78d42ff3ab18a5cd148a4fa3afeef25b2366d8f0`，`complete=true`；在 workplace 分析，收尾时清理并保留路径、字节数、SHA256 与 purge 元数据，不进入 deliver）
- 交付关键窗口：`run/wave/cetrig_critical_window.vcd`（19,693 bytes，SHA256 `ce8807a01184afdb7f68dd4ddd0376c0dfa0a56c6ab863d88f1421b39c2be78b`，cycles `41500..42100`，times `83000..84200`，59 个信号）
- 事件摘录：`run/wave/text/cetrig_critical_events.txt`（9,297 bytes，SHA256 `3b6bf1932ce08a3b2838650e31e9b8bf560a49b75b68df378885d3a3040d321e`）

### 核心因果结论

`NewCSR.scala:1516` 把 `io.status.criticalErrorState` 定义为粘滞 `criticalErrorState` 与 `!dcsr.regOut.CETRIG` 的组合，且没有排除 Debug Mode。目标程序在临界错误 Debug Mode 中于 `0x80002204` 执行 `csrrc zero,dcsr,t0` 清除 `dcsr.CETRIG`：CSR 写被接受、`CETRIG` 在 cycle 41702 由 1 变 0，但同一周期该组合信号立刻重新变为 1，经 `Backend.scala:312/582`、`CtrlBlock.scala:801` 送入 `Rob.scala:769-785` 的 `blockCommit`，使 `io.commits.isCommit` 一直为 0。ROB 队头 PC 冻结在 `0x80002204`，后续 dcsr 回读、`dpc` 设置和 `DRET` 均未到达，运行一直阻塞到 50,000 周期上限。

## 方法与输入

- 运行记录：`run/runs/cetrig_critical.bin-selfcheck/emu.log`（model `selfcheck`，exit 0，cycle limit）。
- EMU：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`，SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`。
- 完整运行命令（包内相对路径）：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config -i case/programs/bin/cetrig_critical.bin --no-diff --ram-size=256MB -C 50000 --dump-wave-full --wave-path=run/wave_full/cetrig_critical.bin-selfcheck.vcd --enable-jtag --remote-jtag-port 23334`。
- 驱动：`python3 case/programs/src/jtag_driver.py --port 23334 --emu-log run/runs/cetrig_critical.bin-selfcheck/emu.log`。
- 采样范围：完整波形采样 `TOP.clock` 上升沿 0..50055 周期（50056 个采样点）；重点窗口为 cycles `41500..42100`。
- 目标指令归一化：PC `0x80002204`，指令字 `0x7b02b073`，`csrrc zero,dcsr,t0`；类别为 CSR 读写/清除；源寄存器 `t0=0x80000` 清除 `dcsr` bit19（CETRIG）；期望写被 CSR 接受，随后执行 `0x80002208` 回读、设置 `dpc` 并执行 `0x8000223c` 的 `dret` 退出 Debug Mode。
- 本报告所有额外补查（redirect/flush/dret）直接使用 wavekit VcdReader 读取完整 VCD；交付窗口 `run/wave/cetrig_critical_window.vcd` 是由完整波形派生的选定信号窗口，不是完整 FST/VCD 的二进制截断。

## 时间线与逐阶段因果链

### 1. 前置会话与 critical-error Debug Mode 入口

波形显示：`dcsr.CETRIG` 在 cycle 20922 由 0 变 1（JTAG 第一次调试会话写入）；`debugMode` 在 cycle 16377 进入第一次调试会话、24295 经 `DRET` 退出；cycle 24958 由 critical-error 入口再次进入 Debug Mode（`cause=7`）并保持到采样结束。UART 在入口后输出自检结果：

```text
RESULT: dcsr=00000000400801C3 dpc=0000000080000060 mstatus=0000040A00000000 mnstatus=0000000000001800 mepc=0000000080007A00 mcause=0000000000000005 mtval=0000000000000055 state=OK
CRIT_ENTRY
BEFORE_CLEAR
```

`RESULT` 说明入口时 `dcsr=0x400801C3`（CETRIG=1、CAUSE=7）、`dpc=0x80000060`，`mnstatus=0x1800`（NMIE=0），`mstatus=0x40A00000000`（MDT bit42=1）；`mepc=0x80007A00`、`mcause=0x5`、`mtval=0x55` 是进入 Debug Mode 之前 M-mode 自陷保存的机器 CSR 值，不是 critical-error Debug 入口更新的 trap CSR。

### 2. 目标指令进入提交通道

| 阶段/身份 | 信号 | cycle | 值 | 说明 |
| --- | --- | --- | --- | --- |
| ROB commit 队头 PC | `...inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` | 41699 | `0x80002204` | 目标 CSRRC 进入 ROB 提交通道；反汇编 `7b02b073 csrrc zero,dcsr,t0` |
| commit lane 0 有效 | `...rob.io_commits_commitValid_0` | 41693..41695 | 1→0 | 前一条 `0x800000bc` 提交脉冲后，目标指令进入队头 |
| 目标 PC 锚点 | `...rob.io_commits_info_0_debug_pc[49:0]` | 41699..50055 | `0x80002204` | 一直保持到采样结束，未推进到 `0x80002208` |

### 3. 0x80002204 CSR 清除写被接受并生效

| 信号 | cycle | 值 | 角色/解释 |
| --- | --- | --- | --- |
| `...csrMod.io_in_bits_wen` | 41700 | `0x1`（41701 回 0） | CSR 部件收到写使能 |
| `...csrMod.io_in_bits_addr[11:0]` | 41700 | `0x7b0` | 地址为 `dcsr` |
| `...csrMod.dcsr.w_wen` | 41701 | `0x1`（41702 回 0） | `dcsr` CSRModule 的写使能，CSR 写被接受 |
| `...csrMod.dcsr.w_wdata[63:0]` | 41701 | `0x400001c3` | 写值清除了 bit19（原 `0x400801c3`） |
| `...csrMod.dcsr.regOut_CETRIG` | 41702 | `0x0` | CETRIG 由 1 变 0，写效果生效 |
| `...csrMod.debugMod.io_out_criticalErrorStateEnterDebug` | 41702 | `0x0` | `Debug.scala:75` 的 `criticalErrorState && CETRIG` 因 CETRIG=0 不再成立 |

因此 `csrrc zero,dcsr,t0` 的写请求和寄存器更新在硬件上已经完成；没有观察到 CSR 写被拒绝或数据保持旧值。

### 4. 同一周期 criticalErrorState 重新拉高并阻断提交

| 信号 | cycle | 值 | 角色/解释 |
| --- | --- | --- | --- |
| `...csrMod.criticalErrorState` | 41702..50055 | `0x1` | `NewCSR.scala:297` 的粘滞 `RegEnable(true.B, false.B, io.fromTop.criticalErrorState \|\| criticalErrorStateInCSR)` 保持为 1 |
| `...csrMod.io_status_criticalErrorState` | 41702..50055 | `0x1` | `NewCSR.scala:1516` 的组合输出 `criticalErrorState && !dcsr.regOut.CETRIG` 在 CETRIG 变 0 的同一周期变为 1 |
| `...rob.io_csr_criticalErrorState` | 41702..50055 | `0x1` | 经 `Backend.scala:312` / `582` 与 `CtrlBlock.scala:801` 路由到 ROB |
| `...rob.blockCommit` | 41702..50055 | `0x1` | `Rob.scala:781-782` 中 `blockCommit` 包含 `criticalErrorState` 项 |
| `...rob.io_commits_isCommit` | 41702..50055 | `0x0` | `Rob.scala:785` `io.commits.isCommit := state === s_idle && !blockCommit` |
| `...rob.state` | 41702..50055 | `0x0` | ROB 状态保持 `s_idle`（`Rob.scala:298`，`Enum(2)` 的 0） |
| `...rob.io_commits_commitValid_0` | 41703..50055 | `0x1` | 提交有效位保持为 1，但 `isCommit=0`，无法真正退休 |

从 cycle 41702 起因组合反馈重新拉高 `io.status.criticalErrorState`，ROB `blockCommit` 恒为 1，`io.commits.isCommit` 恒为 0。`rob.state_next` 在 41702 后保持 0，未进入 `s_walk`；`DebugMod` 的 `enterDebug` 输出也在 41702 变 0，且 `debugMode` 仍为 1：hart 留在 Debug Mode 中却无法退休任何后续指令。

### 5. 清除后无前进、无重定向/flush、无 DRET

- cycles `41400..42200` 内，`inner_ctrlBlock.io_redirect_valid`、`rob.io_redirect_valid`、`rob.io_flushOut_valid`、`rob.redirectValidReg`、`rob.redirectAll`、`redirectGen.flushAfter_valid`、`csrMod.io_in_bits_redirectFlush` 采样均为 `0`；说明目标指令与后续冻结不是由重定向或流水线 flush 造成，而是提交级阻断。
- `csrMod.io_in_bits_dret` 在窗口内及 50055 采样均为 `0`；程序没有到达 `0x8000223c` 的 `dret`。
- `csrMod.io_in_bits_wen` 在 41700 之后保持 0；没有后续 `dcsr` 回读（`0x80002208`）或 `dpc` 写（`0x8000222c`）到达 CSR 模块。
- PC 队头在 41699..50055 始终为 `0x80002204`；运行在 50,000 周期达到上限，日志记录 `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000b8`、`instrCnt=14,012`、`cycleCnt=50,000`（隔离复跑在 putc 辅助例程另一指令 `pc=0x800000b0`、`instrCnt=14,016` 处到达同一上限；终端日志 PC 与 ROB 队头 PC 是不同的观测来源，本报告不推断二者差异的具体来源）。

## 提交/架构状态与自检证据

- 波形 UART 输出包含完整 `RESULT: ... state=OK` 行，与 `run/runs/cetrig_critical.bin-selfcheck/emu.log` L7 完全一致。
- 进入 critical-error Debug Mode 后，M-mode trap CSR 快照在波形中为 `mepc=0x80007a00`、`mcause=0x5`、`mtval=0x55`；`mstatus` 在 cycle 24916 变为 `0x40a00000000`（MDT=1），`mnstatus` 在 UART 自检中为 `0x1800`（NMIE=0）。
- 目标指令是 CSR 指令，不涉及 load/store/AMO/向量访存；无需 LSQ/DCache/StoreQueue 扩展分析。
- 本运行使用 `--no-diff`，没有任何外部参考模型或 difftest 比较；判据是 UART 自检 `RESULT: ... state=OK` 加上周期上限终止，符合本 issue 的 selfcheck 参考分类。未执行 fixed RTL 对照。

## 模块 FSM、信号来源与 Chisel 源码摘录

以下路径均相对于 XiangShan 仓库，RTL commit 为 `1fd6f257469ba99a00004595c92a3e5d482e9619`；JSON 中记录同一出处。

- **CSR 粘滞状态与输出** — `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:297`、`:302`、`:1516`：

```scala
// NewCSR.scala:297
val criticalErrorState = RegEnable(true.B, false.B, io.fromTop.criticalErrorState || criticalErrorStateInCSR)
// NewCSR.scala:302
val holdDpc = RegEnable(criticalErrorState && dcsr.regOut.CETRIG, false.B, dretEvent.valid)
// NewCSR.scala:1516
io.status.criticalErrorState := criticalErrorState && !dcsr.regOut.CETRIG.asBool
```

  `criticalErrorState` 是粘滞寄存器；`:1516` 未加 `!debugMode` 条件，因此在 Debug Mode 内清除 `CETRIG` 会使 `io.status.criticalErrorState` 再次为 1。`holdDpc` 在目标窗口为 0；本报告不把它当作阻断原因。

- **CSR 写接口** — `src/main/scala/xiangshan/backend/fu/NewCSR/CSRModule.scala:22-58`：`w.wen`/`w.wdata` 写入 CSR 字段；`src/main/scala/xiangshan/backend/fu/NewCSR/DebugLevel.scala:312` 将 `dcsr.CETRIG` 定义为 RW bit19；`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:185`、`:402` 把 `csrMod.io.status.criticalErrorState` 导出为 `csrOut.criticalErrorState`。
- **Debug 入口判定** — `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:75`：`val criticalErrorStateEnterDebug = trapInfo.bits.criticalErrorState && dcsr.CETRIG.asBool`；当 CETRIG=0 时为 0 (cycle 41702 观测吻合)。
- **后端/ROB 路由** — `src/main/scala/xiangshan/backend/Backend.scala:312`、`:582`；`src/main/scala/xiangshan/backend/CtrlBlock.scala:801`；`src/main/scala/xiangshan/backend/rob/Rob.scala:769-785`：

```scala
// Rob.scala:769-785
val criticalErrorState = io.csr.criticalErrorState
...
val blockCommit = misPredBlock || lastCycleFlush || hasWFI || io.redirect.valid ||
  (deqNeedFlush && !deqHasFlushed) || deqFlushBlock || criticalErrorState || traceBlock
io.commits.isCommit := state === s_idle && !blockCommit
```

  ROB 状态枚举在 `Rob.scala:298-300`：`val s_idle :: s_walk :: Nil = Enum(2)`，波形 `state=0` 即 `s_idle`；`state_next` 在 41702 后保持 0。
- **ROB 提交冻结**：`blockCommit` 由 0 变 1 的同一周期 `io.commits.isCommit` 由 1 变 0；`commitValid_0` 后续仍为 1，说明阻断点在 ROB 的 `blockCommit` 而非取指/执行单元主动清空。

## 前端预测/重定向与气泡/性能分析

- 重定向/flush 分析：目标 PC 位于 Debug Mode 内的 CSR 指令，不是分支/异常重定向路径。完整波形在 cycles `41400..42200` 内上述 7 个 redirect/flush 信号均为 0；没有观察到 redirect/flush，也没有 `io_in_bits_redirectFlush` 刷新。由此可排除“清除指令被重定向/flush 冲洗后重取”的解释。
- 气泡/性能：目标指令在 ROB 队头停留 41699..50055；其写在 41701 接受、CETRIG 在 41702 生效，41702..50055 共 8,354 个采样周期内 `blockCommit=1`、`isCommit=0`、`commitValid_0=1` 且 `debug_pc=0x80002204` 不变，明确归因于 `Rob.scala:781-785` 的 `blockCommit(criticalErrorState)`，不是前端取指气泡或并发资源压力。由于本报告只追踪选定信号，未对其他流水级做完整 `valid/ready` 气泡统计，也不声称已量化所有非目标接口。

## 一致性与检查

- bug 一致性判定：`consistent`（置信度 `high`）
- C1 `reproduced_and_rtl_bug`：`pass` — reproduced=true 且 is_rtl_bug=true，触发强制波形分析。
- C2 `target_pc_resolved`：`pass` — 目标 PC `0x80002204` 来自 `case/issue.json` 与反汇编。
- C3 `target_pc_in_disasm`：`pass` — `case/programs/disasm/cetrig_critical.disasm: 80002204: 7b02b073 csrrc zero,dcsr,t0`。
- C4 `target_pc_in_waveform`：`pass` — 在 41699..41706 的 ROB 提交通道 PC 中观察到目标 PC。
- C5 `trap_mepc_matches_target`：`unknown` — `mepc=0x80007a00` 是 critical-error Debug 入口之前 M-mode trap 的保存值；目标 PC 是 Debug Mode 内指令，critical-error Debug 入口不更新 trap CSR。
- C6 `reported_actual_matches_waveform`：`unknown` — 运行日志的 `RESULT` 与波形 UART 一致（C7/人工确认），但 issue 文本没有独立的参考模型断言值逐字段对照。
- C7 `uart_matches_run_result`：`pass` — UART 输出匹配运行日志 `RESULT` 行。
- C8 `manual_csr_clear_commit_block_chain`：`pass` — 完整波形证明 41700/41701 写被接受、41702 CETRIG 清零，同周期 `status.criticalErrorState` 拉高导致 `blockCommit=1`、`isCommit=0`，与 Chisel 逻辑一致。
- C9 `no_forward_progress_after_clear`：`pass` — 41702..50055 冻结，UART 停在 `BEFORE_CLEAR`，无 DRET，与周期上限终止一致。
- C10 `frontend_redirect_flush_inactive`：`pass` — 补充查询的 redirect/flush/dret 信号在目标窗口均为 0。
- 矛盾项（contradictions）：无。
- 未验证项（unverified）：见下节。

## 未覆盖 / 未确认项

- 仅覆盖 `cetrig_critical.bin` 的这一次匹配配置运行（1 core、`KunminghuV2Config`、50,000 周期上限）；未覆盖其他程序、核数或配置。
- 未使用参考模型（`--no-diff`），没有 fixed/修补 RTL 对照运行；C5/C6 保持 `unknown`。
- 未逐级读取所有前端/译码/重命名/发射/LSQ 握手、物理寄存器写回和向量状态；本报告对 redirect/flush/dret 的补查只覆盖列出的信号窗口。
- 终端日志的上限 `pc=0x800000b8`（隔离复跑 `pc=0x800000b0`，JTAG 墙钟时序决定的 putc 辅助例程落点）与波形 ROB 队头 `pc=0x80002204` 属于不同观测来源，本报告不推断该差异的传播路径。
- 完整波形只在分析期间保留在 `run/wave_full/`，最终收尾清理后以本报告和 JSON 中的路径、字节数、SHA256、`complete`/purge 元数据为准；`run/wave/` 是交付的派生窗口，不是完整波形原文件。

## 完整波形与交付窗口

- `run/wave_full/`：workplace 中由 trace-enabled EMU 生成的完整 VCD，用于本次分析；分析/报告完成后清理，保留路径、字节数、SHA256、`complete=true`、`purged`/`purged_at`/`purge_reason` 元数据，永不进入 deliver。
- `run/wave/`：交付用的派生关键窗口 `run/wave/cetrig_critical_window.vcd`（选定 59 个信号、cycles 41500..42100）与文本事件摘录 `run/wave/text/cetrig_critical_events.txt`。两者由 wavekit 从完整波形派生，不是二进制截断。
- 清单：`run/wave/wave_manifest.json` 记录完整波形 tombstone、窗口波形 SHA256 和生成工具。
- 本报告明确区分 `run/wave_full/` 的完整捕获与 `run/wave/` 的交付窗口。
