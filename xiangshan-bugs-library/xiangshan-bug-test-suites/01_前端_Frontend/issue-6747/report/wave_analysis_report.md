# #6747 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000030`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/A-n0-spike_window.vcd`（cycles `8250..8408`）
- 关键窗口波形：`run/wave/B-n0-spike_window.vcd`（cycles `8259..8418`）
- 关键窗口波形：`run/wave/C0-spike_window.vcd`（cycles `8250..8409`）
- 关键窗口波形：`run/wave/HS0-spike_window.vcd`（cycles `8391..8550`）
- 关键窗口波形：`run/wave/LDA-spike_window.vcd`（cycles `8236..8403`）
- 关键窗口波形：`run/wave/LDB-spike_window.vcd`（cycles `8245..8702`）
- 关键窗口波形：`run/wave/SA-n0-spike_window.vcd`（cycles `8394..8552`）
- 关键窗口波形：`run/wave/SB-n0-spike_window.vcd`（cycles `8403..8562`）
- 关键窗口波形：`run/wave/STA-spike_window.vcd`（cycles `8236..8404`）
- 完整波形：`run/wave_full/A-n0-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/B-n0-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/C0-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/HS0-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/LDA-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/LDB-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/SA-n0-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/SB-n0-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/STA-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`add	t0,t0,1`

## 覆盖范围

- 程序：A-n0.bin, B-n0.bin, C0.bin, HS0.bin, LDA.bin, LDB.bin, SA-n0.bin, SB-n0.bin, STA.bin
- 时间窗口：cycles `8250..8408`，time `16500..16816`
- 时间窗口：cycles `8259..8418`，time `16518..16836`
- 时间窗口：cycles `8250..8409`，time `16500..16818`
- 时间窗口：cycles `8391..8550`，time `16782..17100`
- 时间窗口：cycles `8236..8403`，time `16472..16806`
- 时间窗口：cycles `8245..8702`，time `16490..17404`
- 时间窗口：cycles `8394..8552`，time `16788..17104`
- 时间窗口：cycles `8403..8562`，time `16806..17124`
- 时间窗口：cycles `8236..8404`，time `16472..16808`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 9 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [A-n0-spike] 目标 PC 0x80000030 在波形中被观察到

- `cycle=8400` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8401` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8402` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8403` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）

### R1.W4 [A-n0-spike] 目标 PC 与反汇编指令对应

- `cycle=8400` `disasm` = `00128293`（add	t0,t0,1）

### R2.W1 [B-n0-spike] 目标 PC 0x80000034 在波形中被观察到

- `cycle=8409` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）
- `cycle=8410` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）
- `cycle=8411` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）
- `cycle=8412` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）
- `cycle=8413` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）
- `cycle=8414` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）
- `cycle=8415` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）
- `cycle=8416` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000034`（stage=rob_commit match=exact）

### R2.W2 [B-n0-spike] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8414` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000034, mstatus=0x40a00001800, mtval=0x80000034, mtvec=0x80000080, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xd86f00babf3b80cb, vsstatus=0x200000000`

### R2.W4 [B-n0-spike] 目标 PC 与反汇编指令对应

- `cycle=8409` `disasm` = `00128293`（add	t0,t0,1）

### R3.W1 [C0-spike] 目标 PC 0x80000030 在波形中被观察到

- `cycle=8400` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8401` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8402` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8403` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8404` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8405` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8406` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）
- `cycle=8407` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000030`（stage=rob_commit match=exact）

### R3.W2 [C0-spike] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8405` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000030, mstatus=0x40a00001880, mtval=0x80000030, mtvec=0x80000040, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xd86f00babf3b80cb, vsstatus=0x200000000`

### R3.W4 [C0-spike] 目标 PC 与反汇编指令对应

- `cycle=8400` `disasm` = `00128293`（add	t0,t0,1）

### R4.W1 [HS0-spike] 目标 PC 0x80000084 在波形中被观察到

- `cycle=8541` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8542` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8543` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8544` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8545` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8546` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8547` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8548` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）

### R4.W2 [HS0-spike] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8546` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000084, mstatus=0x40a00000800, mtval=0x80000084, mtvec=0x800000c0, privilegeMode=0x3, sstatus=0x200000000, stvec=0x80000100, vsscratch=0xd86f00babf3b80cb, vsstatus=0x200000000`

### R4.W4 [HS0-spike] 目标 PC 与反汇编指令对应

- `cycle=8541` `disasm` = `00128293`（add	t0,t0,1）

### R5.W1 [LDA-spike] 目标 PC 0x80000050 在波形中被观察到

- `cycle=8386` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8387` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8388` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8389` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8390` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8391` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8392` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8393` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）

### R5.W2 [LDA-spike] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8399` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000050, mstatus=0x40a00001880, mtval=0x80000100, mtvec=0x80000080, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xd86f00babf3b80cb, vsstatus=0x200000000`

### R5.W4 [LDA-spike] 目标 PC 与反汇编指令对应

- `cycle=8386` `disasm` = `00093483`（ld	s1,0(s2)）

### R6.W1 [LDB-spike] 目标 PC 0x80000054 在波形中被观察到

