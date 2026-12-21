# #6848 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000548`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/mm007f1b-nemu_window.vcd`（cycles `10941..11928`）
- 关键窗口波形：`run/wave/mm007f1b-nodiff_window.vcd`（cycles `10941..13228`）
- 完整波形：`run/wave_full/mm007f1b-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/mm007f1b-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`ld	t5,40(t6)`

## 覆盖范围

- 程序：mm007f1b.bin
- 时间窗口：cycles `10941..11928`，time `21882..23856`
- 时间窗口：cycles `10941..13228`，time `21882..26456`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [mm007f1b-nemu] 目标 PC 0x80000548 在波形中被观察到

- `cycle=11272` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11273` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_6_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11274` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11275` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11276` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11277` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11278` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11279` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11668` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11669` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_6_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11670` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11671` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）

### R1.W2 [mm007f1b-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=11091` `csr.hstatus,mstatus,scause,sepc,sstatus,virtMode` = `hstatus=0x200000180, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xa, sepc=0x100000164, sstatus=0x200000100, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11263` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x200000180, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xa, sepc=0x100000168, sstatus=0x200000100, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11580` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, htval=0x8000000000, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0x15, sepc=0x100000214, sstatus=0x200000100, stval=0x140008000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11659` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, htval=0x8000000000, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0x15, sepc=0x100000218, sstatus=0x200000100, stval=0x140008000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11723` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xd, sepc=0x100000254, sstatus=0x200000100, stval=0x80000000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11790` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xd, sepc=0x100000258, sstatus=0x200000100, stval=0x80000000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### R1.W4 [mm007f1b-nemu] 目标 PC 与反汇编指令对应

- `cycle=11272` `disasm` = `028fbf03`（ld	t5,40(t6)）

### R2.W1 [mm007f1b-nodiff] 目标 PC 0x80000548 在波形中被观察到

- `cycle=11272` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11273` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_6_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11274` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11275` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11276` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11277` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11278` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11279` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11668` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11669` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_6_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11670` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）
- `cycle=11671` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x80000548`（stage=rob_commit match=exact）

### R2.W2 [mm007f1b-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=11091` `csr.hstatus,mstatus,scause,sepc,sstatus,virtMode` = `hstatus=0x200000180, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xa, sepc=0x100000164, sstatus=0x200000100, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11263` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x200000180, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xa, sepc=0x100000168, sstatus=0x200000100, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11580` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, htval=0x8000000000, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0x15, sepc=0x100000214, sstatus=0x200000100, stval=0x140008000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11659` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, htval=0x8000000000, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0x15, sepc=0x100000218, sstatus=0x200000100, stval=0x140008000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11723` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xd, sepc=0x100000254, sstatus=0x200000100, stval=0x80000000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11790` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xd, sepc=0x100000258, sstatus=0x200000100, stval=0x80000000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=11942` `csr.hstatus,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080050, hstatus=0x200000180, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xa, sepc=0x10000030c, sstatus=0x200000100, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=12087` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x200000180, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0xa, sepc=0x100000310, sstatus=0x200000100, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=12346` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, htval=0x8000000000, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0x15, sepc=0x100000330, sstatus=0x200000100, stval=0x140000000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=12425` `csr.sepc` = `hgatp=0x8000000000080050, hstatus=0x2000001c0, htval=0x8000000000, mepc=0x80000088, mstatus=0xa00000188, mtvec=0x8000042c, privilegeMode=0x1, scause=0x15, sepc=0x100000334, sstatus=0x200000100, stval=0x140000000, stvec=0x80000454, vsatp=0x8000000000080060, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### R2.W4 [mm007f1b-nodiff] 目标 PC 与反汇编指令对应

- `cycle=11272` `disasm` = `028fbf03`（ld	t5,40(t6)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80000548 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/mm007f1b.disasm: 80000548:	028fbf03          	ld	t5,40(t6) |
| R1.C4 target_pc_in_waveform | `pass` | 在 36 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `unknown` | 目标 PC 0x80000548 是 phase 6/7 目标 load 的 PC，并非异常 mepc；trap_mepc 与目标 PC 不具可比性 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形在 cycle 11580 观察到 GPF 状态 scause=0x15、htval=0x8000000000、stval=0x140008000，在 cycle 11723 观察到 phase 6/7 后保留的 scause=0xd、stval=0x80000000，与日志记录的 DUT 实际路径一致 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000548 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/mm007f1b.disasm: 80000548:	028fbf03          	ld	t5,40(t6) |
| R2.C4 target_pc_in_waveform | `pass` | 在 49 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `unknown` | 目标 PC 0x80000548 是 phase 6/7 目标 load 的 PC，并非异常 mepc；trap_mepc 与目标 PC 不具可比性 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形在 cycle 11580 观察到 scause=0x15、htval=0x8000000000，在 cycle 11723 观察到保留的 scause=0xd、stval=0x80000000，与 no-diff 日志及 issue 描述的 DUT 路径一致 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- mm007f1b-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- mm007f1b-nodiff R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
