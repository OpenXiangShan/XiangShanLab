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

A pure straight-line scalar RV64GC load/store sequence can outrun `LoadQueueReplay`'s `FreeList` drain rate, skip a newly freed slot, and allocate a stale index on `ldu 2` while `canAllocate = 3'b110` and `doAllocate = 3'b111`. When the stale slot is occupied by an older in-flight load, default assertion-enabled builds abort with `LoadQueueReplay: can not accept more load, check: ldu 2, robIdx 391!` (while `LoadQueueReplay Overflow` does not fire); with `STOP_COND=0`, the older load is silently overwritten and dropped, permanently deadlocking core 0 (`No instruction of core 0 commits for 15000 cycles, maybe get stuck`). When the stale slot is still waiting in `freeMask`, no assertion fires at all during the overflow—one slot is permanently leaked and the stale slot is duplicated in `FreeList`, causing a later ordinary 40-load burst after `fence rw, rw` to collide on `ldu 0` and deadlock.

First, `LoadQueueReplay` instantiates its 72-entry `FreeList` with `allocWidth = 3`, `freeWidth = 4`, and `enablePreAlloc = true`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:251-257
  val freeList = Module(new FreeList(
    size = LoadQueueReplaySize,
    allocWidth = LoadPipelineWidth,
    freeWidth = 4,
    enablePreAlloc = true,
    moduleName = "LoadQueueReplay freelist"
  ))
```

Second, `FreeList` partitions `freeMask` into four `index % 4` banks and drains at most one freed slot per bank per cycle via `PriorityEncoderOH` and a 1-cycle register stage (`freeReq`/`freeSlotOH`). If 18 loads occupying the same mod-4 bank complete at 3/cycle while replacement loads allocate at 3/cycle, allocation outruns the 1/cycle per-bank drain:

```scala
// src/main/scala/xiangshan/mem/lsqueue/FreeList.scala:64-105
  def getRemBits(input: UInt)(rem: Int): UInt = {
    VecInit((0 until size / freeWidth).map(i => { input(freeWidth * i + rem) })).asUInt
  }
  ...
  freeMask := (io.free | freeMask) & ~freeSelMask

  val remFreeSelMaskVec = VecInit(Seq.tabulate(freeWidth)(rem => getRemBits((freeMask & ~freeSelMask))(rem)))
  val remFreeSelIndexOHVec = VecInit(Seq.tabulate(freeWidth)(fport => {
    val highIndexOH = PriorityEncoderOH(remFreeSelMaskVec(fport))
    ...
  }))

  val freeReq = GatedRegNext(VecInit(remFreeSelMaskVec.map(_.asUInt.orR)))
  val freeSlotOH = GatedRegNext(remFreeSelIndexOHVec)
  ...
  for (i <- 0 until freeWidth) {
    ...
    val enqPtr = tailPtr + offset

    when (freeReq(i)) {
      freeList(enqPtr.value) := OHToUInt(freeSlotOH(i))
    }
    ...
  }
  tailPtrNext := tailPtr + PopCount(freeReq)
  tailPtr := Mux(doFree, tailPtrNext, tailPtr)
```

Third, with `enablePreAlloc = true`, `io.canAllocate(i)` compares `deqPtr` against `tailPtr` (not `tailPtrNext`) and `io.allocateSlot(i)` latches `freeList(deqPtr.value)` without bypassing a same-cycle `freeReq` write. When `deqPtr(2) == tailPtr`, port 2 registers `canAllocate(2) = false` together with the stale previous-lap slot ID still stored in `freeList(tailPtr.value)`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/FreeList.scala:112-128
  for (i <- 0 until allocWidth) {
    val offset = PopCount(io.allocateReq.take(i))

    if (enablePreAlloc) {
      val deqPtr = headPtr + numAllocate + offset
      io.canAllocate(i) := RegEnable(isBefore(deqPtr, tailPtr), enablePreAlloc.B)
      io.allocateSlot(i) := RegEnable(freeList(deqPtr.value), enablePreAlloc.B)
    } else {
      ...
    }
  }
  headPtrNext := headPtr + numAllocate
  headPtr := Mux(doAllocate, headPtrNext, headPtr)
```