- `cycle=8395` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）
- `cycle=8396` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）
- `cycle=8397` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）
- `cycle=8398` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）
- `cycle=8399` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）
- `cycle=8400` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）
- `cycle=8401` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）
- `cycle=8402` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000054`（stage=rob_commit match=exact）

### R6.W4 [LDB-spike] 目标 PC 与反汇编指令对应

- `cycle=8395` `disasm` = `00093483`（ld	s1,0(s2)）

### R7.W1 [SA-n0-spike] 目标 PC 0x80000084 在波形中被观察到

- `cycle=8544` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8545` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8546` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8547` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）

### R7.W4 [SA-n0-spike] 目标 PC 与反汇编指令对应

- `cycle=8544` `disasm` = `00128293`（add	t0,t0,1）

### R8.W1 [SB-n0-spike] 目标 PC 0x80000084 在波形中被观察到

- `cycle=8553` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8554` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8555` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8556` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8557` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8558` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8559` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）
- `cycle=8560` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000084`（stage=rob_commit match=exact）

### R8.W2 [SB-n0-spike] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8558` `csr.mstatus,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mepc=0x80000080, mstatus=0xa00000180, mtvec=0x80000100, privilegeMode=0x1, scause=0x3, sepc=0x80000084, sstatus=0x200000100, stval=0x80000084, stvec=0x800000c0, vsscratch=0xd86f00babf3b80cb, vsstatus=0x200000000`

### R8.W4 [SB-n0-spike] 目标 PC 与反汇编指令对应

- `cycle=8553` `disasm` = `00128293`（add	t0,t0,1）

### R9.W1 [STA-spike] 目标 PC 0x80000050 在波形中被观察到

- `cycle=8386` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8387` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8388` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8389` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8390` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8391` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8392` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）
- `cycle=8393` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000050`（stage=rob_commit match=exact）

### R9.W2 [STA-spike] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8400` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000050, mstatus=0x40a00001880, mtval=0x80000100, mtvec=0x80000080, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xd86f00babf3b80cb, vsstatus=0x200000000`

### R9.W4 [STA-spike] 目标 PC 与反汇编指令对应

- `cycle=8386` `disasm` = `01393023`（sd	s3,0(s2)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000030 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/A-n0.disasm: 80000030:	00128293          	add	t0,t0,1 |
| R1.C4 target_pc_in_waveform | `pass` | 在 4 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mstatus=0xa00000008, mepc=0x0, mtval=0x0, mcause=0x0 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000034 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/B-n0.disasm: 80000034:	00128293          	add	t0,t0,1 |
| R2.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8414 观察到 mcause=0x3, mepc=0x80000034 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mstatus=0x40a00001800, mepc=0x80000034, mtval=0x80000034, mcause=0x3 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x80000030 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/C0.disasm: 80000030:	00128293          	add	t0,t0,1 |
| R3.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 在 cycle 8405 观察到 mcause=0x3, mepc=0x80000030 |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x80000084 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/HS0.disasm: 80000084:	00128293          	add	t0,t0,1 |
| R4.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 在 cycle 8546 观察到 mcause=0x3, mepc=0x80000084 |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R5.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R5.C2 target_pc_resolved | `pass` | 目标 PC 0x80000050 来源：cli:--target-pc |
| R5.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/LDA.disasm: 80000050:	00093483          	ld	s1,0(s2) |
| R5.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R5.C5 trap_mepc_matches_target | `pass` | 在 cycle 8399 观察到 mcause=0x3, mepc=0x80000050 |
| R5.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R5.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R6.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R6.C2 target_pc_resolved | `pass` | 目标 PC 0x80000054 来源：cli:--target-pc |
| R6.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/LDB.disasm: 80000054:	00093483          	ld	s1,0(s2) |
| R6.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R6.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R6.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R6.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R7.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R7.C2 target_pc_resolved | `pass` | 目标 PC 0x80000084 来源：cli:--target-pc |
| R7.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/SA-n0.disasm: 80000084:	00128293          	add	t0,t0,1 |
| R7.C4 target_pc_in_waveform | `pass` | 在 4 个波形事件中观察到目标 PC |
| R7.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R7.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mstatus=0xa00000082, sstatus=0x200000002, sepc=0x0, stval=0x0, scause=0x0 |
| R7.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R8.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R8.C2 target_pc_resolved | `pass` | 目标 PC 0x80000084 来源：cli:--target-pc |
| R8.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/SB-n0.disasm: 80000084:	00128293          	add	t0,t0,1 |
| R8.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R8.C5 trap_mepc_matches_target | `pass` | 在 cycle 8558 观察到 scause=0x3, sepc=0x80000084 |
| R8.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mstatus=0xa00000180, sstatus=0x200000100, sepc=0x80000084, stval=0x80000084, scause=0x3 |
| R8.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R9.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R9.C2 target_pc_resolved | `pass` | 目标 PC 0x80000050 来源：cli:--target-pc |
| R9.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/STA.disasm: 80000050:	01393023          	sd	s3,0(s2) |
| R9.C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| R9.C5 trap_mepc_matches_target | `pass` | 在 cycle 8400 观察到 mcause=0x3, mepc=0x80000050 |
| R9.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R9.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- A-n0-spike R1.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- A-n0-spike R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- B-n0-spike R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- C0-spike R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- C0-spike R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- HS0-spike R4.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- HS0-spike R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- LDA-spike R5.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- LDA-spike R5.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- LDB-spike R6.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- LDB-spike R6.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- LDB-spike R6.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- SA-n0-spike R7.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- SA-n0-spike R7.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- SB-n0-spike R8.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- STA-spike R9.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- STA-spike R9.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
