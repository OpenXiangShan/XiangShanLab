# #7306 波形分析 · PASS

## 结论摘要

- 波形分析状态：`status = pass`；缺陷一致性判定：`bug_consistency.verdict = consistent`，置信度 `high`。
- 分析工具：`wavekit 0.8.3` 的 `VcdReader` 解析/查询波形；时钟 `TOP.clock`，采样边沿 `posedge`。
- 分析范围：3 个 run（`vload-need-gpa-livelock.bin-nemu`、`control-elem3.bin-nemu`、`control-no-young.bin-nemu`）的完整波形 `run/wave_full/`，以及由选定信号派生的关键窗口 `run/wave/*_window.vcd`。
- 核心结论：波形证据与 issue 描述及 `run/result.json` 的判定一致——主 run 在目标指令 `0x800015b8`（`vlse16.v v4,(t6),s9`）上发生永久 livelock：目标 PC 进入 ROB commit-info `debug_pc` 但从未产生 `commitValid`，最后一条提交为 cycle 54955 的 `0x800015b0`，此后 15,006 周期无提交、无目标 trap、无 UART；CSR 自 cycle 54110 起冻结为 difftest 报告的 RTL 实际值。两个对照 run 在目标指令上正确 trap（`mcause=0x15`, `mepc=0x800015b8`）并输出完整预期 UART 行。
- 一致性检查：23 项检查中 22 项 `pass`，1 项 `unknown`（主 run `R1.C5 trap_mepc_matches_target`，因缺陷 RTL 在目标指令上从不 trap，不存在可比的 target xepc；该缺失本身即 livelock 缺陷表现）；`contradictions` 为空。

## 方法与信号来源

- 工具与读取方式：`wavekit 0.8.3` `VcdReader`，`clock=TOP.clock`，`sample_on_posedge=True`。自动脚本 `scripts/wave_analyze.py` 生成关键窗口与初始 C1-C7 检查；随后按 `references/07-wavekit-instruction-trace.md` 在 `run/wave_full/` 全量波形上人工深度复核，读取额外提交握手信号并在全量波形上核对 UART 字符流。
- 完整波形（仅用于分析，不在 `deliver/` 中）：
  - `run/wave_full/vload-need-gpa-livelock.bin-nemu.vcd`：18,754,587,654 bytes，SHA256 `84f634a811f98f27f2160f54afb93d2e92a7b76a0f4cc2035d22f40e64297b2c`，`complete=true`。
  - `run/wave_full/control-elem3.bin-nemu.vcd`：16,773,863,256 bytes，SHA256 `a82dda4fae55f750b2f9beec3e333b08a1c361138f21ad34ea4ced9bcd253a13`，`complete=true`。
  - `run/wave_full/control-no-young.bin-nemu.vcd`：16,733,087,162 bytes，SHA256 `b8aff4ea0f2610181e92087bdf05c4979295e28b8c92ca1b3b1682e1940fe2f1`，`complete=true`。
- 派生关键窗口 `run/wave/`：
  - `run/wave/vload-need-gpa-livelock.bin-nemu_window.vcd`（cycles 53829..55263，81,742 bytes，SHA256 `da4cbb1908e546885ccb5ae32204950ebfd88fd5ca045f798873d968969938a2`）
  - `run/wave/control-elem3.bin-nemu_window.vcd`（cycles 53846..55562，108,092 bytes，SHA256 `fa0fb2031229d9ff6c5cdaccf3f7003933cdc3ed572aa291e0ec4e9bb4576d72`）
  - `run/wave/control-no-young.bin-nemu_window.vcd`（cycles 53829..55392，94,594 bytes）
