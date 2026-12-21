# #6497 波形分析 · PASS

本分析使用 wavekit 0.8.3（`VcdReader`）解析完整波形，按 `TOP.clock` 上升沿（`posedge`）采样。本报告中的 cycle 均指 wavekit 给出的 VCD 绝对周期号。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000013e`（`8000013e: 34463073 csrc mip,a2`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/lcofip-lost-poc-riscv64-xs_window.vcd`（cycles `43450..43599`，time `86900..87198`，150 cycles，80 个选定信号）
- 完整波形：`run/wave_full/lcofip-lost-poc-riscv64-xs.bin-nemu.vcd`（8,950,419,174 bytes，SHA256 `56c9595d454c8cf0135e5b2ca5bb45429190f4036f7628e4f02e49708423d91d`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 核心结论：在最终失败执行中，`mhpmcounters_8`（`Mhpmcounter11`）于 cycle 43593 回绕并产生单拍 `mip.lcofiReq=1`（此时 `Mhpmevent11.regOut_OF=0`），同拍 `csrc mip,a2` 正在 CSR 单元执行；cycle 43594 溢出把 `mhpmevent11.OF` 置 1、`mip.LCOFIP` 短暂置 1，但同拍 RMW 的 T1 写回 `mip.w_wen=1` 携带旧值 `mip.w_wdata=0x0`（bit13=0）；cycle 43595 stale 写回生效后将 `mip.LCOFIP` 与 endpoint `io_bits_mip` 清回 0。此后 `OF` 保持 1，`lcofiReq` 因 `OF=1` 不再产生，`LCOFIP` 直到波形末尾（cycle 43599）仍为 0，计数溢出请求永久丢失。这与运行日志 `mip different at pc = 0x008000013e, right = 0x2000, wrong = 0x0` 一致。

## 方法与范围

- 解析工具：wavekit 0.8.3，`VcdReader`；未加载或匹配 `TOP.**`，仅按层次发现结果显式加载有界信号集合（80 个信号）。
- 运行记录：`run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/emu.log`（`diff_mismatch`，`ABORT at pc = 0x800002a8`，`instrCnt=12657`，`cycleCnt=43547`）。
- EMU：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`（SHA256 `a3b90572eae792981dbf62a65cd1ef21bffbec8d641002e868af75d17e8baed2`），RTL commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`，`DefaultConfig` / 1 core。
- 参考模型：`artifacts/references/ready-nemu.so`（NEMU commit `67da68a2590e3402d81729c7f9103fb1041fff80`）。
- 程序：`case/programs/bin/lcofip-lost-poc-riscv64-xs.bin`；反汇编 `case/programs/disasm/lcofip-lost-poc-riscv64-xs.disasm`。
- 窗口：cycles `43450..43599`，覆盖 `0x80000132`/`0x80000136`/`0x8000013a`/`0x8000013e` 四条 CSR 指令的最终失败执行与溢出窗口。
- X/Z 检查：对 `mip`、`lcofiReq`、`Mhpmevent11`、`mhpmcounters_8`、`mip.w_wen`/`w_wdata`、`rob` commit 控制等关键信号执行 `load_unknown_mask`，窗口内无 X/Z。
- 周期偏移说明：运行日志的 `cycleCnt=43547` 与 VCD 绝对周期轴存在固定偏移；本报告统一使用 wavekit 的 VCD 绝对周期号，不把两者混用。

## 信号来源与 Chisel 映射

