# #7234 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000080`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/s1_vse32_single_elem1_mret.bin-nemu_window.vcd`（cycles `8452..8735`）
- 关键窗口波形：`run/wave/s1_vse32_single_elem1_mret.bin-nodiff_window.vcd`（cycles `8452..8777`）
- 关键窗口波形：`run/wave/s2_vle32_single_elem1_mret.bin-nemu_window.vcd`（cycles `8452..8642`）
- 关键窗口波形：`run/wave/s2_vle32_single_elem1_mret.bin-nodiff_window.vcd`（cycles `8452..8861`）
- 完整波形：`run/wave_full/s1_vse32_single_elem1_mret.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/s1_vse32_single_elem1_mret.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/s2_vle32_single_elem1_mret.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/s2_vle32_single_elem1_mret.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`vse32.v	v8,(a5)`

## 覆盖范围

- 程序：s1_vse32_single_elem1_mret.bin, s2_vle32_single_elem1_mret.bin
- 时间窗口：cycles `8452..8735`，time `16904..17470`
- 时间窗口：cycles `8452..8777`，time `16904..17554`
- 时间窗口：cycles `8452..8642`，time `16904..17284`
- 时间窗口：cycles `8452..8861`，time `16904..17722`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 4 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [s1_vse32_single_elem1_mret.bin-nemu] 目标 PC 0x80000080 在波形中被观察到

- `cycle=8602` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8603` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8604` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8605` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8606` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8607` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8608` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8609` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8610` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8611` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8612` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8731` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）

### R1.W2 [s1_vse32_single_elem1_mret.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8630` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000080, mstatus=0x8000040a00007e82, mtval=0x80001044, mtvec=0x800000fc, privilegeMode=0x3, sstatus=0x8000000200006602, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R1.W4 [s1_vse32_single_elem1_mret.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8602` `disasm` = `0207e427`（vse32.v	v8,(a5)）

### R2.W1 [s1_vse32_single_elem1_mret.bin-nodiff] 目标 PC 0x80000080 在波形中被观察到

