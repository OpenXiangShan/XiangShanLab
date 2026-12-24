# #7266 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x10000041e`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro.bin-nodiff_window.vcd`（cycles `88545..91545`）
- 关键窗口波形：`run/wave/repro.bin-nemu_window.vcd`（cycles `88545..91545`）
- 关键窗口波形：`run/wave/repro.bin-spike_window.vcd`（cycles `643..1143`）
- 关键窗口波形：`run/wave/repro.bin-nodiff_causal_window.vcd`（cycles `102180..102215`，人工因果窗口）
- 关键窗口波形：`run/wave/repro.bin-nemu_causal_window.vcd`（cycles `102180..102208`，人工因果窗口）
- 完整波形：`run/wave_full/repro.bin-nodiff.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/repro.bin-nemu.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 完整波形：`run/wave_full/repro.bin-spike.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）

## 覆盖范围

- 程序：repro.bin
- 时间窗口：cycles `88545..91545`，time `177090..183090`
- 时间窗口：cycles `88545..91545`，time `177090..183090`
- 时间窗口：cycles `643..1143`，time `1286..2286`
- 时间窗口（人工因果）：cycles `102180..102215`，time `204360..204430`（nodiff）
- 时间窗口（人工因果）：cycles `102180..102208`，time `204360..204416`（nemu）
- 已读取信号数：40

## 未覆盖 / 未验证项

- 已分析所选的全部 3 个 run
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [repro.bin-nodiff] 目标 PC 0x10000041e 在波形中被观察到

- `cycle=88695` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88696` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88697` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88698` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88699` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88700` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88701` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88702` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88703` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88704` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88705` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88706` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）

### R1.W2 [repro.bin-nodiff] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=102204` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xc, mepc=0x10000041e, mstatus=0x40a00000800, mtval=0x100000420, mtvec=0x80000244, privilegeMode=0x3, satp=0x8000000000080011, sstatus=0x200000000, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`

### R2.W1 [repro.bin-nemu] 目标 PC 0x10000041e 在波形中被观察到

- `cycle=88695` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88696` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88697` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88698` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88699` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88700` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88701` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88702` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88703` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88704` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88705` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）
- `cycle=88706` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x10000041e`（stage=rob_commit match=exact）

### R2.W2 [repro.bin-nemu] 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=102204` `csr.mcause,mepc,mstatus,mtval,privilegeMode` = `hstatus=0x200000000, mcause=0xc, mepc=0x10000041e, mstatus=0x40a00000800, mtval=0x100000420, mtvec=0x80000244, privilegeMode=0x3, satp=0x8000000000080011, sstatus=0x200000000, vsscratch=0x5966f766ade8d3d3, vsstatus=0x200000000`


### M1 [repro.bin-nodiff] cycle 102192 flush 与阻塞 iTLB 请求重合，TLB 伪造 pf.instr/pbmt=0 响应

- 人工因果窗口 `run/wave/repro.bin-nodiff_causal_window.vcd`（cycles `102180..102215`，含 `IPrefetch`/`iTLB`/`IFU`/`backend redirect` 额外信号；文本摘录 `run/wave/text/repro.bin-nodiff_causal_events.txt`）显示：
  - `cycle=102192`：`prefetcher.s1_valid=1`、`s1_flush=1`、`from_bpu_s1_flush_probe=1`、`io_flushFromBpu_s3_valid=1`、`io_itlbFlushPipe=1`；`itlb.io_flushPipe_0/1/2=1`；`itlb.req_out_v_2=1`、`req_out_2_vaddr=0x100000420`；`ifu.needResend=1`。
  - 同周期 `itlb.io_requestor_2_resp_valid=1`、`resp_ready=1`、`resp_bits_excp_0_pf_instr=1`、`resp_bits_pbmt_0=0`、`resp_bits_paddr_0=0x80020420`；`ifu.tlb_exception=1`。
  - `cycle=102193`：`ifu.mmio_exception=1`，`mmio_state=0xa`；`cycle=102194` 状态继续变化，`cycle=102195` 回到 `0x0`。
- 结论：这是整段波形中唯一一次 `itlbFlushPipe` 与阻塞端口 `req_out_v_2` 及 `needResend` 重合的周期，直接对应 `TLB.scala:701-714` 在 `flush_pipe` 下强制返回 `pf.instr=1`、`pbmt=0` 的路径。

### M2 [repro.bin-nodiff] cycle 102204 trap CSR 提交错误 page fault

