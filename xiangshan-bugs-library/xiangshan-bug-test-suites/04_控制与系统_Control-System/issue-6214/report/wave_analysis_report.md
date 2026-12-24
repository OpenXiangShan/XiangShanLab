# #6214 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析 `run/wave_full/` 下的完整波形，并按 `TOP.clock` 上升沿采样；自动分析后另做人工 wavekit 深度追踪，定位 `LoadUnit` s1 触发器比较链路。所有证据均来自本包内程序、日志、波形及 RTL 提交源码。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 主程序目标 PC：`0x800000c8`（`ld t0,0(a0)`，反汇编 `00053283`）
- 对照组目标 PC：`0x80000098`（`ld t0,0(a0)`，反汇编 `00053283`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/pm-load-trigger-len16-selfcheck_window.vcd`（cycles `8339..8678`）
- 关键窗口波形：`run/wave/trigger-control-untagged-selfcheck_window.vcd`（cycles `8313..8602`）
- 完整波形：`run/wave_full/pm-load-trigger-len16-selfcheck.vcd`（cycles 0..8678，1,703,607,870 bytes，SHA256 `e02a062d462127d4a86c59c3e9d1519efae632bf92b86b0b949849587f9e0ef6`；用于分析；报告完成后清理并保留元数据，不进入 deliver）
- 完整波形：`run/wave_full/trigger-control-untagged-selfcheck.vcd`（cycles 0..8600，1,684,237,088 bytes，SHA256 `46a5dfce5921842b293de5283fdc51be7f12da16e9eaa2af1f0ecda1f1a92553`；用于分析；报告完成后清理并保留元数据，不进入 deliver）

## 方法与覆盖范围

- 分析工具：wavekit 0.8.3，自动脚本 `scripts/wave_analyze.py` 生成确定性检查与关键窗口，随后对完整 VCD 做人工深度追踪（信号路径含 `inner_LoadUnit_2`、`.loadTrigger`、ROB commit、CSR、TLB PMM）。
- 程序：`pm-load-trigger-len16.bin`（主复现），`trigger-control-untagged.bin`（PMM=0 未加标签对照组）。
- 已读取信号：自动覆盖 ROB debug PC、CSR/HCSR、UART、`TOP.clock` 共 40 个信号；人工追踪额外读取 `s1_valid`、`s1_fire_probe`、`s1_in_r_uop_pc`、`s1_in_r_vaddr`、`io_tlb_resp_bits_fullva`、`loadTrigger.tdataVec_io_fromLoadStore_vaddr`、`loadTrigger...tdata2`、`loadTrigger.tiggerVaddrHit_0`、`triggerCanFireVec_0`、`triggerFireVec_0`、`breakPointExp`、`s1_trigger_breakpoint`、`io_ldout_bits_data/paddr/vaddr`、ROB commit 与 `io_commits_isCommit`、`io_ooo_to_mem_tlbCsr_pmm_mseccfg`、`mstatus/mtvec/mcause/mepc/mtval`。
- 时间窗口：主运行 cycles `8339..8678`（time `16678..17356`）；对照组 cycles `8313..8602`（time `16626..17204`）。完整轨迹分析覆盖前序触发器编程与整个目标 load 生命周期。

## 主运行逐阶段因果追踪（pm-load-trigger-len16-selfcheck）

1. 配置阶段：波形中 `mseccfg.PMM` 生效值为 `3`（PMLEN16），`mstatus=0xa00000008`（MIE=1），`mtvec=0x80000100`，PMP/触发器回读通过；目标 load PC `0x800000c8` 在 `s1_in_r_uop_pc` 可追踪，随后多次进入 LoadUnit s1（cycles 8573、8593、8613、8633、8653，`s1_valid=1`、`s1_fire_probe=1`）。
2. 地址生成：目标 load 的 `s1_in_r_vaddr[49:0] = 0x0003000080001030`（带标签 `&cell | 0x0003000000000000`，tag bits 49:48=0b11）；TLB 按 PMM=PMLEN16 掩码后输出 `io_tlb_resp_bits_fullva[63:0] = 0x80001030`（与数据地址 `0x80001030` 一致，无 page fault）。
3. 触发器比较：`loadTrigger.tdataVec_io_fromLoadStore_vaddr[49:0] = 0x0003000080001030`（原始 `s1_vaddr`，未使用 TLB 掩码后的 `fullva`），`tdata2 = 0x80001030`，`load=1`、`matchType=0(EQ)`、`tEnableVec_0=1`、`triggerCanRaiseBpExp=1`。`TriggerCmp` 对原始低 50 位做 EQ 比较，结果 `tiggerVaddrHit_0=0`、`triggerCanFireVec_0=0`、`triggerFireVec_0=0`、`fireBreakpointExpVec_0=0`、`breakPointExp=0`、`s1_trigger_breakpoint=0`。
4. 访存与提交：LoadUnit 输出 `io_ldout_bits_data[63:0] = 0x1122334455667788`（cycles 8635、8655），`debug_paddr=0x80001030`，`debug_vaddr=0x0003000080001030`；目标指令 `pc=0x800000c8`、`instr=0x00053283` 于 cycle 8657 真正提交（`isCommit=1`），随后提交 `0x800000e0..0x800000fc`，并在 cycle 8675 提交 `0x80000300`（`bug_triggered`，`instr=0x0000006b`）。全窗口 `mcause=0`、`mepc=0`、`mtval=0`，未进入 trap_handler。

这与 RTL 源码一致：提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` 下 `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1137` 将 `loadTrigger.io.fromLoadStore.vaddr` 赋为原始 `s1_vaddr`（line 941-943 拼接自 `s1_in.vaddr`），而指针掩码后的地址已在 line 1011 的 `s1_out.fullva` 中可用；`src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249` 的 `TriggerCmp` 比较 `data(VAddrBits-1,0)`（VAddrBits=50，含 tag bits 49:48），因此 `0x3000080001030[49:0]` 与 `0x80001030` 不相等；`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:290-295` 据此生成 `triggerHitVec`。上游修复 commit `130149fc5f9547e735e8f1b647790d9409ff7e88` 将 LoadUnit:1137 改为 `s1_vaddr -> s1_out.fullva`、StoreUnit:347 改为 `s1_in.vaddr -> s1_fullva`。

