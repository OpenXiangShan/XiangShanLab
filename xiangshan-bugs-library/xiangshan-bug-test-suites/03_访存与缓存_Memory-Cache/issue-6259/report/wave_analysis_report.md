# #6259 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000029a`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu_window.vcd`（cycles `52517..55517`）
- 完整波形：`run/wave_full/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`.insn	4, 0x6815c573`

## 覆盖范围

- 程序：bug-6126-hlv-spvp-pmp-riscv64-xs.bin
- 时间窗口：cycles `52517..55517`，time `105034..111034`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x8000029a 在波形中被观察到

- `cycle=52667` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x8000029a`（stage=rob_commit match=exact）
- `cycle=53228` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x8000029a`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=65612` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x5, mepc=0x80000320, mstatus=0x8000044a00007800, mtval=0x80100000, mtvec=0x8000012c, privilegeMode=0x3, sstatus=0x8000000200006000, vsscratch=0x789b836f16320633, vsstatus=0x200000000`
- `cycle=65653` `csr.mepc` = `hstatus=0x200000000, mcause=0x5, mepc=0x80000324, mstatus=0x8000044a00007800, mtval=0x80100000, mtvec=0x8000012c, privilegeMode=0x3, sstatus=0x8000000200006000, vsscratch=0x789b836f16320633, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=52667` `disasm` = `6815c573`（.insn	4, 0x6815c573）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000029a 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/bug-6126-hlv-spvp-pmp-riscv64-xs.disasm: 8000029a:	6815c573          	.insn	4, 0x6815c573 |
| C4 target_pc_in_waveform | `pass` | 在 2 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中存在 CSR 更新，但未证明这些 trap 对应目标 PC |
| C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志自检结果行 `BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check`（人工复核） |

### 未验证项

- bug-6126-hlv-spvp-pmp-riscv64-xs-nemu C5 trap_mepc_matches_target: 波形中存在 CSR 更新，但未证明这些 trap 对应目标 PC
- bug-6126-hlv-spvp-pmp-riscv64-xs-nemu C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工复核：完整波形解析得到的 UART 输出包含运行日志 L19 的 `BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check` 自检失败标记，因此将 C7 由 `unknown` 提升为 `pass`；目标 PC `0x8000029a` 在 ROB commit 观察到 2 次，后续 `0x80000320` 的 control `HLV.WU` trap（`mcause=5, mepc=0x80000320, mtval=0x80100000`）与日志一致。
