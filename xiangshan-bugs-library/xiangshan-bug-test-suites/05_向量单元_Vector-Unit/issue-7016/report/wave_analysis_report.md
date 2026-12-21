# #7016 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000fe`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/u_inv15-selfcheck_window.vcd`（cycles `8574..9271`）
- 关键窗口波形：`run/wave/ctl_u_ok-selfcheck_window.vcd`（cycles `8574..9312`）
- 完整波形：`run/wave_full/u_inv15-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/ctl_u_ok-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`vle8ff.v	v8,(a1)`

## 覆盖范围

- 程序：u_inv15.bin, ctl_u_ok.bin
- 时间窗口：cycles `8574..9271`，time `17148..18542`
- 时间窗口：cycles `8574..9312`，time `17148..18624`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [u_inv15-selfcheck] 目标 PC 0x800000fe 在波形中被观察到

- `cycle=8724` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8725` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8726` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8727` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8728` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8729` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8730` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8731` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）

### R1.W2 [u_inv15-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8863` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xd, mepc=0x800000fe, mstatus=0x8000040a00000e00, mtval=0x40000ff1, mtvec=0x8000010c, privilegeMode=0x3, satp=0x8000000000080001, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=8929` `csr.mepc` = `hstatus=0x200000000, mcause=0xd, mepc=0x80000102, mstatus=0x8000040a00000e00, mtval=0x40000ff1, mtvec=0x8000010c, privilegeMode=0x3, satp=0x8000000000080001, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=8971` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0x80000106, mstatus=0x8000040a00000e00, mtvec=0x8000010c, privilegeMode=0x3, satp=0x8000000000080001, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R1.W4 [u_inv15-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=8724` `disasm` = `03058407`（vle8ff.v	v8,(a1)）

### R2.W1 [ctl_u_ok-selfcheck] 目标 PC 0x800000fe 在波形中被观察到

- `cycle=8724` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8725` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8726` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8727` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8728` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8729` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8730` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）
- `cycle=8731` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000fe`（stage=rob_commit match=exact）

### R2.W2 [ctl_u_ok-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8904` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xd, mepc=0x800000fe, mstatus=0x8000040a00000e00, mtval=0x40000ff1, mtvec=0x8000010c, privilegeMode=0x3, satp=0x8000000000080001, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=8970` `csr.mepc` = `hstatus=0x200000000, mcause=0xd, mepc=0x80000102, mstatus=0x8000040a00000e00, mtval=0x40000ff1, mtvec=0x8000010c, privilegeMode=0x3, satp=0x8000000000080001, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=9012` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0x80000106, mstatus=0x8000040a00000e00, mtvec=0x8000010c, privilegeMode=0x3, satp=0x8000000000080001, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R2.W4 [ctl_u_ok-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=8724` `disasm` = `03058407`（vle8ff.v	v8,(a1)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x800000fe 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/u_inv15.disasm: 800000fe:	03058407          	vle8ff.v	v8,(a1) |
| R1.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 8863 观察到 mcause=0xd, mepc=0x800000fe |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x800000fe 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/ctl_u_ok.disasm: 800000fe:	03058407          	vle8ff.v	v8,(a1) |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8904 观察到 mcause=0xd, mepc=0x800000fe |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- u_inv15-selfcheck R1.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- u_inv15-selfcheck R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- ctl_u_ok-selfcheck R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- ctl_u_ok-selfcheck R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
