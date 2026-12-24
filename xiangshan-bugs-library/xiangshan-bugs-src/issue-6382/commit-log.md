# Commit Log
- Issue: #6382
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6382
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6382
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6382
- Changed files: 3
- Additions: 20
- Deletions: 11

## Files
- `src/main/scala/xiangshan/mem/MemBlock.scala`
- `src/main/scala/xiangshan/mem/pipeline/Bundles.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/MemBlock.scala b/src/main/scala/xiangshan/mem/MemBlock.scala
index a8f16531baf..52a117470e3 100644
--- a/src/main/scala/xiangshan/mem/MemBlock.scala
+++ b/src/main/scala/xiangshan/mem/MemBlock.scala
@@ -1045,6 +1045,7 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     stu.io.vecstout.ready := false.B
     // from storeQueue
     stu.io.sqDeqPtr := lsq.io.sqDeqPtr
+    stu.io.sqAddrReadyPtr := lsq.io.issuePtrExt
   }
 
   val sqStoutLatch = Wire(DecoupledIO(new MemToRob(staParams.head)))
diff --git a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
index ed13eafe0fb..7b533d63392 100644
--- a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
@@ -268,6 +268,7 @@ class StorePipeBundle(
   val align = Option.when(param.hasUnalignHandling)(Bool())
   val unalignHead = Option.when(param.hasUnalignHandling)(Bool())
   val cross4KPage = Option.when(param.hasUnalignHandling)(Bool())
+  val isAddrReadyHead = Option.when(param.hasUnalignHandling)(Bool())
 
   // MMU & exception handling
   val tlbHit = Option.when(param.hasAddrTrans)(Bool())
@@ -295,6 +296,7 @@ class StorePipeBundle(
     align.get := DontCare
     unalignHead.get := DontCare
     cross4KPage.get := DontCare
+    isAddrReadyHead.get := DontCare
   }
   def DontCareVectorFields(): Unit = {
     vecBaseVaddr.get := 0.U
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index 549b279dcf1..faa88bafea3 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -54,6 +54,8 @@ class StoreUnitS0(param: ExeUnitParams)(
 
     // DCache request
     val dcacheReq = DecoupledIO(new DcacheStoreRequestIO)
+
+    val sqAddrReadyPtr = Input(new SqPtr)
   })
 
   /**
@@ -186,6 +188,7 @@ class StoreUnitS0(param: ExeUnitParams)(
     false.B,
     Mux(isUnalignTail, unalignTail.bits.cross4KPage.get, cross4KPage)
   )
+  sink.bits.isAddrReadyHead.get := sink.bits.uop.sqIdx === io.sqAddrReadyPtr
 
   def alignCheck(vaddr: UInt, size: UInt, valid: Bool): (Bool, Bool, Bool) = {
     require(size.getWidth == MemorySize.Size.width)
@@ -334,9 +337,10 @@ class StoreUnitS1(param: ExeUnitParams)(
   val cross16Byte = isUnalignTail || isUnalignHead
   val vecBaseVaddr = in.vecBaseVaddr.get
   val illegalIssue = pipeIn.valid && !in.uop.sqIdx.withInPhysicalQueue(io.sqDeqPtr)
-  val legalIssue = pipeIn.valid && in.uop.sqIdx.withInPhysicalQueue(io.sqDeqPtr)
+  // Younger cross-page unalign head need to be killed
+  val youngCrossHead = pipeIn.valid && isScalar && isUnalignHead && cross4KPage && !in.isAddrReadyHead.get
 
-  val kill = robIdx.needFlush(io.redirect) || illegalIssue
+  val kill = robIdx.needFlush(io.redirect) || illegalIssue || youngCrossHead
   val fire = pipeIn.fire && !kill
 
   // Tlb & DCache
@@ -390,7 +394,7 @@ class StoreUnitS1(param: ExeUnitParams)(
   )
 
   // Unalign tail inject to s0
-  val unalignTailInjectValid = fire && isUnalignHead && legalIssue
+  val unalignTailInjectValid = fire && isUnalignHead
   val unalignTail = Wire(io.unalignTail.bits.cloneType)
   connectSamePort(unalignTail, in)
   unalignTail.entrance := StoreEntrance.unalignTail.U
@@ -405,14 +409,14 @@ class StoreUnitS1(param: ExeUnitParams)(
   assert(!(unalignTailInjectValid && (isCbo || isCboNoZero)))
 
   // Nuke check to LoadUnit
-  val nukeQueryReqValid = fire && tlbHit && !isHwPrefetch && legalIssue
+  val nukeQueryReqValid = fire && tlbHit && !isHwPrefetch
   val nukeQueryReq = Wire(new StoreNukeQueryReq)
   nukeQueryReq.robIdx := robIdx
   nukeQueryReq.paddr := paddr
   nukeQueryReq.mask := mask
   nukeQueryReq.matchType := Mux(isCbo, StLdNukeMatchType.CacheLine, StLdNukeMatchType.Normal)
 
-  val updateLFSTValid = fire && tlbHit && isScalar && !isUnalignTail && legalIssue
+  val updateLFSTValid = fire && tlbHit && isScalar && !isUnalignTail
 
   /**
     * Generate replay feedback for scalar stores.
@@ -421,16 +425,16 @@ class StoreUnitS1(param: ExeUnitParams)(
     * report feedback; the tail combines the TLB results of both parts into one feedback.
     *
     * For a cross-page unaligned store, successful feedback also requires the UnalignQueue to accept
-    * the second physical address.
+    * the second physical address. A younger unalign head is killed like illegalIssue and reports a miss.
     *
     * A illegalIssue means the request is out of range and must be replayed by RS.
     */
-  val canFeedBack = isScalar && !isUnalignHead // unalign head should not feed back.
-  val illegalScalarIssue = isScalar && illegalIssue
-  val feedBackValid = fire && canFeedBack || illegalScalarIssue // if is illegalIssue, always feedback miss
+  val forceReplay = isScalar && (illegalIssue || youngCrossHead)
+  val canFeedBack = isScalar && !isUnalignHead
+  val feedBackValid = fire && canFeedBack || forceReplay
   val unalignBothTlbHit = tlbHit && io.unalignHeadTlbHit
   val unalignTailHit = unalignBothTlbHit && (!cross4KPage || io.toUnalignQueue.ready)
-  val feedBackHit = Mux(isUnalignTail, unalignTailHit, tlbHit) && legalIssue
+  val feedBackHit = Mux(isUnalignTail, unalignTailHit, tlbHit) && !forceReplay
   val needRSReplay = feedBackValid && !feedBackHit
   val toUnalignQueueValid = fire && isUnalignTail && cross4KPage && unalignBothTlbHit
 
@@ -448,7 +452,7 @@ class StoreUnitS1(param: ExeUnitParams)(
     *
     * [NOTE]: the normal request is also the last request,
     */
-  val toSqAddrValid = fire && !isHwPrefetch && legalIssue
+  val toSqAddrValid = fire && !isHwPrefetch
   val toSqAddr = Wire(io.toSqAddr.bits.cloneType)
   def alignVWordAddr(addr: UInt) = {
     Cat(addr(addr.getWidth - 1, DCacheVWordOffset), 0.U(DCacheVWordOffset.W))
@@ -921,6 +925,7 @@ class StoreUnitIO(val param: ExeUnitParams)(implicit p: Parameters) extends XSBu
   val prefetchTrainHintS2 = Output(Bool())
   val prefetchTrain = ValidIO(new TrainReqBundle())
   val sqDeqPtr = Input(new SqPtr)
+  val sqAddrReadyPtr = Input(new SqPtr)
   // Feedback to RS in s2, for store issue control
   val feedBackSlow = ValidIO(new RSFeedback)
   // Writeback
@@ -955,6 +960,7 @@ class NewStoreUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSM
   s0.io.stin <> io.stin
   s0.io.vecstin <> io.vecstin
   s0.io.prefetchReq <> io.prefetchReq
+  s0.io.sqAddrReadyPtr := io.sqAddrReadyPtr
   io.tlb.req <> s0.io.tlbReq
   io.tlb.req_kill := s0.io.tlbReqKill
   io.dcache.req <> s0.io.dcacheReq
```
