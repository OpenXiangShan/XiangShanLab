# #6885 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80200000`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/IGPFOFF01.elf-nemu_window.vcd`（cycles `6260..6423`）
- 关键窗口波形：`run/wave/IGPFOFF06.elf-nemu_window.vcd`（cycles `6294..6457`）
- 完整波形：`run/wave_full/IGPFOFF01.elf-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/IGPFOFF06.elf-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）

## 覆盖范围

- 程序：IGPFOFF01.elf, IGPFOFF06.elf
- 自动分析关键窗口：cycles `6260..6423`（time `12520..12846`）、cycles `6294..6457`（time `12588..12914`）
- 自动分析读取信号数：40
- 深层因果探测窗口：run1 cycles `6200..6423`（time `12400..12846`）、run2 cycles `6284..6457`（time `12568..12914`）
- 深层探测额外加载信号：GPAMem 10 个、IFU 12 个、Prefetcher 8 个；`report/wave_analysis.json:covered.signals` 共记录 70 个信号

## 未覆盖 / 未验证项

- 已分析所选的全部 2 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 深层探测已通过 GPAMem/IFU/Prefetcher 信号确认隐式 PTE GPA 的偏移链路，但未构建从 PTW、页表遍历与 CSR 提交到异常交付的完整逐周期因果链
- PTW 宽窗口探测（run1 cycles `5000..6424`）仅得到零散记录，不能据此证明完整 PTW 行为；保持未验证
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [IGPFOFF01.elf-nemu] 目标 PC 0x80200000 在波形中被观察到

- `cycle=6410` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6411` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6412` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6413` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6414` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6415` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6416` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6417` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6418` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6419` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6420` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6421` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）

### R1.W2 [IGPFOFF01.elf-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6419` `csr.mcause,mepc,mstatus,mtinst,mtval,mtval2,privilegeMode,virtMode` = `hgatp=0x8000000000080028, hstatus=0x200000000, mcause=0x14, mepc=0x80200000, mstatus=0x4ca00000800, mtinst=0x3000, mtval=0x80200000, mtval2=0x2000fbf1, mtvec=0x80002484, privilegeMode=0x3, sstatus=0x200000000, vsatp=0x8000000000080023, vsscratch=0xe3958ff4cb3efdf3, vsstatus=0x200000000`

### R2.W1 [IGPFOFF06.elf-nemu] 目标 PC 0x80200000 在波形中被观察到

- `cycle=6444` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6445` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6446` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6447` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6448` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6449` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6450` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6451` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6452` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6453` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6454` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）
- `cycle=6455` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80200000`（stage=rob_commit match=exact）

### R2.W2 [IGPFOFF06.elf-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=6453` `csr.hstatus,htinst,htval,mstatus,scause,sepc,sstatus,stval,virtMode` = `hgatp=0x8000000000080028, hstatus=0x2000001c0, htinst=0x3000, htval=0x2000fbf1, mepc=0x801ff000, mstatus=0xa01000180, mtvec=0x80002484, privilegeMode=0x1, scause=0x14, sepc=0x80200000, sstatus=0x201000100, stval=0x80200000, stvec=0x80003000, vsatp=0x8000000000080023, vsscratch=0xe3958ff4cb3efdf3, vsstatus=0x200000000`

## 深层因果证据

本节的信号均来自 `run/wave_full/` 中的完整 VCD（分析时用 wavekit 显式加载 GPAMem、IFU 与 Prefetcher 的有界信号集），不是由交付窗口 VCD 反推。下表按 `TOP.clock` 上升沿采样，时间单位为 VCD 时间戳。

### 隐式 PTE 地址链

