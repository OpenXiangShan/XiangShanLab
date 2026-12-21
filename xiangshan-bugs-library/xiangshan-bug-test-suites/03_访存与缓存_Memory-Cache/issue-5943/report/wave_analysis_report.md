# #5943 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800023dc`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/seeds_894_.elf-nemu_window.vcd`（cycles `16582..18396`）
- 完整波形：`run/wave_full/seeds_894_.elf-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`vsse16.v	v20,(s3),t4`

## 覆盖范围

- 程序：seeds_894_.elf
- 时间窗口：cycles `16582..18396`，time `33164..36792`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x800023dc 在波形中被观察到

- `cycle=18185` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18186` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18187` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18188` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18189` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18190` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18191` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18192` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18193` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18194` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18195` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）
- `cycle=18249` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800023dc`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=1879` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001044, mstatus=0x8000040a00567f20, mtval=0xfcca52ff, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=1911` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001048, mstatus=0x8000040a00567f20, mtval=0xfcca52ff, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=1969` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x2, mepc=0x8000105c, mstatus=0x8000040a00567f20, mtval=0xfc347783, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=2001` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001060, mstatus=0x8000040a00567f20, mtval=0xfc347783, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=2452` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x2, mepc=0x8000111c, mstatus=0x8000040a00567f20, mtval=0xd30722d7, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=2498` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001120, mstatus=0x8000040a00567f20, mtval=0xd30722d7, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=2606` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001128, mstatus=0x8000040a00567f20, mtval=0x4a95fb, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=2638` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x8000112c, mstatus=0x8000040a00567f20, mtval=0x4a95fb, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=2731` `csr.mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001154, mstatus=0x8000040a00567f20, mtval=0xa1b15c57, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`
- `cycle=2763` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001158, mstatus=0x8000040a00567f20, mtval=0xa1b15c57, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200046720, stvec=0x80001010, vsscratch=0x793c5aef95c66495, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=18185` `disasm` = `0bd9da27`（vsse16.v	v20,(s3),t4）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800023dc 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/seeds_894_.disasm: 800023dc:	0bd9da27          	vsse16.v	v20,(s3),t4 |
| C4 target_pc_in_waveform | `pass` | 在 19 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 18226, 18392 观察到 mcause=0x2, mepc=0x800023dc |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x7, mepc=0x800023dc, mtval=0x31 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- seeds_894_.elf-nemu C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
