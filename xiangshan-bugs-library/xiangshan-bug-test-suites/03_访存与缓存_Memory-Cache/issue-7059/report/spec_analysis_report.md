# #7059 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/store_misalign_trigger-selfcheck/emu.log`（store 探针）；`run/runs/vector_misalign_trigger-selfcheck/emu.log`（vector 探针）；RTL commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b` 下 `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:488-498`、`src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:349`、`src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala:431-440,540`、`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:277-298,328-347`

## 规范依据

- 手册版本：RISC-V Debug Specification (Sdtrig)，issue 引用的官方仓库 commit `40e5c3546638279f6b7ca189b0bdcc0dcfe1c8b3`（`https://github.com/riscv/riscv-debug-spec`）。
- 最新版核验：已按 `/xs-riscv-manual` 核验 RISC-V International 最新正式版 ISA 手册 `v20260120`（`edition_status=latest_verified`）；其 Volume I（Unprivileged）与 Volume II（Privileged）不包含 Sdtrig 调试规范，因此无法从该正式版 PDF 提供 Sdtrig 章节页码。
- 页码：Sdtrig 上述源文件（XML/AsciiDoc）无编号印刷页或 PDF 页面；本报告不虚构页码，使用字段/章节与源文件行号作为精确定位锚点。
- 卷/章节与原文：
  - 位置 1：Debug Specification, `xml/hwbp_registers.xml`, `mcontrol6` 的 `select` 字段（bits 21，WARL，reset 0），lines 799-809：
    > value v=0 name="address": There is at least one compare value and it contains the lowest virtual address of the access. In addition, it is recommended that there are additional compare values for the other accessed virtual addresses match. (E.g. on a 32-bit read from 0x4000, the lowest address is 0x4000 and the other addresses are 0x4001, 0x4002, and 0x4003.)
  - 位置 2：Debug Specification, `Sdtrig.adoc`, section `Combined Accesses`, lines 238-246：
    > Some instructions lead a hart to perform multiple memory accesses. This includes vector loads and stores, as well as `cm.push` and `cm.pop` instructions. The Trigger Module should match such accesses as if they all happened individually. E.g. a vector load should be treated as if it performed multiple loads of size SEW (selected element width), and `cm.push` should be treated as if it performed multiple stores of size XLEN.
- 规范要求：
  1. `mcontrol6.select=0`（address 模式）下，比较值必须包含该次架构内存访问的最低虚拟地址；附加比较值用于其余访问地址是推荐项，但首先必须匹配访问的最低虚拟地址。
  2. 向量 load/store 等组合访问应按每个独立 SEW 宽度的访问分别匹配，而不是与内部拆分/对齐后的临时地址匹配。

## 行为对比

- Issue/架构期望：
  - store 探针：`sd zero, 13(s0)` 在 EA=`buf+13`（`0x800003bd`）执行 8 字节 store，架构访问字节为 `[0x800003bd, 0x800003c5)`，最低访问虚拟地址为 `0x800003bd`。`tdata2=buf+8=0x800003b8=EA-5` 不在该访问的地址集合中，不应触发断点，期望 `STORE_FALSE_HIT_COUNT=0`。
  - vector 探针：`vlseg2e32.v v2,(s0)`（vl=1, EEW=32, LMUL=1, nf=2）在 EA=`buf+13`（`0x800003cd`）按 Combined Accesses 视为两个独立 4 字节访问，访问字节为 `[0x800003cd,0x800003d1)` 与 `[0x800003d1,0x800003d5)`，最低访问虚拟地址为 `0x800003cd`。`tdata2=buf+8=0x800003c8=EA-5` 不在任一访问内，不应触发断点，期望 `VECTOR_FALSE_HIT_COUNT=0`。
- 实际 RTL 行为：
  - store 探针输出 `STORE_FALSE_HIT_COUNT=0000000000000001`、`TRAP_MCAUSE=0000000000000003`、`TRAP_MEPC=0000000080000188`、`TRAP_MTVAL=00000000800003B8`、`TDATA2_READ=00000000800003B8`（`run/runs/store_misalign_trigger-selfcheck/emu.log`）。
  - vector 探针输出 `VECTOR_FALSE_HIT_COUNT=0000000000000001`、`TRAP_MCAUSE=0000000000000003`、`TRAP_MEPC=0000000080000198`、`TRAP_MTVAL=00000000800003C8`、`TDATA2_READ=00000000800003C8`（`run/runs/vector_misalign_trigger-selfcheck/emu.log`）。
  - 两次断点异常均发生在 probe 指令 PC 上，且 `mtval` 等于 `tdata2` 而非架构访问地址。