| 波形信号 | 含义 | RTL 来源（commit `2e148b41d5`） |
| --- | --- | --- |
| `TOP.SimTop.endpoint.csr.io_bits_mip[63:0]` | endpoint CSR `mip` 快照 | `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala` 中 `mip` 模块输出 |
| `...exus_7.csr.csrMod.mip.regOut_LCOFIP` / `reg_LCOFIP` | `mip.LCOFIP` 寄存器及其输出 | `MachineLevel.scala:294-305` |
| `...exus_7.csr.csrMod.mip.lcofiReq` | count-overflow interrupt request | `NewCSR.scala:1271-1304` |
| `...exus_7.csr.csrMod.mip.w_wen` / `w_wdata[63:0]` | `mip` 写使能与写回值 | `MachineLevel.scala:294-305`、`wrapper/CSR.scala:71-93,104-112` |
| `...exus_7.csr.csrMod.wen` | CSR 写意图（wrapper/NewCSR 内部） | `wrapper/CSR.scala:82-112`、`NewCSR.scala:242-245,303-310` |
| `...exus_7.csr.csrMod.Mhpmevent11.regOut_OF` / `ofFromPerfCnt` | `mhpmevent11.OF` 与溢出输入 | `MachineLevel.scala:190-199`、`NewCSR.scala:1284-1292` |
| `...exus_7.csr.csrMod.mhpmcounters_8.regOut_ALL[63:0]` / `counterAdd[64:0]` / `toMhpmeventOF` | 架构 `mhpmcounter11` 的计数、65 位加法与回绕 | `MachineLevel.scala:350-364`（Seq 3..31 的第 8 项对应 `mhpmcounter11`，生成 Verilog 实例名 `mhpmcounters_8`） |
| `...exus_7.csr.io_in_valid` / `io_in_bits_ctrl_fuOpType[8:0]` / `io_in_bits_ctrl_robIdx_value[7:0]` / `io_out_valid` / `io_out_bits_ctrl_robIdx_value[7:0]` | CSR 单元执行握手与指令类型/ROB 索引 | `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala` |
| `...inner_ctrlBlock.rob.io_commits_info_{0..7}_debug_pc[49:0]` / `commit_v` / `debug_instr[31:0]` | ROB 提交 PC、有效位与指令位 | `src/main/scala/xiangshan/backend/rob/ROB.scala`（ROB commit 输出） |

说明：生成 RTL `NewCSR.sv` 中 `Mhpmcounter11Module` 实例名为 `mhpmcounters_8`，其 `toMhpmeventOF` 连接到 `Mhpmevent11.ofFromPerfCnt`，与 `NewCSR.scala:1280-1292` 的 `ofFromPerfCntVec(i)` 连接一致。

## 因果时间线

目标指令序列（反汇编）：

- `80000132: 34401073 csrw mip,zero`（清 `mip`）
- `80000136: 32b51073 csrw mhpmevent11,a0`（配置 event 4，`OF=0`）
- `8000013a: b0b59073 csrw mhpmcounter11,a1`（初始化计数器为负值 `-k`）
- `8000013e: 34463073 csrc mip,a2`（RMW：读取 `mip` 并写回 `old & ~a2`，`a2` 仅含 `SSIP` 掩码位）

ROB 在 cycles `43592..43597` 提交 `0x8000013e`（`commit_v=1`，`debug_instr=0x34463073`；43592-43596 位于 port 0，43597 位于 port 7）。

| cycle | 关键信号与值 | 解释 |
| --- | --- | --- |
| 43592 | `mhpmcounters_8.regOut_ALL=0xfffffffffffffff9`，`counterAdd=0xffffffffffffffff`，`toMhpmeventOF=0`，`OF=0`，`lcofiReq=0`，`endpoint.io_bits_mip=0x0` | 计数器接近回绕；ROB 提交 `0x8000013e` |
| 43593 | `regOut_ALL=0xffffffffffffffff`，`counterAdd=0x10000000000000005`（bit64 进位），`toMhpmeventOF=1`，`Mhpmevent11.ofFromPerfCnt=1`，`Mhpmevent11.regOut_OF=0`，`mip.lcofiReq=1`；`csr.io_in_valid=1`，`csr.wen=1`，`fuOpType=11`，`inRob=117`；`mip.w_wen=0`，`mip.regOut_LCOFIP=0` | `mhpmcounter11` 回绕，`OF=0` 允许产生单拍请求；同时 `csrc mip,a2` 处于 CSR 读/执行拍并采样到 `mip.LCOFIP=0` |
| 43594 | `Mhpmevent11.regOut_OF=1`，`mip.lcofiReq=0`，`mip.regOut_LCOFIP=1`，`endpoint.io_bits_mip=0x2000`；`mip.w_wen=1`，`mip.w_wdata=0x0`（bit13=0）；`csr.io_out_valid=1`，`outRob=117` | 溢出请求将 `OF` 和 `LCOFIP` 置 1；同时 RMW 的 T1 写回用 T0 采样的旧值 `0x0` 写 `mip` |
| 43595 | `mip.regOut_LCOFIP=0`，`endpoint.io_bits_mip=0x0`，`Mhpmevent11.regOut_OF=1`，`mip.lcofiReq=0` | stale 写回覆盖并清零 `LCOFIP`；`OF=1` 使后续请求关闭 |
| 43596..43599 | `Mhpmevent11.regOut_OF=1`，`mip.lcofiReq=0`，`mip.regOut_LCOFIP=0`，`endpoint.io_bits_mip=0x0` | 请求永久丢失，直到波形末尾仍未恢复 |

## RTL 根因与上游修复

- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:294-305`：`mip.LCOFIP` 的更新优先级为 `when (fromSip.LCOFIP.valid || fromVSip.LCOFIP.valid || wen) ... .elsewhen(lcofiReq)`；`wen` 分支优先于 `lcofiReq`，且 `lcofiReq` 没有保持逻辑。
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:350-364`：`mhpmcounters` 的 `toMhpmeventOF := !countingInhibit & counterAdd.head(1)` 只在计数器回绕的单拍有效。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1271-1304`：`lcofiReqVec(i) := ofFromPerfCntVec(i) && !mhpmevent.OF.asBool`，因此 `lcofiReq` 是单拍脉冲；`OF` 一旦置 1，同一计数器不会再产生请求。
- `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:71-93,104-112`：RMW 在 `io.in.fire`（T0）采样 `regOut` 并寄存 `wdataReg`，在下一拍（T1）用该旧值写回 CSR。
- 上游修复 PR #6522 / commit `280b54bda8fbe9a0c544ecdec9a576371b6c1150` 将逻辑改为 `val lcofiReqHold = lcofiReq || RegNext(lcofiReq, false.B)`，并在 `wen` 之前优先处理 `lcofiReqHold`，从而跨过 RMW 的 T0/T1 窗口保留请求（既修复请求落在写回同拍被 `wen` 吞掉的路径，也修复请求落在 T0、随后被 T1 stale 写回清掉的路径）。

## 架构状态与 difftest 对比

- 运行日志 `run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/emu.log:L191`：`mip different at pc = 0x008000013e, right = 0x0000000000002000, wrong = 0x0000000000000000`；`right` 为 NEMU 期望（`LCOFIP=1`），`wrong` 为 DUT 实际（`LCOFIP=0`）。
- 原始日志 `case/original_logs/emu_diff_nemu.log` 的 PC、right/wrong、`ABORT at pc = 0x800002a8`、`instrCnt=12657`、`cycleCnt=43547` 与本次运行逐项一致。
- 波形 `TOP.SimTop.endpoint.csr.io_bits_mip[63:0]` 在 cycle 43594 短暂为 `0x2000`，在 cycle 43595 被 stale 写回清为 `0x0` 并保持到 cycle 43599；`Mhpmevent11.regOut_OF` 在同一时段保持 1。这与 DUT 日志 `wrong=0x0` 一致，也证实 `OF=1` 时 `LCOFIP` 未最终置 1。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x8000013e` 来自 `cli:--target-pc`，与 difftest 日志 `pc = 0x008000013e` 及原始日志一致 |
| C3 target_pc_in_disasm | `pass` | `8000013e: 34463073 csrc mip,a2` |
| C4 target_pc_in_waveform | `pass` | 在 cycles `43592..43597` 观察到 `0x8000013e` 以 `commit_v=1` 提交，`debug_instr=0x34463073` |
| C5 trap_mepc_matches_target | `unknown` | 本 issue 为直接 CSR 写与计数溢出竞争，未进入 trap 路径，C5 不适用 |
| C6 reported_actual_matches_waveform | `pass` | 波形显示 cycle 43593 产生 `lcofiReq=1`；cycle 43594 `OF=1`、`LCOFIP=1`、`mip.w_wen=1`、`wdata=0x0`；cycle 43595 起 `LCOFIP=0`、`mip=0x0`、`OF=1`，与日志 `right=0x2000, wrong=0x0` 对齐 |
| C7 uart_matches_run_result | `unknown` | 本 issue 使用 NEMU difftest，无自检 `RESULT:` 行；UART 仅输出 PoC 横幅 |

### 矛盾与未验证项

- 矛盾：无（`contradictions=[]`）。
- C5 `unknown`：无 trap；C7 `unknown`：无自检 RESULT 行。
- NEMU 期望值 `0x2000` 来自 `ready-nemu.so` difftest 日志，NEMU 内部状态不在 DUT 波形中。
- 关键窗口只包含选定信号；完整流水线其他级与全部内部信号未在交付窗口中逐拍追踪。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 自动 wavekit 分析给出 C1-C4 通过、C5/C7 不适用/unknown；人工复核在完整波形中补齐 C6 与 W5-W7 的 CSR/计数器证据，因此最终 `status=pass`、`bug_consistency.verdict=consistent`、`confidence=high`。
- 关键窗口内已检查控制信号 X/Z，无未知值；所有精确周期与数值可在 `run/wave/text/lcofip-lost-poc-riscv64-xs_events.txt` 中复核。
- 本次运行与 issue 原始日志的 PC、right/wrong、ABORT PC、instrCnt/cycleCnt 完全一致。
