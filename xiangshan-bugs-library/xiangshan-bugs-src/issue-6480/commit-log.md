# Commit Log
- Issue: #6480
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6480
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6480
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6480
- Changed files: 3
- Additions: 20
- Deletions: 2

## Files
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala`
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
index ddeb5b457a9..ee08b5183c8 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
@@ -335,9 +335,14 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
   val storeDataWakeupCancel = VecInit(io.storeDataWakeupCancel.map(cancel => RegNext(cancel, 0.U.asTypeOf(cancel))))
   val loadWakeup = VecInit(io.loadWakeup.map(delayWakeup(_)))
   val loadWakeupPrev = VecInit(loadWakeup.map(delayWakeup(_)))
+  val loadWakeupPrevPrev = VecInit(loadWakeupPrev.map(delayWakeup(_)))
   // Fast hint selects C_TM replays directly. The delayed original hint remains the fallback.
   val fastTlbHintResp = io.fast_tlb_hint
   val tlbHintResp = delayWakeup(io.tlb_hint.resp)
+  // An unaligned head enters the replay queue one cycle later than an ordinary load.
+  // Retain the previous TLB hint and let only S4-delayed head records consume it.
+  val tlbHintPrevCycleValid = RegNext(tlbHintResp.valid, false.B)
+  val tlbHintPrevCycleBits = RegEnable(tlbHintResp.bits, tlbHintResp.valid)
   // Arrive-cycle hint unblocks first-beat C_DM. Last-beat uses the same match,
   // registered for one cycle, so s0 never rematches a delayed hint.
   val l2Hint = io.l2_hint
@@ -431,6 +436,10 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
     VecInit(loadWakeupPrev.map(ch => ch.valid && ch.bits.mshrId === mshrId)).asUInt.orR
   }
 
+  private def tlDChannelHitPrevPrev(mshrId: UInt): Bool = {
+    VecInit(loadWakeupPrevPrev.map(ch => ch.valid && ch.bits.mshrId === mshrId)).asUInt.orR
+  }
+
   private def l2HintMatchVec(mshrId: UInt): Seq[Bool] = {
     l2Hint.map(hint => hint.valid && hint.bits.sourceId === mshrId)
   }
@@ -902,8 +911,13 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
 
       // special case: tlb miss
       when (replayInfo.cause(LoadReplayCauses.C_TM)) {
+        val tlbHintHitThisCycle = tlbHintResp.valid &&
+          (tlbHintResp.bits.id === replayInfo.tlb_id || tlbHintResp.bits.replay_all)
+        val tlbHintHitPrevCycle = replayInfo.rep_from_unalign_head &&
+          tlbHintPrevCycleValid &&
+          (tlbHintPrevCycleBits.id === replayInfo.tlb_id || tlbHintPrevCycleBits.replay_all)
         blocking(enqIndex) := !replayInfo.tlb_full &&
-          !(tlbHintResp.valid && (tlbHintResp.bits.id === replayInfo.tlb_id || tlbHintResp.bits.replay_all))
+          !(tlbHintHitThisCycle || tlbHintHitPrevCycle)
         when (fastTlbHintResp.valid && fastTlbHintResp.bits.id === replayInfo.tlb_id) {
           blocking(enqIndex) := false.B
         }
@@ -914,9 +928,11 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
       when (replayInfo.cause(LoadReplayCauses.C_DM) && enq.bits.handledByMSHR) {
         val tlDHitThisCycle = tlDChannelHit(replayInfo.mshr_id)
         val tlDHitPrevCycle = tlDChannelHitPrev(replayInfo.mshr_id)
+        val tlDHitPrevPrevCycle = tlDChannelHitPrevPrev(replayInfo.mshr_id)
         blocking(enqIndex) := !replayInfo.full_fwd && //  dcache miss
                               !tlDHitThisCycle && // no refill in this cycle
-                              !tlDHitPrevCycle // not refill in last cycle
+                              !tlDHitPrevCycle && // not refill in last cycle
+                              !(replayInfo.rep_from_unalign_head && tlDHitPrevPrevCycle)
       }
 
       when (isFF) {
diff --git a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
index 1b083bea3c8..94c714c2b4c 100644
--- a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
@@ -65,6 +65,7 @@ class LoadToLsqReplayIO(implicit p: Parameters) extends XSBundle
   // tlb hint
   val tlb_id          = UInt(log2Up(loadfiltersize).W)
   val tlb_full        = Bool()
+  val rep_from_unalign_head = Bool()
 
   // alias
   def mem_amb       = cause(LoadReplayCauses.C_MA)
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index 2f8a1a8817e..b2f4a1b70c3 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -1601,6 +1601,7 @@ class LoadUnitS3(param: ExeUnitParams)(
   lqWrite.rep_info.debug := uop.perfDebugInfo
   lqWrite.rep_info.tlb_id := lqWriteTlbId
   lqWrite.rep_info.tlb_full := lqWriteTlbFull
+  lqWrite.rep_info.rep_from_unalign_head := useS4HeadReplay
 
   val perfIsReplayExec = LoadEntrance.isReplay(entrance) || s4HeadIsReplay && s4HeadValid
   val perfMdpAddrValid = Mux(s4HeadValid, s4Head.perfMdpAddrValid.get, in.perfMdpAddrValid.get)
```
