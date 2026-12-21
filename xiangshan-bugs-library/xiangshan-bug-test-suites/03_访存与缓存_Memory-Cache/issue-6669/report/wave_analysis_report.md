# #6669 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000213a`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/xs_ppn_high_seq_g-nemu_window.vcd`（cycles `8324..9670`）
- 完整波形：`run/wave_full/xs_ppn_high_seq_g-nemu.vcd`（1,462,770,495 bytes，SHA256 `9bc10ae4844f6288792a4e942e0a00d525c73afc1ab17dd0c076b5957e062be9`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`ld	t4,0(a4) # 40007000 <_start-0x3fff9000>`

## 覆盖范围

- 程序：xs_ppn_high_seq_g.bin
- 时间窗口：cycles `8324..9670`，time `16648..19340`
- 已读取信号数：64

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形在分析/报告完成后清理，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x8000213a 在波形中被观察到

- `cycle=8474` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8474` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8475` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8475` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8475` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x8000213a`（stage=rename match=exact）
- `cycle=8476` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8476` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8476` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x8000213a`（stage=rename match=exact）
- `cycle=8477` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x8000213a`（stage=rename match=exact）
- `cycle=8565` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8565` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.out_uops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）
- `cycle=8566` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.decode.decodeChannels.in_mops_7_bits_ctrl_debug_pc[49:0]` = `0x8000213a`（stage=decode match=exact）

### W4 目标 PC 与反汇编指令对应

- `cycle=8474` `disasm` = `00073e83`（ld	t4,0(a4) # 40007000 <_start-0x3fff9000>）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000213a 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/xs_ppn_high_seq_g.disasm: 8000213a:	00073e83          	ld	t4,0(a4) # 40007000 <_start-0x3fff9000> |
| C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x0, mepc=0x800020ec, mtval=0x0, mstatus=0xa00000080 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
