# #5958 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000258`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/kmh-v2-vector-replay-min-poc-nemu_window.vcd`（cycles `6961..7522`）
- 完整波形：`run/wave_full/kmh-v2-vector-replay-min-poc-nemu.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`bne	a4,a5,800002dc <main+0x212>`

## 覆盖范围

- 程序：`kmh-v2-vector-replay-min-poc.bin`
- 时间窗口：cycles `6961..7522`，time `13922..15044`
- 已读取信号数：40
- 人工复核：在同一 SHA256 的完整波形中读取 `loadQueueReplay`、`inner_vlMergeBuffer` 与 `memBlock.io_redirect_*` 内部信号，核对 replay entry 分配、调度、反馈与释放时序

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号；LoadQueueReplay 与 VL merge buffer 微架构因果链已人工复核，交付窗口 VCD 只包含 40 个选定信号
- 关键窗口为选定信号的派生 VCD；完整波形位于 `run/wave_full/`，分析/报告完成后清理并保留元数据，不随 deliver 交付
- 未在 RTL 上回放参考补丁验证修复；本包仅完成复现与因果分析

## 关键事件

### W1 目标 PC 0x80000258 在波形中被观察到

- `cycle=7111..7122`（节选）ROB commit 调试 PC 多次为 `0x80000258`，共在 58 个波形事件中观察到目标 PC。

### W4 目标 PC 与反汇编指令对应

- `cycle=7111` `disasm` = `08f71263`（`bne a4,a5,800002dc <main+0x212>`），与 `case/programs/disasm/kmh-v2-vector-replay-min-poc.disasm` 的 `80000258` 一致。

### W5 LoadQueueReplay entry 8 在 cycle 7478 分配

- `cycle=7477`：`loadQueueReplay.io_enq_1_valid=1`，`isLoadReplay=0`，`robIdx=0x4a`，`uopIdx=0`，`mbIndex=2`。
- `cycle=7478`：`allocated_8` 由 0 变为 1；`uop_8` 记录 `robIdx=0x4a`、`uopIdx=0`、`lqIdx=0x46`、`fuOpType=0x80`；`vecReplay_8_mbIndex=2`、`vecReplay_8_mask=0xff00`。
- `cycle=7479`：`allocated_9` 由 0 变为 1，为同一 `robIdx=0x4a` 的后续向量 load replay entry。

### W6 replay entry 8/9 被调度并返回 VL merge buffer

- `cycle=7515`：`io_replay_0_valid=1`（`schedIndex=9`），`io_replay_2_valid=1`（`schedIndex=8`）。
- `cycle=7518`：`inner_vlMergeBuffer.io_fromPipeline_0_valid=1` 与 `io_fromPipeline_2_valid=1`，对应 `mBIndex=2`。
- `cycle=7519`：`allocated_9` 由 1 变为 0，`allocated_8` 仍为 1。

### W7 cycle 7521 的 COMMIT 反馈直接触发 entry 8 断言

- `cycle=7521`：`inner_vlMergeBuffer.uopFinish_2=1`、`needCancel_2=1`、`io_toLsq_0_valid=1`；输出 `robIdx=0x4a`、`uopIdx=0`、`vaddr=0x900210ff8`、`feedback_0=0`、`feedback_1=1`。
- 同一拍 `loadQueueReplay.io_vecFeedback_0_valid=1`，`robidx=0x4a`，`uopidx=0`，`feedback_0=0`，`feedback_1=1`；此时 `allocated_8=1`、`needCancel_8=1`、`freeMaskVec_8=1`。
- 按 `src/main/scala/xiangshan/mem/vector/VecBundle.scala:170-178 @ 4d1d56db9374d8163c1475e0ebf41265ec85d240`，`feedback_0` 为 `FLUSH=0`、`feedback_1` 为 `COMMIT=1`，即本次命中 `vecLdCommit` 而非 flush。
- 按 `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:112-125 @ 4d1d56db9374d8163c1475e0ebf41265ec85d240`，`ToLsqConnect` 将 `!hasExp` 编码为 `COMMIT`、将 `hasExp` 编码为 `FLUSH`。
- 按 `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:741-746 @ 4d1d56db9374d8163c1475e0ebf41265ec85d240`，entry 8 的 `vecLdCommit(8)=1` 且 `allocated(8)=1`，直接触发 `XSError`：`vector load, should not have replay entry 8 when commit or flush.`。

### W8 redirect 与反馈同拍到达，entry 8 下一拍才释放

- `cycle=7520`：`memBlock.io_redirect_valid=1`，`robIdx=0x4a`，`level=1`（flush）。
- `cycle=7521`：`loadQueueReplay.io_redirect_valid=1`，`robIdx=0x4a`，`level=1`，但同拍 `allocated_8` 仍为 1，未能阻止同拍 `XSError`。
- `cycle=7522`：`allocated_8` 由 1 变为 0，即 entry 8 在断言触发后的下一拍才被 redirect 释放。

### W9 日志、RTL 与参考补丁互相印证

- `run/runs/kmh-v2-vector-replay-min-poc-nemu/emu.log:11`：`LoadQueueReplay.sv:22765` 断言失败；`:13`：`ABORT at pc = 0x80000258`；`:14`：`instrCnt = 5361, cycleCnt = 7468`；`:17`：`vector load, should not have replay entry 8 when commit or flush.`。
- RTL 反馈接口位于 `VMergeBuffer.scala:112-125`，断言条件位于 `LoadQueueReplay.scala:732-746`，与完整波形在 cycle 7521 观察到的反馈与残留 entry 完全一致。
- `run/possible-fix-loadqueue-replay-vector-release.patch` 为 issue 附件参考补丁，同样针对反馈时释放 replay entry 的路径，与波形定位的根因一致。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000258 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 `80000258: 08f71263 bne a4,a5,800002dc <main+0x212>` |
| C4 target_pc_in_waveform | `pass` | 在 58 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 不适用：该失败是微架构内部断言，未进入 CSR trap 路径 |
| C6 reported_actual_matches_waveform | `pass` | cycle 7521 `allocated_8=1` 且匹配的 `COMMIT` 反馈命中 entry 8，与日志断言文本、entry 8 编号一致 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| C8 microarch_assertion_root_cause | `pass` | entry 8 在 cycle 7478 分配，cycle 7521 未释放且收到 COMMIT 反馈，直接触发 `LoadQueueReplay.scala:746` XSError |
| C9 assertion_signature_matches_log | `pass` | 断言文本、ABORT PC、instrCnt、cycleCnt 与 `emu.log` 一致 |

### 未验证项

- C5 不适用：该失败是微架构内部断言，未进入 CSR trap 路径，不能据此要求 `mcause/scause/mepc/sepc` 更新。
- C7 unknown：无自检 `RESULT` 行或波形 UART 信号不可用，不构成矛盾。
- 未在 RTL 上回放参考补丁验证修复；本包仅完成复现与因果分析。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口（cycles `6961..7522`），不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 备注

- 自动 `wave_analyze.py` 仅核对 PC/CSR/UART，因此初次输出为 `partially_consistent`；人工复核完整波形后，确认 cycle 7521 的 `allocated_8=1` 与同身份 `COMMIT` 反馈直接触发断言，最终判定为 `consistent`（置信度 `high`）。
- 日志 `time=7472` 为模拟器内部报告时间；波形按 `TOP.clock` 上升沿编号为 cycle 7521，两者时钟计数体系不同，不直接按数值相等比较。
- 该路径表明 `VL merge buffer` 发出 commit/flush 反馈时，对应 `LoadQueueReplay` entry 必须已经释放；本次波形中 entry 8 到下一拍才由 redirect 释放，与断言检查存在同拍竞态。
