# #6561 RISC-V 规范分析

## 结论摘要

- 规范判定：`implementation_defined`（v20260120 明确允许实现不精确跟踪 `mstatus.VS`）
- 置信度：`high`
- 对应运行证据：`run/runs/seeds_28_.elf-nemu/emu.log:189-190`、`run/wave/text/seeds_28_events.txt:cycle 8896,9450`、`case/programs/disasm/seeds_28_.disasm:0x80001024-0x80001034`、`src/main/scala/xiangshan/backend/rename/Rename.scala:369-382 @ b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`

issue 所引用的“When a vector register or vector CSR is written, VS obtains the value 3”一句未在 v20260120 手册中出现。v20260120 的对应条文在 Volume I §31.3.2，除规定“改变向量状态的指令会把 VS 置 Dirty”外，还明确规定“实现也可以在任何时候、即使没有任何向量状态改变，也将 VS 从 Initial/Clean 改为 Dirty”，并注明“精确设置 mstatus.VS 是一种优化”。因此本次观察到的 `vl=0` 向量访存把 VS 置 Dirty 属于**规范允许的实现定义行为**，不构成 ISA 违背；但相对 NEMU 精确参考模型和 XiangShan 自身试图实现的精确跟踪语义，它是一个真实的 RTL 精度/difftest 缺陷（issue 为 `type: bug/confirmed`，上游 PR #6570 修复）。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume I (Unprivileged) & Volume II (Privileged), v20260120 Official Release
- URL：`https://docs.riscv.org/reference/isa/v20260120/`

### Volume I §31.3.2 Vector Context Status in mstatus

- 卷/章节：Volume I §31.3.2 Vector Context Status in mstatus
- 页码：手册第 280 页 / PDF 第 299 页
- 规范原文：
  > When mstatus.VS is set to Initial or Clean, executing any instruction that changes vector state, including the vector CSRs, will change mstatus.VS to Dirty. Implementations may also change mstatus.VS from Initial or Clean to Dirty at any time, even when there is no change in vector state.
- 规范要求：真正改变向量状态（含向量 CSR）的指令必须把 VS 从 Initial/Clean 置为 Dirty；但实现也可以在没有任何向量状态改变时随时把 VS 置 Dirty。

- 同页 NOTE：
  > Accurate setting of mstatus.VS is an optimization. Software will typically use VS to reduce context-swap overhead.
- 规范要求：精确的 VS 跟踪是性能优化，不是架构正确性的强制要求。

### Volume I §31.3.7 Vector Start Index (vstart) Register

- 卷/章节：Volume I §31.3.7 Vector Start Index (vstart) Register
- 页码：手册第 286 页 / PDF 第 305 页
- 规范原文：
  > All vector instructions are defined to begin execution with the element number given in the vstart CSR, leaving earlier elements in the destination vector undisturbed, and to reset the vstart CSR to zero at the end of execution.
- 规范要求：所有向量指令执行结束时把 `vstart` 复位为 0；`vstart` 本身属于向量 CSR。

### Volume I §31.5.4 Prestart, Active, Inactive, Body, and Tail Element Definitions

- 卷/章节：Volume I §31.5.4 Prestart, Active, Inactive, Body, and Tail Element Definitions
- 页码：手册第 297 页 / PDF 第 316 页
- 规范原文：
  > When vstart ≥ vl, there are no body elements, and no elements are updated in any destination vector register group, including that no tail elements are updated with agnostic values.
  >
  > As a consequence, when vl=0, no elements, including agnostic elements, are updated in the destination vector register group regardless of vstart.
- 规范要求：`vl=0` 时不会更新任何目标向量寄存器元素（包括 tail/agnostic 元素）。

### Volume II §3.1.6.7 Extension Context Status in mstatus Register

- 卷/章节：Volume II §3.1.6.7 Extension Context Status in mstatus Register
- 页码：手册第 39 页 / PDF 第 46 页（VS 定义见第 37 页 / PDF 第 44 页；SD 定义见第 40 页 / PDF 第 47 页）
- 规范原文：
  > Implementations may choose to track the dirtiness of the vector register state in an analogous imprecise fashion, including possibly setting VS to Dirty when software attempts to set VS=Initial or VS=Clean. When VS=Initial or VS=Clean, it is implementation-defined whether an instruction that writes a vector register or vector CSR but does not alter its contents causes VS to transition to Dirty.
  >
  > The SD bit is read-only and is set when either the FS, VS, or XS bits encode a Dirty state (i.e., SD=(FS==0b11 OR XS==0b11 OR VS==0b11)).