Finally, `LoadQueueReplay` ties `enq.ready := true.B` and ignores `freeList.io.canAllocate`. The overflow check at line 616 tests `!freeList.io.canAllocate.reduce(_ || _)` and misses partial depletion (`3'b110`), so line 643 unconditionally advances `headPtr` past the freshly written `freeList(tailPtr.value)` (leaking that slot) and assigns the stale `enqIndex` to `ldu 2`, overwriting a live entry or duplicating an ID still queued in `freeMask`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:611-648
  // LoadQueueReplay can't backpressure.
  // We think LoadQueueReplay can always enter, as long as it is the same size as VirtualLoadQueue.
  val enqNewRequest = io.enq.map{ case enq =>
    enq.valid && !enq.bits.isLoadReplay
  }
  XSError(!freeList.io.canAllocate.reduce(_ || _) && enqNewRequest.reduce(_ || _), s"LoadQueueReplay Overflow")
  ...
  for ((enq, w) <- io.enq.zipWithIndex) {
    ...
    val offset = PopCount(newEnqueue.take(w))
    val enqIndex = Mux(enq.bits.isLoadReplay, enq.bits.schedIndex, freeList.io.allocateSlot(offset))
    ...
    enq.ready := true.B
    ...
    XSError(
      needEnqueue(w) && enq.ready &&
      allocated(enqIndex) && !enq.bits.isLoadReplay,
      p"LoadQueueReplay: can not accept more load, check: ldu $w, robIdx $debug_robIdx!")

    when (needEnqueue(w) && enq.ready) {
      freeList.io.doAllocate(w) := !enq.bits.isLoadReplay

      //  Allocate new entry
      allocated(enqIndex) := true.B
      scheduled(enqIndex) := false.B
      uop(enqIndex)       := enq.bits.uop
```

### Expected behavior

All three straight-line scalar RV64GC images complete without leaking or duplicating `LoadQueueReplay` slots, firing assertions, or deadlocking, printing `S0`, `1`, `2`, `OK` and reaching `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores (default assertions enabled and `STOP_COND=0`), Verilator emu, with and without NEMU difftest.
- Build commands:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0
  ```

### To Reproduce

[lrq-freelist-overflow.zip](https://github.com/user-attachments/files/36698341/lrq-freelist-overflow.zip)

Attachment: `lrq-freelist-overflow.zip`. It contains `lrq-freelist-overflow.S` (pure scalar `divu`/`sd`/`ld`/`addi`), `link.ld`, `build.sh` (rebuilds all three `.bin` images and verifies `SHA256SUMS`), two positive images (`lrq-freelist-overflow-live.bin` with `MODE=1` for immediate live-slot overwrite at slot `3`; `lrq-freelist-overflow-dup.bin` with `MODE=2` for zero-assertion leak/duplication in Phase 2 followed by collision in ordinary 40-load Phase 3 bursts), one control (`control-lrq-freelist-overflow.bin` with `MODE=0`, unrotated Phase 1 where stale `freeList[19]` coincidentally equals `67`), and a short README.

```bash
unzip lrq-freelist-overflow.zip -d repro && cd repro && sh build.sh
./build/emu -i lrq-freelist-overflow-live.bin    --diff <nemu-so> -C 30000
./build/emu -i lrq-freelist-overflow-dup.bin     --diff <nemu-so> -C 30000
./build/emu -i control-lrq-freelist-overflow.bin --diff <nemu-so> -C 30000
```

| Image | Target / Mode | Result |
|---|---|---|
| `lrq-freelist-overflow-live.bin` | 1C & 2C default (`--diff` & `--no-diff`) | Prints `S0`, `1`; `LoadQueueReplay: can not accept more load, check: ldu 2, robIdx 391!` (`LoadQueueReplay.sv:23002`, `Overflow` silent); `Core 0: ABORT at pc = 0x800004c4`, `instrCnt = 291, cycleCnt = 5,201 (1C) / 5,273 (2C)` |
| `lrq-freelist-overflow-live.bin` | 2C `STOP_COND=0` (`--diff` / `--no-diff`) | Prints `S0`, `1`; drops overwritten load and deadlocks (`--diff`: `No instruction of core 0 commits for 15000 cycles`, `ABORT at pc = 0x80000608`, `instrCnt = 385, cycleCnt = 20,447`; `--no-diff`: `EXCEEDING CYCLE/INSTR LIMIT`, `cycleCnt = 30,000`) |
| `lrq-freelist-overflow-dup.bin` | 1C & 2C default (`--diff` & `--no-diff`) | Prints `S0`, `1`, `2` (zero assertions across Phase 2 and `fence rw, rw`); Phase 3 fires `LoadQueueReplay: can not accept more load, check: ldu 0, robIdx 102!` (`LoadQueueReplay.sv:22990`); `Core 0: ABORT at pc = 0x800007e8`, `instrCnt = 495, cycleCnt = 5,705 (1C) / 5,776 (2C)` |
| `lrq-freelist-overflow-dup.bin` | 2C `STOP_COND=0` (`--diff` / `--no-diff`) | Prints `S0`, `1`, `2`; deadlocks in Phase 3 (`--diff`: `No instruction of core 0 commits for 15000 cycles`, `ABORT at pc = 0x80000890`, `instrCnt = 547, cycleCnt = 20,979`; `--no-diff`: `EXCEEDING CYCLE/INSTR LIMIT`, `cycleCnt = 30,000`) |
| `control-lrq-freelist-overflow.bin` | 1C & 2C default & `STOP_COND=0` (`--diff` & `--no-diff`) | Prints `S0`, `1`, `2`, `OK`; `Core 0: HIT GOOD TRAP at pc = 0x800009e8`, `instrCnt = 640, cycleCnt = 6,417 (1C) / 6,488 (2C)`, passes NEMU difftest |

### Additional context

_No response_
