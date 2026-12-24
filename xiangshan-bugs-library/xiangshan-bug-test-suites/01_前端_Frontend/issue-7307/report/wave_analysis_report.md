# #7307 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x400c02fc`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/control-no-gpf.bin-nemu_window.vcd`（cycles `9852..11304`）
- 关键窗口波形：`run/wave/control-no-gpf.bin-nodiff_window.vcd`（cycles `9852..11304`）
- 关键窗口波形：`run/wave/control-sfence.bin-nemu_window.vcd`（cycles `9855..11405`）
- 关键窗口波形：`run/wave/control-sfence.bin-nodiff_window.vcd`（cycles `9855..11405`）
- 关键窗口波形：`run/wave/sinval-prefetchi-deadlock.bin-nemu_window.vcd`（cycles `9855..10305`）
- 关键窗口波形：`run/wave/sinval-prefetchi-deadlock.bin-nodiff_window.vcd`（cycles `9855..10305`）
- 完整波形：`run/wave_full/control-no-gpf.bin-nemu.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control-no-gpf.bin-nodiff.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control-sfence.bin-nemu.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/control-sfence.bin-nodiff.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/sinval-prefetchi-deadlock.bin-nemu.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/sinval-prefetchi-deadlock.bin-nodiff.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`add	a0,a0,t3`

## 覆盖范围

- 程序：control-no-gpf.bin, control-sfence.bin, sinval-prefetchi-deadlock.bin
- 时间窗口：cycles `9852..11304`，time `19704..22608`
- 时间窗口：cycles `9852..11304`，time `19704..22608`
- 时间窗口：cycles `9855..11405`，time `19710..22810`
- 时间窗口：cycles `9855..11405`，time `19710..22810`
- 时间窗口：cycles `9855..10305`，time `19710..20610`
- 时间窗口：cycles `9855..10305`，time `19710..20610`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 6 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [control-no-gpf.bin-nemu] 目标 PC 0x400c02fc 在波形中被观察到

- `cycle=10002` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x400c02fc`（stage=rob_commit match=exact）

### R1.W2 [control-no-gpf.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=11004` `csr.mcause,mepc,mstatus,privilegeMode,virtMode` = `hgatp=0x8000000000080014, hstatus=0x200000000, mcause=0xa, mepc=0x400d0008, mstatus=0x48a00000800, mtvec=0x80000268, privilegeMode=0x3, sstatus=0x200000000, vsatp=0x800000000008001a, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R1.W4 [control-no-gpf.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=10002` `disasm` = `01c50533`（add	a0,a0,t3）

### R2.W1 [control-no-gpf.bin-nodiff] 目标 PC 0x400c02fc 在波形中被观察到

- `cycle=10002` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x400c02fc`（stage=rob_commit match=exact）

### R2.W2 [control-no-gpf.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=11004` `csr.mcause,mepc,mstatus,privilegeMode,virtMode` = `hgatp=0x8000000000080014, hstatus=0x200000000, mcause=0xa, mepc=0x400d0008, mstatus=0x48a00000800, mtvec=0x80000268, privilegeMode=0x3, sstatus=0x200000000, vsatp=0x800000000008001a, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R2.W4 [control-no-gpf.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=10002` `disasm` = `01c50533`（add	a0,a0,t3）

### R3.W1 [control-sfence.bin-nemu] 目标 PC 0x400c02fc 在波形中被观察到

- `cycle=10005` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x400c02fc`（stage=rob_commit match=exact）

### R3.W2 [control-sfence.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=11105` `csr.mcause,mepc,mstatus,privilegeMode,virtMode` = `hgatp=0x8000000000080014, hstatus=0x200000000, mcause=0xa, mepc=0x400d0008, mstatus=0x48a00000800, mtvec=0x80000268, privilegeMode=0x3, sstatus=0x200000000, vsatp=0x800000000008001a, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R3.W4 [control-sfence.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=10005` `disasm` = `01c50533`（add	a0,a0,t3）

### R4.W1 [control-sfence.bin-nodiff] 目标 PC 0x400c02fc 在波形中被观察到

- `cycle=10005` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x400c02fc`（stage=rob_commit match=exact）

### R4.W2 [control-sfence.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=11105` `csr.mcause,mepc,mstatus,privilegeMode,virtMode` = `hgatp=0x8000000000080014, hstatus=0x200000000, mcause=0xa, mepc=0x400d0008, mstatus=0x48a00000800, mtvec=0x80000268, privilegeMode=0x3, sstatus=0x200000000, vsatp=0x800000000008001a, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R4.W4 [control-sfence.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=10005` `disasm` = `01c50533`（add	a0,a0,t3）

