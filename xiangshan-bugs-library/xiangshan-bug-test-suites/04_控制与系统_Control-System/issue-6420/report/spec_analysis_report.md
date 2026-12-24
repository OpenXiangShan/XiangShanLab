# #6420 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/cbo_trigger_match.bin-selfcheck/emu.log` L3（`RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00`，掩码 `0x0964`）、L4（`BUG_REPRODUCED`）、L27918（`HIT BAD TRAP at pc = 0x8000144c`）；RTL 提交 `e12436c7cba86b195deec24981976d78bc263661` 中 `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala` 的 `MemTrigger.DcacheLineBitsEq()` 与 `tiggerVaddrHit` 选择逻辑、`src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249` 的 `TriggerCmp`

## 规范依据

- 手册版本：The RISC-V Debug Specification, edition `v1.0`（Version 1.0, Revised 2025-02-21: Ratified；`edition_status: latest_verified`）。`https://docs.riscv.org/reference/debug/` 指向官方最新 `v1.0`，PDF 取自 `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`，SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`。同时通过 `/xs-riscv-manual` 于 `2026-12-24T08:08:57+08:00` 核验 ISA 官方最新版 `v20260120`（`up to date`），核对 Unprivileged Volume I §20.7.4 `cbo.zero`（印刷页 109 / PDF 页 128）：“A cbo.zero instruction performs stores of zeros to the full set of bytes corresponding to the cache block that contains the address specified in rs1. It is not required that rs1 is aligned to the size of a cache block.”
- 卷/章节：RISC-V Debug Specification v1.0 §5.5.3 Cache Operations；§5.7.12 Match Control Type 6 (mcontrol6, at 0x7a1)
- 页码：
  - §5.5.3 Cache Operations：手册第 63 页 / PDF 第 68 页（起始页，含三类 compare-value 选项的第 1 项），续至手册第 64 页 / PDF 第 69 页（选项 2、3 及 CMO 1.0.1 映射）
  - §5.7.12 Match Control Type 6：章节标题手册第 78 页 / PDF 第 83 页（含 chain 规则）；`match` 字段手册第 83 页 / PDF 第 88 页
  - §5.2 Actions：标题手册第 59 页 / PDF 第 64 页；Table 12 action encoding 手册第 60 页 / PDF 第 65 页
- 规范原文（§5.5.3，印刷页 63-64 / PDF 页 68-69）：
  > For the purposes of debug triggers, two classes of cache operations must match as stores:  
  > 1. Cache operations that enable software to maintain coherence between otherwise non-coherent implicit and explicit memory accesses.  
  > 2. Cache operations that perform block writes of constant data.  
  > Only triggers with size=0 and select=0 will match. Since cache operations affect multiple addresses, there are multiple possible values to compare against. Implementations must implement one of the following options. From most desirable to least desirable, they are:  
  > 1. Every address from the effective address rounded down to the nearest cache block boundary (inclusive) to the effective address rounded up to the nearest cache block boundary (exclusive) is a compare value.  
  > 2. The effective address rounded down to the nearest cache block boundary is a compare value.  
  > 3. The effective address of the instruction is a compare value.

  同页对 CMO 1.0.1 的映射明确：`cbo.clean`/`cbo.flush`/`cbo.inval` 因一致性维护按 store 匹配，`cbo.zero` 因整块写常量数据按 store 匹配。
- 规范原文（§5.7.12 match，印刷页 83 / PDF 页 88）：
  > 0 (equal): Matches when any compare value equals tdata2.  
  > 2 (ge): Matches when any compare value is greater than (unsigned) or equal to tdata2.  
  > 3 (lt): Matches when any compare value is less than (unsigned) tdata2.  
  > All comparisons only look at the lower XLEN (in the current mode) bits of the compare values and of tdata2.
- 规范原文（§5.7.12 chain，印刷页 78 / PDF 页 83）：
  > A chain of triggers must only fire if every trigger in the chain was matched by the same instruction.
- 规范要求：CBO 必须作为 store 匹配，且仅 `mcontrol6.size=0`、`select=0` 的 trigger 参与匹配；有效地址为 `B=0x80003000`（64B 对齐）时，规范允许实现选择三种 compare-value 集合之一：`[B, B+64)` 全部地址、向下取整块地址 `B`、或指令有效地址 `B`。无论选择哪种选项，`mcontrol6.match` 都必须作用于这些 compare values：GE 为“任一 compare value >= tdata2”，LT 为“任一 compare value < tdata2”，EQ 为“任一 compare value == tdata2”。此外，链式触发只有链上所有 trigger 都被同一指令匹配时才可触发。

## 行为对比

- 程序与配置：`case/programs/src/cbo_trigger_match.s` 构造 16 个探针，使用 M-mode `mcontrol6`（`dmode=0`, `action=0` 产生 breakpoint exception，`M=1`, `STORE=1`, `select=0`, `size=0`）与 `mstatus.MIE=1`；有效地址 `s0=B=0x80003000`（`cbo_buf` 64B 对齐）。issue 原文 To Reproduce 使用 `dmode=1`、`action=1` 进入 Debug Mode（该路径需要 JTAG）；本程序透明地改用 M-mode `action=0` 断点异常，以在不依赖 JTAG 的 RTL EMU 上观测同一 `MemTrigger.DcacheLineBitsEq()` 缺陷，匹配判定逻辑相同。
- Issue/架构期望（option 1，与 issue 中 Spike 行为一致）：
  - b00-b03：`cbo.zero`/`cbo.flush`/`cbo.inval`/`cbo.clean`，`match=GE, tdata2=B-0x40`，`@B` → 应触发（compare values 均 ≥ B > B-0x40）；
  - b04：`cbo.zero`，`match=LT, tdata2=B`，`@B` → 不应触发（规范任一选项下 compare values 均不小于 B）；
  - b05：`cbo.zero`，`match=LT, tdata2=B+0x400`，`@B` → 应触发；
  - b06：`cbo.zero`，`match=LT, tdata2=B-0x40`，`@B` → 不应触发；
  - b07/b08：`cbo.zero`，`match=EQ`，`tdata2=B+0x10 / B+0x1000`，`@B` → option 1 下分别触发/不触发；
  - b09-b11：标量 `sd zero,0(s0)` 对照，`GE B-0x400`/`LT B+0x400`/`LT B` → 触发/触发/不触发；
  - b12/b13：链式范围监听（slot0 `GE B+0x20 chain=1`，slot1 `LT B+0x2000`）在 `@B+0x40` 的 `cbo.zero`/标量 `sd` → 均应触发；
  - b14/b15：`cbo.zero`，`GE tdata2=0` / `LT tdata2=0`，`@B` → 应触发/不触发。
  - 期望 16 位掩码 `1111 0101 0110 1110 = 0xF56E`，程序应输出 `SPEC_PASS`。
- 实际 RTL 行为：`run/runs/cbo_trigger_match.bin-selfcheck/emu.log` L3 输出 `RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00`（`0x0964`），L4 输出 `BUG_REPRODUCED`，L27915 显示 `Core  0's Commit SHA is: e12436c7cb, dirty: 0`，L27918 终态 `HIT BAD TRAP at pc = 0x8000144c`，`instrCnt = 2,149, cycleCnt = 13,464`。逐位表现为：b00-b03 GE 全部漏触发（0）；b04 LT tdata2=B 在 `0x800005e0` 误触发 breakpoint exception（1）；b05 LT 漏触发（0）；b06 不触发（0）；b07 同块 EQ 触发（1）；b08 不同块 EQ 不触发（0）；标量对照 b09/b10/b11/b13 = 1/1/0/1 符合预期；b12 链式 CBO 范围监听漏触发（0）；b14 GE tdata2=0 漏触发（0）；b15 不触发（0）。
- 偏差与证据：RTL `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala` 中 `MemTrigger.DcacheLineBitsEq()` 对每个 trigger 计算 `(vaddr >> DCacheLineOffset) === (tdata.tdata2 >> DCacheLineOffset)`（`DCacheLineOffset=6`，即 64B 块索引相等），完全不读取 `matchType`；`val (isCacheLine, cacheLineEq) = DcacheLineBitsEq()` 后，`val tiggerVaddrHit = Mux(isCacheLine, cacheLineEq, Mux(isVectorStride, hitVecVectorStride, triggerHitVec))` 在 `io.isCbo` 为真时选择 `cacheLineEq`，丢弃唯一把 `matchType` 传给 `TriggerCmp` 的 `triggerHitVec`（`Trigger.scala:239-249` 中 `TriggerCmp` 对 EQ/GE/LT 分别计算 `===`/`>=`/`<`）。链式判断 `TriggerCheckCanFire` 依赖 `tiggerVaddrHit`，因此 b12 的 slot0 GE 也退化为块号比较（`B+0x40` 与 `B+0x20` 分属不同 64B 块），链不成立；标量写路径仍走 `triggerHitVec`，故 b09/b10/b11/b13 正确。

