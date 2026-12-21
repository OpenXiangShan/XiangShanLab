# #6500 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000052`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/wfi-ld-min_window.vcd`（cycles `8612..9214`）
- 完整波形：`run/wave_full/wfi-ld-min-selfcheck.vcd`（2,403,902,046 bytes，SHA256 `5a06ebb3d0b98f4697e462038056584dff3ee16137942dd5ff822cb3a50870d1`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`nop`
- 目标 PC 语义：`0x80000052` 是实际观察到的 trap `mepc`（`wfi` 后的 `nop`）；按 RISC-V Privileged ISA §3.3.3，架构期望的 trap PC 为 `0x80000050`（2 字节压缩 `c.ld a0,0(s0)`，编码 `6008`）。二者相差 2 字节，正是 `c.ld` 在 trap 前提交、trap 滑到后继 `nop` 的缺陷表现，而非波形矛盾。

## 覆盖范围

- 程序：wfi-ld-min.bin
- 时间窗口：cycles `8612..9214`，time `17224..18428`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/ 且不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000052 在波形中被观察到

- `cycle=8762` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8763` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8764` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8765` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8766` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8767` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8768` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8769` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8770` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8771` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8772` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）
- `cycle=8773` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000052`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8773` `csr.mcause,mepc,mstatus` = `hstatus=0x200000000, mcause=0x8000000000000007, mepc=0x80000052, mstatus=0x40a00001880, mtvec=0x80000124, privilegeMode=0x3, sstatus=0x200000000, vsscratch=0x391592f304bfba51, vsstatus=0x200000000`

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=12133` `TOP.SimTop.difftest_uart_out` = `RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8762` `disasm` = `0001`（nop）

### W5 实际 trap PC 与架构期望 trap PC 的差值即为缺陷

- `cycle=8762` `disasm` = `8000004c wfi; 80000050 6008 ld a0,0(s0); 80000052 0001 nop`
- `cycle=8773` `csr.mepc` = `0x80000052`（`mepc - wfi = +6`，规范要求 `+4`）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000052 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/wfi-ld-min.disasm: 80000052:	0001                	nop |
| C4 target_pc_in_waveform | `pass` | 在 37 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 8773 观察到 mcause=0x8000000000000007, mepc=0x80000052 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x8000000000000007, mepc=0x80000052 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED` |

### 未验证项

- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- `target_pc=0x80000052` 是实际观察到的 trap `mepc`；按规范 §3.3.3 期望的 trap PC 是 `0x80000050`。波形中的 `mepc` 与运行日志、UART `RESULT` 行及原始附件日志一致，未发现矛盾；完整流水线因果解释仍需结合 RTL 源码人工复核（见 `report/run_report.md` 的 `RTL 分析与最小复现`）。
