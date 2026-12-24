# #7252 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000a4`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/mcontrol6_spurious_victim_ld-nemu_window.vcd`（cycles `8419..8589`）
- 关键窗口波形：`run/wave/mcontrol6_spurious_victim_ld-nodiff_window.vcd`（cycles `8419..8636`）
- 关键窗口波形：`run/wave/ctrl_no_trigger_match-nemu_window.vcd`（cycles `8481..8637`）
- 关键窗口波形：`run/wave/ctrl_no_trigger_match-nodiff_window.vcd`（cycles `8481..8637`）
- 完整波形：`run/wave_full/mcontrol6_spurious_victim_ld-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/mcontrol6_spurious_victim_ld-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/ctrl_no_trigger_match-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/ctrl_no_trigger_match-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`ld	t1,0(a5)`

## 覆盖范围

- 程序：mcontrol6_spurious_victim_ld.bin, ctrl_no_trigger_match.bin
- 时间窗口：cycles `8419..8589`，time `16838..17178`
- 时间窗口：cycles `8419..8636`，time `16838..17272`
- 时间窗口：cycles `8481..8637`，time `16962..17274`
- 时间窗口：cycles `8481..8637`，time `16962..17274`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 4 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [mcontrol6_spurious_victim_ld-nemu] 目标 PC 0x800000a4 在波形中被观察到

- `cycle=8569` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8570` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8571` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8572` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8573` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8574` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8575` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8576` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8577` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8578` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8579` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8580` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）

### R1.W2 [mcontrol6_spurious_victim_ld-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8585` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x800000a4, mstatus=0x40a00001882, mtval=0x80090000, mtvec=0x800000c0, privilegeMode=0x3, sstatus=0x200000002, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R1.W4 [mcontrol6_spurious_victim_ld-nemu] 目标 PC 与反汇编指令对应

- `cycle=8569` `disasm` = `0007b303`（ld	t1,0(a5)）

### R2.W1 [mcontrol6_spurious_victim_ld-nodiff] 目标 PC 0x800000a4 在波形中被观察到

- `cycle=8569` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8570` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8571` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8572` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8573` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8574` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8575` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8576` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8577` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8578` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8579` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）
- `cycle=8580` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000a4`（stage=rob_commit match=exact）

### R2.W2 [mcontrol6_spurious_victim_ld-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8585` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x800000a4, mstatus=0x40a00001882, mtval=0x80090000, mtvec=0x800000c0, privilegeMode=0x3, sstatus=0x200000002, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R2.W4 [mcontrol6_spurious_victim_ld-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8569` `disasm` = `0007b303`（ld	t1,0(a5)）

### R3.W1 [ctrl_no_trigger_match-nemu] 目标 PC 0x800000bc 在波形中被观察到

- `cycle=8631` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8632` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8633` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8634` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8635` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8636` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8637` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）

### R3.W4 [ctrl_no_trigger_match-nemu] 目标 PC 与反汇编指令对应

- `cycle=8631` `disasm` = `0000006b`（.word	0x0000006b）

### R4.W1 [ctrl_no_trigger_match-nodiff] 目标 PC 0x800000bc 在波形中被观察到

- `cycle=8631` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8632` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8633` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8634` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8635` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8636` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）
- `cycle=8637` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000bc`（stage=rob_commit match=exact）

### R4.W4 [ctrl_no_trigger_match-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8631` `disasm` = `0000006b`（.word	0x0000006b）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x800000a4 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/mcontrol6_spurious_victim_ld.disasm: 800000a4:	0007b303          	ld	t1,0(a5) |
| R1.C4 target_pc_in_waveform | `pass` | 在 15 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 8585 观察到 mcause=0x3, mepc=0x800000a4 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mstatus=0x40a00001882, mepc=0x800000a4, mtval=0x80090000, mcause=0x3 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x800000a4 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/mcontrol6_spurious_victim_ld.disasm: 800000a4:	0007b303          	ld	t1,0(a5) |
| R2.C4 target_pc_in_waveform | `pass` | 在 15 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8585 观察到 mcause=0x3, mepc=0x800000a4 |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x800000bc 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/ctrl_no_trigger_match.disasm: 800000bc:	0000006b          	.word	0x0000006b |
| R3.C4 target_pc_in_waveform | `pass` | 在 7 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x800000bc 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/ctrl_no_trigger_match.disasm: 800000bc:	0000006b          	.word	0x0000006b |
| R4.C4 target_pc_in_waveform | `pass` | 在 7 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- mcontrol6_spurious_victim_ld-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- mcontrol6_spurious_victim_ld-nodiff R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- mcontrol6_spurious_victim_ld-nodiff R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- ctrl_no_trigger_match-nemu R3.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- ctrl_no_trigger_match-nemu R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- ctrl_no_trigger_match-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- ctrl_no_trigger_match-nodiff R4.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- ctrl_no_trigger_match-nodiff R4.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- ctrl_no_trigger_match-nodiff R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
