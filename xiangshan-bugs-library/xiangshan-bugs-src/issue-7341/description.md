### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

When a scalar store hits in the TLB (`!miss`), receives its store data (`datavalid = 1`), and raises a synchronous store exception—such as an S-mode store to a PMP read-only region (`mcause = 7`, Store/AMO Access Fault) or a U-mode store to an Sv39 read-only `W = 0` page (`mcause = 15`, Store/AMO Page Fault)—while the 16-entry `Sbuffer` is full and backpressuring `StoreQueue` dequeue, `StoreQueue` marks the faulting store `committed = 1` at ROB head before `brqRedirect` arrives and keeps it allocated in `[deqPtr, enqPtr)` waiting to drain through `dataBuffer`. Because `StoreQueue`'s store-to-load forwarding vector `allValidVec` does not exclude `hasException`, subsequent architectural loads executed inside the `mtvec` trap handler from the same physical address receive the uncommitted data of the faulting store (`0xdeadbeefcafebabe`) instead of the unmodified value in memory (`0x1111222233334444`), immediately failing NEMU difftest with zero RTL assertions firing.

First, when `StoreUnit` reports a TLB-hitting store exception at stage 2 (`io.storeAddrInRe(i).hasException`), `StoreQueue` records `hasException(stWbIndexReg) := true.B`, sets `addrvalid(stWbIndexReg) := true.B`, and clears `waitStoreS2(stWbIndexReg) := false.B`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:574-584
    val storeAddrInFireReg = RegNext(io.storeAddrIn(i).fire && !io.storeAddrIn(i).bits.miss) && io.storeAddrInRe(i).updateAddrValid
    val stWbIndexReg = RegEnable(stWbIndex, io.storeAddrIn(i).fire)
    when (storeAddrInFireReg) {
      pending(stWbIndexReg) := io.storeAddrInRe(i).mmio
      mmio(stWbIndexReg) := io.storeAddrInRe(i).mmio
      memBackTypeMM(stWbIndexReg) := io.storeAddrInRe(i).memBackTypeMM
      hasException(stWbIndexReg) := io.storeAddrInRe(i).hasException
      addrvalid(stWbIndexReg) := addrvalid(stWbIndexReg) || io.storeAddrInRe(i).hasException
      waitStoreS2(stWbIndexReg) := false.B
    }