- 故障隐式 VS-stage PTE 读取的 GPA：`0x8003f000`；参考模型 `right=0x2000fc00` 即 `0x8003f000 >> 2`。
- `IPrefetch.scala@1fd6f257` L238-L250 对所有 gpf 执行 `s1_req_gpaddr_tmp(i) - (i << blockOffBits)`，未排除 `isForVSnonLeafPTE`；本配置 `blockOffBits=6`，port 1 偏移为 `1 << 6 = 64`，`0x8003f000 - 64 = 0x8003efc0`。
- `GPAMem.scala@1fd6f257` L29-L35 读取 `gpabase` 后统一加上 `Cat(ftqOffset, 0.U(instOffsetBits.W))`，同样未排除 `isForVSnonLeafPTE`；本配置 `instOffsetBits=1`（`Parameters.scala@1fd6f257` L866-L867），`0x8003efc0 + (2 << 1) = 0x8003efc4`。
- 最终 `0x8003efc4 >> 2 = 0x2000fbf1`，与波形 CSR `mtval2/htval` 和 difftest `wrong` 值精确一致。

### GPAMem 关键周期

| run | cycle | wen | waddr | wdata_gpaddr | wdata_isForVSnonLeafPTE | exceptionReadAddr | exceptionReadData_gpaddr | ftqOffset_reg |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| IGPFOFF01.elf-nemu | 6404 | 1 | `0x10` | `0x8003efc0` | 1 | — | — | 9 |
| IGPFOFF01.elf-nemu | 6405 | 1 | `0x11` | `0x8003f000` | 1 | — | — | 9 |
| IGPFOFF01.elf-nemu | 6414 | 1 | `0x16` | `0x8003f000` | 1 | `valid=1, ftqPtr=0x10, ftqOffset=2` | — | 9 |
| IGPFOFF01.elf-nemu | 6415 | 1 | `0x16` | `0x8003f000` | 1 | `valid=0, ftqPtr=0x10, ftqOffset=2` | `0x8003efc4`（`isForVSnonLeafPTE=1`） | 2 |
| IGPFOFF06.elf-nemu | 6438 | 1 | `0x11` | `0x8003efc0` | 1 | — | — | 9 |
| IGPFOFF06.elf-nemu | 6439 | 1 | `0x12` | `0x8003f000` | 1 | — | — | 9 |
| IGPFOFF06.elf-nemu | 6448 | 1 | `0x17` | `0x8003f000` | 1 | `valid=1, ftqPtr=0x11, ftqOffset=2` | — | 9 |
| IGPFOFF06.elf-nemu | 6449 | 1 | `0x17` | `0x8003f000` | 1 | `valid=0, ftqPtr=0x11, ftqOffset=2` | `0x8003efc4`（`isForVSnonLeafPTE=1`） | 2 |

### IFU 关键周期

| run | cycle | f3_gpaddr | f3_isForVSnonLeafPTE | f3_exception_0 | f3_exception_1 | toBackend_gpaddrMem | 说明 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| IGPFOFF01.elf-nemu | 6404 | `0x8003efc0` | 1 | 0 | 2 | `wen=1, waddr=0x10, gpaddr=0x8003efc0, isForVSnonLeafPTE=1` | 向 GPAMem 写入错误基址 |
| IGPFOFF01.elf-nemu | 6405 | `0x8003f000` | 1 | 2 | 0 | `wen=1, waddr=0x11, gpaddr=0x8003f000, isForVSnonLeafPTE=1` | 后续槽位写入正确 PTE GPA |
| IGPFOFF01.elf-nemu | 6413 | `0x8003f000` | 1 | 2 | 2 | `wen=1, waddr=0x16, gpaddr=0x8003f000, isForVSnonLeafPTE=1` | 同一 fault 的后续端口继续写入 |
| IGPFOFF06.elf-nemu | 6438 | `0x8003efc0` | 1 | 0 | 2 | `wen=1, waddr=0x11, gpaddr=0x8003efc0, isForVSnonLeafPTE=1` | 向 GPAMem 写入错误基址 |
| IGPFOFF06.elf-nemu | 6439 | `0x8003f000` | 1 | 2 | 0 | `wen=1, waddr=0x12, gpaddr=0x8003f000, isForVSnonLeafPTE=1` | 后续槽位写入正确 PTE GPA |
| IGPFOFF06.elf-nemu | 6447 | `0x8003f000` | 1 | 2 | 2 | `wen=1, waddr=0x17, gpaddr=0x8003f000, isForVSnonLeafPTE=1` | 同一 fault 的后续端口继续写入 |

