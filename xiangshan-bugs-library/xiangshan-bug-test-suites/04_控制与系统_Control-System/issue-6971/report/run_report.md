# #6971 带程序复现 · reproduced

核心bug:NewCSR.scala:1516-1521 将 `io.status.criticalErrorState` 组合为粘滞 `criticalErrorState && !dcsr.regOut.CETRIG` 且未排除 Debug Mode，Debug Mode 内 `0x80002204` 清除 `dcsr.CETRIG` 后同一周期重新拉高该信号，经 `Backend.scala:312/582`、`CtrlBlock.scala:801` 送入 `Rob.scala:769-785` 的 `blockCommit`，使 ROB 队头永久无法退休，后续 dcsr 回读、dpc 设置与 DRET 都不能执行。

## 触发条件合取式

(RTL 提交 1fd6f257469ba99a00004595c92a3e5d482e9619)
∧ (KunminghuV2Config)
∧ (NUM_CORES=1)
∧ (mnstatus.NMIE=0)
∧ (mstatus.MDT=1)
∧ (在 M 模式触发 trap 进入 critical-error Debug Mode)
∧ (dcsr.CAUSE=7)
∧ (dcsr.CETRIG=1)
∧ (dpc=0x80000060)
∧ (当前处于 Debug Mode)
∧ (PC=0x80002204)
∧ (执行 csrrc zero,dcsr,t0)
∧ (X(t0)=0x80000)
∧ (该指令使 dcsr.CETRIG 由 1 变为 0)
∧ (criticalErrorState 粘滞寄存器值为 1)

完整规则：
(RTL 提交 1fd6f257469ba99a00004595c92a3e5d482e9619) ∧ (KunminghuV2Config) ∧ (NUM_CORES=1) ∧ (mnstatus.NMIE=0) ∧ (mstatus.MDT=1) ∧ (在 M 模式触发 trap 进入 critical-error Debug Mode) ∧ (dcsr.CAUSE=7) ∧ (dcsr.CETRIG=1) ∧ (dpc=0x80000060) ∧ (当前处于 Debug Mode) ∧ (PC=0x80002204) ∧ (执行 csrrc zero,dcsr,t0) ∧ (X(t0)=0x80000) ∧ (该指令使 dcsr.CETRIG 由 1 变为 0) ∧ (criticalErrorState 粘滞寄存器值为 1) ⇒ 该 CSRRC 指令正常退休，后续 dcsr 回读、dpc 设置与 DRET 依次提交并使 hart 退出 Debug Mode，ROB 队头不被 criticalErrorState 永久阻断

## 判定摘要

| 字段 | 值 |
| --- | --- |
| verdict | `reproduced` |
| reproduced | `true` |
| is_rtl_bug | `true` |
| deliver | `true` |
| issue_validity | `valid` |
| deterministic_verdict | `reproduced` |
| deterministic_evidence | `selfcheck_limit` |
| reference / model | `selfcheck`（`--no-diff`，程序内 UART 自检；无外部参考模型 diff） |
| RTL commit | `1fd6f257469ba99a00004595c92a3e5d482e9619`（运行时 EMU marker `Core  0's Commit SHA is: 1fd6f25746, dirty: 0`） |
| 配置 / 核数 | `KunminghuV2Config` / 1 core |
| EMU | `artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（295,657,344 bytes，SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`，trace-enabled VCD） |
| 目标 PC / 指令 | `0x80002204`：`7b02b073 csrrc zero,dcsr,t0` |
| 波形分析 | `run/wave/` 关键窗口 + `report/wave_analysis_report.md`；bug 一致性判定 `consistent`（confidence `high`） |
| 规范分析 | `report/spec_analysis_report.md`（Debug Spec 1.0 §4.1/§4.9.1；Privileged v20260120 §3.1.6.2/Ch10）；overall verdict `violation` |

## 输入与程序构造

