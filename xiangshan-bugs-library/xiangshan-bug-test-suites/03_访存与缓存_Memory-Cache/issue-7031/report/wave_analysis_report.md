# #7031 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000238`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_ld.bin-nodiff_window.vcd`（cycles `6688..7072`）
- 关键窗口波形：`run/wave/repro_st.bin-nodiff_window.vcd`（cycles `6735..7109`）
- 关键窗口波形：`run/wave/control.bin-nodiff_window.vcd`（cycles `6767..7214`）
- 关键窗口波形：`run/wave/repro_ld.bin-nemu_window.vcd`（cycles `6688..6989`）
- 关键窗口波形：`run/wave/repro_st.bin-nemu_window.vcd`（cycles `6688..6850`）
- 关键窗口波形：`run/wave/control.bin-nemu_window.vcd`（cycles `6767..7214`）
- 完整波形：`run/wave_full/repro_ld.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/repro_st.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/repro_ld.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/repro_st.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`sd	t4,0(s3)`

## 覆盖范围

- 程序：repro_ld.bin, repro_st.bin, control.bin
- 时间窗口：cycles `6688..7072`，time `13376..14144`
- 时间窗口：cycles `6735..7109`，time `13470..14218`
- 时间窗口：cycles `6767..7214`，time `13534..14428`
- 时间窗口：cycles `6688..6989`，time `13376..13978`
- 时间窗口：cycles `6688..6850`，time `13376..13700`
- 时间窗口：cycles `6767..7214`，time `13534..14428`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 6 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [repro_ld.bin-nodiff] 目标 PC 0x80000238 在波形中被观察到

- `cycle=6838` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6839` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6840` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6841` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6842` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6843` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6844` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6845` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）

### R1.W2 [repro_ld.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6870` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x7, mepc=0x80000238, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=6930` `csr.mepc` = `hstatus=0x200000000, mcause=0x7, mepc=0x8000023c, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R1.W4 [repro_ld.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=6838` `disasm` = `01d9b023`（sd	t4,0(s3)）

### R2.W1 [repro_st.bin-nodiff] 目标 PC 0x8000024c 在波形中被观察到

- `cycle=6885` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6886` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6887` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6888` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6889` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6890` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6891` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6892` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）
- `cycle=6893` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000024c`（stage=rob_commit match=exact）

### R2.W2 [repro_st.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6915` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x5, mepc=0x8000024c, mstatus=0x40a00000800, mtval=0x8060d000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=6993` `csr.mepc` = `hstatus=0x200000000, mcause=0x5, mepc=0x80000250, mstatus=0x40a00000800, mtval=0x8060d000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R2.W4 [repro_st.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=6885` `disasm` = `000a3683`（ld	a3,0(s4)）

### R3.W1 [control.bin-nodiff] 目标 PC 0x80000248 在波形中被观察到

- `cycle=7023` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7024` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7025` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7026` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7027` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7028` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7029` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7030` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7031` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）

### R3.W2 [control.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6917` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x7, mepc=0x8000023c, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=6975` `csr.mepc` = `hstatus=0x200000000, mcause=0x7, mepc=0x80000240, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=7053` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x5, mepc=0x80000248, mstatus=0x40a00000800, mtval=0x8060d000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=7131` `csr.mepc` = `hstatus=0x200000000, mcause=0x5, mepc=0x8000024c, mstatus=0x40a00000800, mtval=0x8060d000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R3.W4 [control.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=7023` `disasm` = `000a3683`（ld	a3,0(s4)）

### R4.W1 [repro_ld.bin-nemu] 目标 PC 0x80000238 在波形中被观察到

