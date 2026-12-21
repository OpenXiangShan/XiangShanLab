# #6264 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x4000000000`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu_window.vcd`（cycles `23359..23518`）
- 关键窗口波形：`run/wave/bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck_window.vcd`（cycles `23359..23922`）
- 完整波形：`run/wave_full/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）

## 覆盖范围

- 程序：bug-canonical-fetch-fallthrough-riscv64-xs.bin
- 时间窗口：cycles `23359..23518`，time `46718..47036`
- 时间窗口：cycles `23359..23922`，time `46718..47844`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu] 目标 PC 0x4000000000 在波形中被观察到

- `cycle=23509` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23510` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23511` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23512` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23513` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23514` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23515` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23516` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23517` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23518` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）

### R2.W1 [bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck] 目标 PC 0x4000000000 在波形中被观察到

- `cycle=23509` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23510` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23511` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23512` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23513` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23514` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23515` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23516` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23517` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23518` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23519` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）
- `cycle=23520` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x4000000000`（stage=rob_commit match=exact）

### R2.W2 [bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck] 目标指令之后的主动 `ecall` 导致 trap/CSR 状态更新

该状态更新发生在目标 PC `0x4000000000` 提交并执行别名 stub 之后，`mcause=0x9` 对应程序主动 `ecall` 返回 M-mode（见 `emu.log` L10-L13 与 UART 输出），不是目标取指产生的 instruction page fault。

- `cycle=23547` `csr.mcause,mepc,mstatus,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0xffffffc000000014, mstatus=0x8000040a00006800, mtvec=0x8000012c, privilegeMode=0x3, satp=0x8000000000082000, sstatus=0x8000000200006000, vsscratch=0x789b836f16320633, vsstatus=0x200000000`
- `cycle=23622` `csr.mepc` = `hstatus=0x200000000, mcause=0x9, mepc=0x8000026e, mstatus=0x8000040a00006800, mtvec=0x8000012c, privilegeMode=0x3, satp=0x8000000000082000, sstatus=0x8000000200006000, vsscratch=0x789b836f16320633, vsstatus=0x200000000`

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x4000000000 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x4000000000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R1.C4 target_pc_in_waveform | `pass` | 在 10 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x0, mtval=0x0, mepc=0x800001cc, mstatus=0x8000000a00006080 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x4000000000 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x4000000000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R2.C4 target_pc_in_waveform | `pass` | 在 14 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `unknown` | 目标 PC 0x4000000000 在 cycle 23509..23522 提交且未触发 IPF；后续 cycle 23547 的 mcause=0x9 来自别名 stub 执行后程序主动 ecall 返回 M-mode，不是目标取指的 trap（人工复核） |
| R2.C6 reported_actual_matches_waveform | `unknown` | 自检实际 RTL 行为为 trap=0, mcause=0, mtval=0x0, alias flag=0xfa；目标取指窗口内 mcause=0、mtval=0，与无 IPF 相符；后续 ecall 的 mepc/mcause 更新不能直接映射为目标取指的 CSR 记录（人工复核） |
| R2.C7 uart_matches_run_result | `pass` | 波形 UART 输出包含自检结果行 `[test] trap = 0, mcause = 0, mtval = 0x0, mepc = 0x0, alias flag = 0xfa` 与 `BUG REPRODUCED: fetch crossed canonical boundary without`（人工复核） |

### 矛盾项

- 无；自动脚本最初将自检 run 的后续 `ecall`（`mcause=0x9`）误判为目标取指矛盾，经人工复核两项改为 `unknown`，不构成矛盾。

### 未验证项

- bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu R1.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x4000000000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu R1.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck R2.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x4000000000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck R2.C5 trap_mepc_matches_target: 目标 PC 0x4000000000 未触发 IPF；后续 mcause=0x9 来自程序主动 ecall，与目标取指无直接对应关系（人工复核）
- bug-canonical-fetch-fallthrough-riscv64-xs.bin-selfcheck R2.C6 reported_actual_matches_waveform: 目标取指窗口内 mcause=0、mtval=0，与无 IPF 一致；后续 ecall 的 mepc/mcause 更新不能直接映射为目标取指的 CSR 记录（人工复核）
- 自动脚本完成确定性核对；完整因果解释已按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工复核：两次重跑均在 ROB commit 观察到目标 PC `0x4000000000`；difftest run 直接给出 `mcause right=0xc vs wrong=0x0`，自检 run 的 UART 明确打印 `alias flag=0xfa` 与 `BUG REPRODUCED`。
- 人工复核：自检 run 在目标 PC 之后执行别名 stub 的 `ecall` 返回 M-mode，因此 cycle 23547 的 `mcause=0x9` 是程序主动控制流，不是目标取指的 instruction page fault；自动脚本的 R2.C5/R2.C6 `fail` 判定已修正为 `unknown`。