```

Second, `Rob` exports `io.lsq.pendingPtr := RegNext(deqPtr)` unconditionally as the ROB head pointer, and `StoreQueue` marks any allocated scalar entry at or older than `pendingPtr` with `!waitStoreS2(ptr)` as `committed(ptr) := true.B` without checking `!hasException(ptr)`—one cycle before the exception redirect `io.brqRedirect` arrives:

```scala
// src/main/scala/xiangshan/backend/rob/Rob.scala:866-868
  io.lsq.commit := RegNext(io.commits.isCommit && io.commits.commitValid(0))
  io.lsq.pendingPtr := RegNext(deqPtr)
  io.lsq.pendingPtrNext := RegNext(deqPtrVec_next.head)
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1155-1170
    val ptr = cmtPtrExt(i).value
    val isCommit = WireInit(false.B)
    when (
      allocated(ptr) &&
      isNotAfter(uop(ptr).robIdx, GatedRegNext(io.rob.pendingPtr)) &&
      !needCancel(ptr) &&
      (!waitStoreS2(ptr) || isVec(ptr))) {
      if (i == 0){
        when ((mmioState === s_idle) || (mmioState === s_wait && scommit > 0.U)){
          when ((isVec(ptr) && vecMbCommit(ptr)) || !isVec(ptr)) {
            isCommit := true.B
            committed(ptr) := true.B
            commitVec(0) := true.B
          }
        }
```

Third, because `needCancel(i)` gates on `!committed(i)`, the trap redirect does not invalidate the faulting entry; instead, the entry stays allocated in `[deqPtr, enqPtr)` until it can advance through `dataBuffer` (which skips writing `Sbuffer` when `hasException` is set):

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1499-1505
  for (i <- 0 until StoreQueueSize) {
    needCancel(i) := allocated(i) && !committed(i) && uop(i).robIdx.needFlush(io.brqRedirect)
    when (needCancel(i)) {
      allocated(i) := false.B
      completed(i) := false.B
    }
  }
```

Finally, while `Sbuffer` / `dataBuffer` backpressure holds `deqPtr` behind the faulting entry, `allValidVec(j)` checks only `addrvalid(j) && datavalid(j) && allocated(j)` and omits `!hasException(j)`. Both `canForward1` and `canForward2` therefore include the faulting entry and forward its uncommitted bytes to architectural post-trap loads targeting the same address:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:673-686
    val addrValidVec = WireInit(VecInit((0 until StoreQueueSize).map(j => addrvalid(j) && allocated(j))))
    val dataValidVec = WireInit(VecInit((0 until StoreQueueSize).map(j => datavalid(j))))
    val allValidVec  = WireInit(VecInit((0 until StoreQueueSize).map(j => addrvalid(j) && datavalid(j) && allocated(j))))
    ...
    val forwardMask1 = Mux(differentFlag, ~deqMask, deqMask ^ forwardMask)
    val forwardMask2 = Mux(differentFlag, forwardMask, 0.U(StoreQueueSize.W))
    val canForward1 = forwardMask1 & allValidVec.asUInt
    val canForward2 = forwardMask2 & allValidVec.asUInt
```


### Expected behavior

A store entry with `hasException = 1` never forwards uncommitted store data to any load. Architectural loads in the trap handler read the unmodified value `0x1111222233334444` from `0x80020000`, matching NEMU and post-`fence` memory state.

### Environment

- XiangShan `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores (default assertions enabled and `STOP_COND=0`), Verilator emu, with and without NEMU difftest.
- Build commands:
  ```bash
  # kunminghu-v2 1-core
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # kunminghu-v2 2-core (default and STOP_COND=0)
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0
  ```

### To Reproduce

[storequeue-faulting-store-post-trap-forward.zip](https://github.com/user-attachments/files/36655536/storequeue-faulting-store-post-trap-forward.zip)

Attachment: `storequeue-faulting-store-post-trap-forward.zip`. It contains `pmp-store-fault-forward.S` (S-mode store to PMP read-only `0x80020000`, `mcause = 7`), `sv39-store-page-fault-forward.S` (U-mode store to Sv39 read-only `W = 0` leaf PTE at `0x80020000`, `mcause = 15`), `link.ld`, `build.sh` (rebuilds all four images and checks `SHA256SUMS`), two positive images (`pmp-store-fault-forward.bin`, `sv39-ro-page-fault-forward.bin` with 24 preceding cache-line stores saturating `Sbuffer`), two 1-knob controls (`control-pmp-store-fault.bin`, `control-sv39-ro-page-fault.bin` where `CTRL=1` drains `Sbuffer` via `fence rw, rw` before the faulting store), and a short README.

```bash
unzip storequeue-faulting-store-post-trap-forward.zip -d repro && cd repro
sh build.sh

./build/emu -i pmp-store-fault-forward.bin    --diff <nemu-so> -C 30000
./build/emu -i pmp-store-fault-forward.bin    --no-diff        -C 30000
./build/emu -i control-pmp-store-fault.bin    --diff <nemu-so> -C 30000

./build/emu -i sv39-ro-page-fault-forward.bin --diff <nemu-so> -C 30000
./build/emu -i sv39-ro-page-fault-forward.bin --no-diff        -C 30000
./build/emu -i control-sv39-ro-page-fault.bin --diff <nemu-so> -C 30000
```

| Image | Target / Mode | Result |
|---|---|---|
| `pmp-store-fault-forward.bin` | `kunminghu-v2` 1C, `--diff` | `a1` / `a3 different at pc = 0x0080000010, right = 0x1111222233334444, wrong = 0xdeadbeefcafebabe`; `Core 0: ABORT at pc = 0x80000010`, `instrCnt = 225, cycleCnt = 4,740` |
| `pmp-store-fault-forward.bin` | `kunminghu-v2` 1C, `--no-diff` | Prints `mc=0000000000000007 a1=DEADBEEFCAFEBABE a3=DEADBEEFCAFEBABE a4=1111222233334444`; reaches `bug_hit` (`a0 = 1`) at `pc = 0x80000328`, `instrCnt = 867, cycleCnt = 10,159`, zero assertions |
| `control-pmp-store-fault.bin` | `kunminghu-v2` 1C, `--diff` & `--no-diff` | Prints `mc=0000000000000007 a1=1111222233334444 a3=1111222233334444 a4=1111222233334444`; reaches `all_done` (`a0 = 0`) at `pc = 0x800002f4`, `instrCnt = 814, cycleCnt = 10,081`, passes NEMU difftest |
| `sv39-ro-page-fault-forward.bin` | `kunminghu-v2` 1C, `--diff` | `a1` / `a3 different at pc = 0x0080000128, right = 0x1111222233334444, wrong = 0xdeadbeefcafebabe`; `Core 0: ABORT at pc = 0x80000128`, `instrCnt = 11,909, cycleCnt = 8,091` |
| `sv39-ro-page-fault-forward.bin` | `kunminghu-v2` 1C, `--no-diff` | Prints `mc=000000000000000F a1=DEADBEEFCAFEBABE a3=DEADBEEFCAFEBABE a4=1111222233334444`; reaches `bug_hit` (`a0 = 1`) at `pc = 0x800003e8`, `instrCnt = 12,552, cycleCnt = 13,499`, zero assertions |
| `control-sv39-ro-page-fault.bin` | `kunminghu-v2` 1C, `--diff` & `--no-diff` | Prints `mc=000000000000000F a1=1111222233334444 a3=1111222233334444 a4=1111222233334444`; reaches `all_done` (`a0 = 0`) at `pc = 0x800003b4`, `instrCnt = 12,499, cycleCnt = 13,450`, passes NEMU difftest |
| `pmp-store-fault-forward.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--no-diff` | Prints `mc=0000000000000007 a1=DEADBEEFCAFEBABE a3=DEADBEEFCAFEBABE a4=1111222233334444`; reaches `bug_hit` (`a0 = 1`) at `pc = 0x80000328`, `instrCnt = 867, cycleCnt = 10,216`, zero assertions |
| `control-pmp-store-fault.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--no-diff` | Prints `mc=0000000000000007 a1=1111222233334444 a3=1111222233334444 a4=1111222233334444`; reaches `all_done` (`a0 = 0`) at `pc = 0x800002f4`, `instrCnt = 814, cycleCnt = 10,140` |
| `sv39-ro-page-fault-forward.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--no-diff` | Prints `mc=000000000000000F a1=DEADBEEFCAFEBABE a3=DEADBEEFCAFEBABE a4=1111222233334444`; reaches `bug_hit` (`a0 = 1`) at `pc = 0x800003e8`, `instrCnt = 12,552, cycleCnt = 13,556`, zero assertions |
| `control-sv39-ro-page-fault.bin` | `kunminghu-v2` 2C (default & `STOP_COND=0`), `--no-diff` | Prints `mc=000000000000000F a1=1111222233334444 a3=1111222233334444 a4=1111222233334444`; reaches `all_done` (`a0 = 0`) at `pc = 0x800003b4`, `instrCnt = 12,499, cycleCnt = 13,507` |

### Additional context

_No response_