## 对照组逐阶段因果追踪（trigger-control-untagged-selfcheck）

1. `mseccfg.PMM=0`，`tdata2=0x80001030`，`tdata1=0x6000000000000041`，`mstatus=0xa00000008`（MIE=1），`mtvec=0x800000a0`。
2. 目标 load PC `0x80000098` 在 LoadUnit s1 出现（cycles 8462、8546）：`s1_in_r_vaddr = 0x80001030`，`io_tlb_resp_bits_fullva = 0x80001030`，`loadTrigger.tdataVec_io_fromLoadStore_vaddr = 0x80001030`，等于 `tdata2`；`tiggerVaddrHit_0=1`、`triggerCanFireVec_0=1`、`triggerFireVec_0=1`、`fireBreakpointExpVec_0=1`、`breakPointExp=1`、`s1_trigger_breakpoint=1`。
3. 断点异常在 cycle 8557 生效：`mcause=0x3`、`mepc=0x80000098`、`mtval=0x80001030`、`mstatus=0x40a00001880`，进入 `trap_handler=0x800000a0`，最终到达 `spec_passed 0x80000100`。对照组证明触发器编程、M 模式断点使能与 `TriggerCmp` EQ 比较本身工作正常，主运行缺失完全由比较地址未做 PMM 归一化导致。

## 架构与 difftest 状态

- 主运行：`Core 0: HIT GOOD TRAP at pc = 0x80000300`，`instrCnt=97, cycleCnt=8623`；`--no-diff` 自检模式下程序通过 marker PC 报告缺陷命中；波形核对无 trap、load 返回值正确、目标指令提交并到达 `bug_triggered`。
- 对照组：`Core 0: HIT GOOD TRAP at pc = 0x80000100`，`instrCnt=83, cycleCnt=8547`；波形核对 cycle 8557 断点异常 CSR 与 `mepc` 一致。

## 信号来源与窗口说明

- 关键窗口为从完整波形派生所选信号的 VCD（`run/wave/`，非二进制截断）；完整波形原始路径与 SHA256 见 `run/wave/wave_manifest.json` 与清理元数据。
- 事件摘录 `run/wave/text/*_events.txt` 为派生文本；自动事件列表直接匹配 ROB debug PC，未按 commitValid 门控，人工追踪使用 `io_commits_isCommit` 与 `commitValid` 核对真实提交 cycle。
- RTL 源码引用基于提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` 的 `git show` 内容（源码路径为仓库相对路径）。

## 关键事件

### R1.W1 [pm-load-trigger-len16-selfcheck] 目标 PC 0x800000c8 在波形中被观察到

- `cycle=8489..` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_*_debug_pc[49:0]` = `0x800000c8`（stage=rob_commit match=exact；人工追踪确认真实提交在 cycle 8657）
- `cycle=8573/8593/8613/8633/8653` LoadUnit `s1_in_r_uop_pc[49:0]` = `0x800000c8`（s1_valid=1）

### R1.W4 [pm-load-trigger-len16-selfcheck] 目标 PC 与反汇编指令对应

- `case/programs/disasm/pm-load-trigger-len16.disasm`：`800000c8: 00053283 ld t0,0(a0)`

### R1.W5 [pm-load-trigger-len16-selfcheck] 主运行触发器比较使用原始带标签 vaddr

- `cycle=8573` `s1_in_r_vaddr[49:0]` = `0x0003000080001030`；`io_tlb_resp_bits_fullva[63:0]` = `0x80001030`
- `cycle=8573` `loadTrigger.tdataVec_io_fromLoadStore_vaddr[49:0]` = `0x0003000080001030`；`tdata2[63:0]` = `0x80001030`
- `cycle=8573` `tiggerVaddrHit_0=0`、`triggerCanFireVec_0=0`、`triggerFireVec_0=0`、`fireBreakpointExpVec_0=0`、`breakPointExp=0`、`s1_trigger_breakpoint=0`
- `cycle=8573` `io_ooo_to_mem_tlbCsr_pmm_mseccfg[1:0]=3`；`tdataVec_io_fromCsrTrigger_tdataVec_0_load=1`、`matchType=0`、`tEnableVec_0=1`、`triggerCanRaiseBpExp=1`