## 判定与推理

- 为什么构成规范违背：§5.5.3 明确规定 CBO 必须按 store 匹配，并必须实现三种 compare-value 选项之一；§5.7.12 明确规定 GE/LT/EQ 是作用在 compare values 与 `tdata2` 上的无符号比较。DUT 在 CBO 路径上用 64B 块号相等替代 match 判定：对 GE 产生漏触发（b00-b03、b14），对 LT 同时产生误触发（b04 的 `LT tdata2=B` 却触发 breakpoint exception）和漏触发（b05、b12）。“块号相等”是区间相等检查，不是任何允许选项下的 GE/LT 半线比较；b04/b05/b12/b00-b03/b14 的行为在选项 1、2、3 下都违反规范，因此不是选择较弱 compare-value 选项的允许差异。
- EQ 部分的说明：在有效地址 64B 对齐且实现选择选项 1 时，`tdata2` 落在同一 64B 块等价于“块内某地址等于 tdata2”，b07/b08 的 EQ 行为与选项 1 一致（`spec_analysis.json` F4 记为 `compliant`），与 issue 所称“match=EQ 可保留”一致；缺陷在于把这一 EQ 专用逻辑无条件用于 GE/LT 并影响链式范围监听。
- 是否属于实现定义、未规定、扩展或 draft 行为：否。CBO 触发匹配、`size=0/select=0` 前提以及 EQ/GE/LT 语义均为 Debug Specification v1.0 正式版明文要求；`cbo.zero` 覆盖整个 cache block 亦由 ISA Manual v20260120 §20.7.4 明确。RTL 的块号相等替代属于实现缺陷。
- 替代解释或反例：已用 b09/b10/b11/b13 标量 store 对照排除“trigger 未正确编程/未生效/M-mode 断言路径故障”等解释：同样的 `tdata2`/`match` 配置在标量 store 上按 GE/LT 正确触发或不触发，只有 CBO 探针异常；b06/b08/b15 符合规范的阴性结果与 b04 的假阳性共同确认 CBO 路径执行了块号相等而非 match 比较。EMU commit/配置/marker 与构建日志全部匹配，排除构建或配置错误。

