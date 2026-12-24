# #7059 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000188`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/store_misalign_trigger-selfcheck_window.vcd`（cycles `4201..4727`）
- 关键窗口波形：`run/wave/vector_misalign_trigger-selfcheck_window.vcd`（cycles `4244..4812`）
- 完整波形：`run/wave_full/store_misalign_trigger-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vector_misalign_trigger-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`sd	zero, 0xd(s0)`

## 覆盖范围

- 程序：store_misalign_trigger.bin, vector_misalign_trigger.bin
- 时间窗口：cycles `4201..4727`，time `8402..9454`
- 时间窗口：cycles `4244..4812`，time `8488..9624`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [store_misalign_trigger-selfcheck] 目标 PC 0x80000188 在波形中被观察到

- `cycle=4351` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）
- `cycle=4352` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）
- `cycle=4353` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）
- `cycle=4354` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）
- `cycle=4355` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）
- `cycle=4356` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）
- `cycle=4357` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）
- `cycle=4358` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000188`（stage=rob_commit match=exact）

### R1.W2 [store_misalign_trigger-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=4359` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000188, mstatus=0x40a00001880, mtval=0x800003b8, mtvec=0x800002a0, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=4427` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x8000018c, mstatus=0x40a00001880, mtval=0x800003b8, mtvec=0x800002a0, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R1.W4 [store_misalign_trigger-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=4351` `disasm` = `000436a3`（sd	zero, 0xd(s0)）

### R2.W1 [vector_misalign_trigger-selfcheck] 目标 PC 0x80000198 在波形中被观察到

- `cycle=4394` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）
- `cycle=4395` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）
- `cycle=4396` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）
- `cycle=4397` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）
- `cycle=4398` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）
- `cycle=4399` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）
- `cycle=4400` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）
- `cycle=4401` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000198`（stage=rob_commit match=exact）

### R2.W2 [vector_misalign_trigger-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=4444` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000198, mstatus=0x8000040a00001e80, mtval=0x800003c8, mtvec=0x800002b0, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=4512` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x8000019c, mstatus=0x8000040a00001e80, mtval=0x800003c8, mtvec=0x800002b0, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R2.W4 [vector_misalign_trigger-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=4394` `disasm` = `22046107`（vlseg2e32.v	v2, (s0)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000188 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/store_misalign_trigger.disasm: 80000188: 000436a3     	sd	zero, 0xd(s0) |
| R1.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 4359 观察到 mcause=0x3, mepc=0x80000188 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000198 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vector_misalign_trigger.disasm: 80000198: 22046107     	vlseg2e32.v	v2, (s0) |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 4444 观察到 mcause=0x3, mepc=0x80000198 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- store_misalign_trigger-selfcheck R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vector_misalign_trigger-selfcheck R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