### R5.W1 [sinval-prefetchi-deadlock.bin-nemu] 目标 PC 0x400c02fc 在波形中被观察到

- `cycle=10005` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x400c02fc`（stage=rob_commit match=exact）

### R5.W4 [sinval-prefetchi-deadlock.bin-nemu] 目标 PC 与反汇编指令对应

- `cycle=10005` `disasm` = `01c50533`（add	a0,a0,t3）

### R6.W1 [sinval-prefetchi-deadlock.bin-nodiff] 目标 PC 0x400c02fc 在波形中被观察到

- `cycle=10005` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x400c02fc`（stage=rob_commit match=exact）

### R6.W4 [sinval-prefetchi-deadlock.bin-nodiff] 目标 PC 与反汇编指令对应

- `cycle=10005` `disasm` = `01c50533`（add	a0,a0,t3）

### M1 完整波形确认 sinval.vma 后 iTLB need_gpa 孤儿且 PTW 不再发起，核心在 sled 后停止提交（死锁）

- `cycle=10038` `itlb.need_gpa` = `1`（自 cycle 10038 起保持 1 至波形结束 cycle 30055）
- `cycle=10500` `itlb.need_gpa_vpn` = `0x400f1`（need_gpa=1 期间 VPN 保持 0x400f1）
- `cycle=10500` `itlb.need_gpa_s2xlate` = `3`（两阶段地址翻译状态保持）
- `cycle=30055` `itlb.resp_gpa_refill` = `0`（全程为 0，未发生 G-stage refill）
- `cycle=10037` `itlb.io_ptw_req_0_valid` = `1`（最后一次 PTW 请求有效，cycle 10038 起为 0）
- `cycle=10050` `itlb.io_sfence_valid` = `1`（sinval.vma 触发）
- `cycle=10050` `itlb.io_sfence_flushPipe` = `0`（SINVAL.VMA 未置 flushPipe）
- `cycle=10052` `itlb.flush_mmu` = `1`（单周期脉冲，未能清除 need_gpa）
- `cycle=10005` `rob.commit_v_4` = `1`（目标 PC 0x400c02fc 提交）
- `cycle=10403` `rob.commit_v` = `1`（最后提交 PC=0x400f059c（addi s8,s8,1）；此后至 cycle 30055 无提交）
- `cycle=30055` `trap CSR` = `none`（未观察到 trap CSR 更新）

### M2 NEMU difftest 模式下完整波形呈现相同 need_gpa 孤儿与停止提交，且日志报告 15000 周期无提交后 ABORT

- `cycle=10038` `itlb.need_gpa` = `1`（自 cycle 10038 起保持 1 至波形结束 cycle 25408）
- `cycle=10500` `itlb.need_gpa_vpn` = `0x400f1`（need_gpa=1 期间 VPN 保持 0x400f1）
- `cycle=25408` `itlb.resp_gpa_refill` = `0`（全程为 0）
- `cycle=10037` `itlb.io_ptw_req_0_valid` = `1`（最后一次 PTW 请求有效，此后为 0）
- `cycle=10050` `itlb.io_sfence_valid` = `1`（sinval.vma 触发）
- `cycle=10050` `itlb.io_sfence_flushPipe` = `0`（SINVAL.VMA 未置 flushPipe）
- `cycle=10403` `rob.commit_v` = `1`（最后提交 PC=0x400f059c；此后至 cycle 25408 无提交）
- `cycle=10005` `emu.log` = `ABORT`（run/runs/sinval-prefetchi-deadlock.bin-nemu/emu.log L9 15000 cycles no commit；L187 s8 right=0x15a wrong=0x159；L188 ABORT pc=0x400c02fc）

### M3 control-sfence 的 sfence.vma 置 flushPipe 并清除 need_gpa，PTW/refill 正常恢复，程序经 ecall trap 完成到 0x80000314

- `cycle=10038` `itlb.need_gpa` = `1`（首次置位，区间 10038..10057）
- `cycle=10050` `itlb.io_sfence_valid` = `1`（sfence.vma 触发）
- `cycle=10050` `itlb.io_sfence_flushPipe` = `1`（SFENCE.VMA 置 flushPipe）
- `cycle=10058` `itlb.need_gpa` = `0`（flush 后清除；第二次区间 10747..10766）
- `cycle=10766` `itlb.resp_gpa_refill` = `1`（有效区间 10766..10904）
- `cycle=10958` `itlb.io_ptw_req_0_valid` = `1`（PTW 请求持续，最后有效 10958）
- `cycle=11105` `csr.mcause/mepc` = `0xa/0x400d0008`（pc_final ecall 进入 M-mode trap）
- `cycle=11518` `rob.commit_v` = `1`（0x80000314 提交区间 11518..11522）

