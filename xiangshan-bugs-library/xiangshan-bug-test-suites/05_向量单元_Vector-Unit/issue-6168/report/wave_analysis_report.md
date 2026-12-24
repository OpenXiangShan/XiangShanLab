# #6168 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000068`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/fof_debug_trigger.bin-selfcheck_window.vcd`（cycles `27218..27963`）
- 完整波形：`run/wave_full/fof_debug_trigger.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`vle8ff.v	v1,(s4)`

## 覆盖范围

- 程序：fof_debug_trigger.bin
- 时间窗口：cycles `27218..27963`，time `54436..55926`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000068 在波形中被观察到

- `cycle=27368` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27369` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27370` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27371` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27372` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27373` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27374` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27375` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27395` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27396` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27397` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）
- `cycle=27398` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000068`（stage=rob_commit match=exact）

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=33011` `TOP.SimTop.difftest_uart_out` = `RESULT: tdata1=6800000000001041 tdata2=0000000080003081 vl_before=0000000000000004 vl_after=0000000000000001 BUG_REPRODUCED`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=27368` `disasm` = `030a0087`（vle8ff.v	v1,(s4)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000068 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/fof_debug_trigger.disasm: 80000068:	030a0087          	vle8ff.v	v1,(s4) |
| C4 target_pc_in_waveform | `pass` | 在 17 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: tdata1=6800000000001041 tdata2=0000000080003081 vl_before=0000000000000004 vl_after=0000000000000001 BUG_REPRODUCED` |

### 未验证项

- fof_debug_trigger.bin-selfcheck C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- fof_debug_trigger.bin-selfcheck C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
