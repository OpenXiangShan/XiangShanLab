# #7294 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/vse32_pmp_af_elem0_trig_elem1.bin-nemu/emu.log`、`run/runs/vle32_pmp_af_elem0_trig_elem1.bin-nemu/emu.log`、`run/runs/vse32_sv39_pf_elem1_trig_elem2.bin-nemu/emu.log`、`run/runs/vle32_sv39_pf_elem1_trig_elem2.bin-nemu/emu.log`；RTL 位于 XiangShan commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:400-413,497-505`、`LoadUnit.scala:1052-1054,1165-1175,1452`、`src/main/scala/xiangshan/backend/exu/trap/TrapHandleModule.scala:55,77-81`；波形见 `report/wave_analysis_report.md`。

## 规范依据

### F1：向量精确陷阱与 vstart 元素索引

- 手册版本：The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture，`v20260120`（`latest_verified`，https://docs.riscv.org/reference/isa/v20260120/ ）
- 卷/章节：Volume I §31.17 Exception Handling；§31.17.1 Precise vector traps
- 页码：手册第 369-370 页 / PDF 第 388-389 页
- 规范原文：
  > On a trap during a vector instruction (caused by either a synchronous exception or an asynchronous interrupt), the existing *epc CSR is written with a pointer to the trapping vector instruction, while the vstart CSR contains the element index on which the trap was taken.
  >
  > Precise vector traps require that: ... 3. any operations within the trapping vector instruction affecting result elements preceding the index in the vstart CSR have committed their results 4. no operations within the trapping vector instruction affecting elements at or following the vstart CSR have altered architectural state except if restarting and completing the affected vector instruction will nevertheless produce the correct final state.
- 规范要求：向量指令发生同步异常时，`*epc` 指向该向量指令，`vstart` 必须是实际陷阱元素的索引；`vstart` 之前的元素结果必须已提交，`vstart` 及之后的元素除可重启覆盖外不得改写架构状态。

### F2：load 在 vstart 之前的目的元素不得被破坏

- 卷/章节：Volume I §31.17.1 Precise vector traps；§31.7.7 Unit-stride Fault-Only-First Loads
- 页码：手册第 370 页 / PDF 第 389 页；手册第 308 页 / PDF 第 327 页
- 规范原文：
  > any operations within the trapping vector instruction affecting result elements preceding the index in the vstart CSR have committed their results
  >
  > Load instructions may overwrite active destination vector register group elements past the element index at which the trap is reported.
- 规范要求：允许 load 对陷阱报告索引之后（past）的活动目的元素做推测性改写，但不得改写 `vstart` 之前的元素；F2 中 DUT 报告的 `vstart=1`（PMP load）/`vstart=2`（Sv39 load），而 difftest 显示 `v8` 低元素在 `vstart` 之前被破坏。

### F3：Debug mcontrol6 优先级的作用域

- 手册版本：The RISC-V Debug Specification，Version 1.0, Revised 2025-02-21: Ratified（https://docs.riscv.org/reference/debug/v1.0/ ）
- 卷/章节：§5.2 Actions、§5.3 Priority、§5.7.12 Match Control Type 6 (mcontrol6)
- 页码：手册第 60-61 页 / PDF 第 65-66 页；§5.7.12 手册第 78-79 页 / PDF 第 83-84 页
- 规范原文：
  > Table 13 lists the synchronous exceptions from the Privileged Spec, and where the various types of triggers fit in. ... If this table contradicts the table in the Privileged Spec, then the latter takes precedence. This table only applies if triggers are precise.
  >
  > The faulting virtual address for an mcontrol6 trigger with action=0 is the address being accessed and which caused that trigger to fire.
- 规范要求：Table 13 把 `mcontrol/mcontrol6` load/store address before 置于页故障/访问故障之前，但其作用域是精确 trigger 与同一异常点，且与 Privileged Spec 冲突时以 Privileged Spec 为准；Debug 规范没有规定同一向量指令多个元素位于同一微架构 beat 时的跨元素优先级。

### F4：unit-stride 元素访问无序不豁免精确陷阱

