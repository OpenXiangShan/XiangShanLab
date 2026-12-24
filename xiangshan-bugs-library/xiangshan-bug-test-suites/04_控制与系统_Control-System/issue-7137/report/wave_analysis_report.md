# #7137 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000254`
- 目标指令：`ld	x7,0(x24)`（机器码 `000c3383`，反汇编 `case/programs/disasm/repro_mcontrol6_width.disasm`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_mcontrol6_width.bin-selfcheck_window.vcd`（cycles `8316..9340`，time `16632..18680`，40 信号，105,699 bytes，SHA256 `5362b5e059920015ab7ea0362a3c60c052d7fdf71b1bc584ccff8c5039cd5aa9`）
- 完整波形：`run/wave_full/repro_mcontrol6_width.bin-selfcheck.vcd`（2,442,176,373 bytes，SHA256 `1739d29956724e7e96e53bbd62731de29334475ed385178bac8535d2015eea26`，complete=true，truncated=false；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）

## 覆盖范围

- 程序：`repro_mcontrol6_width.bin`（构造自 issue To Reproduce 描述的 mcontrol6 宽度自检程序）
- 运行：`run/runs/repro_mcontrol6_width.bin-selfcheck/emu.log`，匹配 EMU `artifacts/emulator/emu-015cc225bb165353b4deab0673ba0fbfe4643587`（commit `015cc225bb`，DefaultConfig，1 core，trace=vcd，运行 `--no-diff`），总执行 `instrCnt = 1,067`、`cycleCnt = 12,096`
- 时间窗口：cycles `8316..9340`，time `16632..18680`
- 已读取信号数：40（ROB 8 个提交调试 PC 槽位、endpoint CSR/hcsr 架构快照、UART 输出）
- 已检查检查项：C1-C7 由脚本生成，C8-C11 为本次人工复核补充

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序及其单次运行，未覆盖其他程序、配置或核心数。
- 关键窗口不含 TriggerCmp / trigger 内部信号，未逐周期展开前端到 ROB 的完整流水线握手；截断机制结论结合 RTL 源码（`Trigger.scala:239-249`、`Debug.scala` `BaseTriggerIO`、`LoadUnit.scala:1158`）与 T0-T3 行为差异得出。
- 未运行外部 Spike/NEMU 参考模型；期望值依据 RISC-V Debug Specification v1.0 与 issue 描述。
- 未覆盖 issue 提到的 PC/execute 触发、向量 `highBitsEq` 46b vs 60b、NAPOT、select=1 数据匹配、chain 与其他 trigger 类型。
- 关键窗口为选定信号的派生 VCD；完整波形位于 `run/wave_full/`，分析/报告完成后清理并保留元数据，不随 deliver 交付。

## 关键事件

### W1 目标 PC 0x80000254 在波形中被观察到

- `cycle=8681` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_6_debug_pc[49:0]` = `0x80000254`（stage=rob_commit match=exact）
- `cycle=8684`..`8691` `rob.io_commits_info_0_debug_pc[49:0]` = `0x80000254`（共 9 个 ROB commit 事件命中目标 PC）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8466` mcause=0x3, mepc=0x8000012c, mtval=0x80001000, mtvec=0x80000680, privilegeMode=0x3（T0 probe 断点异常）
- `cycle=8573` mepc=0x80000130（handler `mepc+=4` 后状态）
- `cycle=8689` mcause=0x3, mepc=0x80000254, mtval=0x80001000, mtvec=0x80000680, privilegeMode=0x3（目标 PC：T1 probe 偷触发断点异常）
- `cycle=8741` mepc=0x80000258（handler `mepc+=4` 后状态）
- `cycle=8988` mcause=0x3, mepc=0x800004b0, mtval=0x80001000, mtvec=0x80000680, privilegeMode=0x3（T3 probe 偷触发断点异常）
- `cycle=9040` mepc=0x800004b4（handler `mepc+=4` 后状态）
- `cycle=8689` 前后不存在 mepc=0x8000037c 的 trap 快照（T2 probe 未触发，符合 RESULT 的 T2=0）

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=12151` `TOP.SimTop.difftest_uart_out` = `RESULT: T0=1 T1=1 T2=0 T3=1 TRAPS=0000000000000003 BUG_REPRODUCED`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8681` `disasm` = `000c3383`（`ld	x7,0(x24)`）

### W5 波形 trap/CSR 快照与程序 T0-T3 结果一致

- T0（`match=equal, tdata2=0x80001000`，规范与 RTL 均应触发）：cycle 8466 `mepc=0x8000012c`、`mcause=0x3`、`mtval=0x80001000`。
- T1（`match=ge, tdata2=0x0004000000000000=2^50`，规范要求不触发）：cycle 8689 在目标 PC `0x80000254` 产生 `mcause=0x3`、`mtval=0x80001000`，RTL 将 `tdata2` 截为低 50 位 0 后 `0x80001000 >= 0` 偷触发。
- T2（`match=lt, tdata2=2^50`，规范要求触发）：probe 地址 `0x8000037c` 无 trap 快照，RTL 截断后 `0x80001000 < 0` 为假而漏触发。
- T3（`match=equal, tdata2=0x00f0000080001000`，规范要求不触发）：cycle 8988 `mepc=0x800004b0`、`mcause=0x3`、`mtval=0x80001000`，低 50 位别名偷触发。
- 三次断点异常计数与 UART `TRAPS=0000000000000003`、`T0=1 T1=1 T2=0 T3=1` 完全一致。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`
- 矛盾项：无

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000254 来源：cli:--target-pc（与 case/issue.json mismatch_pc 一致） |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/repro_mcontrol6_width.disasm`: `80000254: 000c3383 ld x7,0(x24)` |
| C4 target_pc_in_waveform | `pass` | 在 9 个波形事件中观察到目标 PC（ROB commit 调试 PC，cycles 8681、8684-8691） |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 8689 观察到 mcause=0x3, mepc=0x80000254, mtval=0x80001000 |
| C6 reported_actual_matches_waveform | `pass`（人工复核） | 波形 trap/CSR 快照与日志报告的实际行为一致：T0/T1/T3 分别在 0x8000012c/0x80000254/0x800004b0 触发 mcause=3，T2 probe 0x8000037c 无 trap，与 UART `T0=1 T1=1 T2=0 T3=1 TRAPS=3` 一致 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: T0=1 T1=1 T2=0 T3=1 TRAPS=0000000000000003 BUG_REPRODUCED` |
| C8 manual_t0_t1_t3_trap_sequence | `pass`（人工复核） | 三次断点异常按程序顺序发生在 T0/T1/T3 probe 地址，均 mcause=0x3、mtval=0x80001000、mtvec=0x80000680、privilegeMode=0x3 |
| C9 manual_t2_lt_missing_trap | `pass`（人工复核） | T2 probe 0x8000037c 位于 T1(8689) 与 T3(8988) trap 之间，无对应 trap 快照，印证 T2=0 |
| C10 manual_mtval_ea_matches_probe | `pass`（人工复核） | 每次断点异常快照 mtval 均为 0x80001000（程序 s8=probe EA），mtvec=0x80000680 与反汇编 mtrap 一致，证明 trap 来自 probe load 地址匹配 |
| C11 manual_trap_count_matches_uart | `pass`（人工复核） | 三次断点 trap（T0/T1/T3）及 handler `mepc+4` 序列（8573/8741/9040）与 UART `TRAPS=0000000000000003` 一致 |

