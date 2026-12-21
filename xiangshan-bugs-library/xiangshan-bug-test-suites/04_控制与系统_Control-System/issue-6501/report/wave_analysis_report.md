# #6501 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000000c`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/minstret_write_minimal_window.vcd`（cycles `8180..8636`）
- 完整波形：`run/wave_full/minstret_write_minimal.bin-selfcheck.vcd`（2,119,883,468 bytes，SHA256 `387ad8b6d3b29da090f557e7f3e9861cc72bbe230e4b9a6eb4f240142d489b2a`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`csrr	t1,minstret`
- 人工因果复核：完整波形确认 `csrw minstret` 写入 `0x1000` 后，同一指令自身的退休增量把计数加到 `0x1001`，随后 `csrr` 读到 `0x1001`

## 覆盖范围

- 程序：minstret_write_minimal.bin
- 时间窗口：cycles `8180..8636`，time `16360..17272`
- 自动窗口已读取信号数：40
- 完整波形人工补读信号：ROB `io_commits_info_7_commit_v/debug_pc` 与 minstret CSR 单元 `w_wen`、`w_wdata`、`rdata`、`reg_ALL`、`robCommit_instNum_bits`

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 已人工核对 ROB 提交、minstret 写使能/写数据/累加与 `csrr` 读取的因果链；未逐级追踪 fetch/decode/rename/issue 全流水线
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/ 且不随 deliver 交付

## 关键事件

### W1 目标 PC 0x8000000c 在波形中被观察到

- `cycle=8330` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000000c`（stage=rob_commit match=exact）
- `cycle=8331` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000000c`（stage=rob_commit match=exact）
- `cycle=8332` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000000c`（stage=rob_commit match=exact）
- `cycle=8333` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000000c`（stage=rob_commit match=exact）
- `cycle=8334` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000000c`（stage=rob_commit match=exact）
- `cycle=8335` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000000c`（stage=rob_commit match=exact）
- `cycle=8336` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000000c`（stage=rob_commit match=exact）

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=10770` `TOP.SimTop.difftest_uart_out` = `RESULT: BUG minstret=X+1`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8330` `disasm` = `b0202373`（csrr	t1,minstret）

### W5 完整波形显示写指令自身被计入 minstret

- `cycle=8321..8326`：ROB 提交槽出现 PC `0x80000008`（`csrw minstret,t0`），其中 `cycle=8326` 槽 7 `io_commits_info_7_commit_v=1`。
- `cycle=8323`：`minstret.w_wen=1`、`minstret.w_wdata=0x1000`；`cycle=8324` `minstret.reg_ALL=0x1000`，显式写先落地。
- `cycle=8327`：经 `Rob.scala:1248-1254` 生成、`CtrlBlock.scala:768` `RegNext`、`NewCSR.scala:613` 接线的 `robCommit.instNum.bits=1` 到达 CSR；`MachineLevel.scala:356-357` 的 `elsewhen` 分支把该提交计入 minstret。
- `cycle=8328`：`minstret.reg_ALL` 由 `0x1000` 变为 `0x1001`。
- `cycle=8330`：目标指令 `csrr t1,minstret`（PC `0x8000000c`）提交，`minstret.rdata=0x1001`；随后 UART 输出 `RESULT: BUG minstret=X+1`。

上述顺序直接对应 `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:353-361`：`when(w.wen)` 立即写 `w.wdata`，稍后独立的 `elsewhen(!this.mcountinhibit.IR && robCommit.instNum.valid)` 又把同一 `csrw` 的退休数累加。`src/main/scala/xiangshan/backend/rob/Rob.scala:1248-1254` 与 `src/main/scala/xiangshan/backend/CtrlBlock.scala:768` 解释了退休计数到达 CSR 的两级延迟。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000000c 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/minstret_write_minimal.disasm: 8000000c:	b0202373          	csrr	t1,minstret |
| C4 target_pc_in_waveform | `pass` | 在 7 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `pass` | 人工复核完整波形 minstret CSR 单元：写指令 `0x80000008` 在 cycle 8323 写入 `0x1000`，cycle 8327 `robCommit.instNum=1`，cycle 8328 `reg_ALL=0x1001`，cycle 8330 目标 `csrr` 读取 `rdata=0x1001`，与 issue/日志报告的 X+1 一致 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: BUG minstret=X+1` |

### 未验证项

- C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- 未逐级追踪 fetch/decode/rename/issue 全流水线；人工复核覆盖 ROB 提交和 minstret CSR 写/累加/读取数据通路

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工复核使用 wavekit 0.8.3 读取 workplace 完整波形中的 ROB 与 minstret CSR 内部信号；`run/wave/` 的交付窗口仍是自动分析器选择的 40 个信号派生窗口，不含 `minstret` 内部信号，因此 W5 证据来自 `run/wave_full/`。
