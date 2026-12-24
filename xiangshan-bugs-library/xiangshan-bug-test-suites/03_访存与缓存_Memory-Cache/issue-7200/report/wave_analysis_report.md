# #7200 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80001180`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/probe-min-selfcheck_window.vcd`（cycles `13074..16074`）
- 完整波形：`run/wave_full/probe-min-selfcheck.vcd`（4,564,715,325 字节，SHA256 `60097eafe384cbd1bd4e158a3dbbc843fdab0da1db36f38d87e38c84d6e5066a`，`complete=true`；用于分析，分析/报告完成后已清理并保留 `purged=true`、`purged_at=2026-12-23T13:11:43+08:00`、`purge_reason=analysis_and_report_complete` 元数据；不进入 deliver）
- 反汇编指令：`ld	a0,0(a0)`

## 覆盖范围

- 程序：probe-min.bin
- 时间窗口：cycles `13074..16074`，time `26148..32148`
- 已读取信号数：64

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后已清理并保留字节数、SHA256、complete 与 purged 元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80001180 在波形中被观察到

- `cycle=14033` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14034` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14035` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14036` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14037` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14038` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14039` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14040` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_0_bits_pc_addr[48:0]` = `0x400008c0`（stage=ibuffer match=halfword）
- `cycle=14074` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_0_bits_ctrl_debug_pc[49:0]` = `0x80001180`（stage=decode match=exact）
- `cycle=14074` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_0_bits_ctrl_debug_pc[49:0]` = `0x80001180`（stage=decode match=exact）
- `cycle=14075` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_0_bits_debug_pc[49:0]` = `0x80001180`（stage=rename match=exact）
- `cycle=14076` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_0_bits_debug_pc[49:0]` = `0x80001180`（stage=rename match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=13224` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x2, mepc=0x80000e34, mstatus=0x40a00001800, mtval=0xc0001073, mtvec=0x80000044, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=13353` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x80000e38, mstatus=0x40a00001800, mtval=0xc0001073, mtvec=0x80000044, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=14067` `csr.mepc` = `hstatus=0x200000000, mcause=0x2, mepc=0x80001180, mstatus=0xa00000080, mtval=0xc0001073, mtvec=0x80000044, privilegeMode=0x3, satp=0x800010000008000a, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=14244` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0x9, mepc=0x800011a4, mstatus=0x40a00000800, mtvec=0x80000044, privilegeMode=0x3, satp=0x800010000008000a, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=14374` `csr.mepc` = `hstatus=0x200000000, mcause=0x9, mepc=0x800008fc, mstatus=0x40a00000800, mtvec=0x80000044, privilegeMode=0x3, satp=0x800010000008000a, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=14746` `csr.mepc` = `hstatus=0x200000000, mcause=0x9, mepc=0x80001180, mstatus=0xa00000080, mtvec=0x80000044, privilegeMode=0x3, satp=0x800010000008000a, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=14963` `csr.mcause,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xd, mepc=0x80001180, mstatus=0x40a00000800, mtval=0x100000000, mtvec=0x80000044, privilegeMode=0x3, satp=0x800010000008000a, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=15053` `csr.mepc` = `hstatus=0x200000000, mcause=0xd, mepc=0x800008fc, mstatus=0x40a00000800, mtval=0x100000000, mtvec=0x80000044, privilegeMode=0x3, satp=0x800010000008000a, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=15250` `csr.mepc` = `hstatus=0x200000000, mcause=0xd, mepc=0x80001180, mstatus=0xa00000080, mtval=0x100000000, mtvec=0x80000044, privilegeMode=0x3, satp=0x8000200000080009, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=15471` `csr.mepc` = `hstatus=0x200000000, mcause=0xd, mepc=0x800008fc, mstatus=0x40a00000800, mtval=0x100000000, mtvec=0x80000044, privilegeMode=0x3, satp=0x8000200000080009, sstatus=0x200000000, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=14033` `disasm` = `00053503`（ld	a0,0(a0)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80001180 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/probe-min.disasm: 80001180:	00053503          	ld	a0,0(a0) |
| C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 14067, 14746, 14963, 15250 观察到 mcause=0x2, mepc=0x80001180 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0xd |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- probe-min-selfcheck C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形（4,564,715,325 字节，SHA256 `60097eafe384cbd1bd4e158a3dbbc843fdab0da1db36f38d87e38c84d6e5066a`）用于波形分析；分析/报告完成后已删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged=true`、`purged_at=2026-12-23T13:11:43+08:00`、`purge_reason=analysis_and_report_complete` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
