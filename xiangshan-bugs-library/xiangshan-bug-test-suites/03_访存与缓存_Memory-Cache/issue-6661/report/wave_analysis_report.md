# #6661 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000248`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/t47-selfcheck_window.vcd`（cycles `2215..3149`）
- 关键窗口波形：`run/wave/t49-selfcheck_window.vcd`（cycles `2215..3154`）
- 完整波形：`run/wave_full/t47-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/t49-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`lbu	s6,0(s7)`

## 覆盖范围

- 程序：t47_pte_g_stale_fault.bin, t49_pte_g_cross_asid.bin
- 时间窗口：cycles `2215..3149`，time `4430..6298`
- 时间窗口：cycles `2215..3154`，time `4430..6308`
- 已读取信号数：64

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [t47-selfcheck] 目标 PC 0x80000248 在波形中被观察到

- `cycle=2365` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2365` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x80000248`（stage=rename match=exact）
- `cycle=2367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x80000248`（stage=rename match=exact）
- `cycle=2368` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x80000248`（stage=rename match=exact）
- `cycle=2370` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_4_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2381` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2382` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）

### R1.W2 [t47-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=2703` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xd, mepc=0x80000248, mstatus=0x40a00000a00, mtval=0x80200000, mtvec=0x80000250, privilegeMode=0x3, satp=0x8000100000080002, sstatus=0x200000200, vsscratch=0xe58cbb8befce48f5, vsstatus=0x200000000`

### R1.W3 [t47-selfcheck] 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=7670` `TOP.SimTop.difftest_uart_out` = `RESULT: 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00`（uart_matches_run_result）

### R1.W4 [t47-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=2365` `disasm` = `000bcb03`（lbu	s6,0(s7)）

### R2.W1 [t49-selfcheck] 目标 PC 0x80000248 在波形中被观察到

- `cycle=2365` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2365` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x80000248`（stage=rename match=exact）
- `cycle=2367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_1_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x80000248`（stage=rename match=exact）
- `cycle=2368` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x80000248`（stage=rename match=exact）
- `cycle=2381` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2382` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）
- `cycle=2383` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x80000248`（stage=decode match=exact）

### R2.W2 [t49-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=2703` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xd, mepc=0x80000248, mstatus=0x40a00000a00, mtval=0x80200000, mtvec=0x80000250, privilegeMode=0x3, satp=0x8000100000080002, sstatus=0x200000200, vsscratch=0xe58cbb8befce48f5, vsstatus=0x200000000`

### R2.W3 [t49-selfcheck] 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=7690` `TOP.SimTop.difftest_uart_out` = `RESULT: 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00`（uart_matches_run_result）

### R2.W4 [t49-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=2365` `disasm` = `000bcb03`（lbu	s6,0(s7)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000248 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/t47_pte_g_stale_fault.disasm: 80000248:	000bcb03          	lbu	s6,0(s7) |
| R1.C4 target_pc_in_waveform | `pass` | 在 56 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 2703 观察到 mcause=0xd, mepc=0x80000248 |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R1.C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00` |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000248 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/t49_pte_g_cross_asid.disasm: 80000248:	000bcb03          	lbu	s6,0(s7) |
| R2.C4 target_pc_in_waveform | `pass` | 在 55 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 2703 观察到 mcause=0xd, mepc=0x80000248 |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00` |

### 未验证项

- t47-selfcheck R1.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- t49-selfcheck R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
