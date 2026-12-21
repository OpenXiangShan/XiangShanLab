# #6561 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80001034`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/seeds_28_window.vcd`（cycles `8769..9451`）
- 完整波形：`run/wave_full/seeds_28_.elf-nemu.vcd`（1,862,649,471 bytes，SHA256 `036e36b8ce2c3c96d5f489fa1f8fcf96de34791938768e8485bdc1202b9ec13a`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`vsseg4e32.v	v13,(t6),v0.t`

## 覆盖范围

- 程序：seeds_28_.elf
- 时间窗口：cycles `8769..9451`，time `17538..18902`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号；已补充定向人工复核（见下节），但未逐拍追踪前端取指/重命名内部握手
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/ 且不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80001034 在波形中被观察到

- `cycle=8919` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=8920` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=8921` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=8922` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=8923` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=8924` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=8925` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=8926` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=9447` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=9448` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=9449` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）
- `cycle=9450` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80001034`（stage=rob_commit match=exact）

### W4 目标 PC 与反汇编指令对应

- `cycle=8919` `disasm` = `600fe6a7`（vsseg4e32.v	v13,(t6),v0.t）

### W5 触发前基线：`csrrw sstatus` 写入 VS=Clean、SD=0

- `cycle=8896` `TOP.SimTop.endpoint.csr.io_bits_mstatus[63:0]` = `0x0000000a0004058a`（`VS=bits[10:9]=0b10` Clean，`SD=bit63=0`）
- `cycle=8896` `TOP.SimTop.endpoint.csr.io_bits_sstatus[63:0]` = `0x0000000200040502`（shadow VS=Clean、SD=0）
- 对应 `case/programs/disasm/seeds_28_.disasm` 中 `80001030: csrrw t2,sstatus,s7`

### W6 目标指令提交拍：`mstatus.VS` 由 Clean 变 Dirty、SD 置 1

- `cycle=9447..9451` PC `0x80001034` 经 `rob.io_commits_info_7` 提交；`cycle=9450` 同拍 CSR 更新
- `cycle=9450` `TOP.SimTop.endpoint.csr.io_bits_mstatus[63:0]` = `0x8000000a0004078a`（`VS=0b11` Dirty，`SD=1`）
- `cycle=9450` `TOP.SimTop.endpoint.csr.io_bits_sstatus[63:0]` = `0x8000000200040702`
- 前后差值 `0x8000000000000200` 恰好对应 `SD=1`（bit 63）与 `VS` 0b10→0b11（bit 9）

### W7 与 difftest 日志及 RTL 路径对照

- `run/runs/seeds_28_.elf-nemu/emu.log:189-190` 报告 `wrong mstatus=0x8000000a0004078a`、`wrong sstatus=0x8000000200040702`，与 `cycle=9450` 波形值逐位一致；`right=0x0000000a0004058a` / `0x0000000200040502` 与 `cycle=8896` 基线一致
- RTL `b36a1a2a57`：`src/main/scala/xiangshan/backend/rename/Rename.scala:369-382` 对除 `vfmv.f.s`/`vcpop.m`/`vfirst.m`/`vmv.x.s` 以外的向量 uop 均置 `dirtyVs=1`；`src/main/scala/xiangshan/backend/rob/Rob.scala:720-726,835` 在提交时汇总 `dirty_vs`；`src/main/scala/xiangshan/backend/fu/CSR.scala:1059-1064` 在 `dirty_vs` 时将 `mstatus.VS` 写为 `Dirty` 并置 `SD=1`
- 上游修复 PR #6570 / `db2a9c26b424ba7733abe11a66db83835548a5a4` 仅在 `Rename.scala` 中对 vector store 增加 `isVStore` / `vStoreNeedVstartReset` 判断，未覆盖 vector load 路径（由 #6602 跟踪）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80001034 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/seeds_28_.disasm: 80001034:	600fe6a7          	vsseg4e32.v	v13,(t6),v0.t |
| C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mstatus=0x8000000a0004078a, sstatus=0x8000000200040702 |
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

- RISC-V v20260120 Volume I §31.3.2 允许实现将 `mstatus.VS` 从 Initial/Clean 随时改为 Dirty（精确跟踪是优化），因此本行为属于实现允许的“不精确跟踪”，不构成 ISA 违背；但它是 XiangShan 精确跟踪语义与 NEMU difftest 对齐上的真实 RTL 精度缺陷（issue 为 `type: bug/confirmed`，PR #6570 修复）。
- 完整因果复核结论：`cycle=8896` CSRRW 写 Clean 后，`vl=0` 的 `vsseg4e32.v` 在 `cycle=9450` 提交时经 `dirtyVs -> dirty_vs -> mstatusNew.vs=Dirty/SD=1` 使 VS 变 Dirty，波形、difftest 日志与 RTL 源码三者一致。
