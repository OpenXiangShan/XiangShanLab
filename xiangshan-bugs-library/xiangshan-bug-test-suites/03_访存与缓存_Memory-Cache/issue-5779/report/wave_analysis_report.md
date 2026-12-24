# #5779 波形分析报告（consistent）

本报告对 issue #5779 的 RTL EMU 运行进行波形一致性核对。核心结论：目标 PC `0x800000c6` 的 `ld s2,0(a0)` 在波形中实际提交，并将错误值 `0x2222222222222222` 写入架构寄存器 `s2(x18)`；该值与 `emu.log` 的实际值及 difftest 差异报告一致，且与反汇编指令逐位一致，支撑 `bug_consistency.verdict = consistent`（置信度 `high`）。

## 分析方法与采样

- 工具：`wavekit 0.8.3`，读取器 `VcdReader`（完整 VCD 波形），通过 `load_waveform` 按 `TOP.clock` 上升沿（`posedge`）采样。
- 程序：`gvma_vmid_bits.bin`（`case/programs/bin/gvma_vmid_bits.bin`）。
- 运行：`gvma_vmid_bits-nemu`（`run/runs/gvma_vmid_bits-nemu/`），使用 commit `54944b0202f43034465e3609872cbd7f971eba96` 的精确匹配 EMU。
- 关键窗口：`run/wave/gvma_vmid_bits-nemu_window.vcd`（cycles `8943..9103`，time `17886..18206`），由自动脚本从完整波形派生 40 个 PC/CSR/UART 信号；文本事件摘录位于 `run/wave/text/gvma_vmid_bits-nemu_events.txt`。
- 深层追踪：自动分析完成后，使用相同 EMU、程序与参数重新采集完整波形（bytes `1778107309`，sha256 `72ed7b3fc757bd2d531de4b359791a7c9670cfe672ee6e7c4f4ff75d909e4103`），用 `wavekit 0.8.3 VcdReader` 补读 ROB 提交/写回与 `intRegFilePart0..3` 信号。重采集波形与原始捕获（bytes `1778107305`，sha256 `c11fdd75c43ec1ced1bdd3267cde70fab32ff9f02c2340a600c634dd425c5731`）仅 4 字节差异，程序行为、`instrCnt=107`、`cycleCnt=9050` 与 difftest 差异完全一致；深层追踪完成后重采集波形已删除，不进入交付包。

## 关键时间线（完整波形 cycle）

| cycle | PC | 指令 / 事件 | 架构可见结果与证据 |
| --- | --- | --- | --- |
| 8771 | `0x8000007c` | `00053403 ld s0,0(a0)` | 初始 G-stage load；`emu.log:38` 记录 `s0=0x1111111111111111` |
| 8836 | `0x80000094` | `62b00073 hfence.gvma zero,a1` | phase 1 干净 fence（运行时 `a1=1`，reserved 位为 0） |
| 8997 | `0x800000a0` | `00053483 ld s1,0(a0)` | 对照 load 提交，`rfwen=1`、`wdest=9`；`emu.log:51` 写回 `0x2222222222222222`（新页 `page_new`），控制路径正确 |
| 9063 | `0x800000ba` | `62b00073 hfence.gvma zero,a1` | phase 2 问题 fence；`emu.log:60` 记录此前 `a1=0x4001`（bit14 置位，VMID 字段仍为 1） |
| 9098 | — | ROB 写回端口 22 | `io_writeback_22_valid=1`、`bits_intWen=1`、`bits_pdest=78`、`bits_robIdx_value=77`、`bits_data_0=0x2222222222222222`；`intRegFilePart0..3.io_writePorts_7_wen=1`、`addr=78`、`data=0x2222` |
| 9099 | `0x800000c6` | `00053903 ld s2,0(a0)` | 目标 load 提交：`difftest_commit_valid=1`、`instr=0x00053903`、`rfwen=1`、`wdest=18`、`robIdx=77`、`isLoad=1`；ROB slot 0 `io_commits_info_0_commit_w=1`、`debug_ldest=18`、`debug_pdest=78`；`emu.log:64` 记录 `dst 18 data 2222222222222222` |
| 9099 起 | — | 寄存器堆读回 | `intRegFilePart0..3.io_debug_all_rdata_78` 在 cycle 9099..9103 均为 `0x2222`（cycle 9098 前为旧值 `0xff12/0xbcc5/0x46a3/0x2e43`） |
| difftest | `0x00800000c6` | s2 差异 | `emu.log:189`：`right = 0x3333333333333333`（NEMU / 规范期望），`wrong = 0x2222222222222222`（DUT 实际） |

周期编号与关键窗口 `cycles 8943..9103` 对齐；8771 与 8836 来自完整波形中同一运行的更早指令。

## 指令位与反汇编核对

