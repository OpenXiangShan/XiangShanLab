# #6127 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000d8`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_hperf_oob_selector.bin-selfcheck_window.vcd`（cycles `8380..9420`）
- 完整波形：`run/wave_full/repro_hperf_oob_selector.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`csrrs	x14,mhpmcounter28,x0`

## 覆盖范围

- 程序：repro_hperf_oob_selector.bin
- 时间窗口：cycles `8380..9420`，time `16760..18840`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x800000d8 在波形中被观察到

- `cycle=8530` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8582` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8666` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8683` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8700` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8705` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8706` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8708` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8709` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8710` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）
- `cycle=8719` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000d8`（stage=rob_commit match=exact）

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=23769` `TOP.SimTop.difftest_uart_out` = `RESULT: RB27=000000000000000e RB28=000000000000008e RB29=0000000000000064 RB30=0000000000000000 RB31=00000000000000c4 C27=0000000000000014 C28=0000000000000014 C29=0000000000000000 C30=0000000000000000 C31=0000000000000000 ALIAS=1 NOEVENT_ZERO=1 READBACK_OK=1 TRAP=0000000000000000 TRAPCNT=0000000000000000 STATUS=ALIAS_REPRODUCED`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8530` `disasm` = `b1c02773`（csrrs	x14,mhpmcounter28,x0）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800000d8 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_hperf_oob_selector.disasm: 800000d8:	b1c02773          	csrrs	x14,mhpmcounter28,x0 |
| C4 target_pc_in_waveform | `pass` | 在 16 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: RB27=000000000000000e RB28=000000000000008e RB29=0000000000000064 RB30=0000000000000000 RB31=00000000000000c4 C27=0000000000000014 C28=0000000000000014 C29=0000000000000000 C30=0000000000000000 C31=0000000000000000 ALIAS=1 NOEVENT_ZERO=1 READBACK_OK=1 TRAP=0000000000000000 TRAPCNT=0000000000000000 STATUS=ALIAS_REPRODUCED` |

### 未验证项

- repro_hperf_oob_selector.bin-selfcheck C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- repro_hperf_oob_selector.bin-selfcheck C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