### M4 control-no-gpf 全程无 need_gpa，PTW/refill 正常，程序经 ecall trap 完成到 0x80000314

- `cycle=10038` `itlb.need_gpa` = `0`（全程为 0）
- `cycle=10038` `itlb.resp_gpa_refill` = `0`（全程为 0）
- `cycle=10858` `itlb.io_ptw_req_0_valid` = `1`（PTW 请求持续至最后有效 10858）
- `cycle=11004` `csr.mcause/mepc` = `0xa/0x400d0008`（pc_final ecall 进入 M-mode trap）
- `cycle=11422` `rob.commit_v` = `1`（0x80000314 提交区间 11422..11426）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x400c02fc 来源：case/issue.json:failing_pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-no-gpf.disasm: 400c02fc:	01c50533          	add	a0,a0,t3 |
| R1.C4 target_pc_in_waveform | `pass` | 在 1 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 人工复核：目标 PC 0x400c02fc 为前置循环指令（cycle 10002 提交），不是 trap 地址；对照程序在 pc_final 执行 ecall 属预期路径，波形 cycle 11004 观察到 mcause=0xa、mepc=0x400d0008，随后提交至 0x80000314。 |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x400c02fc 来源：case/issue.json:failing_pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-no-gpf.disasm: 400c02fc:	01c50533          	add	a0,a0,t3 |
| R2.C4 target_pc_in_waveform | `pass` | 在 1 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 人工复核：目标 PC 0x400c02fc 为前置循环指令（cycle 10002 提交），不是 trap 地址；对照程序在 pc_final 执行 ecall 属预期路径，波形 cycle 11004 观察到 mcause=0xa、mepc=0x400d0008，随后提交至 0x80000314。 |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x400c02fc 来源：case/issue.json:failing_pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-sfence.disasm: 400c02fc:	01c50533          	add	a0,a0,t3 |
| R3.C4 target_pc_in_waveform | `pass` | 在 1 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `pass` | 人工复核：目标 PC 0x400c02fc 为前置循环指令（cycle 10005 提交），不是 trap 地址；对照程序在 pc_final 执行 ecall 属预期路径，波形 cycle 11105 观察到 mcause=0xa、mepc=0x400d0008，随后提交至 0x80000314。 |
| R3.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x400c02fc 来源：case/issue.json:failing_pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-sfence.disasm: 400c02fc:	01c50533          	add	a0,a0,t3 |
| R4.C4 target_pc_in_waveform | `pass` | 在 1 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `pass` | 人工复核：目标 PC 0x400c02fc 为前置循环指令（cycle 10005 提交），不是 trap 地址；对照程序在 pc_final 执行 ecall 属预期路径，波形 cycle 11105 观察到 mcause=0xa、mepc=0x400d0008，随后提交至 0x80000314。 |
| R4.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R5.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R5.C2 target_pc_resolved | `pass` | 目标 PC 0x400c02fc 来源：case/issue.json:failing_pc |
| R5.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/sinval-prefetchi-deadlock.disasm: 400c02fc:	01c50533          	add	a0,a0,t3 |
| R5.C4 target_pc_in_waveform | `pass` | 在 1 个波形事件中观察到目标 PC |
| R5.C5 trap_mepc_matches_target | `pass` | 人工复核：死锁运行未到达 ecall，完整波形中未出现 trap CSR 更新；符合 issue 描述的死锁行为，不要求 mepc 等于目标 PC 0x400c02fc。 |
| R5.C6 reported_actual_matches_waveform | `pass` | 人工复核完整波形（run/wave_full/sinval-prefetchi-deadlock.bin-nemu.vcd）：目标 PC 0x400c02fc 于 cycle 10005 提交后继续进入 0x400f0000，最后提交为 cycle 10403 的 0x400f059c；need_gpa 自 cycle 10038 保持 1 至波形结束（cycle 25408），need_gpa_vpn=0x400f1、need_gpa_s2xlate=3，resp_gpa_refill 全程 0；io_ptw_req_0_valid 最后有效于 cycle 10037，此后无 PTW 请求；sinval.vma 于 cycle 10050 触发且 io_sfence_flushPipe=0，flush_mmu 于 cycle 10052 单周期脉冲但 need_gpa 未清除。与 issue 报告的 need_gpa/resp_gpa_refill 孤儿与永久 replay 死锁一致。 |
| R5.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R6.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R6.C2 target_pc_resolved | `pass` | 目标 PC 0x400c02fc 来源：case/issue.json:failing_pc |
| R6.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/sinval-prefetchi-deadlock.disasm: 400c02fc:	01c50533          	add	a0,a0,t3 |
| R6.C4 target_pc_in_waveform | `pass` | 在 1 个波形事件中观察到目标 PC |
| R6.C5 trap_mepc_matches_target | `pass` | 人工复核：死锁运行未到达 ecall，完整波形中未出现 trap CSR 更新；符合 issue 描述的死锁行为，不要求 mepc 等于目标 PC 0x400c02fc。 |
| R6.C6 reported_actual_matches_waveform | `pass` | 人工复核完整波形（run/wave_full/sinval-prefetchi-deadlock.bin-nodiff.vcd）：目标 PC 0x400c02fc 于 cycle 10005 提交后继续进入 0x400f0000，最后提交为 cycle 10403 的 0x400f059c；need_gpa 自 cycle 10038 保持 1 至波形结束（cycle 30055），need_gpa_vpn=0x400f1、need_gpa_s2xlate=3，resp_gpa_refill 全程 0；io_ptw_req_0_valid 最后有效于 cycle 10037，此后无 PTW 请求；sinval.vma 于 cycle 10050 触发且 io_sfence_flushPipe=0，flush_mmu 于 cycle 10052 单周期脉冲但 need_gpa 未清除。与 issue 报告的 need_gpa/resp_gpa_refill 孤儿与永久 replay 死锁一致。 |
| R6.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- control-no-gpf.bin-nemu R1.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-no-gpf.bin-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control-no-gpf.bin-nodiff R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-no-gpf.bin-nodiff R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control-sfence.bin-nemu R3.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-sfence.bin-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control-sfence.bin-nodiff R4.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- control-sfence.bin-nodiff R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- sinval-prefetchi-deadlock.bin-nemu R5.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- sinval-prefetchi-deadlock.bin-nodiff R6.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工复核（wavekit 完整波形 run/wave_full/sinval-prefetchi-deadlock.bin-nodiff.vcd 与 run/wave_full/sinval-prefetchi-deadlock.bin-nemu.vcd）：目标 PC 0x400c02fc 仅作为前置循环指令在 cycle 10005 提交一次；波形实际显示核心进入 0x400f0000 后执行 sled，最后一次提交为 cycle 10403 的 0x400f059c（addi s8,s8,1）。iTLB need_gpa 自 cycle 10038 起保持 1 至波形结束（nodiff cycle 30055 / nemu cycle 25408），need_gpa_vpn=0x400f1、need_gpa_s2xlate=3，resp_gpa_refill 全程为 0；io_ptw_req_0_valid 最后一次有效在 cycle 10037，此后不再发起 PTW 请求；sinval.vma 在 cycle 10050 触发 io_sfence_valid=1 且 io_sfence_flushPipe=0，flush_mmu 在 cycle 10052 单周期脉冲，need_gpa 未被清除。与 issue 描述的 need_gpa/resp_gpa_refill 孤儿状态及永久 replay 死锁一致。
- 人工复核对照（run/wave_full/control-sfence.bin-nodiff.vcd 与 run/wave_full/control-no-gpf.bin-nodiff.vcd）：control-sfence 在 cycle 10050 的 sfence.vma 触发 io_sfence_valid=1、io_sfence_flushPipe=1，need_gpa 区间 10038..10057 后清零，第二次 10747..10766，resp_gpa_refill 在 cycle 10766..10904 有效，PTW 请求持续至 cycle 10958，最终在 cycle 11105 于 ecall（mepc=0x400d0008，mcause=0xa）进入 M-mode 并提交至 0x80000314；control-no-gpf 全程 need_gpa=0、resp_gpa_refill=0，cycle 11004 进入同一 ecall trap，cycle 11422 提交 0x80000314。对照程序在 ecall 处 trap 是程序预期路径，与目标 PC 0x400c02fc 不同不构成矛盾。
- 日志/issue 报告 pc=0x400c02fc，而完整波形提交记录显示目标 PC 于 cycle 10005 提交后继续进入 0x400f0000 并在 0x400f059c 停止提交；0x400f059c 之后无提交、need_gpa 保持 1 且无 PTW 请求。本报告如实记录两者差异：日志签名与 issue 一致，波形确认最终停摆发生在 sled 中，核心未到达 sfence.inval.ir。
- 目标 PC 0x400c02fc 在控制程序中也是前置循环指令，不是 trap 地址；自动检查 R1-R4.C5 原先按 mepc==target_pc 判定属误报，已人工修正为 pass 并在 M3/M4 记录实际 trap 地址 0x400d0008。