## 覆盖范围与未确认项

- 已核对章节：Debug Specification v1.0 §5.5.3（CBO 按 store 匹配、`size=0/select=0`、compare-value 选项 1/2/3 与 CMO 1.0.1 映射）、§5.7.12（`match` 字段 EQ/GE/LT 与 XLEN 规则、chain 规则）、§5.2（`action=0` 断点异常，`action=1` 需 `dmode=1`）；ISA Manual v20260120 Unprivileged Volume I §20.7.4（`cbo.zero` 整块写零）。
- 未核对 / 待确认：未执行外部 Spike/NEMU 参考模型，期望值来自规范原文及 issue 对 Spike option-1 的描述；未单独验证 `cbo.zero` 的内存写零语义，仅验证 trigger 行为；未覆盖向量 `highBitsEq` 同类限制（issue 中标注为 should）、非 64B 对齐有效地址的 CBO、其他触发类型、NAPOT/数据匹配模式及链式触发中超过两个槽位的情形；程序在 M-mode 下用 `action=0` 替代 issue 的 Debug Mode 进入方式（原因见 `report/run_report.md`）。

## 参考

- RISC-V Debug Specification v1.0 PDF：`https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`（§5.5.3 PDF p68-69；§5.7.12 PDF p83/p88；§5.2 PDF p64-65）
- 官方文档入口：`https://docs.riscv.org/reference/debug/`（指向 `v1.0`）
- RISC-V ISA Manual 官方入口：`https://docs.riscv.org/reference/isa/`（`/xs-riscv-manual` 核验最新版 `v20260120`）
- 本地证据：`case/programs/src/cbo_trigger_match.s`、`case/programs/disasm/cbo_trigger_match.disasm`、`run/runs/cbo_trigger_match.bin-selfcheck/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
