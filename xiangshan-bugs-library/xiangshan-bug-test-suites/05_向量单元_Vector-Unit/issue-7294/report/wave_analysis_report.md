# #7294 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000088`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/vle32_pmp_af_elem0_trig_elem1.bin-nemu_window.vcd`（cycles `8367..8554`）
- 关键窗口波形：`run/wave/vle32_pmp_af_elem0_trig_elem1.bin-nodiff_window.vcd`（cycles `8367..8592`）
- 关键窗口波形：`run/wave/vle32_sv39_pf_elem1_trig_elem2.bin-nemu_window.vcd`（cycles `8619..8935`）
- 关键窗口波形：`run/wave/vle32_sv39_pf_elem1_trig_elem2.bin-nodiff_window.vcd`（cycles `8619..8973`）
- 关键窗口波形：`run/wave/vse32_pmp_af_elem0_trig_elem1.bin-nemu_window.vcd`（cycles `8367..8546`）
- 关键窗口波形：`run/wave/vse32_pmp_af_elem0_trig_elem1.bin-nodiff_window.vcd`（cycles `8367..8592`）
- 关键窗口波形：`run/wave/vse32_sv39_pf_elem1_trig_elem2.bin-nemu_window.vcd`（cycles `8619..8883`）
- 关键窗口波形：`run/wave/vse32_sv39_pf_elem1_trig_elem2.bin-nodiff_window.vcd`（cycles `8619..8929`）
- 完整波形：`run/wave_full/vle32_pmp_af_elem0_trig_elem1.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vle32_pmp_af_elem0_trig_elem1.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vle32_sv39_pf_elem1_trig_elem2.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vle32_sv39_pf_elem1_trig_elem2.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vse32_pmp_af_elem0_trig_elem1.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vse32_pmp_af_elem0_trig_elem1.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vse32_sv39_pf_elem1_trig_elem2.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/vse32_sv39_pf_elem1_trig_elem2.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`vle32.v	v8,(s0)`

## 覆盖范围

- 程序：vle32_pmp_af_elem0_trig_elem1.bin, vle32_sv39_pf_elem1_trig_elem2.bin, vse32_pmp_af_elem0_trig_elem1.bin, vse32_sv39_pf_elem1_trig_elem2.bin
- 时间窗口：cycles `8367..8554`，time `16734..17108`
- 时间窗口：cycles `8367..8592`，time `16734..17184`
- 时间窗口：cycles `8619..8935`，time `17238..17870`
- 时间窗口：cycles `8619..8973`，time `17238..17946`
- 时间窗口：cycles `8367..8546`，time `16734..17092`
- 时间窗口：cycles `8367..8592`，time `16734..17184`
- 时间窗口：cycles `8619..8883`，time `17238..17766`
- 时间窗口：cycles `8619..8929`，time `17238..17858`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 8 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [vle32_pmp_af_elem0_trig_elem1.bin-nemu] 目标 PC 0x80000088 在波形中被观察到

- `cycle=8517` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8518` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8519` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8520` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8521` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8522` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8523` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8524` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）

### R1.W2 [vle32_pmp_af_elem0_trig_elem1.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8542` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000088, mstatus=0x8000040a00001e80, mtval=0x80201004, mtvec=0x80000098, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R1.W4 [vle32_pmp_af_elem0_trig_elem1.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8517` `disasm` = `02046407`（vle32.v	v8,(s0)）

### R2.W1 [vle32_pmp_af_elem0_trig_elem1.bin-nodiff] 目标 PC 0x80000088 在波形中被观察到