- Issue 输入只有描述、metadata（`has_comments=false`）和两段源码片段（`program-01.txt`、`program-02.scala`），没有预编译 `.bin` 或 `.elf`。
- 依据 issue 描述构造了纯汇编最小自检程序 `cetrig_critical.s`，四件套位于 `case/programs/`：
  - `case/programs/bin/cetrig_critical.bin` SHA256 `32a6db2f187a55cd7265b2687311c3f2905907494d32f1b909660609d2ce2297`
  - `case/programs/elf/cetrig_critical.elf`（`elf_kind: reconstructed`）SHA256 `6891d02d11c68944e3d91ef91d4d5639f79dd1b102cc5ef0cbd9a65e3b102ab4`
  - `case/programs/disasm/cetrig_critical.disasm` SHA256 `5ee37453039cac42a634439f714b7671b056a1947a47435699a452340484ae97`
  - `case/programs/src/cetrig_critical.s` SHA256 `f9e4546afb2615fdb839a82edeae0cfab73ca6f04a6ce955452f4092d62f920b`
  - 辅助文件：`case/programs/src/build.sh` SHA256 `5d5da11a5e5dfda6856535956f35e9beca2547324e497a9b3a9ca46049543f6b`、`case/programs/src/link.ld` SHA256 `b2777c2c9107bca93aad8fcb6b451be8deb7bce9751b2aa7d3134446ecb3631e`、`case/programs/src/jtag_driver.py` SHA256 `b81f84bfcf8dcb9e3082046826eed233d62c4553f16a2b6e110980b5781384f7`
- 重建验证：使用 `case/programs/src/build.sh` 在隔离目录重新汇编/链接后，BIN、ELF、disasm/SHA256 与交付件逐字节一致；ELF 由 `.s` 重建并明确标注为 `reconstructed`。
- JTAG 调试入口：EMU 以 `--enable-jtag --remote-jtag-port 23334` 启动，`case/programs/src/jtag_driver.py` 通过 remote bitbang 驱动两次调试会话。boot ROM 先执行 `csrrsi zero,mnstatus,8` 将 `mnstatus.NMIE=1`；程序的 `mtvec=ecall_insn`，第一次 ECALL 进入 `TrapEntryMN` 清 `NMIE` 并重定向重执行，第二次 ECALL 在 `NMIE=0`、`mstatus.MDT=1` 下触发 critical-error；JTAG 第一次会话设置 `dcsr.CETRIG=1`、`dpc=m_resume`，第二次会话进入 critical-error Debug Mode（cause=7）后执行自检并在 `0x80002204` 清除 `dcsr.CETRIG`。

## 运行命令与观测结果

### 运行记录

- 运行目录：`run/runs/cetrig_critical.bin-selfcheck/`（`command.json`、`result.json`、`emu.log`、`environment.json`）
- 运行状态：`outcome=limit`、`exit_code=0`、`timed_out=false`、`duration_seconds=286.0`、`timeout_seconds=900.0`
- 命令（包内相对路径）：

```bash
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/bin/cetrig_critical.bin \
  --no-diff --ram-size=256MB -C 50000 \
  --dump-wave-full --wave-path=run/wave_full/cetrig_critical.bin-selfcheck.vcd \
  --enable-jtag --remote-jtag-port 23334
# 另一终端/进程运行驱动：
python3 case/programs/src/jtag_driver.py --port 23334 \
  --emu-log run/runs/cetrig_critical.bin-selfcheck/emu.log
```

### 关键日志行（`run/runs/cetrig_critical.bin-selfcheck/emu.log`）

- L7：`RESULT: dcsr=00000000400801C3 dpc=0000000080000060 mstatus=0000040A00000000 mnstatus=0000000000001800 mepc=0000000080007A00 mcause=0000000000000005 mtval=0000000000000055 state=OK`
- L8：`CRIT_ENTRY`
- L9：`BEFORE_CLEAR`
- 未出现：`AFTER_CLEAR`、`DRET_ATTEMPT`、`DRET_OK`、`MTRAP`（也在 selfcheck forbidden regex 列表中，实际命中为空）
- L27921：`Core  0's Commit SHA is: 1fd6f25746, dirty: 0`
- L27924：`Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000b8`
- L27925：`Core-0 instrCnt = 14,012, cycleCnt = 50,000, IPC = 0.280240`
- L27927：Host time 约 280,640 ms（实际运行约 286 s）
- JTAG 时序说明：remote-bitbang 驱动由主机墙钟轮询/等待，调试会话与 postexec 到达的 RTL 周期随主机速度略有偏移。隔离复跑在 `-C 50000` 处记录 `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000b0`、`instrCnt = 14,016`（原始运行为 `pc = 0x800000b8`、`instrCnt = 14,012`），两者都落在 `0x800000b0` 起始的 UART putc 辅助例程内；实质自检结果一致，终端 PC 不作为稳定复跑签名。