### Prefetcher 关键周期

| run | cycle | wayLookupWrite_gpf_gpaddr | wayLookupWrite_isForVSnonLeafPTE | s1_req_gpaddr | s1_req_isForVSnonLeafPTE | s1_itlb_exception_gpf |
| --- | --- | --- | --- | --- | --- | --- |
| IGPFOFF01.elf-nemu | 6347 | `0x8003efc0` | 1 | — | — | `gpf_0=0, gpf_1=1` |
| IGPFOFF01.elf-nemu | 6348 | `0x8003efc0` | 1 | `tmp_r_1=0x8003f000` | `tmp_r_1=1` | `gpf_1=1` |
| IGPFOFF01.elf-nemu | 6379 | `0x8003f000` | 1 | `tmp_r_1=0x8003f000` | `tmp_r_1=1` | `gpf_0=1, gpf_1=1` |
| IGPFOFF01.elf-nemu | 6380 | `0x8003f000` | 1 | `tmp_r=0x8003f000` | `tmp_r=1` | `gpf_0=1, gpf_1=1` |
| IGPFOFF06.elf-nemu | 6381 | `0x8003efc0` | 1 | — | — | `gpf_0=0, gpf_1=1` |
| IGPFOFF06.elf-nemu | 6382 | `0x8003efc0` | 1 | `tmp_r_1=0x8003f000` | `tmp_r_1=1` | `gpf_1=1` |
| IGPFOFF06.elf-nemu | 6413 | `0x8003f000` | 1 | `tmp_r_1=0x8003f000` | `tmp_r_1=1` | `gpf_0=1, gpf_1=1` |
| IGPFOFF06.elf-nemu | 6414 | `0x8003f000` | 1 | `tmp_r=0x8003f000` | `tmp_r=1` | `gpf_0=1, gpf_1=1` |

### 与异常 CSR 的闭合

- run1 cycle 6419：`mcause=0x14`、`mepc=0x80200000`、`mtval2=0x2000fbf1`、`mtinst=0x3000`。
- run2 cycle 6453：`scause=0x14`、`sepc=0x80200000`、`htval=0x2000fbf1`、`htinst=0x3000`、`mepc=0x801ff000`。
- 两条 run 中，GPAMem 对 `ftqPtr=0x10/0x11`、`ftqOffset=2` 的读取都在下一次 trap 前置入 `0x8003efc4`，与 CSR 写回值 `0x2000fbf1` 逐位一致；因此该错误值不是日志或参考模型产物，而是 RTL 内部偏移计算直接写入异常 CSR 的结果。
- 局限：PTW 宽窗口 `5000..6424` 仅观测到零散记录（如 cycle 6342 `hptw_resp_h_gpf=1`），不足以单独证明完整页表遍历与权限检查因果链；RTL 根因仍由 GPAMem/IFU/Prefetcher 波形与 RTL 源码行号交叉印证。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80200000 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x80200000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R1.C4 target_pc_in_waveform | `pass` | 在 12 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 6419 观察到 mcause=0x14, mepc=0x80200000 |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mtval2=0x2000fbf1 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80200000 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x80200000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R2.C4 target_pc_in_waveform | `pass` | 在 12 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 6453 观察到 scause=0x14, sepc=0x80200000 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：htval=0x2000fbf1 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- IGPFOFF01.elf-nemu R1.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x80200000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- IGPFOFF01.elf-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- IGPFOFF06.elf-nemu R2.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x80200000；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- IGPFOFF06.elf-nemu R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
