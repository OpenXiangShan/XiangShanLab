# #7027 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000180`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/nc-err-selfcheck_window.vcd`（cycles `5027..6172`）
- 关键窗口波形：`run/wave/nc-control-selfcheck_window.vcd`（cycles `5844..6357`）
- 关键窗口波形：`run/wave/io-err-selfcheck_window.vcd`（cycles `5027..6172`）
- 关键窗口波形：`run/wave/io-control-selfcheck_window.vcd`（cycles `5862..6375`）
- 完整波形：`run/wave_full/nc-err-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/nc-control-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/io-err-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/io-control-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`ld	t0,0(a7)`

## 覆盖范围

- 程序：nc-err.bin, nc-control.bin, io-err.bin, io-control.bin
- 时间窗口：cycles `5027..6172`，time `10054..12344`
- 时间窗口：cycles `5844..6357`，time `11688..12714`
- 时间窗口：cycles `5027..6172`，time `10054..12344`
- 时间窗口：cycles `5862..6375`，time `11724..12750`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 4 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [nc-err-selfcheck] 目标 PC 0x80000180 在波形中被观察到

- `cycle=5177` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5178` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5179` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5180` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5181` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5182` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5183` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5184` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5185` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5186` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5187` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5188` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）

### R1.W2 [nc-err-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=5322` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x13, mepc=0x80000180, mstatus=0x40a00001800, mtval=0x80500000, mtvec=0x80000300, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=5375` `csr.mepc` = `hstatus=0x200000000, mcause=0x13, mepc=0x80000184, mstatus=0x40a00001800, mtval=0x80500000, mtvec=0x80000300, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=5872` `csr.mepc` = `hstatus=0x200000000, mcause=0x13, mepc=0x80000200, mstatus=0xa00000080, mtval=0x80500000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080101, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R1.W4 [nc-err-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=5177` `disasm` = `0008b283`（ld	t0,0(a7)）

### R2.W1 [nc-control-selfcheck] 目标 PC 0x800001fc 在波形中被观察到

- `cycle=5994` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=5995` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=5996` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=5997` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=5998` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=5999` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6000` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6001` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）

### R2.W2 [nc-control-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6005` `csr.mcause,mepc,mstatus,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0x800001fc, mstatus=0x40a00000800, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080101, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=6057` `csr.mepc` = `hstatus=0x200000000, mcause=0x9, mepc=0x80000204, mstatus=0x40a00000800, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080101, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R2.W4 [nc-control-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=5994` `disasm` = `00000073`（ecall）

### R3.W1 [io-err-selfcheck] 目标 PC 0x80000180 在波形中被观察到

- `cycle=5177` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5178` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5179` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5180` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5181` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5182` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5183` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5184` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5185` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5186` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5187` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）
- `cycle=5188` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000180`（stage=rob_commit match=exact）

### R3.W2 [io-err-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=5322` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x13, mepc=0x80000180, mstatus=0x40a00001800, mtval=0x80500000, mtvec=0x80000300, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=5375` `csr.mepc` = `hstatus=0x200000000, mcause=0x13, mepc=0x80000184, mstatus=0x40a00001800, mtval=0x80500000, mtvec=0x80000300, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=5872` `csr.mepc` = `hstatus=0x200000000, mcause=0x13, mepc=0x80000200, mstatus=0xa00000080, mtval=0x80500000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080101, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R3.W4 [io-err-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=5177` `disasm` = `0008b283`（ld	t0,0(a7)）

### R4.W1 [io-control-selfcheck] 目标 PC 0x800001fc 在波形中被观察到

- `cycle=6012` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6013` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6014` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6015` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6016` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6017` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6018` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）
- `cycle=6019` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fc`（stage=rob_commit match=exact）

### R4.W2 [io-control-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6023` `csr.mcause,mepc,mstatus,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0x800001fc, mstatus=0x40a00000800, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080101, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=6075` `csr.mepc` = `hstatus=0x200000000, mcause=0x9, mepc=0x80000204, mstatus=0x40a00000800, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080101, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R4.W4 [io-control-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=6012` `disasm` = `00000073`（ecall）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000180 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/nc-err.disasm: 80000180:	0008b283          	ld	t0,0(a7) |
| R1.C4 target_pc_in_waveform | `pass` | 在 24 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 5322 观察到 mcause=0x13, mepc=0x80000180 |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x800001fc 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/nc-control.disasm: 800001fc:	00000073          	ecall |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 6005 观察到 mcause=0x9, mepc=0x800001fc |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x80000180 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/io-err.disasm: 80000180:	0008b283          	ld	t0,0(a7) |
| R3.C4 target_pc_in_waveform | `pass` | 在 24 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 5322 观察到 mcause=0x13, mepc=0x80000180 |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x800001fc 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/io-control.disasm: 800001fc:	00000073          	ecall |
| R4.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 6023 观察到 mcause=0x9, mepc=0x800001fc |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- nc-err-selfcheck R1.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- nc-err-selfcheck R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- nc-control-selfcheck R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- nc-control-selfcheck R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- io-err-selfcheck R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- io-err-selfcheck R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- io-control-selfcheck R4.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- io-control-selfcheck R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