- `cycle=8602` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8603` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8604` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8605` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8606` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8607` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8608` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8609` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8610` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8611` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8612` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8731` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）

### R2.W2 [s1_vse32_single_elem1_mret.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8630` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000080, mstatus=0x8000040a00007e82, mtval=0x80001044, mtvec=0x800000fc, privilegeMode=0x3, sstatus=0x8000000200006602, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R2.W4 [s1_vse32_single_elem1_mret.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8602` `disasm` = `0207e427`（vse32.v	v8,(a5)）

### R3.W1 [s2_vle32_single_elem1_mret.bin-nemu] 目标 PC 0x80000080 在波形中被观察到

- `cycle=8602` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8603` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8604` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8605` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8606` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8607` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8608` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8609` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8610` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8611` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8612` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）

### R3.W2 [s2_vle32_single_elem1_mret.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8630` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000080, mstatus=0x8000040a00007e82, mtval=0x80001044, mtvec=0x800000f0, privilegeMode=0x3, sstatus=0x8000000200006602, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R3.W4 [s2_vle32_single_elem1_mret.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8602` `disasm` = `0207e407`（vle32.v	v8,(a5)）

### R4.W1 [s2_vle32_single_elem1_mret.bin-nodiff] 目标 PC 0x80000080 在波形中被观察到

- `cycle=8602` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8603` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8604` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8605` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8606` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8607` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8608` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8609` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8610` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8611` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8612` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）
- `cycle=8781` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000080`（stage=rob_commit match=exact）

### R4.W2 [s2_vle32_single_elem1_mret.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8630` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000080, mstatus=0x8000040a00007e82, mtval=0x80001044, mtvec=0x800000f0, privilegeMode=0x3, sstatus=0x8000000200006602, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R4.W4 [s2_vle32_single_elem1_mret.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8602` `disasm` = `0207e407`（vle32.v	v8,(a5)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000080 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/s1_vse32_single_elem1_mret.disasm: 80000080:	0207e427          	vse32.v	v8,(a5) |
| R1.C4 target_pc_in_waveform | `pass` | 在 16 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 8630 观察到 mcause=0x3, mepc=0x80000080 |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000080 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/s1_vse32_single_elem1_mret.disasm: 80000080:	0207e427          	vse32.v	v8,(a5) |
| R2.C4 target_pc_in_waveform | `pass` | 在 23 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8630 观察到 mcause=0x3, mepc=0x80000080 |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x80000080 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/s2_vle32_single_elem1_mret.disasm: 80000080:	0207e407          	vle32.v	v8,(a5) |
| R3.C4 target_pc_in_waveform | `pass` | 在 11 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 8630 观察到 mcause=0x3, mepc=0x80000080 |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x80000080 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/s2_vle32_single_elem1_mret.disasm: 80000080:	0207e407          	vle32.v	v8,(a5) |
| R4.C4 target_pc_in_waveform | `pass` | 在 39 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 8630 观察到 mcause=0x3, mepc=0x80000080 |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- s1_vse32_single_elem1_mret.bin-nemu R1.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- s1_vse32_single_elem1_mret.bin-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- s1_vse32_single_elem1_mret.bin-nodiff R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- s1_vse32_single_elem1_mret.bin-nodiff R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- s2_vle32_single_elem1_mret.bin-nemu R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- s2_vle32_single_elem1_mret.bin-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- s2_vle32_single_elem1_mret.bin-nodiff R4.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- s2_vle32_single_elem1_mret.bin-nodiff R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 人工深度波形核对

### 方法与范围

- 工具与采样：wavekit 0.8.3，`VcdReader` 读取 `run/wave_full/` 的完整 VCD，时钟 `TOP.clock`，posedge 采样；周期号均为波形 cycle。结论只来自波形观测值、反汇编与 RTL commit `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` 源码。
- 覆盖 run：`s1_vse32_single_elem1_mret.bin-nemu`（8580–8735）、`s1_vse32_single_elem1_mret.bin-nodiff`（8580–8777）、`s2_vle32_single_elem1_mret.bin-nemu`（8580–8642）、`s2_vle32_single_elem1_mret.bin-nodiff`（8580–8861），并补看 s1 早期窗口 8400–8635。
- 覆盖信号：StoreUnit/LoadUnit 0/1/2 的 `s1/s2/s3_valid/ready`、`io_vecstin/vecstout/vecldin/vecldout`；`storeTrigger`/`loadTrigger` 的 `triggerVaddr`、`triggerMask`、`triggerAction`、`triggerFireVec_0`、`tiggerVaddrHit_0`、`breakPointExp`；VLMergeBuffer 的 split/pipeline/toLsq/writeback 接口与 `entries_*`、`feedbackValid`、`pipeValidReg_*`；StoreQueue `io_sbuffer_*`、Sbuffer `io_in_*`/`io_dcache_req_*`；ROB `io_redirect_*`/`io_commits_*`；frontend `cfVec` 与 `toFtq_redirect`；DecodeUnit `io_in_*`；CSR 与 vstart 相关信号。
- 缺失信号（未伪造）：VCD 中不存在 `inner_LoadUnit_{0,1,2}.io_vecldout_ready` 与 `inner_vlMergeBuffer.pipelineOut_2_valid`。

### 时间线（关键周期）

| run | cycle | 观测 |
|---|---|---|
| s1/s2 | 8455 | 目标指令进入 Decode：`decode.io_in_4_valid=1, ready=0, bits_pc=0x80000080, bits_instr=0x0207e427`；frontend cfVec lanes 在 `0x80000078/7a/7c` |
| s1-nemu/nodiff | 8611 | `StoreUnit_1.io_vecstin_valid=1`，vaddr/basevaddr `0x80001040`，mask `0xffff` |
| s1-nemu/nodiff | 8612 | `s1_valid=1`；`triggerVaddr=0x80001044`、`triggerMask=0x0010`、`triggerAction=0`、`triggerFireVec_0=1`、`tiggerVaddrHit_0=1`、`breakPointExp=1` |
| s1-nemu/nodiff | 8613–8614 | `s2_in_vecVaddrOffset=4`、`s2_in_vecTriggerMask=0x10`、`s2_exception=1`；`s3_in_uop_vpu_vstart=1`、`s3_in_mask=0xffff`、`s3_in_uop_exceptionVec_3=1`、`s3_exception=1` |
| s1-nemu/nodiff | 8615 | `io_vecstout_valid=1`，vstart `1`，mask `0xffff`，`vecTriggerMask=0x10`，`exceptionVec_3=1`，`hasException=1` |
| s1-nemu/nodiff | 8616–8618 | `entries_0_vstart=1`、`exceptionVec_3=1`、`feedback_0=1`(FLUSH)；`io_toLsq_0_valid=1` 于 8617；`io_uopWriteback_0_valid=1` 于 8618 |
| s1-nemu/nodiff | 8620 | `StoreQueue.io_sbuffer_0_valid=1`，mask `0xffff`，data `0xddddddddccccccccbbbbbbbbaaaaaaaa`，**`vecValid=0`**；`Sbuffer.io_in_0_valid=1` 同 data/mask、`vecValid=0`；两者 ready 均为 1 |
| s1/s2 | 8626–8630 | 8626 `rob.io_redirect_valid=1`、`io_robio_csr_vstart_valid=1 bits=1`；8627 `robCommit_vstart_valid=1`；8628 `vstart.reg_vstart=1`、`io_toDecode_vstart=1`；8630 CSR `mcause=0x3, mepc=0x80000080, mtval=0x80001044` |
| s1/s2 | 8631–8632 | frontend `toFtq_redirect_valid=1`，target `0x800000fc`(s1)/`0x800000f0`(s2)，`level=1, ftqIdx=10, ftqOffset=5, debugIsMemVio=0`；8632 `inner_needFlush=1` |
| s1/s2 | 8686–8688 | 8686 mstatus 变化（mret）；8687 `rob.io_redirect_valid=1` 且 frontend redirect target `0x80000080`, `taken=1, level=0, ftqIdx=11, ftqOffset=10`；8688 `inner_needFlush=1` |
| s1/s2 | 8695 | 重取目标：`cfVec_0_bits_pc=0x80000080`；`decode.io_in_0_bits_pc=0x80000080` |
| s1-nemu/nodiff | 8710–8714 | 重执行 `io_vecstin_valid=1`，mask `0xfff0`，vstart `1`；8714 `io_vecstout_valid=1`，`vecTriggerMask=0`、`exceptionVec_3=0`、`hasException=0` |
| s1-nemu/nodiff | 8719–8721 | `StoreQueue.io_sbuffer_0_valid=1`，mask `0xfff0`，**`vecValid=1`**；Sbuffer 接收同 mask 请求；8721 `io_dcache_req_valid=1`，vaddr `0x80001040`，mask `0xfff0` |
| s1-nemu/nodiff | 8732–8733 | `robCommit_vstart_valid=1 bits=0`；`vstart.reg_vstart=0` |
| s1-nodiff | 8771 | ROB commit lane0 PC=`0x800000e4`，与 `HIT BAD TRAP at pc = 0x800000e4` 一致 |
| s2-nemu/nodiff | 8609–8610 | `io_fromSplit_1_req_valid=1`，`req_bits_mask=0x000f`（元素掩码），`flowNum=1`；`entries_1_mask=0x000f` |
| s2-nemu/nodiff | 8611–8612 | `LoadUnit_1.io_vecldin_valid=1`，vaddr `0x80001040`，mask `0xffff`；`loadTrigger` `triggerFireVec_0=1`、`tiggerVaddrHit_0=1`、`breakPointExp=1`、`triggerVaddr=0x80001044`、`triggerMask=0x10`、`triggerAction=0` |
| s2-nemu/nodiff | 8613–8614 | `s2_exception=1`；`s3_in_uop_vpu_vstart=1`、`exceptionVec_3=1`、`s3_exception=1`；`io_vecldout_valid=1`，vstart `1`，`vecTriggerMask=0x10`，`vecdata=0xc49e08ec0e37cad862c1214db639f6c8`；VLMergeBuffer `io_fromPipeline_1_valid=1` 同数据 |
| s2-nemu/nodiff | 8616–8618 | `entries_1_vstart=1`、`exceptionVec_3=1`、`entries_1_data=0xc49e08ec0e37cad862c12100b639f6c8`；8617 `io_toLsq_0_valid=1`、`feedback_0=1`；8618 `io_uopWriteback_0_valid=1`、`uop_vpu_vstart=1`、`uop_vpu_vmask=0x000f` |
| s2-nemu/nodiff | 8708–8713 | 重执行 split `req_bits_mask=0x000e`；8710 `LoadUnit_1.io_vecldin_valid=1`，mask `0xfff0`；8713 `vecldout` 位但 `valid` 未在该单元拉高 |
| s2-nemu/nodiff | 8763 | 实际重执行 `vecldout_valid=1` 在 **LoadUnit_2**：mask `0xfff0`，vstart `1`，`vecTriggerMask=0`、`exceptionVec_3=0`、`hasException=0`，`vecdata=0x44444444333333332222222211111111`（四元素均正确） |
| s2-nemu/nodiff | 8766–8767 | 8766 `io_toLsq_0_valid=1`、`feedback_1=1`；8767 `io_uopWriteback_0_valid=1`、`uop_vpu_vstart=0`，data `0x444444443333333322222222b639f6c8`（元素0仍为 `0xb639f6c8`） |
| s2-nemu/nodiff | 8782–8783 | `robCommit_vstart_valid=1 bits=0`；`vstart.reg_vstart=0`；随后进入 `bug_elem0_corrupt`，emu.log 报 `HIT BAD TRAP at pc = 0x800000d8` |

### 逐级因果追踪

**Store（s1-nemu/nodiff）**

1. `StoreUnit_1` 在 s1 级以 `triggerVaddr=0x80001044`、`triggerMask=0x0010` 命中元素1（`target_buf+4`），`triggerAction=0`、`breakPointExp=1`。
2. `StoreUnit.scala:405-410` 计算 `vecVaddrOffset = triggerVaddr - vecBaseVaddr = 4`，`vecTriggerMask = triggerMask`；`:502` 得 `vstart = vecVaddrOffset >> veew = 1`。波形 8614–8615 的 `s3_in_uop_vpu_vstart=1`、`io_vecstout` vstart=1、`exceptionVec_3=1` 与此一致。
3. `VMergeBuffer.scala:119-120` 在 `hasExp` 时发送 `VecFeedbacks.FLUSH`；波形 8616 `feedback_0=1`。
4. `StoreQueue.scala:1261` 的 `toSbufferVecValid` 要求 `!exceptionValid && !vecHasExceptionFlagValid`。波形 8620 `StoreQueue.io_sbuffer_0_valid=1`、mask `0xffff`、data 完整，但 `vecValid=0`。
5. `Sbuffer.scala:529` `writeReq(i).valid := in.fire && in.bits.vecValid`，`:538` `accessValid := in.fire && in.bits.vecValid`。因此即使 `io_in_0_valid=1`、`ready=1`、mask 与 data 均完整，`vecValid=0` 仍使整个 16 字节请求（含元素0字节）不被接受/分配；Sbuffer 未写入任何字节。
6. `mret` 后从 `vstart=1` 重执行：`VSplit` 生成元素掩码 `0x000e`，byte mask `0xfff0`；8719–8721 观测 `vecValid=1`、mask `0xfff0` 的请求进入 Sbuffer 并生成 `io_dcache_req_valid=1`。元素0字节从未被写入，最终 `DUT origin mask=0xfff0`、`target_buf[0]` 保持 `0x11111111`；DiffTest 报 REF `data=0xaaaaaaaa, mask=0x0f` 对 DUT `data=0xbbbbbbbb00000000, mask=0xf0`。

**Load（s2-nemu/nodiff）**

1. `LoadUnit_1` 在 s1 级以 `triggerVaddr=0x80001044`、`triggerMask=0x0010` 命中元素1，`breakPointExp=1`。
2. `LoadUnit.scala:929,964,968,984` 在 `s1_exception` 时置 `io.dcache.s1_kill` 并关闭 sbuffer/ubuffer/forward；波形 8613 `s2_exception=1`。
3. `LoadUnit.scala:1860-1876` 仍用被 kill 的 `s3_merged_data_frm_pipe` 驱动 `vecldout`；8614 观测 `vecldout_valid=1`、vstart=1、`vecTriggerMask=0x10`、`exceptionVec_3=1`、`vecdata=0xc49e08ec0e37cad862c1214db639f6c8`。
4. `VMergeBuffer.scala:443-449` 在 trigger 异常时 `maskWithexceptionMask = ~vecTriggerMask & mask = ~0x10 & 0xffff = 0xffef`；而 split 条目 `entries_1_mask=0x000f`（仅元素0），合并后 8616 `entries_1_data=0xc49e08ec0e37cad862c12100b639f6c8`，元素0 `0xb639f6c8` 来自被 kill 的数据；8618 写回 `vstart=1`、`vmask=0x000f`。
5. `mret` 后从 `vstart=1` 重执行：split 请求 `mask=0x000e`，流水 byte mask `0xfff0`；8763 `LoadUnit_2` 实际读回正确数据 `0x44444444333333332222222211111111`；但 8767 写回 `vstart=0` 时元素0仍为先前被破坏的 `0xb639f6c8`（VLMergeBuffer 未恢复/重写元素0），最终 `v8_low` 错误。与 emu.log `right=0xbbbbbbbb11111111, wrong=0xbbbbbbbbb639f6c8` 一致。

### 前端取指/译码与重定向证据

- 初始取指/译码：cycle 8455，`decode.io_in_4_valid=1, ready=0`，`bits_pc=0x80000080`，`bits_instr=0x0207e427`；frontend `cfVec` lanes 在 `0x80000078/7a/7c`。
- trap 重定向：cycle 8626 `rob.io_redirect_valid=1`（robIdx 36）；8631 frontend `io_backend_toFtq_redirect_valid=1`，target `0x800000fc`(s1 mtvec)/`0x800000f0`(s2 mtvec)，`level=1, ftqIdx=10, ftqOffset=5, debugIsMemVio=0`；8632 `inner_needFlush=1`。
- mret 重定向：cycle 8686 mstatus 变化；8687 frontend redirect `valid=1`，target `0x80000080`，`taken=1, level=0, ftqIdx=11, ftqOffset=10`；8688 `inner_needFlush=1`。
- 重取目标：cycle 8695 frontend `cfVec_0_bits_pc=0x80000080`，decode `io_in_0_bits_pc=0x80000080`。
- 后续重定向说明：s1-nemu 8716 redirect target `0x80000088`、`debugIsMemVio=1`；s2-nodiff 8714/8779/8805/8813/8834 的 redirect（如 target `0x800000d6`、`debugIsMemVio=1` target `0x80000090`）出现在重执行之后，对应后续检查分支/访存路径，不作为初始 trap 原因。

### 气泡与握手表

| 阶段/接口 | 观察周期 | 结果 |
|---|---|---|
| StoreUnit_1 s1/s2/s3 | 8611–8615、8710–8714 | valid 依次推进；s1/s2/s3 ready 观测均为 1；无 valid&&!ready 气泡 |
| StoreQueue→Sbuffer | 8620、8719 | `io_sbuffer_0_valid=1` 时 ready=1；8620 `vecValid=0` 是功能抑制而非握手反压 |
| Sbuffer 输入/DCache 请求 | 8620、8719、8721 | `io_in_0_ready=1`；8721 `io_dcache_req_valid=1` |
| LoadUnit_1 流水 | 8610–8614、8709–8713 | s1/s2/s3 valid 推进，ready 观测均为 1；无 target 相关气泡 |
| VLMergeBuffer split/pipeline/writeback | 8609–8618、8708–8711、8763–8767 | `io_fromSplit_1_req_ready=1`；`io_fromPipeline_1_valid=1` 于 8614；`io_toLsq_0_valid=1` 于 8617/8766；`io_uopWriteback_0_ready=1`；`pipeValidReg_1=1` 于 8615；`feedbackValid=1` 于 8617/8766 |

### 状态机与架构状态汇总

- Store 流水：`vecstin(8611) → s1(8612) → s2(8613) → s3(8614) → vecstout(8615)`；触发后 vstart=1 并携带 `exceptionVec_3`；VMergeBuffer 以 FLUSH feedback 结束首轮条目（`entries_0_vstart=1, exceptionVec_3=1, feedback_0=1`）。mret 后同流水以 mask `0xfff0` 完成写回并清 vstart。
- Load 流水：`vecldin(8611) → s1(8612) → s2(8613) → s3/vecldout(8614)`；VLMergeBuffer 接收 pipeline_1 条目（`entries_1_mask=0x000f, vstart=1, exceptionVec_3=1`），首轮 `feedback_0=1` 且写回 vstart=1。重执行 split `mask=0x000e`（8708），`LoadUnit_1 vecldin`(8710)，实际 `vecldout` 在 `LoadUnit_2`(8763)，写回 vstart=0(8767)。
- vstart CSR：`robCommit_vstart_valid=1 bits=1`(8627) → `vstart.reg_vstart=1`(8628) → 重执行完成后 bits=0(8732/8782) → `reg_vstart=0`(8733/8783)。
- 前端 flush：`inner_needFlush=1` 在 trap redirect 后 8632、mret redirect 后 8688；`inner_FlushControlRedirect` 随 redirect 事件变化。
- 架构/difftest 状态：s1-nemu REF `data=0xaaaaaaaa, mask=0x0f` vs DUT `data=0xbbbbbbbb00000000, mask=0xf0`，DUT origin mask `0xfff0`，ABORT at pc `0x800000a2`（50 instr/8681 cycle）；s1-nodiff `HIT BAD TRAP at pc=0x800000e4`（60 instr/8722 cycle）；s2-nemu `v8_low` right `0xbbbbbbbb11111111` / wrong `0xbbbbbbbbb639f6c8`，REF v8 `0xddddddddcccccccc_bbbbbbbb11111111`，vstart=1，ABORT at pc `0x8000009c`（43 instr/8588 cycle）；s2-nodiff `HIT BAD TRAP at pc=0x800000d8`（61 instr/8806 cycle）。

### 信号来源

- 时钟/采样：`TOP.clock`，posedge。
- 波形来源：`run/wave_full/` 完整 VCD（分析后清理，保留路径/字节/SHA256/complete/purged 元数据）；`run/wave/` 仅保存派生关键窗口。
- 信号层次示例：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.memBlock.inner_StoreUnit_1.*`、`...inner_LoadUnit_1.*`（重执行 `vecldout` 在 `inner_LoadUnit_2.*`）、`...inner_vlMergeBuffer.*`、`...inner_storeQueue.*`、`...inner_sbuffer.*`、`...inner_ctrlBlock.rob.*`、`...inner_ctrlBlock.frontend.*`、`...inner_decode.*`；trigger 信号位于 `...inner_StoreUnit_1.storeTrigger.tdataVec_io_toLoadStore_triggerVaddr/triggerMask/triggerAction` 与 `...inner_LoadUnit_1.loadTrigger.tdataVec_io_fromLoadStore_vaddr/triggerFireVec_0/tiggerVaddrHit_0/breakPointExp`。

### Chisel 源码对应（commit 7a1bbc60873e61307c0c8cbe7c7242392f9c07bb）

- `Debug.scala:268-269`：`triggerVaddr = tdata2`，`triggerMask = UIntToOH(tdata2(lowBitWidth-1,0))`。
- `StoreUnit.scala:405-410,502`：`vecVaddrOffset = triggerVaddr - vecBaseVaddr`，`vecTriggerMask = triggerMask`；`vstart = vecVaddrOffset >> veew`。
- `VMergeBuffer.scala:119-120,443-449,494-497`：`feedback(COMMIT)=!hasExp`、`feedback(FLUSH)=hasExp`；`maskWithexceptionMask = Mux(triggerExp||dmode, ~vecTriggerMask, Fill(...)) & mask`；`entries(wbIndex).data := ...`。
- `StoreQueue.scala:1261`：`toSbufferVecValid = (...) && !exceptionValid && !vecHasExceptionFlagValid`。
- `Sbuffer.scala:529,538`：`writeReq(i).valid := in.fire && in.bits.vecValid`；`accessValid := in.fire && in.bits.vecValid`。
- `LoadUnit.scala:929,964,968,984,1155-1160,1436,1860-1876`：`s1_exception` kill；`vecVaddrOffset/vecTriggerMask`；`vstart`；`vecldout` 仍驱动被 kill 的 `s3_merged_data_frm_pipe`。
- `VSplit.scala:100-160,217,251`：`flowMask/byteMask` 生成、`s1_mask`、`req.bits.mask`。

### 矛盾与未验证项

- 矛盾：无。自动检查与人工逐周期追踪在 trap 状态、PC、vstart 与最终架构错误上相互一致。
- 未验证：VCD 无 `io_vecldout_ready`（无法统计 LoadUnit 写回口 ready）与 `pipelineOut_2_valid`；未探测全部内部 hazard/scoreboard 状态；s2-nodiff 重执行后到 bad trap 之间的分支重定向只按 PC/`debugIsMemVio` 记录，未逐条指令建立完整前端时间线；C7（UART/RESULT）仍无对应信号/自检行。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
