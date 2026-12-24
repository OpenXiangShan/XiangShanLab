### Summary

The IFU performs a speculative uncached read from a page mapped with Svpbmt PBMT=IO. A cold conditional branch at the end of a normal code page is always taken but predicted not-taken. Its fall-through fetch block is on the next page, which is mapped PBMT=IO, and the IFU sends a read for it to the bus even though that page is never executed. The privileged spec does not allow implicit reads of non-idempotent regions to be performed speculatively (PMA "Idempotency"; Svpbmt IO is non-idempotent). With a real device behind that page, a read side effect (FIFO pop, read-to-clear status) would happen.

Version: `kunminghu-v3` ffe2c0f7 (current HEAD).

### Reproducer

`iofetch.S` + `link.ld` (S-mode, Sv39, `menvcfg.PBMTE = 1`):

- VA 0xC0000000 → PA 0x80010000, normal, RWX: `li t0, 1; j tail; ...; tail (last word of the page): bnez t0, back`
- VA 0xC0001000 → PA 0x80011000, **PBMT=IO**, RWX: never executed (filled with `ebreak`)
- S-mode calls this code once or 16 times (`fence.i; jalr`), then `ecall`.

We count memory-bus reads to PA 0x80011xxx in the AXI trace of a whole-core Verilator model:

| Variant | Program result | Reads of the IO page |
|---|---|---|
| P1 PBMT=IO, 1 call | PASS (no `ebreak` trap) | **1** (`addr=80011000 len=1 size=3`, one 8-byte uncached read) |
| P1 PBMT=IO, 16 calls | PASS | **1** (first call; the predictor learns the branch afterwards) |
| P1 PBMT=IO, 16 calls, no `fence.i` | PASS | **1** |
| P1 PBMT=PMA (control) | PASS | 14 (cacheable prefetch, allowed) |

### Cause

`IfuUncacheUnit` holds an MMIO/IO fetch in `WaitLastCommit` until `emptyAfter` ([IfuUncacheUnit.scala L97-L103](https://github.com/OpenXiangShan/XiangShan/blob/ffe2c0f77e6e88bbe8589e99b404044defac7c6e/src/main/scala/xiangshan/frontend/ifu/IfuUncacheUnit.scala#L97-L103)), with `emptyAfter := io.backendEmpty && io.ibufferEmpty` ([Ifu.scala L484](https://github.com/OpenXiangShan/XiangShan/blob/ffe2c0f77e6e88bbe8589e99b404044defac7c6e/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L484)). The two signals do not cover the same instructions at the same time:

- `ibufferEmpty` ([IBuffer.scala L127](https://github.com/OpenXiangShan/XiangShan/blob/ffe2c0f77e6e88bbe8589e99b404044defac7c6e/src/main/scala/xiangshan/frontend/ibuffer/IBuffer.scala#L127)) becomes true in the cycle after decode takes the last instruction.
- `backendEmpty` ([CtrlBlock.scala L422-L426](https://github.com/OpenXiangShan/XiangShan/blob/ffe2c0f77e6e88bbe8589e99b404044defac7c6e/src/main/scala/xiangshan/backend/CtrlBlock.scala#L422-L426)) is a `RegNext` of `RegNext`'d decode/rename/dispatch valids, so it only goes false about two cycles after the instructions reach decode. It also does not include the extra register stage between dispatch and the ROB (`enqRob.req`, [CtrlBlock.scala L809-L811](https://github.com/OpenXiangShan/XiangShan/blob/ffe2c0f77e6e88bbe8589e99b404044defac7c6e/src/main/scala/xiangshan/backend/CtrlBlock.scala#L809-L811)).

A probe on the IFU/IBuffer signals shows the race in the 1-call run:

```
c=9184  block with the branch (pc ...ffc) leaves the IBuffer; IO fetch request enters IfuUncacheUnit
c=9185  WaitLastCommit, ibufferEmpty=1, backendEmpty=1  -> emptyAfter=1
c=9186  request sent to the bus; backendEmpty only now goes 0
c=9193  branch resolves, redirect / IBuffer flush
c=9205  AXI read of 0x80011000
```

### Fix (tested)

We needed to change both sides. Changing either one by itself left the IO-page read in place:

```diff
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -421,7 +421,8 @@
   val isEmptyDelay = !(RegNext(VecInit(decode.in.mop.map(_.valid))).asUInt.orR ||
     RegNext(VecInit(rename.io.in.map(_.valid))).asUInt.orR ||
-    RegNext(VecInit(dispatch.io.enqRob.req.map(_.valid))).asUInt.orR) &&
+    RegNext(VecInit(dispatch.io.enqRob.req.map(_.valid))).asUInt.orR ||
+    RegNext(VecInit(rob.in.enq.req.map(_.valid))).asUInt.orR) &&
     RegNext(rob.in.enq.isEmpty)
--- a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
@@ -481,7 +481,8 @@
-  uncacheUnit.io.emptyAfter      := io.backendEmpty && io.ibufferEmpty
+  private val ibufferEmptyAligned = io.ibufferEmpty && RegNext(io.ibufferEmpty, false.B) && RegNext(RegNext(io.ibufferEmpty, false.B), false.B)
+  uncacheUnit.io.emptyAfter      := io.backendEmpty && ibufferEmptyAligned
```

| Build | IO, 1 call | IO, 16 calls | IO, no `fence.i` | PMA control | correct-path IO execution (16 calls) |
|---|---|---|---|---|---|
| ffe2c0f7 | 1 | 1 | 1 | 14 | PASS, 32 reads, 12608 cycles |
| + Ifu.scala only | 1 | 1 | 1 | 14 | – |
| + CtrlBlock.scala only | 1 | 1 | 1 | 14 | – |
| + both | **0** | **0** | **0** | 14 | PASS, 32 reads, 12775 cycles |

All programs still PASS. The patch is only a demonstration. Maintainers may prefer a different fix, e.g. an explicit "nothing in flight between IBuffer and ROB" signal instead of matching delays.

Reproduced with our own Verilator testbench of `XSTop` (not emu/difftest); bus reads are counted from its AXI trace. Files: https://gist.github.com/ttkxclr/3f794105b6e815d1b2eedfb3e2b26006

This report was prepared with AI assistance (Claude).