### R1.W6 [pm-load-trigger-len16-selfcheck] 无 trap、load 返回期望值并到达 bug_triggered

- `cycle=8635/8655` `io_ldout_bits_data[63:0]` = `0x1122334455667788`；`debug_paddr=0x80001030`；`debug_vaddr=0x0003000080001030`
- `cycle=8657` ROB `isCommit=1` lane 0 PC=`0x800000c8` instr=`0x00053283`
- `cycle=8675` 提交 PC=`0x80000300` (`bug_triggered`) instr=`0x0000006b`
- 全窗口 `mcause/mepc/mtval=0`

### R2.W1/R2.W4 [trigger-control-untagged-selfcheck] 目标 PC 与反汇编对应

- `cycle=8463..` ROB debug PC `0x80000098`；人工追踪目标 load 在 cycles 8462/8546 处于 LoadUnit s1
- `case/programs/disasm/trigger-control-untagged.disasm`：`80000098: 00053283 ld t0,0(a0)`

### R2.W5 [trigger-control-untagged-selfcheck] 未加标签地址命中触发器并产生 breakpointExp

- `cycle=8462/8546` `s1_in_r_vaddr[49:0]` = `0x80001030`；`loadTrigger.tdataVec_io_fromLoadStore_vaddr[49:0]` = `0x80001030`；`tdata2=0x80001030`；`pmm_mseccfg=0`
- `cycle=8546` `tiggerVaddrHit_0=1`、`triggerCanFireVec_0=1`、`triggerFireVec_0=1`、`fireBreakpointExpVec_0=1`、`breakPointExp=1`、`s1_trigger_breakpoint=1`

### R2.W2 [trigger-control-untagged-selfcheck] trap/CSR 状态更新

- `cycle=8557` `mcause=0x3`、`mepc=0x80000098`、`mtval=0x80001030`、`mstatus=0x40a00001880`、`mtvec=0x800000a0`、`privilegeMode=0x3`

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x800000c8 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | `case/programs/disasm/pm-load-trigger-len16.disasm` 800000c8: 00053283 ld t0,0(a0) |
| R1.C4 target_pc_in_waveform | `pass` | 波形事件中观察到目标 PC，人工追踪确认 s1 与真实提交 cycle |
| R1.C5 trap_mepc_matches_target | `unknown` | 主运行按缺陷行为未触发 trap：全窗口 mcause/mepc/mtval 保持 0 |
| R1.C6 reported_actual_matches_waveform | `pass` | issue 实际行为（raw vaddr 未掩码未命中触发器、load 正常完成）与波形一致 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用；程序以 marker PC 自检 |
| R1.C8 trigger_compare_uses_raw_vaddr | `pass` | loadTrigger 比较输入 0x0003000080001030 != tdata2 0x80001030，hit/fire/breakPointExp=0 |
| R1.C9 no_trap_load_completes_bug_marker | `pass` | load 返回 0x1122334455667788，目标提交@8657，bug_triggered@8675 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x80000098 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | `case/programs/disasm/trigger-control-untagged.disasm` 80000098: 00053283 ld t0,0(a0) |
| R2.C4 target_pc_in_waveform | `pass` | 波形事件中观察到目标 PC，人工追踪确认 s1 |
| R2.C5 trap_mepc_matches_target | `pass` | 在 cycle 8557 观察到 mcause=0x3, mepc=0x80000098 |
| R2.C6 reported_actual_matches_waveform | `pass` | 对照组命中触发器并正确进入断点异常，与预期行为一致 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用；程序以 marker PC 自检 |
| R2.C8 trigger_hit_and_fire_untagged | `pass` | 比较地址 0x80001030 == tdata2，hit/fire/breakPointExp=1 |
| R2.C9 trap_cause_epc_mtval_matches_target | `pass` | cycle 8557 mcause=0x3, mepc=0x80000098, mtval=0x80001030 |

### 未验证项

- pm-load-trigger-len16-selfcheck R1.C5：缺陷路径不触发 trap，mcause/mepc/mtval 保持 0，未进入 trap_handler（符合缺陷行为，非因果链缺口）
- 两个 run 的 R1.C7/R2.C7：波形 UART 信号不可用；程序通过 marker PC 自检
- StoreUnit `storeTrigger` 对称缺陷（line 347）仅由 RTL 源码与上游修复确认，本包未运行 store 触发程序
- 深度追踪聚焦目标 load 的 s1/trigger/TLB/ROB/CSR 关键信号，未覆盖所有无关流水级

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后已清理以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 自动分析与人工深度追踪结论一致：主运行比较使用未掩码原始虚拟地址导致漏触发，对照组同一触发器正常命中并产生断点异常。
