# #6851 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000302`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/vtrig-selfcheck_window.vcd`（cycles `7337..10337`）
- 完整波形：`run/wave_full/vtrig-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`.word	0x0005006b`

## 覆盖范围

- 程序：vtrig.bin
- 时间窗口：cycles `7337..10337`，time `14674..20674`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000302 在波形中被观察到

- `cycle=71819` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000302`（stage=rob_commit match=exact）
- `cycle=71820` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000302`（stage=rob_commit match=exact）
- `cycle=71821` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000302`（stage=rob_commit match=exact）
- `cycle=71822` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000302`（stage=rob_commit match=exact）
- `cycle=71823` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000302`（stage=rob_commit match=exact）
- `cycle=71824` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000302`（stage=rob_commit match=exact）
- `cycle=71825` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000302`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=7487` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000082, mstatus=0x8000040a00001e80, mtval=0x80002000, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=7591` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000086, mstatus=0x8000040a00001e80, mtval=0x80002000, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=16847` `csr.mepc,mstatus` = `hstatus=0x200000000, mcause=0x3, mepc=0x800000e2, mstatus=0x8000040a00001e80, mtval=0x80002000, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=16954` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x800000e6, mstatus=0x8000040a00001e80, mtval=0x80002000, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=26256` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000146, mstatus=0x8000040a00001e80, mtval=0x80002010, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=26363` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x8000014a, mstatus=0x8000040a00001e80, mtval=0x80002010, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=37329` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x800001b2, mstatus=0x8000040a00001e80, mtval=0x80002004, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=37436` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x800001b6, mstatus=0x8000040a00001e80, mtval=0x80002004, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=46691` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000212, mstatus=0x8000040a00001e80, mtval=0x80002000, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=46798` `csr.mepc` = `hstatus=0x200000000, mcause=0x3, mepc=0x80000216, mstatus=0x8000040a00001e80, mtval=0x80002000, mtvec=0x80000308, privilegeMode=0x3, sstatus=0x8000000200000600, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=71819` `disasm` = `0005006b`（.word	0x0005006b）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000302 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vtrig.disasm: 80000302:	0005006b          	.word	0x0005006b |
| C4 target_pc_in_waveform | `pass` | 在 7 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 目标 PC 0x80000302 是 bad-trap PC，不是异常 mepc；波形中的 trap mepc 与目标 PC 不具可比性 |
| C6 reported_actual_matches_waveform | `pass` | 波形在 cycles 7487/16847/26256/37329/46691 观察到 trap CSR 更新，mcause=0x3 与日志记录一致 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- vtrig-selfcheck C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
