# #7233 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000170`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/atom-cache-error-mtval.bin-selfcheck_window.vcd`（cycles `8263..9567`）
- 完整波形：`run/wave_full/atom-cache-error-mtval.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`amoadd.d	t1,t2,(s1)`

## 覆盖范围

- 程序：atom-cache-error-mtval.bin
- 时间窗口：cycles `8263..9567`，time `16526..19134`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000170 在波形中被观察到

- `cycle=9234` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）
- `cycle=9235` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）
- `cycle=9236` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）
- `cycle=9237` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）
- `cycle=9238` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）
- `cycle=9239` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）
- `cycle=9240` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）
- `cycle=9241` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000170`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8413` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x5, mepc=0x80000044, mstatus=0x40a00001800, mtval=0x20000000, mtvec=0x800001b4, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=8461` `csr.mepc` = `hstatus=0x200000000, mcause=0x5, mepc=0x80000048, mstatus=0x40a00001800, mtval=0x20000000, mtvec=0x800001b4, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`
- `cycle=9267` `csr.mcause,mepc,mstatus` = `hstatus=0x200000000, mcause=0x13, mepc=0x80000170, mstatus=0x40a00001800, mtval=0x20000000, mtvec=0x800001b4, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x2d7247cc4ea9cf65, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=9234` `disasm` = `0074b32f`（amoadd.d	t1,t2,(s1)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000170 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/atom-cache-error-mtval.disasm: 80000170:	0074b32f          	amoadd.d	t1,t2,(s1) |
| C4 target_pc_in_waveform | `pass` | 在 8 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 9267 观察到 mcause=0x13, mepc=0x80000170 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x13, mtval=0x20000000 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- atom-cache-error-mtval.bin-selfcheck C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
