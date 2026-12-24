# #7025 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000228`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/SQ6976D01-selfcheck_window.vcd`（cycles `4752..5288`）
- 关键窗口波形：`run/wave/SQ6976D01_repro-selfcheck_window.vcd`（cycles `4770..5306`）
- 完整波形：`run/wave_full/SQ6976D01-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/SQ6976D01_repro-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`.insn	4, 0x0bd3e427`

## 覆盖范围

- 程序：SQ6976D01.elf, SQ6976D01_repro.elf
- 时间窗口：cycles `4752..5288`，time `9504..10576`
- 时间窗口：cycles `4770..5306`，time `9540..10612`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [SQ6976D01-selfcheck] 目标 PC 0x80000228 在波形中被观察到

- `cycle=4902` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4903` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4904` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4905` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4906` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4907` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4908` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4909` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4910` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4911` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4912` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4913` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）

### R1.W2 [SQ6976D01-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=4946` `csr.mstatus,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mepc=0x80000200, mstatus=0x8000000a00006780, mtvec=0x80000280, privilegeMode=0x1, scause=0x7, sepc=0x80000228, sstatus=0x8000000200006700, stval=0x80300000, stvec=0x80000240, vsscratch=0xe3958ff4cb3efdf3, vsstatus=0x200000000`
- `cycle=4988` `csr.mcause,mepc,mstatus,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0x80000248, mstatus=0x8000040a00006f00, mtvec=0x80000280, privilegeMode=0x3, scause=0x7, sepc=0x80000228, sstatus=0x8000000200006700, stval=0x80300000, stvec=0x80000240, vsscratch=0xe3958ff4cb3efdf3, vsstatus=0x200000000`

### R1.W4 [SQ6976D01-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=4902` `disasm` = `0bd3e427`（.insn	4, 0x0bd3e427）

### R2.W1 [SQ6976D01_repro-selfcheck] 目标 PC 0x80000228 在波形中被观察到

- `cycle=4920` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4921` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4922` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4923` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4924` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4925` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4926` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4927` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4928` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4929` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4930` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）
- `cycle=4931` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000228`（stage=rob_commit match=exact）

### R2.W2 [SQ6976D01_repro-selfcheck] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=4964` `csr.mstatus,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mepc=0x800001d0, mstatus=0x8000000a00006780, mtvec=0x80000280, privilegeMode=0x1, scause=0x7, sepc=0x80000228, sstatus=0x8000000200006700, stval=0x80300000, stvec=0x80000240, vsscratch=0xe3958ff4cb3efdf3, vsstatus=0x200000000`
- `cycle=5006` `csr.mcause,mepc,mstatus,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0x80000248, mstatus=0x8000040a00006f00, mtvec=0x80000280, privilegeMode=0x3, scause=0x7, sepc=0x80000228, sstatus=0x8000000200006700, stval=0x80300000, stvec=0x80000240, vsscratch=0xe3958ff4cb3efdf3, vsstatus=0x200000000`

### R2.W4 [SQ6976D01_repro-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=4920` `disasm` = `0bd3e427`（.insn	4, 0x0bd3e427）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000228 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/SQ6976D01.disasm: 80000228:	0bd3e427          	.insn	4, 0x0bd3e427 |
| R1.C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 4946, 4988 观察到 scause=0x7, sepc=0x80000228 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：scause=0x7 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000228 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/SQ6976D01_repro.disasm: 80000228:	0bd3e427          	.insn	4, 0x0bd3e427 |
| R2.C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 4964, 5006 观察到 scause=0x7, sepc=0x80000228 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：scause=0x7 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- SQ6976D01-selfcheck R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- SQ6976D01_repro-selfcheck R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。

## 人工深度追踪（完整波形补查）

自动脚本的 C1-C6 核对定位了目标 PC 与 trap CSR。为闭环缺陷因果，使用 wavekit `VcdReader` 对完整波形中 `storeQueue.dataBuffer`/`storeQueue` 的入队、出队指针与 `vecExceptionFlag` 信号作只读抽样，得到以下证据：

- `SQ6976D01_repro-selfcheck`：cycle 5015 双出队端口读取槽位 34 与 35。槽位 34 为故障向量指令（`vsse32.v`）的最后一个 flow：地址 `0x803003c0`，`isVec=1`，`hasException=1`，完整 `robIdx=94`；槽位 35 为 trap 入口标量 FSD `fsd ft0,0(sp)`：地址 `0x80040000`，`isVec=0`，`hasException=0`，完整 `robIdx=94`。
- `StoreQueue.scala:1203-1205` 因两条目完整 ROB tag 相等，将槽位 34 的 `hasException` 继承给槽位 35；`StoreQueue.scala:1250` 的 `toSbufferVecValid` 与右侧 `vecValid` 因此为 0，波形中观测到该 FSD 条目以 `enq1_bits_vecValid=0`/`vecValid=0` 进入并完成出队，但 Sbuffer 没有对应写入。地址 `0x80040000` 在 FENCE 后的检查 load 处仍为旧哨兵 `0x8877665544332211`，`0x80000404` 比较失败并跳转 `0x80002578`。
- 对照 run `SQ6976D01-selfcheck` 的 StoreQueue 槽位对齐不同：故障向量末 flow 位于槽位 33（地址 `0x803003c0`），trap 入口标量 FSD 位于槽位 34（地址 `0x80040000`），两者未在同周期由双出队端口配对，因此 FSD 正常写入，程序到达成功循环 `0x80002538`。该对照支持“仅 ROB tag 复用后的双出队误配对触发异常传播”的根因判断。
- `SQ6976D01_repro-selfcheck` 的 trap 入口 `0x80000240` 处的 FSD 在波形/程序检查中保持正确地址 `0x80040000`、数据 `0x123456789abcdef0` 与 mask `0xff`，排除了地址或数据计算错误。
