# #5958 RISC-V 规范分析

## 结论摘要

- 规范判定：`not_covered`
- 置信度：`high`
- 对应运行证据：`run/runs/kmh-v2-vector-replay-min-poc-nemu/emu.log`、`run/runs/kmh-v2-vector-replay-min-poc-nemu/result.json`、`report/wave_analysis.json`、`case/programs/disasm/kmh-v2-vector-replay-min-poc.disasm`
- 核心结论：本 issue 的直接失败是 `LoadQueueReplay` 内部断言（commit/flush 反馈到达时 entry 8 仍未释放），ISA 不定义 replay entry 生命周期、VL merge buffer 反馈或该内部断言。程序的 `vle8.v`/`vse8.v` 以 1 字节元素跨页访问，不构成对齐违规；由于未进入架构 trap，也不适用精确向量 trap 的 CSR 更新要求。

## 规范依据

- 手册版本：RISC-V Unprivileged and Privileged Architecture, `v20260120 Official Release`，https://docs.riscv.org/reference/isa/v20260120/
- 卷/章节：Volume I §31.7 `Vector Loads and Stores`
- 页码：手册第 301 页 / PDF 第 320 页
- 规范原文：
  > Vector loads and stores move values between vector registers and memory. Vector loads and stores can be masked, and they only access memory or raise exceptions for active elements.
- 规范要求：向量 load/store 为 active 元素访问内存或产生异常；规范只定义架构可见访存和异常行为，不规定内部 replay entry 管理。

- 卷/章节：Volume I §31.8 `Vector Memory Alignment Constraints`
- 页码：手册第 315 页 / PDF 第 334 页
- 规范原文：
  > If an element accessed by a vector memory instruction is not naturally aligned to the size of the element, either the element is transferred successfully or an address-misaligned exception is raised on that element. Support for misaligned vector memory accesses is independent of an implementation's support for misaligned scalar memory accesses.
- 规范要求：元素未自然对齐时，可成功传输或产生 address-misaligned 异常；1 字节元素在任何字节地址都自然对齐。

- 卷/章节：Volume I §31.17 `Exception Handling` / §31.17.1 `Precise vector traps`
- 页码：手册第 369–370 页 / PDF 第 388–389 页
- 规范原文：
  > On a trap during a vector instruction (caused by either a synchronous exception or an asynchronous interrupt), the existing *epc CSR is written with a pointer to the trapping vector instruction, while the vstart CSR contains the element index on which the trap was taken.
  >
  > Precise vector traps require that: 1. all instructions older than the trapping vector instruction have committed their results 2. no instructions newer than the trapping vector instruction have altered architectural state
- 规范要求：精确向量 trap 规则适用于确实发生向量指令 trap 的场景，规定 `*epc`、`vstart` 与新旧指令的架构状态约束。

## 行为对比

- Issue/架构期望：程序在 `vl=16`、e8/m1 配置下执行 `vle8.v v8,(a0)` 与 `vse8.v v8,(a1)`。跨页访问起始地址为 `kCrossSrcVa + (4096 - 8) = 0x900210ff8`，共 16 个字节；由于 EEW=8，每个元素都自然对齐，跨 4 KiB 页边界本身不要求 address-misaligned 异常。
- 实际 RTL 行为：完整波形显示 `loadQueueReplay.allocated_8` 在 cycle 7478 设为 1，绑定 `robIdx=0x4a`、`uopIdx=0`、`lqIdx=0x46`、`vecReplay_8_mbIndex=2`；cycle 7521 `inner_vlMergeBuffer` 发送 `robIdx=0x4a`、`uopIdx=0` 的 `COMMIT` 反馈（`feedback_0=0`、`feedback_1=1`）时，entry 8 仍为 allocated，直接触发 `LoadQueueReplay.scala:741-746` 的 `XSError: vector load, should not have replay entry 8 when commit or flush.`。日志随后记录 `ABORT at pc = 0x80000258`、`instrCnt=5361`、`cycleCnt=7468`。
- 偏差与证据：
  - 源码 `case/programs/src/main.c:125-138,234-236` 与反汇编 `case/programs/disasm/kmh-v2-vector-replay-min-poc.disasm:66,68` 确认使用 1 字节向量 load/store；`80000258` 为校验循环中的 `bne`（反汇编第 201 行）。
  - 完整波形 `report/wave_analysis.json` W5–W8 记录 entry 8 分配、replay 调度、cycle 7521 COMMIT 反馈与同拍 `allocated_8=1`、cycle 7522 才释放的完整因果链。
  - `src/main/scala/xiangshan/mem/vector/VecBundle.scala:170-178` 定义 `FLUSH=0`、`COMMIT=1`；`VMergeBuffer.scala:112-125` 将 `!hasExp` 编码为 COMMIT；`LoadQueueReplay.scala:732-746` 规定 VL merge buffer commit/flush 时对应 replay entry 应已释放。

## 判定与推理

- 为什么构成或不构成规范违背：从架构语义看，`vle8.v/vse8.v` 使用 1 字节 active 元素，跨越页边界不会产生 address-misaligned 异常；程序期望访存完成。RTL 终止的直接原因是内部 `XSError` 断言，而不是 ISA 定义的同步异常。因此，ISA 文本不能直接判定该断言违反某条具体规范条款；它属于微架构内部不变量冲突导致的真实 RTL 缺陷。
- 是否属于实现定义、未规定、扩展或 draft 行为：replay entry 生命周期、VL merge buffer 反馈和内部断言属于实现细节，ISA 未规定，整体归类为 `not_covered`。这不是 draft 或扩展问题；对齐规则部分已确认 compliant。
- 替代解释或反例：若将跨页访问误认为“未对齐”，可能在程序层面期待 address-misaligned 异常；但 `vle8.v` 的元素宽度为 1 字节，任何字节地址都自然对齐，且 §31.8 只对未自然对齐元素才允许该异常，因此该替代解释不成立。若将断言误认为 CSR trap，则 §31.17.1 要求 `*epc` 指向 trapping vector instruction；本次波形和日志均无该 trap 入口，说明它是断言中止而非架构 trap。
- 上游/附件佐证：`run/possible-fix-loadqueue-replay-vector-release.patch` 同样针对反馈路径释放 replay entry，与波形暴露的 entry 8 残留直接对应。

## 覆盖范围与未确认项

- 已核对章节：Volume I §31.7、§31.8、§31.17/§31.17.1。
- 已核对证据：程序源码/反汇编、运行日志、`run/result.json`、完整波形人工因果链、RTL `4d1d56db9374d8163c1475e0ebf41265ec85d240` 源码、issue 附件参考补丁。
- 未核对 / 待确认：未运行完整合规测试套件；未在 RTL 上应用参考补丁回放修复；ISA 不覆盖内部 replay buffer 实现，因此没有把内部断言强行映射为具体 ISA 违背条款。

## 参考

- RISC-V Unprivileged Architecture v20260120, §31.7 Vector Loads and Stores, printed page 301 / PDF page 320: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=320
- RISC-V Unprivileged Architecture v20260120, §31.8 Vector Memory Alignment Constraints, printed page 315 / PDF page 334: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=334
- RISC-V Unprivileged Architecture v20260120, §31.17 Exception Handling and §31.17.1 Precise vector traps, printed pages 369–370 / PDF pages 388–389: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=389
- XiangShan issue #5958: https://github.com/OpenXiangShan/XiangShan/issues/5958
- RTL：`src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala`、`src/main/scala/xiangshan/mem/vector/VecBundle.scala`、`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala` @ `4d1d56db9374d8163c1475e0ebf41265ec85d240`