- `cycle=6838` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6839` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6840` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6841` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6842` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6843` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6844` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）
- `cycle=6845` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000238`（stage=rob_commit match=exact）

### R4.W2 [repro_ld.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6870` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x7, mepc=0x80000238, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=6930` `csr.mepc` = `hstatus=0x200000000, mcause=0x7, mepc=0x8000023c, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R4.W4 [repro_ld.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=6838` `disasm` = `01d9b023`（sd	t4,0(s3)）

### R5.W1 [repro_st.bin-nemu] 目标 PC 0x80000240 在波形中被观察到

- `cycle=6838` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6839` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6840` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6841` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6842` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6843` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6844` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6845` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6846` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6847` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6848` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）
- `cycle=6849` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000240`（stage=rob_commit match=exact）

### R5.W4 [repro_st.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=6838` `disasm` = `01d9b023`（sd	t4,0(s3)）

### R6.W1 [control.bin-nemu] 目标 PC 0x80000248 在波形中被观察到

- `cycle=7023` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7024` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7025` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7026` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7027` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7028` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7029` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7030` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）
- `cycle=7031` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000248`（stage=rob_commit match=exact）

### R6.W2 [control.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6917` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x7, mepc=0x8000023c, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=6975` `csr.mepc` = `hstatus=0x200000000, mcause=0x7, mepc=0x80000240, mstatus=0x40a00000800, mtval=0x80605000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=7053` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x5, mepc=0x80000248, mstatus=0x40a00000800, mtval=0x8060d000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=7131` `csr.mepc` = `hstatus=0x200000000, mcause=0x5, mepc=0x8000024c, mstatus=0x40a00000800, mtval=0x8060d000, mtvec=0x80000300, privilegeMode=0x3, satp=0x8000000000080010, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### R6.W4 [control.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=7023` `disasm` = `000a3683`（ld	a3,0(s4)）

### M1 人工复核 repro_ld.bin-nemu 的 trap 与 mret CSR 时间线，确认 difftest 报告的 wrong 状态均出现在波形中

- `cycle=6870` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `mstatus=0x40a00000800 mepc=0x80000238 mcause=0x7 mtval=0x80605000 privilegeMode=0x3`（tgt_st trap 入口（绝对 cycle））
- `cycle=6930` `csr.mepc` = `mepc=0x8000023c`（trap handler 将 mepc += 4）
- `cycle=6938` `csr.mstatus,privilegeMode` = `mstatus=0x0a00000080 privilegeMode=0x1`（mret 返回 S-mode，与 difftest wrong mstatus 一致）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000238 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_ld.disasm: 80000238:	01d9b023          	sd	t4,0(s3) |
| R1.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 6870 观察到 mcause=0x7, mepc=0x80000238 |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x8000024c 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_st.disasm: 8000024c:	000a3683          	ld	a3,0(s4) |
| R2.C4 target_pc_in_waveform | `pass` | 在 9 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 6915 观察到 mcause=0x5, mepc=0x8000024c |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x80000248 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control.disasm: 80000248:	000a3683          	ld	a3,0(s4) |
| R3.C4 target_pc_in_waveform | `pass` | 在 9 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 7053 观察到 mcause=0x5, mepc=0x80000248 |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x80000238 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_ld.disasm: 80000238:	01d9b023          	sd	t4,0(s3) |
| R4.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 6870 观察到 mcause=0x7, mepc=0x80000238 |
| R4.C6 reported_actual_matches_waveform | `pass` | 人工复核完整窗口波形确认 diff 的 wrong 值均与 DUT 波形一致：trap 入口 cycle=6870 mstatus=0x40a00000800、mepc=0x80000238、mcause=0x7、mtval=0x80605000；handler 更新 mepc cycle=6930 mepc=0x8000023c；mret 返回 S-mode cycle=6938 mstatus=0x0a00000080、privilegeMode=0x1。自动检查仅比较 trap_snapshots，故未看到 mret 后的 mstatus=0xa00000080；该值是 DUT 在 tgt_st trap 处理返回 S-mode 后的状态，而 REF 的 right=0x40a00000800 是其在 tgt_ld 再次 trap 入口的状态，二者对应不同架构时刻，不构成矛盾。 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R5.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R5.C2 target_pc_resolved | `pass` | 目标 PC 0x80000240 来源：cli:--target-pc |
| R5.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_st.disasm: 80000240:	01d9b023          	sd	t4,0(s3) |
| R5.C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| R5.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R5.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R5.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R6.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R6.C2 target_pc_resolved | `pass` | 目标 PC 0x80000248 来源：cli:--target-pc |
| R6.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control.disasm: 80000248:	000a3683          	ld	a3,0(s4) |
| R6.C4 target_pc_in_waveform | `pass` | 在 9 个波形事件中观察到目标 PC |
| R6.C5 trap_mepc_matches_target | `pass` | 在 cycle 7053 观察到 mcause=0x5, mepc=0x80000248 |
| R6.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R6.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- repro_ld.bin-nodiff R1.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- repro_ld.bin-nodiff R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- repro_st.bin-nodiff R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- repro_st.bin-nodiff R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control.bin-nodiff R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control.bin-nodiff R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- repro_ld.bin-nemu R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- repro_st.bin-nemu R5.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- repro_st.bin-nemu R5.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- repro_st.bin-nemu R5.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control.bin-nemu R6.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control.bin-nemu R6.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工复核（wavekit 窗口波形 run/wave/repro_ld.bin-nemu_window.vcd，窗口 cycles 6688..6989）：R4.C6 自动检查只比较 trap_snapshots，未包含 mret 后的 CSR 快照；实际波形在 cycle 6870（trap 入口）为 mstatus=0x40a00000800/mepc=0x80000238/mcause=0x7/mtval=0x80605000，cycle 6930 mepc=0x8000023c，cycle 6938（mret 返回 S-mode）mstatus=0x0a00000080、privilegeMode=0x1。difftest 报错的 wrong mstatus=0xa00000080 与波形 cycle 6938 一致，right=0x40a00000800 是 REF 在 tgt_ld 再次 trap 入口的状态。
