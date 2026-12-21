# #6057 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000101c`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/mtval_wrong_instruction_repro-spike_window.vcd`（cycles `8357..8585`）
- 完整波形：`run/wave_full/mtval_wrong_instruction_repro-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`frrm	a3`

## 覆盖范围

- 程序：mtval_wrong_instruction_repro.bin
- 时间窗口：cycles `8357..8585`，time `16714..17170`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x8000101c 在波形中被观察到

- `cycle=8507` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8508` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8509` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8510` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8511` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8512` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8513` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8514` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8532` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8533` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8534` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）
- `cycle=8535` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x8000101c`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8511` `csr.mcause,mstatus,mtval,privilegeMode,virtMode` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001010, mstatus=0x48a00342200, mtval=0xe20b8953, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x200042200, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`
- `cycle=8543` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001014, mstatus=0x48a00342200, mtval=0xe20b8953, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x200042200, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`
- `cycle=8581` `csr.mepc,mstatus,mtval,privilegeMode,virtMode` = `hstatus=0x200000000, mcause=0x2, mepc=0x8000101c, mstatus=0x48a00342200, mtval=0xc02cf5d3, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x200042200, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=8507` `disasm` = `002026f3`（frrm	a3）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000101c 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/mtval_wrong_instruction_repro.disasm: 8000101c:	002026f3          	frrm	a3 |
| C4 target_pc_in_waveform | `pass` | 在 24 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 8581 观察到 mcause=0x2, mepc=0x8000101c |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mepc=0x8000101c, mcause=0x2, mtval=0xc02cf5d3 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- mtval_wrong_instruction_repro-spike C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