- 反汇编 `case/programs/disasm/gvma_vmid_bits.disasm:64`：`800000c6: 00053903 ld s2,0(a0)`。
- 波形 `rob.difftest_commit_instr` 在 cycle 9099 为 `0x00053903`，`rob.io_commits_info_0_debug_pc` 为 `0x800000c6`，与反汇编逐位一致。
- 控制路径 `ld s1,0(a0)` 在 `0x800000a0` 的指令位为 `00053483`，与 cycle 8997 波形 `difftest_commit_instr=0x53483` 一致；其写回值 `0x2222...` 说明干净 `HFENCE.GVMA`（`rs2=1`）确实使旧映射失效并重新取到 `page_new`。
- 问题路径 `ld s2,0(a0)` 重取时仍得到旧页 `page_new` 的 `0x2222...`，而非更新后 PTE 指向的 `page_third`（`0x3333...`），说明 `rs2=0x4001` 的 `HFENCE.GVMA` 未使 VMID=1 的旧 TLB 项失效。

## Chisel 源码出处与机制解释

以下 RTL 出处来自 issue 记录与 commit `54944b0202f43034465e3609872cbd7f971eba96` 源码审查（详见 `case/issue.json` 的 `rtl_evidence`）：

- `src/main/scala/xiangshan/backend/fu/Fence.scala:68-74`：`HFENCE.GVMA` 将 `rs2` 低位直接复制进 `SfenceBundle.id`，未屏蔽保留的高位。
- `src/main/scala/xiangshan/Bundle.scala:594-604`（`id` 在 line 600）：`SfenceBundle.id` 为 16 位，能够承载 bit14，而规范要求 `VMIDLEN=14` 的实现忽略 bit14 及以上保留位。
- `src/main/scala/xiangshan/common/Parameters.scala:81-82`：`AsidLength=16`、`VmidLength=14`。
- `src/main/scala/xiangshan/cache/mmu/TLBStorage.scala:268-276`（line 274）与 `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1201-1238`：TLB/页表缓存按 VMID 比较与哈希失效；`rs2=0x4001` 被截断为 16 位后仍保留 bit14，与表项 `vmid=1` 不匹配，导致目标条目未被失效。
- `emu.log:10-13` 的 `l1tlb resp test` 告警（`REF commits ppn 0x8000c, DUT commits ppn 0x8000b`）与波形中目标 load 返回旧页值一致，交叉支持旧映射仍被命中的判断。
- 修复提交 `ad21e8099ed6a16daa4858c29e300435abd56606`（PR #5788，`Fence.scala`）按 `VmidLength` 对 `HFENCE.GVMA` 的 rs2 做掩码；该提交不属于本次复现运行所用的 RTL commit。以上源码结论用于解释已观察到的架构错误结果，未在本次波形中逐周期采集 TLB/PageTableCache 内部条目比较信号。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`
- 矛盾项：无

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x800000c6`，来源 `cli:--target-pc` |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/gvma_vmid_bits.disasm:64` 为 `00053903 ld s2,0(a0)` |
| C4 target_pc_in_waveform | `pass` | 关键窗口在 11 个 ROB 提交槽事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 本程序未触发 trap，trap CSR 未更新；不适用于本案例，非矛盾 |
| C6 reported_actual_matches_waveform | `pass` | 波形 cycle 9098 写回端口 22 将 `0x2222222222222222` 写入 p78/ROB 77，寄存器堆分片于 cycle 9099 起读回 `0x2222`，与 `emu.log:64` 的 `data 2222222222222222` 和 `emu.log:189` 的 `wrong` 值一致 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行且不以 UART 判定；不适用于本案例，非矛盾 |

通过项为 C1、C2、C3、C4、C6，共 5 项，满足 `consistent` 与 `high` 置信度条件。未验证项集中在不适用于本案例的 trap/UART 检查，以及未逐周期展开的 TLB 内部失效比较信号；不存在已证实的反证。

## 覆盖范围与限制

- 覆盖：当前选中程序 `gvma_vmid_bits.bin`，cycle `8943..9103` 窗口的 40 个自动信号，以及完整波形中 cycle `8771..9103` 的关键提交/写回/寄存器堆深层信号。
- 未覆盖：未逐周期展开 TLBStorage/PageTableCache 内部条目命中与失效比较；未读取非相关流水线模块。
- 详细结论与证据同时记录在 `report/wave_analysis.json`、`run/wave/wave_manifest.json` 与 `run/result.json:wave`。

## 完整波形与交付窗口

- 完整波形 `run/wave_full/gvma_vmid_bits-nemu.vcd` 仅用于分析；分析/报告完成后已清理（含深层追踪重采集文件），各记录保留路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 元数据，不进入 deliver、manifest 或 SHA256SUMS。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD、事件摘录与 `wave_manifest.json`，随交付包交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。
