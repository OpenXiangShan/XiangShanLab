# #7186 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800001b4`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_traptval.bin-selfcheck_window.vcd`（cycles `8673..10026`）
- 完整波形：`run/wave_full/repro_traptval.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`jalr	x0,0(x9)`

## 覆盖范围

- 程序：repro_traptval.bin
- 时间窗口：cycles `8673..10026`，time `17346..20052`
- 已读取信号数：64

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x800001b4 在波形中被观察到

- `cycle=8823` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_5_bits_pc_addr[48:0]` = `0x400000da`（stage=ibuffer match=halfword）
- `cycle=8824` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_5_bits_ctrl_debug_pc[49:0]` = `0x800001b4`（stage=decode match=exact）
- `cycle=8824` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_5_bits_ctrl_debug_pc[49:0]` = `0x800001b4`（stage=decode match=exact）
- `cycle=8824` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_6_bits_ctrl_debug_pc[49:0]` = `0x800001b4`（stage=decode match=exact）
- `cycle=8824` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_7_bits_ctrl_debug_pc[49:0]` = `0x800001b4`（stage=decode match=exact）
- `cycle=9000` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_7_bits_pc_addr[48:0]` = `0x400000da`（stage=ibuffer match=halfword）
- `cycle=9001` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_7_bits_pc_addr[48:0]` = `0x400000da`（stage=ibuffer match=halfword）
- `cycle=9002` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x800001b4`（stage=decode match=exact）
- `cycle=9002` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_7_bits_pc_addr[48:0]` = `0x400000da`（stage=ibuffer match=halfword）
- `cycle=9003` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x800001b4`（stage=decode match=exact）
- `cycle=9003` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_7_bits_pc_addr[48:0]` = `0x400000da`（stage=ibuffer match=halfword）
- `cycle=9004` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x800001b4`（stage=decode match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=9105` `csr.mstatus,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa00000180, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0xc, sepc=0xcafebabe00002000, sstatus=0x200000100, stval=0xcafebabe00002000, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=9148` `csr.sepc` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa00000180, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0xc, sepc=0x80000158, sstatus=0x200000100, stval=0xcafebabe00002000, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=9220` `csr.mstatus,sepc,sstatus` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa00000180, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0xc, sepc=0xcafebabe00002000, sstatus=0x200000100, stval=0xcafebabe00002000, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=9261` `csr.sepc` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa00000180, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0xc, sepc=0x8000017c, sstatus=0x200000100, stval=0xcafebabe00002000, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=9529` `csr.mstatus,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa000001a0, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0x8000000000000005, sepc=0x800001b4, sstatus=0x200000120, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=9623` `csr.sepc` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa000001a0, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0x8000000000000005, sepc=0x800001b8, sstatus=0x200000120, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=9669` `csr.mstatus,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa000001a0, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0xc, sepc=0xdeadbeef00001000, sstatus=0x200000120, stval=0xdeadbeef00001000, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`
- `cycle=9726` `csr.sepc` = `hstatus=0x200000000, mepc=0x80000110, mstatus=0xa000001a0, mtvec=0x80000100, privilegeMode=0x1, satp=0x8000000000080010, scause=0xc, sepc=0x800001c4, sstatus=0x200000120, stval=0xdeadbeef00001000, stvec=0x80000248, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=25233` `TOP.SimTop.difftest_uart_out` = `RESULT:  c1=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c2=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c3=000000000000000C,DEADBEEF00001000,DEADBEEF00001000 irq_sepc=00000000800001B4 fail=3 BUG_REPRODUCED`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8823` `disasm` = `00048067`（jalr	x0,0(x9)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800001b4 来源：case/issue.json:failing_pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_traptval.disasm: 800001b4:	00048067          	jalr	x0,0(x9) |
| C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 9529 观察到 scause=0x8000000000000005, sepc=0x800001b4 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：scause=0xc, sepc=0xdeadbeef00001000, stval=0xdeadbeef00001000 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: c1=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c2=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c3=000000000000000C,DEADBEEF00001000,DEADBEEF00001000 irq_sepc=00000000800001B4 fail=3 BUG_REPRODUCED` |

### 未验证项

- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