- 偏差与证据：
  - `StoreMisalignBuffer.scala:488-498` 对 misaligned SD（EA[2:0]=b101）生成低半子 store `req.vaddr - 5`；`StoreUnit.scala:349` 在 `s1_frm_mabuf` 回放时把该拆分地址 `s1_out.vaddr` 送入 `storeTrigger.io.fromLoadStore.vaddr`，`Debug.scala:286-298` 的 `TriggerCmp` 将其与 `tdata2` 做 EQUAL 比较并命中。
  - `VSegmentUnit.scala:431-440,540` 对非对齐向量段访存使用 `misalignLowVaddr = Cat(latchVaddr(XLEN-1,3),0)`（8 字节下取整，即 `EA-5`）并送入 `segmentTrigger.io.fromLoadStore.vaddr`，`Debug.scala:336-347` 的 `VSegmentTrigger` 据此与 `tdata2` 命中。
  - 两者都比较了非架构访问地址（比最低访问地址低 5 字节），直接违反上述位置 1 的最低访问地址规则；向量探针还违反位置 2 的个体 SEW 访问匹配方式。
  - 波形记录见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`；程序反汇编见 `case/programs/disasm/store_misalign_trigger.disasm` 与 `case/programs/disasm/vector_misalign_trigger.disasm`。

## 判定与推理

- 为什么构成规范违背：设备实际触发了以架构上不存在的访问地址（内部拆分/对齐地址 `EA-5`）为比较目标的断点异常。规范明确要求 `select=0` 比较“该次访问的最低虚拟地址”，且向量组合访问应按独立 SEW 访问匹配；`EA-5` 既不是最低访问地址，也不落在任何访问字节内。误触发改变了架构可见的异常流（产生本不应存在的 `mcause=3`），因此不是实现定义行为或可选优化，而是违反 Debug Specification 的匹配语义。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。`select` 字段取值 0（address）的语义与 Combined Accesses 匹配方式均在 issue 引用的官方 Debug Spec 中明确规定；Intel/其他实现如何内部拆分访存属于微架构实现自由，但不能改变提供给 Trigger Module 的架构地址定义。
- 替代解释或反例：
  - 若 `tdata2` 设为架构最低访问地址 `EA`（issue 提及的正向对照），命中是符合规范的；本次 `tdata2=EA-5` 位于访问集合之外，规范下必须不命中。
  - 若 `mcontrol6` 被禁用或匹配类型/权限不满足，则不应命中；探针设置 `tdata1=0x6000000000000042`（store，M/STORE/EQ）与 `tdata1=0x6000000000000041`（vector，M/LOAD/EQ），且实测确实触发了本不应发生的命中。
  - 程序自检的 `HIT GOOD TRAP` 是捕获陷阱后记录 CSR 并关闭 trigger 再继续至 halt 的测试控制流，不改变架构可见的误触发事实。

## 覆盖范围与未确认项

- 已核对章节/字段：
  - Debug Spec `xml/hwbp_registers.xml` `mcontrol6.select`（bits 21，value 0 address，lines 799-809）。
  - Debug Spec `Sdtrig.adoc` `Combined Accesses`（lines 238-246）。
  - `/xs-riscv-manual` 最新正式版 ISA 手册 `v20260120` 已核验，确认其 Volume I/II 不含 Sdtrig 调试规范。
- 未核对 / 待确认：
  - 未获取带编号印刷页/PDF 页的 Debug Spec 正式发布 PDF，因此本报告不提供 printed_page/pdf_page，改用官方仓库 commit 下字段/章节与行号定位，并如实标注。
  - issue 描述中提及 kunminghu-v3 commit `120f2540` 标量不误触发、向量未测试；本次未运行 v3，也不对 v3 行为做规范判定。
  - issue 未提供评论（`has_comments=false`），无额外维护者规范讨论可核对。

## 参考

- 官方 Debug Specification 仓库（issue 引用 commit）：`https://github.com/riscv/riscv-debug-spec/tree/40e5c3546638279f6b7ca189b0bdcc0dcfe1c8b3`
- 规范原文定位：`xml/hwbp_registers.xml` lines 799-809；`Sdtrig.adoc` lines 238-246
- RISC-V 官方 ISA 手册（`/xs-riscv-manual` 核验版本）：`https://docs.riscv.org/reference/isa/`（`v20260120 Official Release`，用于核验 ISA 正式版范围，不含 Sdtrig）
- 包内证据：`run/runs/store_misalign_trigger-selfcheck/emu.log`、`run/runs/vector_misalign_trigger-selfcheck/emu.log`、`case/programs/disasm/store_misalign_trigger.disasm`、`case/programs/disasm/vector_misalign_trigger.disasm`、`report/wave_analysis_report.md`
- RTL 引用（XiangShan 仓库相对路径，commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`）：`src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:488-498`、`src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:349`、`src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala:431-440,540`、`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:277-298,328-347`
