# #6420 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800005e0`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/cbo_trigger_match.bin-selfcheck_window.vcd`（cycles `5299..7144`）
- 完整波形：`run/wave_full/cbo_trigger_match.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`cbo.zero	(s0)`

## 覆盖范围

- 程序：cbo_trigger_match.bin
- 时间窗口：cycles `5299..7144`，time `10598..14288`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x800005e0 在波形中被观察到

- `cycle=5449` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_3_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5450` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5451` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5452` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5453` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5454` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5455` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5456` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5457` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5458` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5459` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）
- `cycle=5460` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800005e0`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=5459` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x800005e0, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=5595` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x800005e4, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=6294` `csr.mepc,mstatus` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000958, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=6328` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x8000095c, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=6810` `csr.mepc,mstatus` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000ba8, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=6844` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000bac, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=7116` `csr.mepc,mstatus` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000cd0, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=7150` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000cd4, mstatus=0x40a00001880, mtval=0x80003000, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=8094` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80001158, mstatus=0x40a00001880, mtval=0x80003040, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=8128` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x8000115c, mstatus=0x40a00001880, mtval=0x80003040, mtvec=0x80001480, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=13519` `TOP.SimTop.difftest_uart_out` = `RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=5449` `disasm` = `0044200f`（cbo.zero	(s0)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800005e0 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/cbo_trigger_match.disasm: 800005e0:	0044200f          	cbo.zero	(s0) |
| C4 target_pc_in_waveform | `pass` | 在 12 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 5459 观察到 mcause=0x3, mepc=0x800005e0 |
| C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00` |

### 未验证项

- cbo_trigger_match.bin-selfcheck C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