- 卷/章节：Volume I §31.7 Vector Loads and Stores
- 页码：手册第 304 页 / PDF 第 323 页
- 规范原文：
  > Vector unit-stride and constant-stride memory accesses do not guarantee ordering between individual element accesses. ... For implementations with precise vector traps, exceptions on indexed-unordered stores must also be precise.
- 规范要求：实现可在内部任意安排元素访问顺序，但陷阱报告仍必须满足精确向量陷阱要求。

## 行为对比

- Issue/架构期望：
  - PMP store/load（元素 0 在 `0x80201000` 触发 PMP Access Fault，元素 1 的 `0x80201004` 命中 mcontrol6）：`mcause=7`（store）/`5`（load），`mtval=0x80201000`，`vstart=0`。
  - Sv39 store/load（Beat 1 元素 1 在 `0x80201000` 触发 Page Fault，元素 2 的 `0x80201004` 命中 mcontrol6）：`mcause=15`（store）/`13`（load），`mtval=0x80201000`，`vstart=1`。
- 实际 RTL 行为：
  - 四个 `-nemu` run 均报告 `mcause=3`、`mtval=0x80201004`、`vstart=1`（PMP）或 `2`（Sv39）；两个 `-nodiff` run 均在 `bad` 的 ebreak 处触发 `HIT BAD TRAP`。
  - load 两个 run 还报告 `v8_low` 与参考不一致（PMP：DUT `0xe6fda4b4f7ca8e68` vs 参考 `0xe6fda4b47efd3c73`；Sv39：DUT `0x200000cf00000000` vs 参考 `0xe6fda4b400000000`）。
- 偏差与证据：波形显示同一 16 字节 beat 内更早元素的故障位与后一元素 trigger 同时存在，但 `vecVaddrOffset`/`vecTriggerMask`/`vstart` 取 trigger 元素，`TrapHandle` 选 `breakpoint(3)`；见 `report/wave_analysis_report.md` 人工深度波形核对及 `report/wave_analysis.json:manual_analysis`。

## 判定与推理

- F1/F2/F4 构成规范违背：`vstart=e_trig > e_fault` 宣称更早的故障元素已完成，软件清除 trigger 后从 `vstart=e_trig` 恢复会永久跳过 `e_fault`；load 还破坏 `vstart` 之前的目的元素。精确向量陷阱要求不因 unit-stride 元素访问无序而豁免。
- F3 不单独作为 violation 依据：Debug Spec Table 13 的 breakpoint 优先于页/访问故障是在单个精确 trigger/异常点的排序，不能解释为允许在更早元素已经出错时报告后一元素并推进 `vstart`；跨元素情形在 Debug Spec 中未专门定义，故记为 `ambiguous`。
- 替代解释：一种观点认为元素访问顺序未保证，硬件可以先看到后一元素 trigger；但无论内部访问顺序如何，最终报告的陷阱元素与 `vstart` 必须满足 §31.17.1，且不得跳过更早的故障元素。该解释不能使观测行为合规。

## 覆盖范围与未确认项

- 已核对章节：Unprivileged v20260120 §31.17、§31.17.1、§31.7、§31.7.7；Debug Spec 1.0 §5.2、§5.3、§5.7.12。
- 未核对/待确认：未测试 masked vector（`v0.t`）或跨多个 16 字节 beat 的组合；未运行修复版对照（issue 未提供修复 commit）；结论针对 commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的观测行为。

## 参考

- [RISC-V Unprivileged Architecture v20260120 §31.17](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=388)
- [RISC-V Unprivileged Architecture v20260120 §31.17.1](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=389)
- [RISC-V Unprivileged Architecture v20260120 §31.7](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=323)
- [RISC-V Unprivileged Architecture v20260120 §31.7.7](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=327)
- [RISC-V Debug Specification 1.0 §5.3](https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=65)
- [RISC-V Debug Specification 1.0 §5.7.12](https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=83)
- 包内结构化记录：`report/spec_analysis.json`；波形证据：`report/wave_analysis_report.md`、`report/wave_analysis.json`。