- `cycle=8517` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8518` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8519` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8520` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8521` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8522` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8523` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8524` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）

### R2.W2 [vle32_pmp_af_elem0_trig_elem1.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8542` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000088, mstatus=0x8000040a00001e80, mtval=0x80201004, mtvec=0x80000098, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R2.W4 [vle32_pmp_af_elem0_trig_elem1.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8517` `disasm` = `02046407`（vle32.v	v8,(s0)）

### R3.W1 [vle32_sv39_pf_elem1_trig_elem2.bin-nemu] 目标 PC 0x80000128 在波形中被观察到

- `cycle=8769` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8770` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8771` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8772` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8773` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8774` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8775` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8776` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8777` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8778` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8779` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8780` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）

### R3.W2 [vle32_sv39_pf_elem1_trig_elem2.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8923` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000128, mstatus=0x8000040a00006e82, mtval=0x80201004, mtvec=0x80000138, privilegeMode=0x3, satp=0x8000000000080080, sstatus=0x8000000200006602, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R3.W4 [vle32_sv39_pf_elem1_trig_elem2.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8769` `disasm` = `02046407`（vle32.v	v8,(s0)）

### R4.W1 [vle32_sv39_pf_elem1_trig_elem2.bin-nodiff] 目标 PC 0x80000128 在波形中被观察到

- `cycle=8769` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8770` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8771` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8772` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8773` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8774` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8775` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8776` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8777` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8778` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8779` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8780` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）

### R4.W2 [vle32_sv39_pf_elem1_trig_elem2.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8923` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000128, mstatus=0x8000040a00006e82, mtval=0x80201004, mtvec=0x80000138, privilegeMode=0x3, satp=0x8000000000080080, sstatus=0x8000000200006602, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R4.W4 [vle32_sv39_pf_elem1_trig_elem2.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8769` `disasm` = `02046407`（vle32.v	v8,(s0)）

### R5.W1 [vse32_pmp_af_elem0_trig_elem1.bin-nemu] 目标 PC 0x80000088 在波形中被观察到

- `cycle=8517` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8518` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8519` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8520` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8521` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8522` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8523` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8524` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）

### R5.W2 [vse32_pmp_af_elem0_trig_elem1.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8542` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000088, mstatus=0x8000040a00001e80, mtval=0x80201004, mtvec=0x80000098, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R5.W4 [vse32_pmp_af_elem0_trig_elem1.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8517` `disasm` = `02046427`（vse32.v	v8,(s0)）

### R6.W1 [vse32_pmp_af_elem0_trig_elem1.bin-nodiff] 目标 PC 0x80000088 在波形中被观察到

- `cycle=8517` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8518` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8519` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8520` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8521` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8522` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8523` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）
- `cycle=8524` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000088`（stage=rob_commit match=exact）

### R6.W2 [vse32_pmp_af_elem0_trig_elem1.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8542` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000088, mstatus=0x8000040a00001e80, mtval=0x80201004, mtvec=0x80000098, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R6.W4 [vse32_pmp_af_elem0_trig_elem1.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8517` `disasm` = `02046427`（vse32.v	v8,(s0)）

### R7.W1 [vse32_sv39_pf_elem1_trig_elem2.bin-nemu] 目标 PC 0x80000128 在波形中被观察到

- `cycle=8769` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8770` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8771` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8772` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8773` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8774` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8775` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8776` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8777` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8778` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8779` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8780` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）

### R7.W2 [vse32_sv39_pf_elem1_trig_elem2.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8879` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000128, mstatus=0x8000040a00006e82, mtval=0x80201004, mtvec=0x80000138, privilegeMode=0x3, satp=0x8000000000080080, sstatus=0x8000000200006602, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R7.W4 [vse32_sv39_pf_elem1_trig_elem2.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=8769` `disasm` = `02046427`（vse32.v	v8,(s0)）

### R8.W1 [vse32_sv39_pf_elem1_trig_elem2.bin-nodiff] 目标 PC 0x80000128 在波形中被观察到

- `cycle=8769` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8770` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8771` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8772` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8773` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8774` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8775` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8776` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8777` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8778` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8779` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）
- `cycle=8780` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000128`（stage=rob_commit match=exact）

### R8.W2 [vse32_sv39_pf_elem1_trig_elem2.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8879` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000128, mstatus=0x8000040a00006e82, mtval=0x80201004, mtvec=0x80000138, privilegeMode=0x3, satp=0x8000000000080080, sstatus=0x8000000200006602, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R8.W4 [vse32_sv39_pf_elem1_trig_elem2.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=8769` `disasm` = `02046427`（vse32.v	v8,(s0)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000088 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vle32_pmp_af_elem0_trig_elem1.disasm: 80000088:	02046407          	vle32.v	v8,(s0) |
| R1.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 8542 观察到 mcause=0x3, mepc=0x80000088 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000088 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vle32_pmp_af_elem0_trig_elem1.disasm: 80000088:	02046407          	vle32.v	v8,(s0) |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8542 观察到 mcause=0x3, mepc=0x80000088 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x80000128 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vle32_sv39_pf_elem1_trig_elem2.disasm: 80000128:	02046407          	vle32.v	v8,(s0) |
| R3.C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 8923 观察到 mcause=0x3, mepc=0x80000128 |
| R3.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x80000128 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vle32_sv39_pf_elem1_trig_elem2.disasm: 80000128:	02046407          	vle32.v	v8,(s0) |
| R4.C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 8923 观察到 mcause=0x3, mepc=0x80000128 |
| R4.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R5.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R5.C2 target_pc_resolved | `pass` | 目标 PC 0x80000088 来源：cli:--target-pc |
| R5.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vse32_pmp_af_elem0_trig_elem1.disasm: 80000088:	02046427          	vse32.v	v8,(s0) |
| R5.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R5.C5 trap_mepc_matches_target | `pass` | 在 cycle 8542 观察到 mcause=0x3, mepc=0x80000088 |
| R5.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R5.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R6.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R6.C2 target_pc_resolved | `pass` | 目标 PC 0x80000088 来源：cli:--target-pc |
| R6.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vse32_pmp_af_elem0_trig_elem1.disasm: 80000088:	02046427          	vse32.v	v8,(s0) |
| R6.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R6.C5 trap_mepc_matches_target | `pass` | 在 cycle 8542 观察到 mcause=0x3, mepc=0x80000088 |
| R6.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R6.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R7.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R7.C2 target_pc_resolved | `pass` | 目标 PC 0x80000128 来源：cli:--target-pc |
| R7.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vse32_sv39_pf_elem1_trig_elem2.disasm: 80000128:	02046427          	vse32.v	v8,(s0) |
| R7.C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| R7.C5 trap_mepc_matches_target | `pass` | 在 cycle 8879 观察到 mcause=0x3, mepc=0x80000128 |
| R7.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R7.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R8.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R8.C2 target_pc_resolved | `pass` | 目标 PC 0x80000128 来源：cli:--target-pc |
| R8.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vse32_sv39_pf_elem1_trig_elem2.disasm: 80000128:	02046427          	vse32.v	v8,(s0) |
| R8.C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| R8.C5 trap_mepc_matches_target | `pass` | 在 cycle 8879 观察到 mcause=0x3, mepc=0x80000128 |
| R8.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x3, mtval=0x80201004 |
| R8.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- vle32_pmp_af_elem0_trig_elem1.bin-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vle32_pmp_af_elem0_trig_elem1.bin-nodiff R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vle32_sv39_pf_elem1_trig_elem2.bin-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vle32_sv39_pf_elem1_trig_elem2.bin-nodiff R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vse32_pmp_af_elem0_trig_elem1.bin-nemu R5.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vse32_pmp_af_elem0_trig_elem1.bin-nodiff R6.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vse32_sv39_pf_elem1_trig_elem2.bin-nemu R7.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- vse32_sv39_pf_elem1_trig_elem2.bin-nodiff R8.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 人工深度波形核对

使用 wavekit 0.8.3 在 `TOP.clock` 上升沿读取完整波形中的 `StoreUnit`/`LoadUnit`、`MergeBuffer`、`TrapHandle`、`vstart` 与 `endpoint.csr` 信号，对四个 `-nemu` run 的目标 beat 逐周期核对如下（完整结构化记录见 `report/wave_analysis.json:manual_analysis`）：

- `vse32_pmp_af_elem0_trig_elem1.bin-nemu`（`run/wave_full/vse32_pmp_af_elem0_trig_elem1.bin-nemu.vcd`，`inner_StoreUnit_1`）：cycle 8524 S1 的 beat `vaddr=0x80201000`、`mask=0xffff`，trigger 地址 `0x80201004`、`triggerMask=0x10`、`triggerAction=0`、`triggerFireVec_0=1`；cycle 8525 S2 已给出 `vecVaddrOffset=0x4`、`vecTriggerMask=0x10`；cycle 8527 输出同时含 `exceptionVec_3=1` 与 `exceptionVec_7=1`、`vstart=0x1`、`io_pmp_st=1`；cycle 8540 `trapHandleMod.io_in_trapInfo_bits_trapVec=0x88`、`highestPrioEXVec_3=1`、`causeNO=0x3`，cycle 8542 CSR 为 `mcause=0x3`、`mtval=0x80201004`、`mepc=0x80000088`。
- `vle32_pmp_af_elem0_trig_elem1.bin-nemu`（`run/wave_full/vle32_pmp_af_elem0_trig_elem1.bin-nemu.vcd`，`inner_LoadUnit_1`）：cycle 8524 S1 命中同一 trigger，cycle 8525 S2 为 `vecVaddrOffset=0x4`、`vecTriggerMask=0x10`；cycle 8526 输出 `exceptionVec_3=1` 与 `exceptionVec_5=1`、`vstart=0x1`、`io_pmp_ld=1`；cycle 8527 `inner_vlMergeBuffer.excpMask_1=0x10` 并送往 LSQ；cycle 8540 `trapVec=0x28`、`highestPrioEXVec_3=1`，cycle 8542 CSR `mcause=0x3`、`mtval=0x80201004`。
- `vse32_sv39_pf_elem1_trig_elem2.bin-nemu`（`run/wave_full/vse32_sv39_pf_elem1_trig_elem2.bin-nemu.vcd`，`inner_StoreUnit_1`）：cycle 8846 S1 的 Beat 1 `vaddr=0x80201000`、`mask=0xfff`、`vecBaseVaddr=0x80200ffc`，`s1_exception_new_vec_15=1` 且 trigger 命中 `0x80201004`；cycle 8847 S2 `vecVaddrOffset=0x8`、`vecTriggerMask=0x10`、`s2_in_uop_exceptionVec_15=1`；cycle 8849 输出 `exceptionVec_3=1` 与 `exceptionVec_15=1`、`vstart=0x2`；cycle 8877 `trapVec=0x8008`、`highestPrioEXVec_3=1`、`causeNO=0x3`，cycle 8879 CSR `mcause=0x3`、`mtval=0x80201004`。
- `vle32_sv39_pf_elem1_trig_elem2.bin-nemu`（`run/wave_full/vle32_sv39_pf_elem1_trig_elem2.bin-nemu.vcd`，`inner_LoadUnit_1`）：cycle 8781 TLB 响应 `io_tlb_resp_bits_miss=1`、`excp_0_pf_ld=0`；cycle 8782 S1 trigger 命中 `0x80201004`；cycle 8783 S2 `vecVaddrOffset=0x8`、`vecTriggerMask=0x10`、`tlbMiss=1`；cycle 8784 输出 `exceptionVec_3=1`、`vstart=0x2`，未置 `exceptionVec_5/13`；cycle 8921 `trapVec=0x8`（仅 breakpoint）、`highestPrioEXVec_3=1`，cycle 8923 CSR `mcause=0x3`、`mtval=0x80201004`。

人工核对与自动检查结论一致：RTL 在同一 16 字节 beat 内同时保留更早元素的访问/页故障与后一元素的 breakpoint，但 `vecVaddrOffset`/`vecTriggerMask`/`vstart` 按 trigger 元素生成，`TrapHandle` 再按编号 3 优先于 5/7/13/15 选出 breakpoint。load 的 `v8_low` 破坏以 difftest 差异为证据，`endpoint.vrf` 波形值未反映该改写，不作为 vd 破坏的波形证明。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
