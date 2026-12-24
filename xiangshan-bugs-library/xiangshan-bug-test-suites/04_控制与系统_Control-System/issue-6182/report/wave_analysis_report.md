# #6182 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000006c`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_stale_intr_mie_clear.bin-selfcheck_window.vcd`（cycles `8325..10251`）
- 完整波形：`run/wave_full/repro_stale_intr_mie_clear.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`addi	x0,x0,0`

## 覆盖范围

- 程序：repro_stale_intr_mie_clear.bin
- 时间窗口：cycles `8325..10251`，time `16650..20502`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x8000006c 在波形中被观察到

- `cycle=8475` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8476` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8477` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8478` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8479` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8480` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8481` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8482` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8586` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8820` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8821` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）
- `cycle=8822` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x8000006c`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8480` `csr.mcause,mepc,mstatus` = `hstatus=0x200000000, mcause=0x8000000000000005, mepc=0x8000006c, mstatus=0x40a00001800, mtvec=0x800001c0, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xd86f00babf3b80cb, vsstatus=0x200000000`

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=17892` `TOP.SimTop.difftest_uart_out` = `RESULT: STALE_INTERRUPT_TAKEN`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8475` `disasm` = `00000013`（addi	x0,x0,0）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000006c 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_stale_intr_mie_clear.disasm: 8000006c:	00000013          	addi	x0,x0,0 |
| C4 target_pc_in_waveform | `pass` | 在 54 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 8480 观察到 mcause=0x8000000000000005, mepc=0x8000006c |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x8000000000000005, mepc=0x8000006c, mstatus=0x40a00001800 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: STALE_INTERRUPT_TAKEN` |

### 未验证项

- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
