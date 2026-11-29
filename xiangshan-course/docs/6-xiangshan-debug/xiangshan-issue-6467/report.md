# XiangShan Issue #6467：Store Queue 残留状态导致重复出队

## 1. 问题与结论

[Issue #6467](https://github.com/OpenXiangShan/XiangShan/issues/6467) 报告了 Store Queue（SQ）中的重复出队问题：执行 vector store 时，释放指针 `deqPtr` 越过数据读取指针 `rdataPtr`，触发 `double deq` 和指针检查断言；关闭断言后，DiffTest 检测到 store commit 的地址与字节掩码不一致。

**根因是物理 SQ 槽位复用时，inactive vector entry 携带了残留的 `handleFinish`，而出队逻辑没有将 inactive credit 与 uncache credit 互斥。** 同一个 entry 因而可能贡献两次出队计数，推动释放指针多走一步。

上游 [PR #6474](https://github.com/OpenXiangShan/XiangShan/pull/6474) 在 `uncacheMove` 条件中加入 `!vecInactive`，让 inactive entry 只走自己的跳过路径。这个问题的关键是完成状态的适用范围，而不是循环队列的取模运算，也不是两个 pointer 的 inactive gate 写法不同。

下面按“故障现象 → 状态生命周期 → credit 计算 → 波形 → 修复 → 复现”展开。原理图用于解释源码中的因果关系，波形图用于核对实际观测值。

## 2. 故障现象与触发条件

### 2.1 从断言找到被破坏的不变量

[断言日志](evidence/original-assert.log) 中的关键信息为：

```text
double deq! index: 3
deqPtr shouldn't exceed rdataPtr!
pointer update error!
Core-0 instrCnt = 274, cycleCnt = 5,468
```

`deqPtr` 负责释放物理 SQ entry，`rdataPtr` 表示读取和向后续通路移交数据的进度。释放不能越过读取进度；因此，看到这组断言后，应先检查 `sqDeqCnt` 是否多算，以及被释放 entry 是否仍有合法内容。

[关闭断言的日志](evidence/original-noassert-mismatch.log) 显示了架构可见的错误：

```text
REF commits addr 0x80060050, data 0x0, mask 0x000c, pc 0x80000414
DUT commits addr 0x80060052, data 0x0, mask 0x0003, pc 0x80000414, robidx 0x10a
```

[反汇编](materials/id_0_1142.disasm) 中的目标指令是：

```asm
80000414: 02035527  vse16.v v10,(t1)
```

前面的地址计算指向 `d_5_3=0x80060050`。这里直接确认的是 store event 的 **addr/mask 错配**；仅凭地址字段相差 `+2`，不能推断实际写入字节的偏移，还需结合对应的地址对齐和 mask 编码。日志末尾的 `ABORT PC=0x8000044a` 是退出位置，不能替代出错 event 的 PC `0x80000414`。

### 2.2 理解 SQ 中的几个状态

STA 是 Store Address 通路；NC/MMIO/CBO 分别指不可缓存访问、内存映射 I/O 和缓存块操作。credit 在本文中表示某个完成条件为出队贡献的一次计数。

物理 entry 是可复用的槽位；lane 是一次出队窗口中的位置。`lane 0` 表示窗口队首，并不表示物理槽位编号一定为 0。

| 状态或信号 | 含义 |
|---|---|
| `addrValid` / `dataValid` | 该 entry 是否已经收到有效地址 / 数据 |
| `vecInactive` | 该 entry 对应不需要实际写内存的 vector element |
| `committed` | 该 entry 已满足 SQ 的提交条件 |
| `handleFinish` | NC/MMIO/CBO 等特殊请求已经完成，可用于推进出队 |
| `sqDeqCnt` | 当前释放的 entry 数量，由多个来源的 credit 计算得到 |
| `dataQueue` | SQ 到 Sbuffer 之间的中间队列 |

inactive vector element 不需要向 Sbuffer 写数据，但它占用的物理槽位仍要按顺序释放。本例的危险组合出现在队首：

```text
committed = 1
vecInactive = 1
handleFinish = 1  ← 可能来自该物理槽位的前一次使用
```

这个组合如何形成，以及它为什么会重复计数，需要分别查看字段的写入逻辑和出队消费逻辑。

## 3. Bug 分析：残留状态怎样变成额外 credit

本节使用 [NewStoreQueue.scala 源码快照](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala)。重点追踪两条链：`STA / 完成响应 → entry 状态 → credit`，以及 `credit → next pointer → deqCancel → 断言`。

### 3.1 同一槽位为什么可能留下 handleFinish

![图 1：同一物理 SQ 槽位的状态残留](images/01-slot-state-reuse.png)

图 1 按源码关系示意同一个物理槽位的复用过程。普通 STA 写入会重新初始化 `handleFinish`；inactive 路径没有这次写入，字段便可能继续保留旧值。

[STA 初始化与完成更新，1604、1621、1655 行](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1604)：

```scala
val ncFinish = io.toUncacheBuffer.idResp.valid &&
  !io.toUncacheBuffer.idResp.bits.is2lq && isPbmtNC(dataEntries(i).memoryType)
val handleFinishSet = rdataPtrExt.head.value === i.U && (io.writeBack.fire || ncFinish)

val staValidSetVec = VecInit(io.fromStoreUnit.storeAddrIn.map { case port =>
  val index = port.bits.uop.sqIdx.value
  val setValid = index === i.U && port.fire && !needCancel(i)
  setValid
})
val staSetValid = staValidSetVec.reduce(_ || _)

when(staSetValid) {
  ctrlEntries(i).handleFinish := false.B
}.elsewhen(handleFinishSet) {
  ctrlEntries(i).handleFinish := true.B
}
```

`handleFinish` 是 SQ 控制项中的完成标志，其字段注释说明用于 NC/MMIO/CBO dequeue。生产链是完成响应/写回握手 → `handleFinishSet` → 物理 entry 寄存器；STA 端口 fire → `staSetValid` 是复用该槽位时的清零条件。dequeue/cancel 本身没有在这一写点清除该字段。inactive entry 不经过 STA，所以没有这一初始化事件；不能把“寄存器曾经 reset 为 0”当成每次复用均为 0。

### 3.2 inactive entry 怎样进入 committed 状态

[inactive 标记，1689 行](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1689)：

```scala
val vecIncativCommit = commitPtrExt.map(ptr =>
  !ctrlEntries(i).addrValid && !ctrlEntries(i).dataValid &&
  ptr.isBefore(virtualStoreQueueRetiredPtr) && ptr.value === i.U
).reduce(_ || _)
when(vecIncativCommit) {
  ctrlEntries(i).vecInactive := true.B
}.elsewhen(deqCancel || needCancel(i)) {
  ctrlEntries(i).vecInactive := false.B
}
```

[commit 条件，1940 行](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1940)：

```scala
when((commitPtrExt(i).isBefore(virtualStoreQueuePreCommitPtr.bits) &&
      virtualStoreQueuePreCommitPtr.valid ||
      commitPtrExt(i).isBefore(virtualStoreQueueRetiredPtr)) &&
      commitPtrExt(i) =/= physicalQueueUpper &&
      !ctrlEntries(ptr).hasException && !ctrlEntries(ptr).waitStoreS2 &&
      ctrlEntries(ptr).allValid || ctrlEntries(ptr).vecInactive) {
  if(i == 0) { commitVec(i) := true.B }
  else       { commitVec(i) := commitVec(i - 1) }
}
ctrlEntries(ptr).committed := commitVec(i) || ctrlEntries(ptr).committed
```

最外层的 `|| vecInactive` 允许 inactive 项绕过 `allValid`，但后续 commit lane 仍要求前驱 `commitVec(i-1)`。inactive 项可以在缺少有效地址和数据时提交；若槽位已有 `handleFinish=1`，这里不会把它清除。

### 3.3 同一 entry 如何被计数两次

![图 2：队首 entry 修复前后的 credit 计算](images/02-double-credit-fix.png)

图 2 固定队首 `committed=1, vecInactive=1, handleFinish=1`，并令 Sbuffer credit 为 0。两个条件都满足时，旧逻辑会得到两个 credit；加上 `!vecInactive` 后，uncache 分支为 0，只剩一个 inactive credit。这是单 entry 的逻辑示意，不是对裁剪波形中 entry 身份的推断。

[deq 侧 credit 公式，1272—1293 行](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1272)：

```scala
deqPtrVectorInactiveValid(i) := ctrl.committed && ctrl.vecInactive
private val deqPtrVectorInactiveMove =
  Cat(deqPtrVectorInactiveValid.zipWithIndex.map { case (v, i) =>
    if(i == 0) v
    else v && (deqPtrVectorInactiveValid(i - 1) ||
               deqPtrMoveFromSbuffer(i - 1).asBool)
  })
private val uncacheMove =
  VecInit(deqCtrlEntries.map(x => x.handleFinish && x.committed)).asUInt
val deqCount = Cat(deqPtrMoveFromSbuffer.asUInt,
                   deqPtrVectorInactiveMove, uncacheMove)
io.sqDeqCnt := PopCount(VecInit(deqCount).asUInt)
io.deqPtrExtNext := io.deqPtrExt.map(_ + io.sqDeqCnt)
```

`deqPtrExt` 选出 `deqCtrlEntries`，其完成状态进入 DeqModule；模块将三类 credit 拼接后 PopCount，再反馈 PhysicalStoreQueue 的指针和清理逻辑。PopCount 不识别两个 bit 是否对应同一 entry，也不去重。

对**队首 lane 0**，`committed && vecInactive && handleFinish` 已足以让 inactive 和 uncache 两项同时为 1。对于 lane 1，inactive move 还受前驱条件约束，不能省略该条件宣称三个输入对任意位置都足够。修复前的 `uncacheMove` 没有相同的前驱约束，因而还可能提前贡献 credit。

`inactiveMove` 使用 `Cat(Seq(...))`，`uncacheMove` 使用 `VecInit(...).asUInt`，两者位序不同。[包内生成 RTL 的相关赋值](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/repro/tb/DeqModule.prefix.sv:627) 可化简为：

```systemverilog
deqPtrVectorInactiveMove = {inactiveValid_0,
  inactiveValid_1 & (inactiveValid_0 | deqPtrMoveFromSbuffer_0)};
uncacheMove = {handle_1 & committed_1, handle_0 & committed_0};
```

因此不能直接把这两个原始 mask 按同一 bit index 做 AND，再断言它们对应同一 entry。

### 3.4 多算一次为什么会触发 double deq

[deqCancel，1592 行](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1592)：

```scala
val deqCancel = VecInit(deqPtrExt.zipWithIndex.map { case (ptr, j) =>
  ptr.value === i.U && sqDeqCnt > j.U
}).asUInt.orR
```

[清理 committed 与 pointer 断言，1958—1965 行](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1958)：

```scala
for (i <- 0 until EnsbufferWidth) {
  val ptr = deqPtrExt(i).value
  when(sqDeqCnt > i.U) { ctrlEntries(ptr).committed := false.B }
}
XSError(commitPtrExt.head < deqPtrExt.head ||
        commitPtrExt.head < rdataPtrExt.head, "pointer update error!\n")
```

[同文件 1805 行的 double-deq 断言](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1805) 为：

```scala
XSError(!ctrlEntries(i).addrValid && !ctrlEntries(i).vecInactive && deqCancel,
        s"double deq! index: ${i}\n")
```

额外 credit 推动指针越过正确释放边界，后续 `deqCancel` 命中无有效地址、也非 inactive 的槽位，产生 double deq。队列回绕使该现象显现，但不是 Boolean 级根因；定向测试无需先绕满 64 项即可触发双计数。

### 3.5 为什么不能直接统一两个 pointer 的 gate

[rdata 侧，1306—1319 行](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/evidence/source/68901834-NewStoreQueue.scala:1306)：

```scala
rdataPtrVectorInactiveValid(i) :=
  ctrl.committed && dataQueue.io.empty && ctrl.vecInactive
private val rdataPtrVectorInactiveMove =
  Cat(rdataPtrVectorInactiveValid.zipWithIndex.map { case (v, i) =>
    if(i == 0) v
    else v && (rdataPtrVectorInactiveValid(i - 1) ||
               pipelineConnectFireNum(i - 1).asBool)
  })
private val rdataMoveCnt =
  Cat(pipelineConnectFireNum, rdataPtrVectorInactiveMove, otherMove)
io.rdataPtrMoveCnt := PopCount(rdataMoveCnt)
```

同文件的注释区分了两个阶段：deqPtr 由写入 Sbuffer 的完成 credit、特殊写回、inactive 项驱动；rdataPtr 由 NC 请求确认、写入 SQ→Sbuffer 的中间队列、inactive 项驱动。前者使用延迟的 `RegNext(dataQueue.io.deqPtrMove)`，后者使用当前 pipeline fire 及 `dataQueue.empty`。

两者对应的完成事件不同，前驱条件和空队列要求自然也不同。[维护者说明](https://github.com/OpenXiangShan/XiangShan/issues/6467#issuecomment-5522852062) 确认这种不对称是设计意图；本 Bug 的修复只需限制 `uncacheMove` 的适用 entry。

## 4. 波形分析：从额外计数追到指针越界

### 4.1 波形范围与读取方法

分析使用 **[wavekit 开源仓库](https://github.com/cxzzzz/wavekit) 的 `VcdReader`** 查询 [SQ 裁剪 VCD](evidence/sq-window-5455-5475.vcd)，脚本为 [audit-vcd-wavekit.py](repro/audit-vcd-wavekit.py)，查询输出见 [wavekit-query.txt](evidence/wavekit-query.txt)。顶层为 `storeQueue_slice`，信号 reference 保留 `TOP/SimTop/cpu/.../storeQueue/physicalQueue` 层级。

VCD 的 timescale 为 `1ns`，实际数据范围为 t=5455—5468。文件没有 clock/reset，表中取每个 timestamp 更新后的最终值，不能把相邻时间标签直接当作连续时钟周期。裁剪波形也没有 `handleFinish`、`uncacheMove` 本体和 PC/ROB 身份，因此这里核对的是 SQ 局部状态。

### 4.2 全窗口：先检查回绕，再检查 credit

![SQ 指针回绕窗口](waveforms/issue6467-01.png)

图中 `deq`、`rdata` 和 `nextDeq` 显示指针的 6-bit value。虚线 `uncache credit count` 是按源码公式反推的数量，不是直接观测的 mask。

| VCD t（ns） | deq 低位 | rdata 低位 | nextDeq 低位 | sqDeqCnt | sbMove [1:0] | inactive mask | rmove | dq.empty | 推得 uncache **PopCount** | cancel3 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 5455 | 50 | 54 | 52 | 2 | 11 | 00 | 2 | 0 | 0 | 0 |
| 5456 | 54 | 58 | 56 | 2 | 11 | 00 | 2 | 0 | 0 | 0 |
| 5457 | 56 | 60 | 58 | 2 | 11 | 00 | 2 | 0 | 0 | 0 |
| 5458 | 58 | 62 | 60 | 2 | 11 | 00 | 0 | 0 | 0 | 0 |
| 5459 | 60 | 62 | 62 | 2 | 11 | 00 | 0 | 1 | 0 | 0 |
| 5460 | 62 | 62 | 62 | 0 | 00 | 00 | 0 | 1 | 0 | 0 |
| 5461 | 62 | 62 | 62 | 0 | 00 | 00 | 0 | 1 | 0 | 0 |
| 5462 | 62 | 62 | 62 | 0 | 00 | 00 | 1 | 1 | 0 | 0 |
| 5463 | 62 | 63 | 62 | 0 | 00 | 00 | 0 | 0 | 0 | 0 |
| 5464 | 62 | 63 | 0 | 2 | 01 | 01 | 1 | 1 | 0 | 0 |
| 5465 | 0 | 0 | 1 | 1 | 00 | 00 | 1 | 1 | 1 | 0 |
| 5466 | 1 | 1 | 3 | 2 | 00 | 10 | 0 | 0 | **1** | 0 |
| 5467 | 3 | 1 | 4 | 1 | 01 | 00 | 0 | 1 | 0 | **1** |
| 5468 | 4 | 1 | 4 | 0 | 00 | 00 | 0 | 1 | 0 | 0 |

关键在 t=5466：`sqDeqCnt=2`，Sbuffer 没有贡献 credit，而 `inactiveMove=10₂` 只有一个置位 bit。

```text
PopCount(uncacheMove)
  = sqDeqCnt - PopCount(sbufferMove) - PopCount(inactiveMove)
  = 2 - 0 - 1
  = 1
```

所以两个 credit 中，一个来自 inactive 项，另一个来自 uncache 项。**mask 的数值 2 不等于两个 credit。** 这个计算只能确定 uncache credit 的数量，不能单凭裁剪 VCD 确定它属于哪个 entry。

### 4.3 放大窗口：指针怎样越过合法边界

![图 3：实际采样值中的出队指针越界](images/03-pointer-overrun.png)

图 3 只使用 VCD 中的采样值：

1. t=5464，`deq=62`、`sqDeqCnt=2`，计算出的 `nextDeq=(62+2) mod 64=0`，进入回绕区间。
2. t=5466，`deq=rdata=1`，但 `nextDeq=3`，同时 `rdataPtrMoveCnt=0`。出队侧准备前进两项，读取侧没有推进。
3. t=5467，`deq=3`、`rdata=1`；两者的 first/second flags 都是 `0/1`，因此这是同一代际内的真实超前，不是仅比较低位造成的误读。
4. 同一标签下 `sqDeqCnt=1`、`deqCancel[3]=1`，而 entry 3 的 `addrValid=0`、`vecInactive=0`，满足 `double deq` 断言条件。

![额外 credit 与 double deq 的波形放大图](waveforms/issue6467-02.png)

这条观测链与日志中的指针断言一致；残留 `handleFinish` 为什么能产生错误 credit，则由第 3 节源码和第 6 节定向 RTL 实验解释。两类证据需要结合使用。

片段开头 t=5455 的 `nextDeq=52`，下一标签的 `deq` 却是 54，说明不能假定每条记录恰好对应一次寄存器更新。排查时应同时检查完整 pointer flags、采样方式和数据连续性，避免仅凭低位值或标签差推算时钟拍数。

## 5. 修复原理

[上游修复补丁](repro/upstream-fix.diff) 只修改了 `uncacheMove` 的适用条件：

```diff
- private val uncacheMove = VecInit(deqCtrlEntries.map(x => x.handleFinish && x.committed)).asUInt
+ private val uncacheMove = VecInit(deqCtrlEntries.map(x => x.handleFinish && x.committed && !x.vecInactive)).asUInt
```

对普通 NC/MMIO/CBO entry，`vecInactive=0`，原完成路径保留。对 inactive entry，即使槽位残留 `handleFinish=1`，uncache 分支也不会再贡献 credit。

| entry 条件 | 修复前 | 修复后 |
|---|---|---|
| committed，非 inactive，特殊请求已完成 | uncache 路径贡献 1 | 仍贡献 1 |
| committed，inactive，handleFinish=0 | inactive 路径贡献 1 | 仍贡献 1 |
| committed，inactive，handleFinish=1，位于队首 | 两条路径各贡献 1 | 只保留 inactive 的 1 |

修复在消费点限定完成字段的适用类型，并没有要求每次释放时清除 `handleFinish`。下一次有效 STA 写入仍负责初始化该字段。设计原则是：**同一 entry 的多个出队来源必须互斥；不能依赖特殊路径一定执行普通路径的初始化。**

## 6. 最小 RTL 复现

### 6.1 测试目标

全核程序涉及槽位复用、vector 拆分和 Sbuffer 时序。为了单独验证重复计数，将 DeqModule 队首的三个 Boolean 输入枚举成八组，其余输入固定，Sbuffer 不贡献 credit，第二个 entry 保持未 committed。

[测试平台](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/repro/tb/inactive_handlefinish_tb.sv:560) 在这组约束下检查：

```text
expected = committed && (inactive || handleFinish)
```

预期行为是一个 entry 最多贡献一次释放。包内 [修复前 RTL](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/repro/tb/DeqModule.prefix.sv) 和 [修复后 RTL](D:/AAA-workbench/OpenXiangShan/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/repro/tb/DeqModule.fixed.sv) 的功能差异仅为 `uncacheMove` 增加 `!vecInactive`。

| committed | inactive | handleFinish | 修复前 sqDeqCnt | 修复后 sqDeqCnt |
|---:|---:|---:|---:|---:|
| 0 | 0 | 0 | 0 | 0 |
| 0 | 0 | 1 | 0 | 0 |
| 0 | 1 | 0 | 0 | 0 |
| 0 | 1 | 1 | 0 | 0 |
| 1 | 0 | 0 | 0 | 0 |
| 1 | 0 | 1 | 1 | 1 |
| 1 | 1 | 0 | 1 | 1 |
| 1 | 1 | 1 | **2，违反预期** | **1** |

### 6.2 执行与结果判断

环境需要 Linux/WSL、bash、Verilator、make 和 C++ 编译器。从本案例根目录执行：

```bash
bash repro/run-boundary-test.sh
```

输出应先出现修复前的失败：

```text
CASE committed=1 inactive=1 handleFinish=1 sqDeqCnt=2 nextDeq=2 expected=1
```

然后修复后八组通过：

```text
RTL_CASES_PASS count=8
boundary test passed: pre-fix fails, fixed passes
```

脚本只有同时观察到“修复前按预期失败”和“修复后全部通过”才返回成功。参考输出为 [boundary-prefix.log](evidence/boundary-prefix.log) 和 [boundary-fixed.log](evidence/boundary-fixed.log)。默认并行度 `JOBS=2`，临时构建目录由脚本创建并打印，也可显式设置：

```bash
OUT_DIR=/tmp/issue6467-boundary JOBS=2 bash repro/run-boundary-test.sh
```

这个实验直接验证 DeqModule 的组合逻辑，不模拟 PhysicalStoreQueue 中 STA 写入、完成、回绕和复用的完整过程。要动态验证字段残留过程，应同时记录槽位代际、STA valid/ready/fire、`handleFinishSet`、`vecInactive`、`committed` 和逐 entry credit，并关联 ROB/PC。

## 7. 全核 ELF 复现

### 7.1 准备源码与配置

全核复现使用 [原始 ELF](materials/id_0_1142.elf)。构建基线固定为 `689018340eb22cb639bdfa1f83c5abb508be0df5`，以便 [replay-config.patch](repro/replay-config.patch) 和修复补丁能直接应用。

准备两个独立、干净的 checkout，分别用于修复前和修复后。按项目说明配置 Java、mill、firtool、Verilator、C++ 工具链和 NEMU，再在每个工作区中执行：

```bash
# XS_DIR 为当前待构建工作区，CASE_DIR 为本案例的绝对路径。
cd "$XS_DIR"
git checkout --detach 689018340eb22cb639bdfa1f83c5abb508be0df5
git submodule update --init --recursive
git apply --check "$CASE_DIR/repro/replay-config.patch"
git apply "$CASE_DIR/repro/replay-config.patch"
```

配置 `Issue6467ReplayConfig` 在 `MinimalConfig` 上将物理 SQ 大小设为 64。两个工作区使用相同配置，其中修复后工作区额外应用一行补丁：

```bash
# 仅在修复后工作区执行。
git apply --check "$CASE_DIR/repro/upstream-fix.diff"
git apply "$CASE_DIR/repro/upstream-fix.diff"
```

分别构建，避免复用另一工作区的 RTL 或仿真器：

```bash
make emu CONFIG=Issue6467ReplayConfig NUM_CORES=1 -j2
```

### 7.2 运行相同 ELF

回到案例根目录，使用同一个 NEMU 动态库、相同 seed 和运行参数进行对照：

```bash
MODE=buggy XS_DIR=/path/to/pre-fix ALLOW_UNPINNED_EMU=1 \
  REF=/path/to/pinned-nemu bash repro/run-full-elf.sh

MODE=fixed XS_DIR=/path/to/fixed ALLOW_UNPINNED_EMU=1 \
  REF=/path/to/pinned-nemu bash repro/run-full-elf.sh
```

[run-full-elf.sh](repro/run-full-elf.sh) 运行已经构建好的 emu，不自动构建。`ALLOW_UNPINNED_EMU=1` 用于明确使用自行重建的二进制，ELF 哈希仍会校验。默认超时 600 秒、最大运行 200000 cycles，可通过 `TIMEOUT` 和 `MAX_CYCLES` 调整。

脚本会保存源码差异、输入哈希、运行参数和返回码。新增但未跟踪的配置或探针文件需另行保存，NEMU 哈希应在两组中保持一致。默认结果目录位于 `evidence/` 下，也可设置 `OUT_DIR`。

### 7.3 怎样判断复现与修复

修复前应检查 SQ 断言和目标 entry 状态；修复后应检查 workload 是否到达 GOOD TRAP，且没有 SQ 断言或 store commit mismatch。不能只搜索某条错误字符串就判断通过。

| 返回码 | 含义 |
|---:|---|
| 0 | buggy：观察到预期非零退出及 SQ 断言；fixed：emu 成功退出、GOOD TRAP 且没有候选错误 |
| 1 | 出现候选错误，或 buggy 模式没有出现预期失败 |
| 2 | 输入、工具、源码或哈希检查失败 |
| 3 | fixed 运行未完成，例如超时、watchdog、ABORT 或没有 GOOD TRAP |

通用 store mismatch 还需要通过 PC、addr/mask 和 entry 身份确认是否属于本 Bug。若执行没有到达目标 store，应先排查阻塞位置，不能将未完成的运行当作修复成功。

## 8. 波形复查与材料使用

### 8.1 查询原始数据

使用 wavekit 查询 VCD，并重绘波形图片：

```bash
python3 -m venv /path/to/issue6467-venv
/path/to/issue6467-venv/bin/pip install numpy vcdvcd pylibfst cairocffi
/path/to/issue6467-venv/bin/python repro/audit-vcd-wavekit.py --wavekit-root /path/to/wavekit
/path/to/issue6467-venv/bin/python repro/render-waveforms.py
```

`--wavekit-root` 指包含 `src/wavekit` 的仓库。若源码导入缺少 `wavekit.readers.value_change`，按 wavekit 项目说明编译所需扩展。绘图需要 pycairo 或 cairocffi 及系统 Cairo 运行库。查询成功时输出 `VCD_WITNESSES_PASS`。

在波形查看器中，可按以下顺序查找信号：

```text
deqPtrExt_0_value / rdataPtrExt_0_value + first_flag / second_flag
    ↓
io_sqDeqCnt / io_deqPtrExtNext_0_value
    ↓
deqPtrMoveFromSbuffer_* / deqPtrVectorInactiveMove
    ↓
deqCancel_3 / ctrlEntries_3_addrValid / ctrlEntries_3_vecInactive
```

先对齐进制与位序，再对照源码计算 credit。`Cat(Seq(...))` 和 `VecInit(...).asUInt` 的位序差异尤其容易把 lane 身份读反。

### 8.2 材料与分析范围

| 材料 | 用途 |
|---|---|
| `materials/id_0_1142.*` | ELF、汇编输入和反汇编 |
| `evidence/original-*.log` | 断言与 store event 失败现场 |
| `evidence/sq-window-5455-5475.vcd`、`wavekit-query.txt` | SQ 局部采样值和查询结果 |
| `evidence/boundary-*.log` | 最小 RTL 对照输出 |
| `evidence/source/` | Bug 分析引用的源码快照 |
| `repro/` | 测试平台、构建配置、补丁和查询脚本 |
| `images/`、`waveforms/` | Bug 原理图和实际数据波形图 |

裁剪波形没有前端、ROB/PC、CSR、redirect、FSM 和完整 DCache 写端口，不能从这个窗口扩展出目标指令的全流水线或实际写入字节结论。图 1、图 2 解释状态与计数机制；图 3 和波形图核对局部错误表现；最小 RTL 则单独验证修复条件。

分析同类问题时，先检查字段在哪些路径初始化，再检查哪些逻辑消费这些字段。特殊 entry 绕过普通初始化并不一定有错，但消费端必须明确其有效范围，且每个 entry 只能贡献一次出队。
