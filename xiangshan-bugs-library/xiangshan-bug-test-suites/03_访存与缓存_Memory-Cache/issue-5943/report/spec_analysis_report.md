# #5943 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/seeds_894_.elf-nemu/emu.log:64,90,179-180,188-190`、`case/programs/disasm/seeds_894_.disasm:2367,2388`、`report/wave_analysis_report.md`、`report/wave_analysis.json`

在 RTL `f3cc750109`、`MinimalConfig`（`StoreQueueSize=20`、`VSMergeBufferSize=8`）与 NEMU 参考模型下，`0x800023dc` 的 `vsse16.v v20,(s3),t4` 正确触发 store access fault（`mcause=7`、`mepc=0x800023dc`），但 DUT 写入的 `mtval=0x31` 是较晚向量元素（element 24）的地址，而规范要求非零 `mtval` 是当前 faulting 访问的虚拟地址，精确向量 trap 也必须锚定在触发 trap 的元素上。NEMU 期望并经 issue 确认的值为 element 0 地址 `0x19`。因此本次行为违反 v20260120 的 `mtval` 与 precise vector trap 要求，不属于实现自由度。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume I (Unprivileged) & Volume II (Privileged), v20260120 Official Release
- URL：`https://docs.riscv.org/reference/isa/v20260120/`

### Volume II §3.1.16 Machine Trap Value (mtval) Register

- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：只要实现在 load/store 的 access-fault 等异常上向 `mtval` 写入非零值，该值必须是触发本次异常的 faulting virtual address。
- 同节上下文：平台可以选择将 `mtval` 置零，但一旦写入非零值，就必须满足上述 faulting 地址要求；本 DUT 在该 trap 上写入非零 `mtval`，因此受该约束。

### Volume I §31.17.1 Precise vector traps

- 卷/章节：Volume I §31.17.1 Precise vector traps（定义见同章 §31.17 Exception Handling）
- 页码：手册第 370 页 / PDF 第 389 页（§31.17 起于第 369 页 / PDF 第 388 页）
- 规范原文：
  > On a trap during a vector instruction (caused by either a synchronous exception or an asynchronous interrupt), the existing *epc CSR is written with a pointer to the trapping vector instruction, while the vstart CSR contains the element index on which the trap was taken.
  >
  > Precise vector traps require that:
  >
  > 1. all instructions older than the trapping vector instruction have committed their results
  > 2. no instructions newer than the trapping vector instruction have altered architectural state
  > 3. any operations within the trapping vector instruction affecting result elements preceding the index in the vstart CSR have committed their results
  > 4. no operations within the trapping vector instruction affecting elements at or following the vstart CSR have altered architectural state except if restarting and completing the affected vector instruction will nevertheless produce the correct final state.
- 规范要求：向量指令发生精确 trap 时，`*epc` 指向该向量指令，`vstart` 记录 trap 发生所在的元素索引；`vstart` 之前的元素必须已完成，`vstart` 及之后的元素不得产生不可恢复的架构状态改变。

### Volume I §31.7.5 Vector Constant-Stride Instructions（指令语义）

- 卷/章节：Volume I §31.7.5 Vector Constant-Stride Instructions
- 页码：手册第 306 页 / PDF 第 325 页
- 规范原文：
  > `vsse16.v vs3, (rs1), rs2, vm    # 16-bit constant-stride store`
  > `# vs3 store data, rs1 base address, rs2 byte constant-stride`
- 规范要求：`vsse16.v` 为 16-bit 常数步长 store，元素地址由基址 `rs1` 加元素索引乘字节步长 `rs2` 得到。

## 行为对比

