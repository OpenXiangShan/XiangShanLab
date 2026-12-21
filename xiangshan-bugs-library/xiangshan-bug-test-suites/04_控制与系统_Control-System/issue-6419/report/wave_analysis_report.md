# #6419 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80002058`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/dcsr_stopcount_window.vcd`（cycles `23900..27250`）
- 完整波形：`run/wave_full/dcsr_stopcount.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`csrrs	a4,mcycle,zero`

## 覆盖范围

- 程序：dcsr_stopcount.bin
- 时间窗口：cycles `23900..27250`，time `47800..54500`
- 已读取信号数：50

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80002058 在波形中被观察到

- `cycle=24218` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24219` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24220` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24221` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24222` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_4_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24223` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24224` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24225` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24226` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24227` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24228` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）
- `cycle=24229` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80002058`（stage=rob_commit match=exact）

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=38132` `TOP.SimTop.difftest_uart_out` = `RESULT: dcsr=00000000400004C3 mcycle=0000000000005E4F-0000000000005F26 minstret=00000000000059D1-0000000000005AE2 cycle=0000000000005E46-0000000000005E46 instret=00000000000059D0-00000000000059D0 post_instret=0000000000005B34 BUG_REPRODUCED`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=24218` `disasm` = `b0002773`（csrrs	a4,mcycle,zero）

### W5 dcsr.stopcount=1 后 Debug Mode 内 mcycle/minstret 持续递增，而 cycle/instret 读值冻结并在 dret 后跳变

- `cycle=24186` `dcsr.reg_STOPCOUNT` = `0x1`（dcsr.rdata=`0x400004c3`，debugMode=`0x1`）
- `cycle=24187` `debugModeStopCount` = `0x1`（冻结生效）
- `cycle=24195` 首次快照：`mcycle=0x5e4f`、`minstret=0x59d1`、`cycle=0x5e46`、`instret=0x59d0`（对应第一条 `mcycle` 读取结果，PC `0x8000200c` 于 cycles 24192–24195 提交）
- `cycle=24410` 128 次循环后的第二次快照：`mcycle=0x5f26`、`minstret=0x5ae2`、`cycle=0x5e46`、`instret=0x59d0`（机器计数器继续增长，影子读值保持冻结）
- `cycle=27167` `dret` 清除 `debugMode`：`mcycle=0x69eb`、`minstret=0x5b30`，而 `cycle`/`instret` 仍为 `0x5e46`/`0x59d0`
- `cycle=27168` `debugModeStopCount=0`，`cycle`/`instret` 切回实时计数器并跳至 `0x69ec`/`0x5b30`
- `cycle=27212` `instret.rdata=0x5b34`，与 RESULT 的 `post_instret=0x5b34` 一致

### W6 目标 PC 0x80002058 对应 Debug Mode 循环后的第二次 mcycle 读取，波形采样值为 0x5f26

- `cycle=24409` ROB commit group 出现目标 PC `0x80002058`（循环后的第二次 `mcycle` 读取）
- `cycle=24410` `mcycle.rdata=0x5f26`、`minstret.rdata=0x5ae2`、`cycle.rdata=0x5e46`、`instret.rdata=0x59d0`，与 RESULT 前半/后半数值逐项一致

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80002058 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/dcsr_stopcount.disasm: 80002058:	b0002773          	csrrs	a4,mcycle,zero |
| C4 target_pc_in_waveform | `pass` | 在 28 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `pass` | 波形计数器信号与运行日志 RESULT 一致：cycle 24195/24410 的 mcycle/minstret 从 0x5e4f→0x5f26、0x59d1→0x5ae2 持续增长，而 cycle/instret 保持 0x5e46/0x59d0；cycle 27167 退出 Debug Mode 后，cycle 27168 cycle/instret 跳到 0x69ec/0x5b30，cycle 27212 instret 达到 RESULT 的 post_instret=0x5b34。 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: dcsr=00000000400004C3 mcycle=0000000000005E4F-0000000000005F26 minstret=00000000000059D1-0000000000005AE2 cycle=0000000000005E46-0000000000005E46 instret=00000000000059D0-00000000000059D0 post_instret=0000000000005B34 BUG_REPRODUCED` |

### 未验证项

- C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
