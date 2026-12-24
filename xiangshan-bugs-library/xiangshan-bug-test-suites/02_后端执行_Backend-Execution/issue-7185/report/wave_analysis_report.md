# #7185 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x404`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/branchunit_fault_selfcheck-selfcheck_window.vcd`（cycles `8918..10721`）
- 完整波形：`run/wave_full/branchunit_fault_selfcheck-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）

## 覆盖范围

- 程序：branchunit_fault_selfcheck.bin
- 时间窗口：cycles `8918..10721`，time `17836..21442`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x404 在波形中被观察到

- `cycle=9068` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9069` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9070` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9071` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9072` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9073` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9074` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9075` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9076` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9077` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9078` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）
- `cycle=9079` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x404`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=9089` `csr.hstatus,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080010, hstatus=0x2000001c0, htval=0x3fffffffffffff00, mepc=0x80000104, mstatus=0xa00000180, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0xfffffffffffffc00, sstatus=0x200000100, stval=0xfffffffffffffc00, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=9153` `csr.sepc` = `hgatp=0x8000000000080010, hstatus=0x200000140, htval=0x3fffffffffffff00, mepc=0x80000104, mstatus=0xa00000180, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0x8000015c, sstatus=0x200000100, stval=0xfffffffffffffc00, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=9222` `csr.sepc` = `hgatp=0x8000000000080010, hstatus=0x2000001c0, htval=0x3fffffffffffff00, mepc=0x80000104, mstatus=0xa000001a0, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0x400, sstatus=0x200000120, stval=0xfffffffffffffc00, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=9266` `csr.hstatus,htval,mstatus,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080010, hstatus=0x2000001c0, htval=0x1ffffffffff00, mepc=0x80000104, mstatus=0xa000001a0, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0x3fffffffc00, sstatus=0x200000120, stval=0x3fffffffc00, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=9331` `csr.sepc` = `hgatp=0x8000000000080010, hstatus=0x200000140, htval=0x1ffffffffff00, mepc=0x80000104, mstatus=0xa000001a0, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0x8000016c, sstatus=0x200000120, stval=0x3fffffffc00, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=9672` `csr.sepc` = `hgatp=0x9000000000080018, hstatus=0x2000001c0, htval=0x1ffffffffff00, mepc=0x80000104, mstatus=0xa000001a2, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0x4, sstatus=0x200000122, stval=0x3fffffffc00, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=9863` `csr.hstatus,htval,mstatus,sepc,sstatus,stval,virtMode` = `hgatp=0x9000000000080018, hstatus=0x2000001c0, htval=0x3ffffffffffffffd, mepc=0x80000104, mstatus=0xa000001a0, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0xfffffffffffffff4, sstatus=0x200000120, stval=0xfffffffffffffff4, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=9928` `csr.sepc` = `hgatp=0x9000000000080018, hstatus=0x200000140, htval=0x3ffffffffffffffd, mepc=0x80000104, mstatus=0xa000001a0, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0x800001bc, sstatus=0x200000120, stval=0xfffffffffffffff4, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=10211` `csr.sepc` = `hgatp=0x8000000000080010, hstatus=0x2000001c0, htval=0x3ffffffffffffffd, mepc=0x80000104, mstatus=0xa000001a2, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0x400, sstatus=0x200000122, stval=0xfffffffffffffff4, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`
- `cycle=10357` `csr.hstatus,htval,mstatus,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080010, hstatus=0x2000001c0, htval=0x3fffffffffffff00, mepc=0x80000104, mstatus=0xa000001a0, mtvec=0x800000f4, privilegeMode=0x1, scause=0x14, sepc=0xfffffffffffffc00, sstatus=0x200000120, stval=0xfffffffffffffc00, stvec=0x80000350, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x404 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x404；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| C4 target_pc_in_waveform | `pass` | 在 15 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 10686 观察到 scause=0xa, sepc=0x404 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：scause=0x14, sepc=0x3fffffffc00, stval=0x3fffffffc00, htval=0x1ffffffffff00 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- branchunit_fault_selfcheck-selfcheck C3 target_pc_in_disasm: 反汇编中未找到 PC 0x404；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- branchunit_fault_selfcheck-selfcheck C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
