# #7230 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x40000ffe`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/IFUNCTV01-kv2_window.vcd`（cycles `4745..5202`）
- 关键窗口波形：`run/wave/IFUNCTV02-kv2_window.vcd`（cycles `4755..5212`）
- 关键窗口波形：`run/wave/IFUNCTV03-kv2_window.vcd`（cycles `4745..5202`）
- 完整波形：`run/wave_full/IFUNCTV01-kv2.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/IFUNCTV02-kv2.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/IFUNCTV03-kv2.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）

## 覆盖范围

- 程序：IFUNCTV01.elf, IFUNCTV02.elf, IFUNCTV03.elf
- 时间窗口：cycles `4745..5202`，time `9490..10404`
- 时间窗口：cycles `4755..5212`，time `9510..10424`
- 时间窗口：cycles `4745..5202`，time `9490..10404`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 3 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [IFUNCTV01-kv2] 目标 PC 0x40000ffe 在波形中被观察到

- `cycle=4895` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4896` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4897` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4898` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4899` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4900` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4901` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4902` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）

### R1.W2 [IFUNCTV01-kv2] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=4900` `csr.mcause,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xc, mepc=0x40000ffe, mstatus=0x40a00000800, mtval=0x40000ffe, mtvec=0x80000140, privilegeMode=0x3, satp=0x8000000000080020, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### R2.W1 [IFUNCTV02-kv2] 目标 PC 0x40000ffe 在波形中被观察到

- `cycle=4905` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4906` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4907` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4908` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4909` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4910` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4911` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4912` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）

### R2.W2 [IFUNCTV02-kv2] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=4910` `csr.mcause,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xc, mepc=0x40000ffe, mstatus=0x40a00000800, mtval=0x40001000, mtvec=0x80000140, privilegeMode=0x3, satp=0x8000000000080020, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### R3.W1 [IFUNCTV03-kv2] 目标 PC 0x40000ffe 在波形中被观察到

- `cycle=4895` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4896` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4897` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4898` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4899` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4900` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4901` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）
- `cycle=4902` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x40000ffe`（stage=rob_commit match=exact）

### R3.W2 [IFUNCTV03-kv2] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=4900` `csr.mcause,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xc, mepc=0x40000ffe, mstatus=0x40a00000800, mtval=0x40000ffe, mtvec=0x80000140, privilegeMode=0x3, satp=0x8000000000080020, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### W_MANUAL_1 三个运行的波形 CSR 快照与 issue 表格逐行一致：IFUNCTV01/03 的 mtval=0x40000ffe（错误），IFUNCTV02 对照 mtval=0x40001000（正确），mcause 均为 0xc、mepc 均为 0x40000ffe。

- `cycle=4900` `TOP.SimTop.endpoint.csr.io_bits_mcause/mepc/mtval` = `mcause=0xc, mepc=0x40000ffe, mtval=0x40000ffe`（IFUNCTV01-kv2 (PBMT=NC, V=0)）
- `cycle=4910` `TOP.SimTop.endpoint.csr.io_bits_mcause/mepc/mtval` = `mcause=0xc, mepc=0x40000ffe, mtval=0x40001000`（IFUNCTV02-kv2 (PBMT=PMA control)）
- `cycle=4900` `TOP.SimTop.endpoint.csr.io_bits_mcause/mepc/mtval` = `mcause=0xc, mepc=0x40000ffe, mtval=0x40000ffe`（IFUNCTV03-kv2 (PBMT=NC, X=0)）

### W_MANUAL_2 故障 VA 0x40000ffe 经 Sv39 映射到 PA 0x80300ffe，对应 text1 中跨页 32 位 addi s5,s5,1（0x001a8a93，0x80300ffe..0x80301001）；该 VA 不出现在物理地址反汇编中，符合取指页故障边界。

- `cycle=0` `disasm` = `80300ffe: 001a8a93 addi s5,s5,1`（case/programs/disasm/IFUNCTV01.disasm text1）
- `cycle=4900` `csr.satp` = `satp=0x8000000000080020`（Sv39 mode=8 root PPN=0x802）
- `cycle=4895` `rob_commit.io_commits_info_0_debug_pc` = `0x40000ffe`（virtual PC observed in waveform）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x40000ffe 来源：case/issue.json:failing_pc |
| R1.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x40000ffe；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R1.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 4900 观察到 mcause=0xc, mepc=0x40000ffe |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0xc, mepc=0x40000ffe, mtval=0x40000ffe |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x40000ffe 来源：case/issue.json:failing_pc |
| R2.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x40000ffe；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 4910 观察到 mcause=0xc, mepc=0x40000ffe |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与该运行在 issue 对照表中的行为一致：IFUNCTV02（PBMT=PMA 对照）mcause=0xc, mepc=0x40000ffe, mtval=0x40001000；自动脚本曾将故障案例期望值 0x40000ffe 套用到对照程序而误报，已按 issue 描述表格的 IFUNCTV02 对照行人工校正。 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x40000ffe 来源：case/issue.json:failing_pc |
| R3.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x40000ffe；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R3.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 4900 观察到 mcause=0xc, mepc=0x40000ffe |
| R3.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0xc, mepc=0x40000ffe, mtval=0x40000ffe |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- IFUNCTV01-kv2 R1.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x40000ffe；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- IFUNCTV01-kv2 R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- IFUNCTV02-kv2 R2.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x40000ffe；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- IFUNCTV02-kv2 R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- IFUNCTV03-kv2 R3.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x40000ffe；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- IFUNCTV03-kv2 R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- R2.C6 人工复核：issue 描述表格将 IFUNCTV02 定义为 PBMT=PMA 对照，其 mtval 为 0x40001000（正确）；自动脚本统一按故障案例 mtval=0x40000ffe 比较导致误报，已依据 issue 原文与波形 CSR 快照（cycle=4910）校正为 pass。