- 信号来源（共 58 个，详见 `report/wave_analysis.json:covered.signals`）：
  - ROB 提交信息：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_{0..7}_debug_pc[49:0]`、`...io_commits_commitValid_{0..7}`、`...io_commits_info_{0..7}_commit_v`、`...io_exception_valid`、`...io_redirect_valid`。
  - 架构 CSR：`TOP.SimTop.endpoint.csr.io_bits_{mcause,mepc,mstatus,mtval,mtvec,privilegeMode,satp,scause,sepc,sstatus,stval,stvec}`、`TOP.SimTop.endpoint.hcsr.io_bits_{hedeleg,hgatp,hideleg,hstatus,htinst,htval,mtinst,mtval2,virtMode,vsatp,vscause,vsepc,vsscratch,vsstatus,vstval,vstvec}`。
  - UART：`TOP.SimTop.difftest_uart_out_valid`、`TOP.SimTop.difftest_uart_out_ch[7:0]`。
  - 时钟：`TOP.clock`。
- 未导出的信号：`v4_low`、`vstart` 不在波形信号集合中；`LoadQueueReplay`、`VLSplitBuffer`、`VirtualLoadQueue`、`VMergeBuffer`、`Repeater`、`TLB` 等内部微架构状态信号未导出；波形也未导出指令码信号。因此内部因果链依据 Chisel 源码与架构可见行为推断，未在波形中逐信号证明。

## 目标指令与反汇编

- 目标 PC：`0x800015b8`，来源 `cli:--target-pc`；`run/result.json:run_targets` 三个 run 均为 `0x800015b8`。
- 反汇编 `case/programs/disasm/vload-need-gpa-livelock.disasm`：`800015b8: 0b9fd207 vlse16.v v4,(t6),s9`（`target_vld_head`），与 issue 的 `triggering_instruction_pc` 一致。
- 主 run 的 difftest 报错 PC 为 `0x800015d4`（`ld zero,0(a3)`，48 条年轻标量 load 之一），与 issue 的 `failing_pc` 一致。
- 说明：波形只导出 PC 信号，未导出指令码，故未做指令位逐位比对；反汇编指令位与源码/二进制一致由程序构建与反汇编文件保证。

## 逐 run 时间线与波形证据

### R1：`vload-need-gpa-livelock.bin-nemu`（主复现）

- 波形总长 cycles 0..69961（69,962 个 posedge 样本）；`emu.log` L193-L194：`ABORT at pc = 0x800015d4`，`instrCnt = 144,282, cycleCnt = 69,907`。
- warmup GPF：`exception_valid` 仅在 cycle 0 与 cycle 53975 置位。CSR 在 cycle 53979 观察到 warmup trap 快照：`mcause=0x15`、`mepc=0x800013c8`、`mstatus=0x800004ca00000e00`、`mtval=0xc0004000`、`mtval2=0x30001000`、`privilegeMode=0x3`、`virtMode=0x0`；随后 `mepc` 在 cycle 54102 变为 `0x800013cc`，`mstatus/privilegeMode/virtMode` 在 cycle 54110 变为 `0x8000004a00000680/0x1/0x1`（返回 VS 模式继续执行）。这些是 `vs_warmup` 的合法 GPF（`0x800013cc` 对应 warmup `ld` 之后的指令地址），不是目标指令 trap。
- 目标指令进入 ROB：`rob.io_commits_info_*_debug_pc` 在 cycles 54939..54954 共 21 个事件命中 `0x800015b8`（`R1.C4`）。`debug_pc` 是 commit-info 的 PC 字段，不受 `commitValid` 门控。
- 实际提交停止：`commitValid` 各 lane 最后事件为 cycle 54955 lane0、`pc=0x800015b0`（`commit group [15]: pc 00800015b0 cmtcnt 2 <--`，`emu.log` L29）；cycles 54956..69961 共 15,006 周期没有任何 `commitValid`。目标 `0x800015b8` 从未产生 `commitValid`（`R1.C9`）。
- 无 trap / 无 UART：`exception_valid` 除 cycle 0/53975 外无置位，目标指令从未进入 trap；`difftest_uart_out_valid` 在整个 0..69961 周期 nonzero=0，与 `emu.log` 无 UART 输出一致（`R1.C7`）。
- CSR 最终 stuck 状态：cycles 54200、54900、55263、69900 采样一致：`mcause=0x15`、`mepc=0x800013cc`、`mstatus=0x8000004a00000680`、`mtval=0xc0004000`、`mtval2=0x30001000`、`privilegeMode=1`、`virtMode=1`；cycle 54110 之后 CSR 无任何变化（`R1.C6`）。这与 `emu.log` L187-L192 的 difftest `wrong` 侧值完全一致：`mode wrong=0x1`、`mstatus wrong=0x8000004a00000680`、`mepc wrong=0x800013cc`、`v wrong=0x1`；`right` 侧为 NEMU 期望值（`mode=0x3`, `mstatus=0x800004ca00000e00`, `mepc=0x800015b8`, `v=0x0`, `v4_low=0`, `vstart=4`）。
- 结论：波形直接证明主 run 在目标指令处形成“目标 PC 在 ROB 头/commit-info 可见但无提交、无 trap、无 UART、CSR 冻结”的永久 livelock，且 RTL 实际 CSR 状态与 difftest 日志一致。`R1.C8 livelock_no_commit_no_trap`、`R1.C9 target_pc_not_committed` 记录上述证据。

### R2：`control-elem3.bin-nemu`（对照：故障元素 3，位于 oldest 窗口内）

- 目标 PC `0x800015b8` 在 `debug_pc` 中被观察到（cycles 54988 起）；trap 在 cycle 55262 出现：`mcause=0x15`、`mepc=0x800015b8`（`R2.C5`）。
- 最终 CSR：`mtval=0xc0003000`、`mtval2=0x30000c00`、`privilegeMode=0x3`、`virtMode=0x0`、`mcause=0x15`、`mepc=0x800015b8`（`R2.C6`），与 `emu.log` L1 的 `V=00000000c0003000 G=0000000030000c00` 一致。
- UART：全量波形 `difftest_uart_out_valid` 共 76 个脉冲（cycles 55343..60267），字符序列为 `C=0000000000000015 V=00000000c0003000 G=0000000030000c00 W=0000000000000001\n`，与 `emu.log` L1 完全一致（`R2.C7`）。
- `emu.log` L27925-L27926：`HIT GOOD TRAP at pc = 0x800020b0`，`instrCnt = 145,008, cycleCnt = 60,250`。

### R3：`control-no-young.bin-nemu`（对照：无年轻标量 load）

- 目标 PC `0x800015b8` 在 `debug_pc` 中被观察到（cycles 54941 起）；trap 在 cycle 55092 出现：`mcause=0x15`、`mepc=0x800015b8`（`R3.C5`）。
- 最终 CSR：`mtval=0xc0004000`、`mtval2=0x30001000`、`privilegeMode=0x3`、`virtMode=0x0`、`mcause=0x15`、`mepc=0x800015b8`（`R3.C6`），与 `emu.log` L1 的 `V=00000000c0004000 G=0000000030001000` 一致。
- UART：全量波形 `difftest_uart_out_valid` 共 76 个脉冲（cycles 55173..60120），字符序列为 `C=0000000000000015 V=00000000c0004000 G=0000000030001000 W=0000000000000001\n`，与 `emu.log` L1 完全一致（`R3.C7`）。
- `emu.log` L27925-L27926：`HIT GOOD TRAP at pc = 0x800020b0`，`instrCnt = 145,007, cycleCnt = 60,103`。

## 一致性检查明细

| 检查 | 状态 | 说明 |
|---|---|---|
| R1.C1 reproduced_and_rtl_bug | pass | `reproduced=true` 且 `is_rtl_bug=true` |
| R1.C2 target_pc_resolved | pass | 目标 PC `0x800015b8`（`cli:--target-pc`） |
| R1.C3 target_pc_in_disasm | pass | 反汇编 `800015b8: 0b9fd207 vlse16.v v4,(t6),s9` |
| R1.C4 target_pc_in_waveform | pass | `debug_pc` cycles 54939..54954 命中目标 PC；但不受 `commitValid` 门控 |
| R1.C5 trap_mepc_matches_target | unknown | 缺陷 RTL 在目标指令上从不 trap，无 target xepc 可比对；无目标 trap 是 livelock 缺陷本身，不构成矛盾 |
| R1.C6 reported_actual_matches_waveform | pass | 最终 stuck CSR（mstatus/mepc/priv/virt）与 difftest wrong 侧完全一致 |
| R1.C7 uart_matches_run_result | pass | 全量波形 UART `valid` 从未置位，与日志无 UART 一致 |
| R1.C8 livelock_no_commit_no_trap | pass | 54955 后 15,006 周期无 `commitValid`；`exception_valid` 仅 0/53975；无 UART；CSR 54110 后冻结 |
| R1.C9 target_pc_not_committed | pass | `0x800015b8` 仅在 `debug_pc` 出现，无 `commitValid`；最后提交为 54955 `0x800015b0` |
| R2.C1..R2.C5 | pass | 目标 PC 可达/反汇编一致/波形命中，cycle 55262 trap `mcause=0x15 mepc=0x800015b8` |
| R2.C6 reported_actual_matches_waveform | pass | 最终 CSR `mtval=0xc0003000 mtval2=0x30000c00` 与日志 UART 一致 |
| R2.C7 uart_matches_run_result | pass | 全量波形 76 字符 UART 行与 `emu.log` L1 完全一致 |
| R3.C1..R3.C5 | pass | 目标 PC 可达/反汇编一致/波形命中，cycle 55092 trap `mcause=0x15 mepc=0x800015b8` |
| R3.C6 reported_actual_matches_waveform | pass | 最终 CSR `mtval=0xc0004000 mtval2=0x30001000` 与日志 UART 一致 |
| R3.C7 uart_matches_run_result | pass | 全量波形 76 字符 UART 行与 `emu.log` L1 完全一致 |

## 与自动脚本初判结果的差异（人工复核）

- 自动脚本初始给出 `R1.C5 fail`：脚本的检查模型假设目标 PC 被观察到后应有 `trap xepc == target`；但本 bug 是缺陷 RTL 在目标指令上永不 trap 的 livelock，且脚本只采样了 early warmup trap 快照（`mepc=0x800013c8/0x800013cc`）。全量波形确认 `exception_valid` 仅在 cycle 0/53975，目标 trap 确实不存在；这是缺陷表现，不是日志与波形矛盾。按 `07-wavekit-instruction-trace.md`，该检查改为 `unknown`，并将“无目标 trap + 无提交 livelock”记录为 `R1.C8`。
- 自动脚本初始给出 `R1.C6 fail`：脚本只将 difftest 报告的 `mstatus` 与 early warmup 快照（cycle 53979 的 `0x800004ca00000e00`）比较，而未读取后续 stuck 状态。全量波形在 cycles 54200..69900 的 `mstatus=0x8000004a00000680`、`mepc=0x800013cc`、`privilegeMode=1`、`virtMode=1` 与 difftest `wrong` 侧完全一致；该检查改为 `pass`。
- 复核后 `contradictions=[]`；无法由波形直接核对的字段（`v4_low`/`vstart`、内部微架构状态、指令码）均列入 `unverified` 与 `not_covered`，未将未验证的因果推断冒充为波形直接证据。

## 微架构因果链（Chisel 源码证据，RTL `f2145ad6dd`）

以下机制用于解释波形观察到的 livelock 签名；内部队列/状态信号未导出，因此属于源码与架构可见行为相互印证的因果链，而不是逐信号波形证明。

1. **向量 load 拆分分配连续 lqIdx，故障元素 el4 位于 L+4**：`src/main/scala/xiangshan/mem/vector/VSplit.scala:525-526`：
   ```scala
   class VLSplitBufferImp(implicit p: Parameters) extends VSplitBuffer(isVStore = false){
     io.out.bits.uop.lqIdx := issueUop.lqIdx + splitIdx
   ```
   `vlse16.v` 的 8 个元素依次获得 `lqIdx = L+0..L+7`；G-stage 仅执行页使元素 4（VA `0xc0004000`）触发 load guest-page fault，位于 `L+4`。
2. **向量 load 的 LQ 表项只能通过 VMergeBuffer 整体完成提交**：`VirtualLoadQueue.scala:232-234` 的 `vecLdCommit(i) && isvec(i)` 置 `committed`；`:262-269` 的标量写回提交条件含 `!io.ldin(i).bits.isvec`，排除向量项；`VMergeBuffer.scala:356-360` 仅在 `allocated(i) && entries(i).allReady()` 时 `uopFinish`。因此 el4 未完成前，向量 load 的 LQ 项不能提交，`ldWbPtr` 冻结在 `L`。
3. **LoadQueueReplay 的 program-order oldest 窗口只有 4 项**：`LoadQueueReplay.scala:453-481`：
   ```scala
   val OldestSelectStride = 4
   val oldestPtrExt = (0 until OldestSelectStride).map(i => io.ldWbPtr + i.U)
   val s0_oldestMatchMaskVec = (0 until LoadQueueReplaySize).map(i => (0 until OldestSelectStride).map(j => s0_loadNormalReplaySelMask(i) && uop(i).lqIdx === oldestPtrExt(j)))
   ...
   val oldestSel = Mux(issOldestValid, issOldestIndexOH, ageOldestIndexOH)
   ```
   `ldWbPtr` 为 `L` 时只匹配 `L..L+3`，el4（`L+4`）永不进入 oldest 选择，仲裁回落到 `AgeDetector`。
4. **Repeater load filter 被 48 条年轻冷标量 load 占满**：`src/main/scala/xiangshan/cache/mmu/Repeater.scala:233-246, 296-302` 中 `Width==4`、`Size==16` 的 `PTWFilterEntry` 每端口分区 4 项（`canenq(i) := !(Cat(VecInit(v.slice(i * 4, (i + 1) * 4))).andR)`），`enqvalid(i)` 要求 `canenq(i)`，`hintIO.req(i).full := !canenq(i) || ptwResp_ReqMatchVec(i)`。48 条更年轻冷标量 load 先入队占满过滤项后，el4 的 `getGpa` PTW 请求无法入队/被丢弃。
5. **TLB `need_gpa` 阻断无关 refill 并强制 replay**：`TLB.scala:267`：
   ```scala
   val refill = ptw.resp.fire && !(ptw.resp.bits.getGpa) && !need_gpa && !maybe_need_gpa_not_allow_refill && !flush_mmu
   ```
   `TLB.scala:599-609` 在 `need_gpa && !need_gpa_req_match && !resp_gpa_refill` 时对 miss 请求 `io.tlbreplay(idx) := true.B`，不向 PTW 发无关请求；`LoadQueueReplay.scala:632` 被 replay 的年轻 load 复用原 `schedIndex`，`:694-698` 普通 replay 的 `blocking` 为 `false`（仅 TLB miss 等特殊原因置位）。于是年轻 load 反复 replay、占住调度与过滤资源，而 el4 的 `getGpa` 请求得不到 PTW 服务，形成永久 livelock。
6. **与波形签名一致**：目标 `vlse16.v` 的 PC 在 ROB commit-info 可见但无提交；`robPendingPtr`/`ldWbPtr` 停在向量 load；无 trap（目标元素 fault 未送达 CSR）；无 UART；CSR 停在 warmup 之后的 VS 模式值。对照 el3（`L+3`，在 oldest 窗口内）与 `N_YOUNG=0`（过滤项不被占满）均正确 trap 并完成，反向支持该因果链。

## 架构/difftest 状态、bubble/redirect 与 FSM

- 架构/difftest：主 run 的 6 项 difftest 差异（`emu.log` L187-L192）为 `mode right=3 wrong=1`、`mstatus right=0x800004ca00000e00 wrong=0x8000004a00000680`、`mepc right=0x800015b8 wrong=0x800013cc`、`v right=0 wrong=1`、`v4_low right=0 wrong=0xb67162e344c73348`、`vstart right=4 wrong=0`。波形直接核对了其中 `mode/mstatus/mepc/v`（以及 `mcause/mtval/mtval2/priv`）；`v4_low/vstart` 未导出，列入 `unverified`。对照 run 无 difftest 差异，且波形 trap/CSR/UART 与日志一致。
- redirect/bubble：主 run `redirect_valid` 共 98 次置位，最后在 cycle 54893；之后到 69961 无 redirect、无提交，不是有限的目标指令 bubble，而是永久无进展。`exception_valid` 仅 cycle 0/53975。未导出前端/后端内部 FSM 信号，无法报告其状态；可观察的 `commitValid`/`exception_valid`/`redirect_valid` 与 CSR 状态已给出上述结论。
- 目标指令 PC 在 `debug_pc` 中出现而 `commitValid` 不出现，说明指令已进入 ROB 并成为可见的 commit-info 项，但未完成提交；与“ROB head 冻结在向量 load”一致。

## 矛盾与未确认项

- `bug_consistency.contradictions`：空。自动脚本初始 `R1.C5/C6 fail` 已在人工全量波形复核后更正，未发现日志/issue 与波形之间的真实矛盾。
- `bug_consistency.unverified` / `not_covered`：
  - 主 run `R1.C5`：缺陷 RTL 在目标指令上从不 trap，无 target xepc 可比对（这是缺陷表现，不是矛盾）。
  - `v4_low`、`vstart` 未导出，difftest 的这两个差异字段未用波形直接核对（对照 run 同样未导出）。
  - `LoadQueueReplay`/`VLSplitBuffer`/`VirtualLoadQueue`/`VMergeBuffer`/`Repeater`/`TLB` 内部状态未导出，微架构因果链基于 Chisel 源码与架构可见行为，未在波形逐信号证明。
  - 波形未导出指令码，未做指令位与反汇编逐位比对。
  - `run/wave/*_window.vcd` 只包含选定信号和目标窗口；对照 run 的完整 UART 行在全量波形 `run/wave_full/` 中核对（窗口只含前 4 个字符 `C=00`）。
- 完整波形清理：`run/wave_full/` 仅用于分析，报告完成后由 `scripts/purge_full_waves.py` / `finalize_repro.py` 清理并保留路径、字节数、SHA256、`complete` 与 `purged` 元数据；`deliver/` 不包含 `run/wave_full/**`。