### 自检判据

- 期望正则：`^RESULT: .* state=OK$`（已命中）
- 禁止正则：`^(?:AFTER_CLEAR|DRET_ATTEMPT|DRET_OK|MTRAP|HIT BAD TRAP|HIT GOOD TRAP|S1_BAD)$`（无命中）
- 期望结果：`limit`（到达周期上限）；实际结果：`limit`，`selfcheck.matches_expected=true`
- 含义：程序按预期进入 critical-error Debug Mode（cause=7、CETRIG=1），自检 RESULT 显示入口状态正确；清除 CETRIG 后不应出现的后续标记均未出现，且 hart 不再有正退休，直到 50,000 周期上限。

## RTL 分析

以下 RTL 引用均相对于 XiangShan 仓库，commit 为 `1fd6f257469ba99a00004595c92a3e5d482e9619`。

### 触发条件（合取式）

1. 进入 critical-error Debug Mode：程序先使 `mnstatus.NMIE=0`，再在 `mstatus.MDT=1` 时触发 trap；第一次 ECALL 走 `TrapEntryMN` 清 NMIE 并重定向重执行，第二次 ECALL 触发 critical-error。
2. `dcsr.CETRIG=1`：由 JTAG 第一次调试会话写入（`dcsr=0x400801C3`，bit19=1）。
3. Debug Mode 中执行清除指令：在 `0x80002204` 执行 `7b02b073 csrrc zero,dcsr,t0`（`t0=0x80000`，清除 `dcsr.CETRIG`）。

上述三项在实际运行中全部满足（`emu.log` L7 的 `dcsr=...400801C3`、`mnstatus=0x1800`、`mstatus=0x40A00000000`，以及波形中 41699 起 ROB 队头 PC 为 `0x80002204`）。

### 缺陷机制与源码摘录

- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:296-302`：

```scala
val criticalErrorStateInCSR = Wire(Bool())
val criticalErrorState = RegEnable(true.B, false.B, io.fromTop.criticalErrorState || criticalErrorStateInCSR)
val holdDpc = RegEnable(criticalErrorState && dcsr.regOut.CETRIG, false.B, dretEvent.valid)
```

- `NewCSR.scala:1516-1521`：

```scala
io.status.criticalErrorState := criticalErrorState && !dcsr.regOut.CETRIG.asBool
...
val csr_dbltrp_inMN = !mnstatus.regOut.NMIE && hasTrap && !(entryDebugMode || debugMode)
...
val criticalErrorStateInCSR = ...
```

  `io.status.criticalErrorState` 未加 `!debugMode` 排除条件。Debug Mode 内 CSRRC 使 `dcsr.regOut.CETRIG=0` 时，粘滞 `criticalErrorState=1` 使该组合输出重新为 1。

- `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:75-77`：

```scala
val criticalErrorStateEnterDebug = trapInfo.bits.criticalErrorState && dcsr.CETRIG.asBool
...
val hasDebugException = hasDebugEbreakException || triggerEnterDebugMode || hasSingleStep || criticalErrorStateEnterDebug
```

  当 CETRIG 清 0 后 `criticalErrorStateEnterDebug` 为 0（波形 41702 观测 `debugMod.io_out_criticalErrorStateEnterDebug=0`），但 `debugMode` 仍为 1，hart 留在 Debug Mode。

- `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:185` 与 `:402`：`csrMod.io.fromTop.criticalErrorState := io.csrin.get.criticalErrorState`；`csrOut.criticalErrorState := csrMod.io.status.criticalErrorState`。
- `src/main/scala/xiangshan/backend/Backend.scala:312`、`:582`、`:967-969`：`ctrlBlock.io.robio.csr.criticalErrorState := intExuBlock.io.csrio.get.criticalErrorState`；`csrin.criticalErrorState := backendCriticalError`；`backendCriticalError := criticalErrors.map(_._2).reduce(_ || _)`；`io.toTop.cpuCriticalError := csrio.criticalErrorState`。
- `src/main/scala/xiangshan/backend/CtrlBlock.scala:801`：`rob.io.csr.criticalErrorState := io.robio.csr.criticalErrorState`。
- `src/main/scala/xiangshan/backend/rob/Rob.scala:298-300`、`:769-785`：

```scala
val s_idle :: s_walk :: Nil = Enum(2)
val state = RegInit(s_idle)
...
val criticalErrorState = io.csr.criticalErrorState
val traceBlock = io.trace.blockCommit
val blockCommit = misPredBlock || lastCycleFlush || hasWFI || io.redirect.valid ||
  (deqNeedFlush && !deqHasFlushed) || deqFlushBlock || criticalErrorState || traceBlock