- `cycle=102204` CSR 更新：`mcause=0xc`、`mepc=0x10000041e`、`mtval=0x100000420`、`mstatus=0x40a00000800`、`privilegeMode=0x3`。
- `cycle=102205`：`backend.io_frontend_toFtq_redirect_valid=1`、`redirect_target=0x80000244`（`mtvec`）；`cycle=102207` CSR 写入有效。
- 与 `--no-diff` 日志 L1-L2 的 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001` 一致。

### M3 [repro.bin-nemu] 同一因果链

- 人工因果窗口 `run/wave/repro.bin-nemu_causal_window.vcd`（cycles `102180..102208`，文本摘录 `run/wave/text/repro.bin-nemu_causal_events.txt`）在 `cycle=102192` 观察到与 nodiff 相同的 `io_itlbFlushPipe=1`、`req_out_v_2=1`、`needResend=1`、`resp_bits_excp_0_pf_instr=1`、`resp_bits_pbmt_0=0`、`resp_bits_paddr_0=0x80020420`，在 `cycle=102204` 观察到相同 trap CSR 更新（`mcause=0xc`、`mepc=0x10000041e`、`mtval=0x100000420`、`mstatus=0x40a00000800`）。NEMU 路在更早的提交 PC `0x010000040e` 因 difftest 分叉 ABORT，但该因果事件在 ABORT 前已完整发生。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x10000041e 来源：case/issue.json:failing_pc |
| R1.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x10000041e；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R1.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `pass` | 在 cycle 102204 观察到 mcause=0xc, mepc=0x10000041e |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0xc, mepc=0x10000041e, mtval=0x100000420 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x10000041e 来源：case/issue.json:failing_pc |
| R2.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x10000041e；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R2.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 102204 观察到 mcause=0xc, mepc=0x10000041e |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0xc, mepc=0x10000041e, mtval=0x100000420, mstatus=0x40a00000800 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x10000041e 来源：case/issue.json:failing_pc |
| R3.C3 target_pc_in_disasm | `unknown` | 反汇编中未找到 PC 0x10000041e；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾 |
| R3.C4 target_pc_in_waveform | `unknown` | 已读取的 decode/rename/ROB/IBuffer PC 信号中未观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R3.C6 reported_actual_matches_waveform | `unknown` | 未能在波形中完整核对该 issue 的实际行为：mcause 在波形 CSR 快照中无可比较值; mepc 在波形 CSR 快照中无可比较值; mtval 在波形 CSR 快照中无可比较值 |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- repro.bin-nodiff R1.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x10000041e；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- repro.bin-nodiff R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- repro.bin-nemu R2.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x10000041e；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- repro.bin-nemu R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- repro.bin-spike R3.C3 target_pc_in_disasm: 反汇编中未找到 PC 0x10000041e；该 PC 可能位于取指或页表访问故障边界，反汇编缺失本身不作为矛盾
- repro.bin-spike R3.C4 target_pc_in_waveform: 已读取的 decode/rename/ROB/IBuffer PC 信号中未观察到目标 PC
- repro.bin-spike R3.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- repro.bin-spike R3.C6 reported_actual_matches_waveform: 未能在波形中完整核对该 issue 的实际行为：mcause 在波形 CSR 快照中无可比较值; mepc 在波形 CSR 快照中无可比较值; mtval 在波形 CSR 快照中无可比较值
- repro.bin-spike R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 自动窗口以最早目标 PC 事件 cycle 88695 为锚，覆盖 cycles 88545..91545；人工补充因果窗口 cycles 102180..102215（nodiff）与 102180..102208（nemu），包含 IPrefetch/iTLB/IFU/backend redirect 额外信号，覆盖 cycle 102192 因果事件与 cycle 102204 trap CSR 更新。
- C3 `target_pc_in_disasm=unknown`：反汇编按物理地址布局，目标 PC `0x10000041e` 为虚拟地址（对应 PA `0x8002041e` 的 `ret`），不是反汇编缺失导致的矛盾。
- C7 `uart_matches_run_result=unknown`：程序无 RESULT 自检行，且波形 UART 信号未匹配到可比较文本；程序输出由 `run/runs/repro.bin-nodiff/emu.log` L1-L2 提供。
- `mmio_state` 数字编码（观测到 `0x5`→`0xa`→`0xb`→`0x0`）未在规范或源码注释中定义为公开枚举，仅按波形值记录，不将其名称作为结论依据。