- Issue/架构期望：在 `PC=0x800023dc` 执行 `vsse16.v v20,(s3),t4`（运行时 `s3=0x19`、`t4=1`、`vl=25`）时，首个 body 元素（index 0，地址 `0x19`）触发 store access fault；精确向量 trap 应报告该元素，`mtval` 应为 `0x19`（NEMU `right=0x19`）。
- 实际 RTL 行为：DUT 在 commit trace 最后记录 `exception pc 00000000800023dc inst 0bd9da27 cause 0000000000000007`，`mepc=0x800023dc`、`mcause=0x7` 正确；但 difftest 在 `pc=0x0080002328` 报告 `mtval different at pc = 0x0080002328, right = 0x19, wrong = 0x31`，随后 ABORT（`instrCnt=2047, cycleCnt=18342`）。由于步长 `t4=1`，`0x31 = 0x19 + 24` 是 element 24 的地址，而非 element 0。
- 偏差与证据：`run/runs/seeds_894_.elf-nemu/emu.log:179-180` 显示参考状态 `vstart=0, vl=0x19`；`emu.log:188` 给出 `mtval` 的 right/wrong；波形分析在 cycle 18392 观察到 `mcause=0x7, mepc=0x800023dc`，并确认日志中的 `mtval=0x31` 与 issue 描述一致。`case/comments.md` 中维护者确认“所有元素均发生异常”、`sqIdx` 为 `(0,b)` 的 element 0 地址为 `0x19`，而 `selectOldest` 在环形队列回绕后选错异常；RTL 根因位于 `StoreQueue.scala@f3cc750109` 的 `StoreExceptionBuffer.selectOldest` 比较逻辑。

## 判定与推理

- **违反 §3.1.16**：该 trap 为 store access-fault，DUT 写入非零 `mtval`，故必须是 faulting virtual address。`0x31` 是较晚元素（element 24）的地址，不是本次 trap 所选元素的 faulting 地址，因而不满足规范。
- **违反 §31.17.1**：精确向量 trap 要求 `vstart` 之前的元素已完成、`vstart` 及之后的元素不产生不可恢复状态。若所有元素均 fault，则不可能越过 element 0 而在 element 24 处报告一个合法精确 trap（元素 0..23 的 store 没有完成），因此 `vstart` 必须指向 element 0，相应 `mtval` 应为 `0x19`。维护者评论确认异常选错发生在 `StoreExceptionBuffer.selectOldest`，上游 PR #6108 将比较恢复为 `(robIdx, uopIdx)`。
- **是否属于实现定义**：不是。`mtval` 是否置零属于平台实现选择，但本 DUT 已写入非零值；一旦写入非零值，faulting 地址是规范强制要求。精确向量 trap 的 `vstart`/元素顺序规则也不是实现自由度。
- **替代解释**：若把 `0x31` 解释为“trap 发生在 element 24”，则该解释要求 element 0..23 已完成；而所有元素均 fault 且未提交，故与 §31.17.1 第 3 条冲突。若解释为平台选择写入非零地址但“任意 faulting 元素均可”，同样忽略了精确 trap 必须锚定在 `vstart` 所指首个未完成元素上的约束，且与 NEMU 参考模型及上游修复语义不符。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.16；Volume I §31.17/§31.17.1（并参考 §31.3.7 `vstart` 定义与 §31.7.5 `vsse16.v` 指令定义）。
- 未核对 / 待确认：未运行完整架构合规套件；未在独立平台或独立 NEMU 构建上复验 `0x19`；difftest 日志未直接打印 DUT 的 `vstart`，该值依据 NEMU 参考状态与 issue/评论推断；未覆盖 page fault、虚拟内存翻译或非 MinimalConfig 下的向量 store 异常路径。

## 参考

- Volume II v20260120 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59`
- Volume I v20260120 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=389`、`#page=388`、`#page=325`
- Issue：`https://github.com/OpenXiangShan/XiangShan/issues/5943`
- RTL：XiangShan `f3cc750109cc2a0ff6c12a920221f1a5a324bc75` 的 `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`、`src/main/scala/xiangshan/backend/vector/VSplit.scala`
- 上游修复：`9045e0633128bd6486859a6bbe97f96633a5da4f`（PR #6108，`fix(StoreQueue): store cannot determine exception priority using sqidx`）
