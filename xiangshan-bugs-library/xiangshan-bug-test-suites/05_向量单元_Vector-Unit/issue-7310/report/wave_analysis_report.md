# #7310 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000014c`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/vleff-stale-mtval2.bin-nemu_window.vcd`（cycles `5072..5350`）
- 关键窗口波形：`run/wave/vleff-stale-mtval2.bin-nodiff_window.vcd`（cycles `5072..5646`）
- 关键窗口波形：`run/wave/control-no-vleff.bin-nemu_window.vcd`（cycles `4928..5536`）
- 关键窗口波形：`run/wave/control-no-vleff.bin-nodiff_window.vcd`（cycles `4928..5536`）
- 完整波形：`run/wave_full/vleff-stale-mtval2.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vleff-stale-mtval2.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control-no-vleff.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control-no-vleff.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`ld	s11,0(s7)`

## 覆盖范围

- 程序：vleff-stale-mtval2.bin, control-no-vleff.bin
- 时间窗口：cycles `5072..5350`，time `10144..10700`
- 时间窗口：cycles `5072..5646`，time `10144..11292`
- 时间窗口：cycles `4928..5536`，time `9856..11072`
- 时间窗口：cycles `4928..5536`，time `9856..11072`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 4 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [vleff-stale-mtval2.bin-nemu] 目标 PC 0x8000014c 在波形中被观察到

- `cycle=5222` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5223` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5224` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5225` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5226` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5227` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5228` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5229` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）

### R1.W2 [vleff-stale-mtval2.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=5346` `csr.mcause,mepc,mstatus,mtval,mtval2,privilegeMode,virtMode` = `hgatp=0x8000100000080010, hstatus=0x200000000, mcause=0x15, mepc=0x8000014c, mstatus=0x800004ca00000e00, mtval=0x40001238, mtval2=0x30000c8e, mtvec=0x80000180, privilegeMode=0x3, sstatus=0x8000000200000600, vsatp=0x800010000008001b, vsscratch=0x5966f766ade8d3d3, vsstatus=0x8000000200000600`

### R1.W4 [vleff-stale-mtval2.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=5222` `disasm` = `000bbd83`（ld	s11,0(s7)）

### R2.W1 [vleff-stale-mtval2.bin-nodiff] 目标 PC 0x8000014c 在波形中被观察到

- `cycle=5222` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5223` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5224` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5225` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5226` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5227` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5228` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5229` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）

### R2.W2 [vleff-stale-mtval2.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=5346` `csr.mcause,mepc,mstatus,mtval,mtval2,privilegeMode,virtMode` = `hgatp=0x8000100000080010, hstatus=0x200000000, mcause=0x15, mepc=0x8000014c, mstatus=0x800004ca00000e00, mtval=0x40001238, mtval2=0x30000c8e, mtvec=0x80000180, privilegeMode=0x3, sstatus=0x8000000200000600, vsatp=0x800010000008001b, vsscratch=0x5966f766ade8d3d3, vsstatus=0x8000000200000600`

### R2.W4 [vleff-stale-mtval2.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=5222` `disasm` = `000bbd83`（ld	s11,0(s7)）

### R3.W1 [control-no-vleff.bin-nemu] 目标 PC 0x8000014c 在波形中被观察到

- `cycle=5078` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5079` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5080` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5081` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5082` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5083` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5084` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5085` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）

### R3.W2 [control-no-vleff.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=5236` `csr.mcause,mepc,mstatus,mtval,mtval2,privilegeMode,virtMode` = `hgatp=0x8000100000080010, hstatus=0x200000000, mcause=0x15, mepc=0x8000014c, mstatus=0x800004ca00000e00, mtval=0x40001238, mtval2=0x1000148e, mtvec=0x80000180, privilegeMode=0x3, sstatus=0x8000000200000600, vsatp=0x800010000008001b, vsscratch=0x5966f766ade8d3d3, vsstatus=0x8000000200000600`

### R3.W4 [control-no-vleff.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=5078` `disasm` = `000bbd83`（ld	s11,0(s7)）

### R4.W1 [control-no-vleff.bin-nodiff] 目标 PC 0x8000014c 在波形中被观察到

- `cycle=5078` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5079` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5080` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5081` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5082` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5083` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5084` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）
- `cycle=5085` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000014c`（stage=rob_commit match=exact）

### R4.W2 [control-no-vleff.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=5236` `csr.mcause,mepc,mstatus,mtval,mtval2,privilegeMode,virtMode` = `hgatp=0x8000100000080010, hstatus=0x200000000, mcause=0x15, mepc=0x8000014c, mstatus=0x800004ca00000e00, mtval=0x40001238, mtval2=0x1000148e, mtvec=0x80000180, privilegeMode=0x3, sstatus=0x8000000200000600, vsatp=0x800010000008001b, vsscratch=0x5966f766ade8d3d3, vsstatus=0x8000000200000600`

### R4.W4 [control-no-vleff.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=5078` `disasm` = `000bbd83`（ld	s11,0(s7)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x8000014c 来源：case/issue.json:failing_pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vleff-stale-mtval2.disasm: 8000014c:	000bbd83          	ld	s11,0(s7) |
| R1.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 5346 观察到 mcause=0x15, mepc=0x8000014c |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mtval2=0x30000c8e |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x8000014c 来源：case/issue.json:failing_pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vleff-stale-mtval2.disasm: 8000014c:	000bbd83          	ld	s11,0(s7) |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 5346 观察到 mcause=0x15, mepc=0x8000014c |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x8000014c 来源：case/issue.json:failing_pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-no-vleff.disasm: 8000014c:	000bbd83          	ld	s11,0(s7) |
| R3.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 5236 观察到 mcause=0x15, mepc=0x8000014c |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x8000014c 来源：case/issue.json:failing_pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-no-vleff.disasm: 8000014c:	000bbd83          	ld	s11,0(s7) |
| R4.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 5236 观察到 mcause=0x15, mepc=0x8000014c |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- vleff-stale-mtval2.bin-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vleff-stale-mtval2.bin-nodiff R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- vleff-stale-mtval2.bin-nodiff R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control-no-vleff.bin-nemu R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-no-vleff.bin-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control-no-vleff.bin-nodiff R4.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-no-vleff.bin-nodiff R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
