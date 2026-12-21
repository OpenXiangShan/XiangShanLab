# #6670 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800020ea`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/xs_ppn_high_perm-nemu_window.vcd`（cycles `8320..8917`）
- 关键窗口波形：`run/wave/xs_ppn_high_perm_s4-nemu_window.vcd`（cycles `8320..8911`）
- 关键窗口波形：`run/wave/xs_ppn_high_perm_s5-nemu_window.vcd`（cycles `8320..8925`）
- 完整波形：`run/wave_full/xs_ppn_high_perm-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/xs_ppn_high_perm_s4-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/xs_ppn_high_perm_s5-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`sd	a4,8(a4)`

## 覆盖范围

- 程序：xs_ppn_high_perm.bin, xs_ppn_high_perm_s4.bin, xs_ppn_high_perm_s5.bin
- 时间窗口：cycles `8320..8917`，time `16640..17834`
- 时间窗口：cycles `8320..8911`，time `16640..17822`
- 时间窗口：cycles `8320..8925`，time `16640..17850`
- 已读取信号数：64

## 未覆盖 / 未验证项

- 已分析所选的全部 3 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [xs_ppn_high_perm-nemu] 目标 PC 0x800020ea 在波形中被观察到

- `cycle=8470` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8470` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8473` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8563` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8563` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8564` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）

### R1.W2 [xs_ppn_high_perm-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8913` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x7, mepc=0x800020ea, mstatus=0x40a00000800, mtval=0x40001008, mtvec=0x8000213c, privilegeMode=0x3, satp=0x8000000000080003, sstatus=0x200000000, vsscratch=0x28ff3437fc3a86b2, vsstatus=0x200000000`

### R1.W4 [xs_ppn_high_perm-nemu] 目标 PC 与反汇编指令对应

- `cycle=8470` `disasm` = `e718`（sd	a4,8(a4)）

### R2.W1 [xs_ppn_high_perm_s4-nemu] 目标 PC 0x800020ea 在波形中被观察到

- `cycle=8470` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8470` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8473` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8563` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8563` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8564` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）

### R2.W2 [xs_ppn_high_perm_s4-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8907` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x5, mepc=0x800020ea, mstatus=0x40a00000800, mtval=0x40002008, mtvec=0x80002124, privilegeMode=0x3, satp=0x8000000000080003, sstatus=0x200000000, vsscratch=0x28ff3437fc3a86b2, vsstatus=0x200000000`

### R2.W4 [xs_ppn_high_perm_s4-nemu] 目标 PC 与反汇编指令对应

- `cycle=8470` `disasm` = `00873e03`（ld	t3,8(a4) # 0x40002008）

### R3.W1 [xs_ppn_high_perm_s5-nemu] 目标 PC 0x800020ea 在波形中被观察到

- `cycle=8470` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8470` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8470` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8471` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_4_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_3_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_4_bits_ctrl_debug_pc[49:0]` = `0x800020ea`（stage=decode match=exact）
- `cycle=8472` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800020ea`（stage=rename match=exact）

### R3.W2 [xs_ppn_high_perm_s5-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8921` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x1, mepc=0x40003000, mstatus=0x40a00000800, mtval=0x40003000, mtvec=0x8000210c, privilegeMode=0x3, satp=0x8000000000080003, sstatus=0x200000000, vsscratch=0x28ff3437fc3a86b2, vsstatus=0x200000000`

### R3.W4 [xs_ppn_high_perm_s5-nemu] 目标 PC 与反汇编指令对应

- `cycle=8470` `disasm` = `000700e7`（jalr	a4 # 0x40003000）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x800020ea 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/xs_ppn_high_perm.disasm: 800020ea:	e718                	sd	a4,8(a4) |
| R1.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 8913 观察到 mcause=0x7, mepc=0x800020ea |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x7 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x800020ea 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/xs_ppn_high_perm_s4.disasm: 800020ea:	00873e03          	ld	t3,8(a4) # 0x40002008 |
| R2.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8907 观察到 mcause=0x5, mepc=0x800020ea |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x5 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x800020ea 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/xs_ppn_high_perm_s5.disasm: 800020ea:	000700e7          	jalr	a4 # 0x40003000 |
| R3.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 人工核对 pass：s5 的目标指令是 0x800020ea 处的 `jalr a4`（跳转目标 0x40003000）；波形在 cycle 8921 观察到 mcause=0x1、mepc=0x40003000、mtval=0x40003000，取指异常 PC 与间接跳转目标一致，且 RTL 报 instruction access fault（1）而非 REF 期望的 instruction page fault（0xc），与 issue/日志的 DUT 行为一致 |
| R3.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x1 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- xs_ppn_high_perm-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- xs_ppn_high_perm_s4-nemu R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- xs_ppn_high_perm_s5-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- s5 的目标指令为 `0x800020ea` 的 `jalr a4`，取指发生在跳转目标 `0x40003000`；因此 trap 的 `mepc`/`mtval` 为 `0x40003000` 而非 `0x800020ea`，已人工核对 `R3.C5` 并判定为 `pass`。
