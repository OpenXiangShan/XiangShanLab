## Motivation

  2-prefetch and 2-fetch require the second fetch block to be flushable within Ftq, so that ICache/Ifu do not have to handle a bpuFlush for it. Until now this was expressed as a fixed distance from bpuPtr:
```
  distanceBetween(bpuPtr(0), pfPtr(0)) > 3.U
```
  The constant 3 encodes the depth of the Bpu pipeline, as the existing comment acknowledged: "this is not portable, if we change the stage count of Bpu, we need to change this too." It is also purely positional, so it stays shut whenever the Bpu pipeline has bubbles, even though the blocks in question have already drained past the last override stage.

## Implementation

  A new pointer, pnrPtr (Point of No Return), names the oldest entry Bpu can still take back. Every older entry has left Bpu's last override stage, cannot be flushed from within Ftq, and may safely be handed to later pipelines:
```
  private def passedPnr(ptr: FtqPtr): Bool = pnrPtr > ptr
```
  It is maintained by two rules:

  - When a block occupies s3, pnrPtr := s3FtqPtr + 1. The entry in s3 always leaves s3 in the next cycle, and an override writes its final prediction straight into Ftq rather than sending it around the Bpu pipeline again, so by the next cycle it has itself passed the point of no return.
  - On redirect, pnrPtr := newFtqIdx, alongside the other pointers. Nothing from newFtqIdx on has been written yet, so everything before it is settled. Assigning it inside the redirect block gives redirect priority over the s3 update, matching how bpuPtr/pfPtr/fetchPtr behave.

  The + 1 is the number of blocks s3 covers, which is one today.

## Changes

  - Add pnrPtr and passedPnr, and use them for canTwoPrefetch and rawTwoFetchValid in place of both > 3.U checks.
  - Add FtqPtrVec.>(that: FtqPtrVec) for the new pointer-ordering assertion.
  - Add two assertions: pnrPtr never runs ahead of bpuPtr, and pnrPtr never passes the entry still in s3. The latter holds with
  equality in steady state, so it also catches pnrPtr being advanced too far.
  - Re-enable the previously commented-out pfPtr runs ahead of bpuPtr assertion.
  - Rename the 2prefetch_fail_reason / 2fetch_fail_reason counter fb_not_enough to fb_not_passed_pnr, since the condition is now
  "second block still overridable" rather than "not enough blocks buffered".