io.commits.isWalk := state === s_walk
io.commits.isCommit := state === s_idle && !blockCommit
```

### 波形闭环证据（`report/wave_analysis_report.md` / `report/wave_analysis.json`）

- 41699：ROB 队头 `rob.io_commits_info_0_debug_pc=0x80002204` 且 `commit_v=1`；PC 锚点稳定在目标 CSRRC。
- 41700：`csrMod.io_in_bits_wen=1`、`io_in_bits_addr=0x7b0`。
- 41701：`csrMod.dcsr.w_wen=1`、`w_wdata=0x400001c3`（bit19 清 0）。
- 41702：`dcsr.regOut_CETRIG` 1→0；同周期 `csrMod.io_status_criticalErrorState` 0→1、`csrMod.criticalErrorState` 保持 1、`rob.io_csr_criticalErrorState` 0→1、`rob.blockCommit` 0→1、`rob.io_commits_isCommit` 1→0、`rob.state` 保持 0（`s_idle`）、`debugMod.io_out_criticalErrorStateEnterDebug` 1→0、`debugMode=1`。
- 41703：`rob.io_commits_commitValid_0=1` 保持，但 `isCommit=0`、PC 保持 `0x80002204`，直到 50055。
- 41400..42200 直接对完整波形补查：`inner_ctrlBlock.io_redirect_valid`、`rob.io_redirect_valid`、`rob.io_flushOut_valid`、`rob.redirectValidReg`、`rob.redirectAll`、`redirectGen.flushAfter_valid`、`csrMod.io_in_bits_redirectFlush` 全部恒为 0；`csrMod.io_in_bits_dret=0`。排除重定向/flush 和 DRET。
- UART 输出停在 `BEFORE_CLEAR`，无 `AFTER_CLEAR`/`DRET_ATTEMPT`/`DRET_OK`，与运行日志一致。

## AI 语义复核

- **Issue 有效性**：`valid`。Issue 描述的是 `kunminghu-v2` 在 critical-error Debug Mode 内清除 `dcsr.CETRIG` 后退休被阻塞、DRET 无法到达；属于可运行的运行时 RTL 缺陷，不是配置/构建问题或预期行为。
- **是否复现 issue**：`reproduced=true`。匹配 commit/config/cores 的 trace-enabled EMU 上，程序自检进入 critical-error Debug Mode（`dcsr=0x400801C3`、`mnstatus=0x1800`、`mstatus=0x40A00000000`），CSRRC 写被接受且 CETRIG 实际变为 0，但随后不再有正退休，读回/dpc/DRET 均未执行，到达 50,000 周期上限。
- **是否运行时 RTL bug**：`is_rtl_bug=true`。缺陷位于 RTL 组合逻辑：`NewCSR.scala:1516` 的 `io.status.criticalErrorState` 没有排除 Debug Mode，Debug Mode 内清 CETRIG 后同周期重新拉高，经 CSR wrapper/Backend/CtrlBlock 进入 ROB `blockCommit`，永久阻断退休。
- **替代解释排查**：不是程序死循环或 JTAG 驱动等待错误（程序 UART 打印到 `BEFORE_CLEAR`，CSR 写已被硬件接受）；不是重定向/flush 清空流水（补查信号全 0）；不是 CSR 写被拒绝（`w_wen=1`、`w_wdata=0x400001c3`、`CETRIG` 1→0）；不是外部 difftest 失配（本次使用 `--no-diff` 程序内自检）。
- **交付判定**：`deliver=true`。匹配 EMU 运行成功、程序四件套与重建校验完整、RTL 波形与规范分析闭环、`bug_consistency.verdict=consistent`、规范综合判定 `violation`。
- **已知限制**：仅单配置（`KunminghuV2Config`、1 core）和 50,000 周期上限；未使用参考模型 diff，未做 fixed RTL 对照；波形分析未覆盖所有前端/LSQ 握手信号，仅覆盖列出的关键信号和补查信号；终端日志 `pc=0x800000b8`（隔离复跑 `pc=0x800000b0`，均位于 UART putc 辅助例程，JTAG 墙钟时序决定落点）与 ROB 队头 `pc=0x80002204` 属不同观测来源，未推断该差异传播路径。

## 波形与规范结论

### 波形

- 完整波形：`run/wave_full/cetrig_critical.bin-selfcheck.vcd`，9,433,747,539 bytes，SHA256 `1335ce72e42145d15294c6ac78d42ff3ab18a5cd148a4fa3afeef25b2366d8f0`，`complete=true`，在 workplace 分析后由收尾流程清理并保留路径/字节数/SHA256/complete/purged 元数据；不进入 deliver。
- 交付窗口：`run/wave/cetrig_critical_window.vcd`（19,693 bytes，SHA256 `ce8807a01184afdb7f68dd4ddd0376c0dfa0a56c6ab863d88f1421b39c2be78b`，cycles 41500..42100）与 `run/wave/text/cetrig_critical_events.txt`（9,297 bytes，SHA256 `3b6bf1932ce08a3b2838650e31e9b8bf560a49b75b68df378885d3a3040d321e`）。
- bug 一致性：`consistent`（`high`）；C1–C4、C7–C10 通过，C5/C6 为 `unknown`（`mepc` 是 critical-error Debug 入口前的 M-mode trap 旧值；issue 文本无独立参考模型实际值逐字段对照），无矛盾项。

### RISC-V 规范

- 规范分析结论：`violation`，置信度 `high`（详见 `report/spec_analysis_report.md`、`report/spec_analysis.json`）。
- 依据：RISC-V Debug Specification 1.0（Revised 2025-02-21, Ratified）§4.1 Debug Mode（printed p48/PDF53、p49/PDF54）、§4.9.1 dcsr `cetrig`（printed p53/PDF58）；RISC-V Privileged Architecture v20260120 §3.1.6.2（printed p34/PDF41）、Chapter 10 Smdbltrp（printed p97/PDF104）。
- 核心结论：Debug Mode 要求已实现指令正常退休并保证前向进展，且允许调试器清除 `cetrig` 后继续/恢复；实际 RTL 接受写并清 CETRIG 后立即因未排除 Debug Mode 的 `criticalErrorState` 组合路径阻断 ROB 退休，违反规范。

## 证据文件索引

- `case/issue.json`、`case/programs/programs.json`
- `run/result.json`、`run/version.json`
- `run/runs/cetrig_critical.bin-selfcheck/{command.json,result.json,emu.log,environment.json}`
- `run/wave/wave_manifest.json`、`run/wave/cetrig_critical_window.vcd`、`run/wave/text/cetrig_critical_events.txt`
- `report/wave_analysis.json`、`report/wave_analysis_report.md`
- `report/spec_analysis.json`、`report/spec_analysis_report.md`
- 程序源码与重建脚本：`case/programs/src/{cetrig_critical.s,link.ld,build.sh,jtag_driver.py}`