### 未验证项

- 未逐周期展开前端到 ROB 的完整发射/提交握手；已用 ROB commit PC、trap CSR 快照、mtval 与 UART 结果完成本 issue 的因果闭环。
- 未运行外部 Spike/NEMU 参考模型；期望值依据 RISC-V Debug Specification v1.0 分析与 issue 描述。
- 关键窗口信号为 ROB 提交调试 PC、endpoint CSR/hcsr 快照与 UART；未导出 TriggerCmp/trigger 内部信号，截断机制依据 RTL 源码（`Trigger.scala:239-249`、`Debug.scala` `BaseTriggerIO`、`LoadUnit.scala:1158`）与 T0-T3 行为差异推断。
- 自动脚本给出的 C6 原为 `unknown`（issue/日志无 CSR 可映射值），本次依据 W2/W5 trap/CSR 快照与运行日志人工复核改为 `pass`。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 目标 PC 0x80000254 来自 `case/issue.json:mismatch_pc` 与 `--target-pc`；issue/result 文本中出现的 0x80000640 是程序自检 good trap 终止 PC，已记录在 `target_candidates`。
- 关键窗口 `run/wave/repro_mcontrol6_width.bin-selfcheck_window.vcd` 包含 40 个信号，cycles 8316..9340；窗口外仅依赖运行日志与完整波形元数据。
