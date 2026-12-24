### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v2

### Describe the bug

A loop with three strided vector stores between an older store (late address) and a load `j`, followed by a store `S` to the same address 160 instructions after `j`, stops the emu at cycle 4594 with:

```
Ftq received a redirect after its commit, check backend or replay
commPtr is before ifuWbPtr!
deqPtr is older than enqPtr!
```

`j` executes before the older store has its address, so it enters LoadQueueRAW. A RAW entry is released only when `stAddrReadySqPtr` passes the load's `sqIdx`; the commit of the load does not release it:

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:183-188
  for (i <- 0 until LoadQueueRAWSize) {
    val deqNotBlock = Mux(!allAddrCheck, !isBefore(io.stAddrReadySqPtr, uop(i).sqIdx), true.B)
    val needCancel = uop(i).robIdx.needFlush(io.redirect)

    when (allocated(i) && (deqNotBlock || needCancel)) {
      allocated(i) := false.B
```

`stAddrReadySqPtr` moves at most 4 StoreQueue entries per cycle:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:430-438
  val IssuePtrMoveStride = 4
  ...
  val addrReadyLookupVec = (0 until IssuePtrMoveStride).map(addrReadyPtrExt + _.U)
  ...
  val nextAddrReadyPtr = addrReadyPtrExt + PriorityEncoder(VecInit(addrReadyLookup.map(!_) :+ true.B))
  addrReadyPtrExt := nextAddrReadyPtr
```

Each `vsse8.v` with 16 elements uses one ROB entry and 16 StoreQueue entries. After the older store gets its address, the pointer needs at least 12 cycles to pass the 48 entries of the three vector stores. In that time `j` commits and the ROB moves on, while `j` is still allocated in LoadQueueRAW.

When `S` sends its address, every allocated RAW entry with `isAfter(uop(j).robIdx, S.robIdx)` and a matching address is a rollback candidate:

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:297-299
    val entryNeedCheck = GatedValidRegNext(VecInit((0 until LoadQueueRAWSize).map(j => {
      allocated(j) && storeIn(i).valid && isAfter(uop(j).robIdx, storeIn(i).bits.uop.robIdx) && datavalid(j) && !uop(j).robIdx.needFlush(io.redirect)
    })))
```

`robIdx` is a circular pointer with `RobSize` = 160. `S` is 160 entries after `j`, so the two indices have the same value and different flag bits, and `isAfter(j, S)` is true. The committed `j` is treated as younger than `S` and selected for rollback, which FTQ reports as a redirect after commit.

### Expected behavior

A load that has already committed is not selected as a rollback target.

### Environment

- XiangShan: kunminghu-v2 `3624cdcaa6`, KunminghuV2Config, 1 core, Verilator emu, difftest with NEMU.

### To Reproduce

[raw-age-wrap.zip](https://github.com/user-attachments/files/35603965/raw-age-wrap.zip)

Attachment: `raw-age-wrap.zip`. It contains `raw-age-wrap.S`, `raw-age-wrap.bin`, the control `raw-control.bin` (`-DCONTROL`: two vector stores instead of three), `build.sh` (rebuilds the images with LLVM and checks `SHA256SUMS`), and a short README.

Each of 300 iterations: four dependent `div` produce 0 late; the oldest store writes `DATA + 0`; three `vsse8.v` (16 elements, stride 3) write other addresses; `j` loads `DATA + 0x8000`; 159 never-taken branches; `S` stores to `DATA + 0x8000`.

```bash
./build/emu -i raw-age-wrap.bin -C 300000
./build/emu -i raw-control.bin  -C 300000
```

| Image | Result |
|---|---|
| `raw-age-wrap.bin` | The three assertion messages above at time 4598, `ABORT` at pc `0x80000228` (cycle 4594, 665 instructions). Same with `--no-diff` |
| `raw-control.bin` | `HIT GOOD TRAP` at pc `0x80000308` (cycle 29254). Same with `--no-diff` |

### Additional context

_No response_
