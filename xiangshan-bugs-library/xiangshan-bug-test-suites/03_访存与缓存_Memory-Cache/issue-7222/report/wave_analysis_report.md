# #7222 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000070`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_ld_cross16b_eq-selfcheck_window.vcd`（cycles `8304..8606`）
- 关键窗口波形：`run/wave/repro_vst_cross16b_eq-selfcheck_window.vcd`（cycles `8364..8609`）
- 完整波形：`run/wave_full/repro_ld_cross16b_eq-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/repro_vst_cross16b_eq-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`ld	t0,0(a5)`

## 覆盖范围

- 程序：repro_ld_cross16b_eq.bin, repro_vst_cross16b_eq.bin
- 时间窗口：cycles `8304..8606`，time `16608..17212`
- 时间窗口：cycles `8364..8609`，time `16728..17218`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [repro_ld_cross16b_eq-selfcheck] 目标 PC 0x80000070 在波形中被观察到

- `cycle=8454` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8455` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8456` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8457` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8458` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8459` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8460` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8461` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8462` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8463` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8464` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）
- `cycle=8465` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000070`（stage=rob_commit match=exact）

### R1.W2 [repro_ld_cross16b_eq-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8542` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000070, mstatus=0x40a00001882, mtval=0x80000070, mtvec=0x8000007c, privilegeMode=0x3, sstatus=0x200000002, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R1.W4 [repro_ld_cross16b_eq-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=8454` `disasm` = `0007b283`（ld	t0,0(a5)）

### R2.W1 [repro_vst_cross16b_eq-selfcheck] 目标 PC 0x80000084 在波形中被观察到

- `cycle=8514` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8515` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8516` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8517` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8518` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8519` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8520` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8521` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）

### R2.W2 [repro_vst_cross16b_eq-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8545` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000084, mstatus=0x8000040a00007e82, mtval=0x80000084, mtvec=0x80000090, privilegeMode=0x3, sstatus=0x8000000200006602, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R2.W4 [repro_vst_cross16b_eq-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=8514` `disasm` = `0a07fc27`（vsse64.v	v24,(a5),zero）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000070 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_ld_cross16b_eq.disasm: 80000070:	0007b283          	ld	t0,0(a5) |
| R1.C4 target_pc_in_waveform | `pass` | 在 16 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 8542 观察到 mcause=0x3, mepc=0x80000070 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000084 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_vst_cross16b_eq.disasm: 80000084:	0a07fc27          	vsse64.v	v24,(a5),zero |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8545 观察到 mcause=0x3, mepc=0x80000084 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- repro_ld_cross16b_eq-selfcheck R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- repro_vst_cross16b_eq-selfcheck R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
