# #5995 波形分析

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800001fe`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/hlvx-pma-xperm-riscv64-xs-nemu_window.vcd`（cycles `7355..7812`）
- 完整波形：`run/wave_full/hlvx-pma-xperm-riscv64-xs-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`.word	0x6835c573`

## 覆盖范围

- 程序：hlvx-pma-xperm-riscv64-xs.bin
- 时间窗口：cycles `7355..7812`，time `14710..15624`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x800001fe 在波形中被观察到

- `cycle=7505` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）
- `cycle=7506` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）
- `cycle=7507` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）
- `cycle=7508` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）
- `cycle=7509` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）
- `cycle=7510` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）
- `cycle=7511` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）
- `cycle=7512` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x800001fe`（stage=rob_commit match=exact）

### W4 目标 PC 与反汇编指令对应

- `cycle=7505` `disasm` = `6835c573`（.word	0x6835c573）

### W5 目标 HLVX 提交期间无 trap CSR 更新（人工复核）

- `cycle=7332` CSR 快照显示 `mcause=0x0 mepc=0x0 mtval=0x0 privilegeMode=0x3`，此前唯一 CSR 写入为 `mtvec=0x8000012c`。
- `cycle=7505..7512` 目标 PC `0x800001fe`（`HLVX.WU`）持续在 `rob_commit` 提交，期间没有 `mcause`/`mepc`/`mtval`/`stval`/`scause`/`sepc` 更新；规范要求 R=1/X=0 的最终 PMA 产生 load access fault，这里缺失 trap 正是 buggy RTL 的实际行为。

### W6 波形 UART 与 run 日志一致（人工复核）

- UART 输出 `trap_count=0 mcause=0 mtval=0x0 mtval2=0x0 htval=0x0 hlvx=0xc33ca55a` 及 `FAIL hlvx bypassed PMA execute permission`，与 `run/runs/hlvx-pma-xperm-riscv64-xs-nemu/emu.log` 的失败签名一致。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800001fe 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/hlvx-pma-xperm-riscv64-xs.disasm: 800001fe:	6835c573          	.word	0x6835c573 |
| C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 人工复核：目标 HLVX 在 cycle 7505-7512 提交期间无 trap CSR 写入，`mcause=0/mepc=0/mtval=0` 保持不变；缺失 trap 正是 buggy RTL 的实际行为 |
| C6 reported_actual_matches_waveform | `pass` | 人工复核：波形 UART 的 `trap_count=0 ... hlvx=0xc33ca55a` 与 run 日志及 PoC 失败签名一致 |
| C7 uart_matches_run_result | `pass` | 人工复核：波形导出的 UART 文本与 `run/runs/hlvx-pma-xperm-riscv64-xs-nemu/emu.log` 一致 |

### 未验证项

- 自动脚本完成确定性核对；人工已复核目标 HLVX 提交与 CSR/UART 证据，未展开完整流水线逐级因果链

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