- 规范要求：实现可以选择不精确地跟踪向量状态置脏；`SD` 必须在 VS=0b11 时置 1。

## 行为对比

- Issue/架构期望（精确跟踪口径）：`0x80001024 csrwi vstart,0`、`0x80001028 vsetivli zero,0,e64,m1,tu,ma` 设置 `vl=0`；`0x80001030 csrrw t2,sstatus,s7` 把 `sstatus.VS` 写成 Clean（10）；随后 `0x80001034 vsseg4e32.v` 在 `vl=0` 下不更新任何向量寄存器元素，也不改变向量 CSR 内容，因此 VS 应保持 Clean、SD=0，期望 `mstatus=0x0000000a0004058a`、`sstatus=0x0000000200040502`（NEMU 的 right 值）。
- 实际 RTL 行为：波形 `cycle=8896` 时 `csrrw sstatus` 写入 `mstatus=0x0000000a0004058a`（VS=Clean、SD=0）；`cycle=9450` 时 PC `0x80001034`（`vsseg4e32.v`）的最后一个 uop 提交，`mstatus` 变为 `0x8000000a0004078a`（VS=0b11 Dirty、SD=1），`sstatus=0x8000000200040702`。difftest 日志报告 `mstatus wrong=0x8000000a0004078a`、`sstatus wrong=0x8000000200040702`，差异 `0x8000000000000200` 正好对应 SD=1 与 VS 0b10→0b11。
- 偏差与证据：RTL `b36a1a2a57` 的 `Rename.scala:369-382` 对除 `vfmv.f.s`/`vcpop.m`/`vfirst.m`/`vmv.x.s` 外的向量 uop 一律置 `dirtyVs=1`；`Rob.scala:720-726,835` 在提交时输出 `dirty_vs`；`CSR.scala:1059-1064` 据此把 `mstatus.VS` 写为 Dirty 并置 `SD=1`。上游 PR #6570（`db2a9c26b424ba7733abe11a66db83835548a5a4`）在 `Rename.scala` 中仅对 vector store 增加 `isVStore`/`vStoreNeedVstartReset` 判断，未修复 vector load 路径。

## 判定与推理

- `mstatus.VS` 由 Clean 变为 Dirty 本身是 v20260120 明确允许的实现自由度（§31.3.2 第二句；§3.1.6.7 不精确跟踪条款），不能据此判定违反 ISA 规范。
- 当 VS=0b11 时 SD=1 是规范强制要求，RTL 的 SD 更新正确（§3.1.6.7）。
- `vl=0` 时向量寄存器元素不更新（§31.5.4）以及 `vstart` 复位为 0（§31.3.7）说明：在“精确跟踪”口径下，本次指令确实不改变向量架构状态，NEMU 保持 Clean 是更精确的参考实现，XiangShan 的 `dirtyVs` 逻辑是对所有向量指令的过度近似。
- 因此本 issue 不是 ISA 规范违背，而是 XiangShan 在 difftest 精确对齐与 `mstatus.VS` 精确跟踪优化上的真实 RTL 精度缺陷；项目已确认（`type: bug/confirmed`）并由 PR #6570 修复 vector store 路径。
- 替代解释：若把 `vsseg4e32.v` 视为“可能修改向量状态的指令”，Table 14 的 “Execute instruction that possibly modifies state” 行也允许把 Clean 置为 Dirty；这与 §31.3.2 的“may ... at any time”一致，进一步说明该行为属于实现选择而非违规。

## 覆盖范围与未确认项

- 已核对章节：Volume I §31.3.2、§31.3.7、§31.5.4；Volume II §3.1.6.7（含 VS/SD 定义与 Table 14）。
- 未核对 / 待确认：未运行完整架构合规套件；未追溯 issue 所引“When a vector register or vector CSR is written, VS obtains the value 3”来自哪一版历史手册；未核对 Hypervisor V=1 路径；NEMU 期望值未在独立参考模型复验。

## 参考

- Volume I v20260120 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=299`、`#page=305`、`#page=316`
- Volume II v20260120 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=46`
- Issue：`https://github.com/OpenXiangShan/XiangShan/issues/6561`
- RTL：XiangShan `b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b` 的 `src/main/scala/xiangshan/backend/rename/Rename.scala`、`src/main/scala/xiangshan/backend/rob/Rob.scala`、`src/main/scala/xiangshan/backend/fu/CSR.scala`
- 上游修复：`db2a9c26b424ba7733abe11a66db83835548a5a4`（`fix(rename): avoid dirtying vector state for vector store helper uops (#6570)`）
