# #7234 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/s1_vse32_single_elem1_mret.bin-nemu/emu.log`、`run/runs/s1_vse32_single_elem1_mret.bin-nodiff/emu.log`、`run/runs/s2_vle32_single_elem1_mret.bin-nemu/emu.log`、`run/runs/s2_vle32_single_elem1_mret.bin-nodiff/emu.log`
- RTL 证据：XiangShan commit `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` 下的 `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:268-269`、`src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:405-410,502`、`src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:929,964,968,984,1155-1160,1436,1860-1876`、`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:119-120,443-449,494-497`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:242,1228,1261,1270`

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture，edition `v20260120`，`edition_status = latest_verified`（经 `/xs-riscv-manual` 校验的正式版），URL：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf>
- 补充规范：The RISC-V Debug Specification，Version 1.0, Revised 2025-02-21: Ratified

### F1：Volume I §31.3.7 Vector Start Index (vstart) Register

- 页码：手册第 286 页 / PDF 第 305 页
- 规范原文：
  > Normally, vstart is only written by hardware on a trap on a vector instruction, with the vstart value representing the element on which the trap was taken (either a synchronous exception or an asynchronous interrupt), and at which execution should resume after a resumable trap is handled. All vector instructions are defined to begin execution with the element number given in the vstart CSR, leaving earlier elements in the destination vector undisturbed, and to reset the vstart CSR to zero at the end of execution.
- 规范要求：陷入时报告的 `vstart` 是恢复执行的元素下标；从 `vstart` 开始重新执行时，编号小于 `vstart` 的目标元素必须保持不被破坏（已正确完成）。

### F2：Volume I §31.17.1 Precise vector traps

- 页码：手册第 369–370 页 / PDF 第 388–389 页
- 规范原文：
  > Precise vector traps require that:
  > 1. all instructions older than the trapping vector instruction have committed their results
  > 2. no instructions newer than the trapping vector instruction have altered architectural state
  > 3. any operations within the trapping vector instruction affecting result elements preceding the index in the vstart CSR have committed their results
  > 4. no operations within the trapping vector instruction affecting elements at or following the vstart CSR have altered architectural state except if restarting and completing the affected vector instruction will nevertheless produce the correct final state.
- 规范要求：精确向量陷入要求“所有位于 `vstart` 之前的元素的操作结果已经提交”（第 3 条），且“位于或晚于 `vstart` 的元素不得改变架构状态，除非重新执行能产生正确最终状态”（第 4 条）。

### F3：Volume I §31.17 Exception Handling

- 页码：手册第 369 页 / PDF 第 388 页
- 规范原文：
  > On a trap during a vector instruction (caused by either a synchronous exception or an asynchronous interrupt), the existing *epc CSR is written with a pointer to the trapping vector instruction, while the vstart CSR contains the element index on which the trap was taken.
- 规范要求：陷入时 `*epc` 指向陷入的向量指令，`vstart` 记录发生陷入的元素下标；处理后从该下标恢复必须产生正确最终状态。

### F4：Volume I §31.7.7 Unit-stride Fault-Only-First Loads

- 页码：手册第 308 页 / PDF 第 327 页
- 规范原文：
  > Load instructions may overwrite active destination vector register group elements past the element index at which the trap is reported. Similarly, fault-only-first load instructions may update active destination elements past the element that causes trimming of the vector length (but not past the original vector length). The values of these spurious updates do not have to correspond to the values in memory at the addressed memory locations.
- 规范要求：load 允许覆盖“陷入报告元素之后”的目标元素，但这条放宽不适用于陷入下标之前的元素；`vstart` 之前的元素仍受精确陷入第 3 条约束。

### F5：Debug Specification 1.0 §5.6 Multiple State Change Instructions

- 页码：手册第 64–65 页 / PDF 第 69–70 页
- 规范原文：
  > An instruction that performs multiple architectural state changes (e.g., register updates and/or memory accesses) might cause a trigger to fire at an intermediate point in its execution. As a result, architectural state changes up to that point might have been performed, while subsequent state changes, starting from the event that activated the trigger, might not have been. The definition of such an instruction will specify the order in which architectural state changes take place. Alternatively, it may state that partial execution is not allowed, implying that a mid-execution trigger must prevent any architectural state changes from occurring.
  >
  > Debuggers won't be aware if an instruction has been partially executed. When they resume execution, they will execute the same instruction once more. Therefore, it's crucial that partially executing the instruction and then executing it again leaves the hart in a state closely resembling the state it would have been in if the instruction had only been executed once.
- 规范要求：对于多状态变更指令（如向量 load/store），在指令中间触发 trigger 时，部分执行后再从恢复点重新执行，必须得到接近单次执行的状态；或者指令定义禁止部分执行。

## 行为对比

- Issue/架构期望：
  - `vse32.v`（`vl=4, e32`）在元素 1（`target_buf+4`）命中单条 `mcontrol6` Store 地址 trigger，陷入报告 `mcause=3`、`vstart=1`；`mret` 从 `vstart=1` 恢复后，元素 0 必须已经提交为 `0xaaaaaaaa`，四个元素最终为 `[0xaaaaaaaa, 0xbbbbbbbb, 0xcccccccc, 0xdddddddd]`（或若整拍被 squash，则必须报告 `vstart=0`，由 `mret` 从元素 0 重新执行）。
  - `vle32.v`（`vl=4, e32`）在元素 1 命中 Load 地址 trigger，`vstart=1`；元素 0 必须保持/获得 `0x11111111`，`mret` 后四个元素为 `[0x11111111, 0x22222222, 0x33333333, 0x44444444]`。
- 实际 RTL 行为：
  - Store：`StoreUnit.scala:405-410,502` 由 `triggerVaddr - vecBaseVaddr` 算出 `vstart=1`；`VMergeBuffer.scala:119-120` 在 `hasExp` 时发送 `VecFeedbacks.FLUSH`；`StoreQueue.scala:1261` 的 `toSbufferVecValid` 要求 `!exceptionValid && !vecHasExceptionFlagValid`，把整个 16 字节向量 store 流（含元素 0 的字节 `[0..3]`）压掉。`mret` 从 `vstart=1` 重执行时 `VSplit` 屏蔽元素 0（`0x000f`），最终 `DUT origin mask=0xfff0`，元素 0 永久丢失。DiffTest 观测：REF 提交 `data 0xaaaaaaaa, mask 0x0f`；DUT 提交 `data 0xbbbbbbbb00000000, mask 0xf0`。
  - Load：`LoadUnit.scala:929,964,968,984` 在 `s1_exception`（`breakPoint`）时置 `io.dcache.s1_kill` 并关闭 sbuffer/ubuffer/forward；但 `LoadUnit.scala:1860-1876` 仍用被 kill 的 `s3_merged_data_frm_pipe` 驱动 `vecldout`。`VMergeBuffer.scala:443-449` 在 trigger 异常时使用 `~x.bits.vecTriggerMask & x.bits.mask`（`vecTriggerMask=0x0010` 时为 `0xffef`）合并数据，把被 kill 的 DCache 垃圾写入 `v8[31:0]`（元素 0）及触发字节之后的字节，然后报告 `vstart=1`。DiffTest 观测：`v8_low different at pc = 0x008000009c, right = 0xbbbbbbbb11111111, wrong = 0xbbbbbbbbb639f6c8`。
- 偏差与证据：
  - Store 路径违反 §31.3.7 / §31.17.1 第 3 条：`vstart=1` 之前（元素 0）未提交，且 `mret` 后不再重新执行元素 0，导致永久丢失。
  - Load 路径违反 §31.3.7 / §31.17.1 第 3 条与 §31.7.7 的适用范围：`vstart=1` 之前的元素 0 被写入了非正确值；§31.7.7 只允许覆盖陷入元素之后的元素，不适用于元素 0。
  - 两条路径都违反 Debug Spec §5.6 的“部分执行后重执行应接近单次执行”要求。

## 判定与推理

- 为什么构成规范违背：两条路径都明确向架构报告了 `vstart=1`，因此元素 0 属于 `vstart` 之前的元素，必须已经完成（store）或保持正确（load）。实际 DUT 在 store 路径完全没有提交元素 0（`mask=0xfff0`），在 load 路径把 killed DCache 数据合并进元素 0（`v8_low` 错误），并在 `mret` 后从 `vstart=1` 恢复，使错误状态永久保留。这直接违反 Vector 1.0 精确向量陷入第 3 条与 `vstart` 语义。
- 是否属于实现定义/未规定：不是。`vstart` 语义与精确向量陷入是规范正式文本的强制要求；Debug Spec §5.6 对多状态变更指令的 trigger 语义也有明确要求。实现可以采取“整拍 squash 并报告 vstart=0”或“真正部分提交元素 0 后报告 vstart=1”，但当前实现报告 `vstart=1` 却既不提交元素 0（store）又破坏元素 0（load），两种合规方案都不满足。
- 替代解释或反例：
  - 触发元素为 0 时 `vstart=0`，元素 0 会被重新执行，不构成丢失；issue 报告的控制实验 s3/s4 通过，说明问题只在非零元素命中且 16 字节拍路径被整体处理时出现（本包未重复运行 s3–s6，见未确认项）。
  - Strided `vsse32.v`/`vlse32.v` 逐元素拆分流，元素 0 在元素 1 陷入前已提交，故不触发该问题（本包未重复运行 s5/s6）。
  - 这不能解释为 §31.7.7 允许的“load 越界/推测性覆盖”：规范只允许覆盖陷入报告元素之后的元素，而这里被破坏的是 `vstart=1` 之前的元素 0。

## 覆盖范围与未确认项

- 已核对章节：Volume I §31.3.7（printed p286 / PDF p305）、§31.17 与 §31.17.1（printed p369–370 / PDF p388–389）、§31.7.7（printed p308 / PDF p327）；Debug Spec 1.0 §5.6（printed p64–65 / PDF p69–70）。
- 未核对 / 待确认：
  - issue 描述中的对照程序 s3–s6 未在本包独立运行。
  - `kunminghu-v3` 对比 commit `04d38fe2acf604921bc3fe74b34e39a93a0115bc` 未测试。
  - issue 使用 GCC 14.2.0，本包使用 GCC 15.2.0，PC 地址与 issue 日志不同，但架构触发条件一致。
  - Debug Specification 使用本地 PDF（Version 1.0, Revised 2025-02-21: Ratified）核对，页码按该版本印刷页/PDF 页记录。

## 参考

- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=305>（Volume I §31.3.7，printed page 286）
- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=388>（Volume I §31.17/§31.17.1，printed pages 369–370）
- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=389>（Volume I §31.17.1，printed page 370）
- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=327>（Volume I §31.7.7，printed page 308）
- The RISC-V Debug Specification, Version 1.0, Revised 2025-02-21: Ratified, §5.6 Multiple State Change Instructions, printed pages 64–65 / PDF pages 69–70
