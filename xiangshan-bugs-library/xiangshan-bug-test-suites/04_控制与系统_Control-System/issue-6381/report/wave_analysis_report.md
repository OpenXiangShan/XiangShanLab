# #6381 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000022`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/sstatus_dte0_sdt1.bin-selfcheck_window.vcd`（cycles `8206..9106`）
- 完整波形：`run/wave_full/sstatus_dte0_sdt1.bin-selfcheck.vcd`（2,176,926,554 bytes，SHA256 `39c033220e462dc672cad68ab6ebac7c462d6292805fddab29e8f8f21b04a319`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`csrs	sstatus,t0`

## 覆盖范围

- 程序：sstatus_dte0_sdt1.bin
- 时间窗口：cycles `8206..9106`，time `16412..18212`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000022 在波形中被观察到

- `cycle=8356` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8357` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8358` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8359` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8360` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8361` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8362` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8363` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8364` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8365` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8366` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）
- `cycle=8367` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000022`（stage=rob_commit match=exact）

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=10994` `TOP.SimTop.difftest_uart_out` = `RESULT: 00 00 00 01 00 01 01 00 00 00 00 00 00 00 00 00`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8356` `disasm` = `1002a073`（csrs	sstatus,t0）

### W5 波形 CSR 状态复现 menvcfg.DTE=0、mstatus.SDT=1 时写 sstatus.SIE 被清零的缺陷，而 SDT=0 的对照组正常置位 SIE

- `cycle=8343` `TOP.SimTop.endpoint.csr.io_bits_mstatus[63:0]` = `0xa01000000`（mstatus.SDT=1 (bit24)、mstatus.SIE=0 (bit1)，此前已写 mstatus.SDT=1）
- `cycle=8356` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000022`（目标 PC 0x80000022（csrs sstatus,t0）提交；触发窗口内 mstatus 保持 0xa01000000，SIE 未变为 1）
- `cycle=8392` `TOP.SimTop.endpoint.csr.io_bits_mstatus[63:0]` = `0xa00000000`（对照组清 mstatus.SDT/SIE 后 mstatus=0xa00000000）
- `cycle=8409` `TOP.SimTop.endpoint.csr.io_bits_sstatus[63:0]` = `0x200000002`（对照组在 mstatus.SDT=0 时写 sstatus.SIE=1 成功，mstatus=0xa00000002、sstatus=0x200000002）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000022 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/sstatus_dte0_sdt1.disasm: 80000022:	1002a073          	csrs	sstatus,t0 |
| C4 target_pc_in_waveform | `pass` | 在 14 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `pass` | 人工复核波形 CSR 快照：cycle 8343 mstatus=0xa01000000（mstatus.SDT=1、mstatus.SIE=0）；cycle 8356..8368 观察到目标 PC 0x80000022 提交期间 mstatus 未置 SIE=1；后续对照组在 cycle 8392 清 SDT/SIE（mstatus=0xa00000000），cycle 8409 写 sstatus.SIE=1 后 mstatus=0xa00000002、sstatus=0x200000002。该结果与日志 RESULT 字节（case 1 的 SIE 为 0，case 2 的 SIE 为 1）一致。 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: 00 00 00 01 00 01 01 00 00 00 00 00 00 00 00 00` |

### 未验证项

- C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- 自动脚本提供确定性核对；人工复核补充了 mstatus/sstatus CSR 快照解释，未对完整流水线内部信号逐拍追踪

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
