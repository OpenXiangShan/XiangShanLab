# #7165 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80031000`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/hgpf_v4_m.bin-nemu_window.vcd`（cycles `8233..9025`）
- 关键窗口波形：`run/wave/hgpf_v4_hs.bin-nemu_window.vcd`（cycles `8233..9066`）
- 关键窗口波形：`run/wave/hgpf_v5_m.bin-nemu_window.vcd`（cycles `8233..9530`）
- 关键窗口波形：`run/wave/hgpf_v5_hs.bin-nemu_window.vcd`（cycles `8233..9534`）
- 完整波形：`run/wave_full/hgpf_v4_m.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/hgpf_v4_hs.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/hgpf_v5_m.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/hgpf_v5_hs.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`addi	x9,x9,1`

## 覆盖范围

- 程序：hgpf_v4_m.bin, hgpf_v4_hs.bin, hgpf_v5_m.bin, hgpf_v5_hs.bin
- 时间窗口：cycles `8233..9025`，time `16466..18050`
- 时间窗口：cycles `8233..9066`，time `16466..18132`
- 时间窗口：cycles `8233..9530`，time `16466..19060`
- 时间窗口：cycles `8233..9534`，time `16466..19068`
- 已读取信号数：64

## 未覆盖 / 未验证项

- 已分析所选的全部 4 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [hgpf_v4_m.bin-nemu] 目标 PC 0x80031000 在波形中被观察到

- `cycle=8383` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8384` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8385` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8386` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8387` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8388` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8389` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8390` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8410` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8413` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8414` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8415` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）

### R1.W2 [hgpf_v4_m.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=9021` `csr.mcause,mepc,mstatus,mtval,mtval2,privilegeMode,virtMode` = `hgatp=0x8000000000080010, hstatus=0x200000000, mcause=0x14, mepc=0x80031000, mstatus=0x4ca00000800, mtval=0x80031000, mtval2=0x3fffffe000000400, mtvec=0x80000100, privilegeMode=0x3, sstatus=0x200000000, vsatp=0x8000000008000000, vsscratch=0x29ea99ae405821a4, vsstatus=0x200000000`

### R1.W4 [hgpf_v4_m.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8383` `disasm` = `00148493`（addi	x9,x9,1）

### R2.W1 [hgpf_v4_hs.bin-nemu] 目标 PC 0x80031000 在波形中被观察到

- `cycle=8383` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8384` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8385` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8386` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8387` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8388` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8389` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8390` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_6_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8410` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8413` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8414` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8415` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_6_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）

### R2.W2 [hgpf_v4_hs.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=9062` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080010, hstatus=0x2000001c0, htval=0x3fffffe000000400, mepc=0x800000c0, mstatus=0xa00000180, mtvec=0x80000100, privilegeMode=0x1, scause=0x14, sepc=0x80031000, sstatus=0x200000100, stval=0x80031000, stvec=0x80000140, vsatp=0x8000000008000000, vsscratch=0x29ea99ae405821a4, vsstatus=0x200000000`

### R2.W4 [hgpf_v4_hs.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8383` `disasm` = `00148493`（addi	x9,x9,1）

### R3.W1 [hgpf_v5_m.bin-nemu] 目标 PC 0x80031000 在波形中被观察到

- `cycle=8383` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8384` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8385` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8386` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8387` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8388` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8389` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8390` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8410` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8413` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8414` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8415` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）

### R3.W2 [hgpf_v5_m.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=9021` `csr.mcause,mepc,mstatus,mtval,mtval2,privilegeMode,virtMode` = `hgatp=0x8000000000080010, hstatus=0x200000000, mcause=0x14, mepc=0x80031000, mstatus=0x4ca00000800, mtval=0x80031000, mtval2=0x2000000400, mtvec=0x80000100, privilegeMode=0x3, sstatus=0x200000000, vsatp=0x8000000000080020, vsscratch=0x29ea99ae405821a4, vsstatus=0x200000000`

### R3.W4 [hgpf_v5_m.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8383` `disasm` = `00148493`（addi	x9,x9,1）

### R4.W1 [hgpf_v5_hs.bin-nemu] 目标 PC 0x80031000 在波形中被观察到

- `cycle=8383` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8384` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8385` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8386` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8387` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8388` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8389` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8390` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40018800`（stage=ibuffer match=halfword）
- `cycle=8410` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8413` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8414` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）
- `cycle=8415` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_3_bits_ctrl_debug_pc[49:0]` = `0x80031000`（stage=decode match=exact）

### R4.W2 [hgpf_v5_hs.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=9062` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080010, hstatus=0x2000001c0, htval=0x2000000400, mepc=0x800000c0, mstatus=0xa00000180, mtvec=0x80000100, privilegeMode=0x1, scause=0x14, sepc=0x80031000, sstatus=0x200000100, stval=0x80031000, stvec=0x80000140, vsatp=0x8000000000080020, vsscratch=0x29ea99ae405821a4, vsstatus=0x200000000`

### R4.W4 [hgpf_v5_hs.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8383` `disasm` = `00148493`（addi	x9,x9,1）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80031000 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/hgpf_v4_m.disasm: 80031000:	00148493          	addi	x9,x9,1 |
| R1.C4 target_pc_in_waveform | `pass` | 在 46 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 9021 观察到 mcause=0x14, mepc=0x80031000 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mtval2=0x3fffffe000000400, mtinst=0x0 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80031000 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/hgpf_v4_hs.disasm: 80031000:	00148493          	addi	x9,x9,1 |
| R2.C4 target_pc_in_waveform | `pass` | 在 54 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 9062 观察到 scause=0x14, sepc=0x80031000 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：htval=0x3fffffe000000400, htinst=0x0 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x80031000 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/hgpf_v5_m.disasm: 80031000:	00148493          	addi	x9,x9,1 |
| R3.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 9021 观察到 mcause=0x14, mepc=0x80031000 |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x80031000 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/hgpf_v5_hs.disasm: 80031000:	00148493          	addi	x9,x9,1 |
| R4.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 9062 观察到 scause=0x14, sepc=0x80031000 |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- hgpf_v4_m.bin-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- hgpf_v4_hs.bin-nemu R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- hgpf_v5_m.bin-nemu R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- hgpf_v5_m.bin-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- hgpf_v5_hs.bin-nemu R4.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- hgpf_v5_hs.bin-nemu R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
