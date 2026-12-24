# #5695 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000038`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_mmio_misaligned.bin-selfcheck_window.vcd`（cycles `8212..8804`）
- 完整波形：`run/wave_full/repro_mmio_misaligned.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`lw	x5,0(x19)`

## 覆盖范围

- 程序：repro_mmio_misaligned.bin
- 时间窗口：cycles `8212..8804`，time `16424..17608`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000038 在波形中被观察到

- `cycle=8362` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8363` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8364` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8365` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8368` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8369` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8371` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8372` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8373` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）
- `cycle=8374` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000038`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8376` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x4, mepc=0x80000038, mstatus=0x40a00001800, mtval=0x20000001, mtvec=0x80000224, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`
- `cycle=8429` `csr.mepc` = `hstatus=0x200000000, mcause=0x4, mepc=0x8000003c, mstatus=0x40a00001800, mtval=0x20000001, mtvec=0x80000224, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`
- `cycle=8467` `csr.mcause,mepc,mstatus` = `hstatus=0x200000000, mcause=0x6, mepc=0x80000054, mstatus=0x40a00001800, mtval=0x20000001, mtvec=0x80000224, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`
- `cycle=8504` `csr.mepc` = `hstatus=0x200000000, mcause=0x6, mepc=0x80000058, mstatus=0x40a00001800, mtval=0x20000001, mtvec=0x80000224, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=18930` `TOP.SimTop.difftest_uart_out` = `RESULT: LOADCAUSE=0000000000000004 STORECAUSE=0000000000000006 MTVAL=0000000020000001 0000000020000001 TRAPS=0000000000000002 FLAGS=0000000000000001 0000000000000000 0000000000000001 0000000000000000 STATUS=0000000000000000`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8362` `disasm` = `0009a283`（lw	x5,0(x19)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000038 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_mmio_misaligned.disasm: 80000038:	0009a283          	lw	x5,0(x19) |
| C4 target_pc_in_waveform | `pass` | 在 12 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 8376 观察到 mcause=0x4, mepc=0x80000038 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：satp=0x0, mcause=0x4, mtval=0x20000001 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: LOADCAUSE=0000000000000004 STORECAUSE=0000000000000006 MTVAL=0000000020000001 0000000020000001 TRAPS=0000000000000002 FLAGS=0000000000000001 0000000000000000 0000000000000001 0000000000000000 STATUS=0000000000000000` |

### 未验证项

- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
