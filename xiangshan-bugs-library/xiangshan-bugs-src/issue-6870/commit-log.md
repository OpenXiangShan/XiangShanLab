# Commit Log
- Issue: #6870
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6870
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6870
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6870
- Changed files: 3
- Additions: 71
- Deletions: 60

## Files
- `src/main/scala/xiangshan/frontend/icache/Bundles.scala`
- `src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala`
- `src/main/scala/xiangshan/frontend/icache/ICacheWayLookup.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/icache/Bundles.scala b/src/main/scala/xiangshan/frontend/icache/Bundles.scala
index 0ed2d809a36..822b8a9b2e3 100644
--- a/src/main/scala/xiangshan/frontend/icache/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/icache/Bundles.scala
@@ -377,8 +377,17 @@ class WayLookupBundle(implicit p: Parameters) extends ICacheBundle {
   def isForVSnonLeafPTE: Bool          = exceptionEntry.isForVSnonLeafPTE
 }
 
-class WayLookupWriteBundle(implicit p: Parameters) extends WayLookupBundle {
-  val ftqIdx: FtqPtr = new FtqPtr
+// one fetch block to be written into ICacheWayLookup
+class WayLookupWriteBlock(implicit p: Parameters) extends ICacheBundle {
+  val entry:  WayLookupEntry = new WayLookupEntry
+  val ftqIdx: FtqPtr         = new FtqPtr
+}
+
+// one enqueue request of ICachePrefetchPipe: up to FetchPorts fetch blocks, but only one exception entry,
+// as the fetch blocks have the same exception and only the first one is stored
+class WayLookupWriteBundle(implicit p: Parameters) extends ICacheBundle {
+  val exceptionEntry: WayLookupExceptionEntry         = new WayLookupExceptionEntry
+  val blocks:         Vec[Valid[WayLookupWriteBlock]] = Vec(FetchPorts, Valid(new WayLookupWriteBlock))
 }
 
 /* ***** Miss ***** */
diff --git a/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
index 6d1610cdfdc..9c5819be19e 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
@@ -51,7 +51,7 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
     val missReq:       DecoupledIO[MissReqBundle]       = DecoupledIO(new MissReqBundle)
     val missResp:      Valid[MissRespBundle]            = Flipped(ValidIO(new MissRespBundle))
 
-    val wayLookupWrite: Vec[DecoupledIO[WayLookupWriteBundle]] = Vec(FetchPorts, DecoupledIO(new WayLookupWriteBundle))
+    val wayLookupWrite: DecoupledIO[WayLookupWriteBundle] = DecoupledIO(new WayLookupWriteBundle)
 
     val perf: PrefetchPipePerfInfo = Output(new PrefetchPipePerfInfo)
   }
@@ -166,7 +166,7 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
   // NOTE: in kunminghu-v3, Bpu/Ftq ensure that a single fetch request will not cross page,
   //       so we need only one Itlb port to get pAddr / itlbException,
   //       and we can simply use vAddr of first cacheline to send Itlb request.
-  private val itlbVAddr  = Mux(s1_needItlb, s1_readMetaVAddr(0), s0_readMetaVAddr(0))
+  private val itlbVAddr  = Mux(s1_needItlb, s1_req(0).startVAddr, s0_req(0).startVAddr)
   private val itlbFullVa = itlbVAddr.signExt(XLEN).toUInt
 
   toItlb.valid             := s1_needItlb || s0_valid
@@ -196,10 +196,7 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
 
   // Guest page fault related: save tlb raw response, select later
   // NOTE: we don't use GPAddrBits or XLEN here, refer to ICacheMainPipe.scala L43-48 and PR#3795
-  private val s1_gpAddr = VecInit(
-    DataHoldBypass(getGPAddr(fromItlb.bits.gpaddr.head, s1_req(0).startVAddr), 0.U(PAddrBitsMax.W), tlbValidPulse),
-    DataHoldBypass(getGPAddr(fromItlb.bits.gpaddr.head, s1_req(1).startVAddr), 0.U(PAddrBitsMax.W), tlbValidPulse)
-  )
+  private val s1_gpAddr = DataHoldBypass(fromItlb.bits.gpaddr.head, 0.U(PAddrBitsMax.W), tlbValidPulse)
   private val s1_isForVSnonLeafPTE =
     DataHoldBypass(
       fromItlb.bits.isForVSnonLeafPTE,
@@ -303,36 +300,39 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
   private val s1_isMmio = Wire(Bool())
 
   // Disallow enqueuing wayLookup when SRAM write occurs.
-  toWayLookup.zipWithIndex.foreach { case (port, i) =>
-    port.valid :=
-      // tlb/meta ready
-      ((s1_state === S1FsmState.EnqWay) || ((s1_state === S1FsmState.Idle) && tlbFinish)) &&
-        // meta is not being updated
-        !fromMiss.valid &&
-        // pipeline is not being flushed
-        !s1_flush &&
-        // enqueue only inStream requests (otherwise is softPrefetch or TODO, which should not affect control flow)
-        s1_req(i).source.inStream &&
-        // first port is always valid, the second port is valid only if we can do 2-prefetch
-        (if (i == 0) true.B else s1_twoPrefetchCase.valid)
-
-    port.bits.ftqIdx            := s1_req(i).ftqIdx
-    port.bits.entry.vSetIdx     := VecInit(get_idx(s1_req(i).startVAddr), get_idx(s1_req(i).nextLineVAddr))
-    port.bits.entry.waymask     := VecInit(s1_reqMetaInfo(i).map(_.waymask))
-    port.bits.entry.pTag        := s1_pTag
-    port.bits.entry.maybeRvcMap := VecInit(s1_reqMetaInfo(i).map(_.maybeRvcMap))
-    port.bits.entry.metaCodes   := VecInit(s1_reqMetaInfo(i).map(_.metaCodes))
-    port.bits.entry.isMmio      := s1_isMmio
-    port.bits.entry.itlbPbmt    := s1_itlbPbmt
-
-    port.bits.exceptionEntry.itlbException     := s1_itlbException
-    port.bits.exceptionEntry.gpAddr            := s1_gpAddr(i)(PAddrBitsMax - 1, 0)
-    port.bits.exceptionEntry.isForVSnonLeafPTE := s1_isForVSnonLeafPTE
-
-    port.bits.entry.debug_ftqIdx.foreach(_ := s1_req(i).ftqIdx)
-    port.bits.entry.debug_startVAddr.foreach(_ := s1_req(i).startVAddr.unGuard)
-
-    when(port.fire) {
+  toWayLookup.valid :=
+    // tlb/meta ready
+    ((s1_state === S1FsmState.EnqWay) || ((s1_state === S1FsmState.Idle) && tlbFinish)) &&
+      // meta is not being updated
+      !fromMiss.valid &&
+      // pipeline is not being flushed
+      !s1_flush &&
+      // enqueue only inStream requests (otherwise is softPrefetch or TODO, which should not affect control flow)
+      s1_req.head.source.inStream
+
+  // the exception is the same for both fetch blocks and only the first one is stored, so there is only one copy
+  toWayLookup.bits.exceptionEntry.itlbException     := s1_itlbException
+  toWayLookup.bits.exceptionEntry.gpAddr            := s1_gpAddr(PAddrBitsMax - 1, 0)
+  toWayLookup.bits.exceptionEntry.isForVSnonLeafPTE := s1_isForVSnonLeafPTE
+
+  toWayLookup.bits.blocks.zipWithIndex.foreach { case (block, i) =>
+    // first block is always valid, the second block is valid only if we can do 2-prefetch
+    block.valid :=
+      (if (i == 0) true.B else s1_req(i).source.inStream && s1_twoPrefetchCase.valid)
+
+    block.bits.ftqIdx            := s1_req(i).ftqIdx
+    block.bits.entry.vSetIdx     := VecInit(get_idx(s1_req(i).startVAddr), get_idx(s1_req(i).nextLineVAddr))
+    block.bits.entry.waymask     := VecInit(s1_reqMetaInfo(i).map(_.waymask))
+    block.bits.entry.pTag        := s1_pTag
+    block.bits.entry.maybeRvcMap := VecInit(s1_reqMetaInfo(i).map(_.maybeRvcMap))
+    block.bits.entry.metaCodes   := VecInit(s1_reqMetaInfo(i).map(_.metaCodes))
+    block.bits.entry.isMmio      := s1_isMmio
+    block.bits.entry.itlbPbmt    := s1_itlbPbmt
+
+    block.bits.entry.debug_ftqIdx.foreach(_ := s1_req(i).ftqIdx)
+    block.bits.entry.debug_startVAddr.foreach(_ := s1_req(i).startVAddr.unGuard)
+
+    when(toWayLookup.fire && block.valid) {
       val waymasksVec = s1_reqMetaInfo(i).map(_.waymask.asTypeOf(Vec(nWays, Bool())))
       assert(
         PopCount(waymasksVec(0)) <= 1.U && (PopCount(waymasksVec(1)) <= 1.U || !s1_req(i).isCrossLine),
@@ -379,9 +379,9 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
       when(s1_valid) {
         when(!tlbFinish) {
           s1_nextState := S1FsmState.ItlbResend
-        }.elsewhen(!toWayLookup.head.fire) { // tlbFinish
+        }.elsewhen(!toWayLookup.fire) { // tlbFinish
           s1_nextState := S1FsmState.EnqWay
-        }.elsewhen(!s2_ready) { // tlbFinish && toWayLookup.head.fire
+        }.elsewhen(!s2_ready) { // tlbFinish && toWayLookup.fire
           s1_nextState := S1FsmState.EnterS2
         } // .otherwise { s1_nextState := S1FsmState.Idle }
       }   // .otherwise { s1_nextState := S1FsmState.Idle }  // !s1_valid
@@ -401,7 +401,7 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
       } // .otherwise { s1_nextState := S1FsmState.metaResend }  // !toMeta.ready
     }
     is(S1FsmState.EnqWay) {
-      when(toWayLookup.head.fire || !s1_req.head.source.inStream) {
+      when(toWayLookup.fire || !s1_req.head.source.inStream) {
         when(!s2_ready) {
           s1_nextState := S1FsmState.EnterS2
         }.otherwise { // s2_ready
diff --git a/src/main/scala/xiangshan/frontend/icache/ICacheWayLookup.scala b/src/main/scala/xiangshan/frontend/icache/ICacheWayLookup.scala
index b9e1cab20e4..c9b18ba228e 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICacheWayLookup.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICacheWayLookup.scala
@@ -20,7 +20,6 @@ import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import utility.CircularQueuePtr
 import utility.HasCircularQueuePtrHelper
-import utility.XSError
 import utility.XSPerfAccumulate
 import utility.XSPerfHistogram
 import utility.XSPerfSeqAccumulate
@@ -38,7 +37,7 @@ class ICacheWayLookup(implicit p: Parameters) extends ICacheModule
     val toMainPipe:   DecoupledIO[WayLookupToMainPipeBundle] = DecoupledIO(new WayLookupToMainPipeBundle)
     val fromMainPipe: MainPipeToWayLookupBundle              = Input(new MainPipeToWayLookupBundle)
 
-    val write: Vec[DecoupledIO[WayLookupWriteBundle]] = Vec(FetchPorts, Flipped(DecoupledIO(new WayLookupWriteBundle)))
+    val write: DecoupledIO[WayLookupWriteBundle] = Flipped(DecoupledIO(new WayLookupWriteBundle))
 
     val update: Valid[MissRespBundle] = Flipped(ValidIO(new MissRespBundle))
 
@@ -77,14 +76,19 @@ class ICacheWayLookup(implicit p: Parameters) extends ICacheModule
   private val bpuS3FlushValid = io.flushFromBpu.shouldFlushByStage3(tailFtqIdx, true.B)
   private val bpuS3FlushPtr   = writePtr - 1.U
 
+  // the first fetch block of a write request is always valid (blocks.head.valid is not read here),
+  // the second one (if FetchPorts == 2) is valid only for 2-prefetch
+  private val writeBlocks = io.write.bits.blocks
+  private val writeTwo    = if (FetchPorts > 1) writeBlocks.last.valid else false.B
+
   when(io.flush) {
     writePtr.value := 0.U
     writePtr.flag  := false.B
   }.elsewhen(bpuS3FlushValid && !empty) {
     writePtr := bpuS3FlushPtr
-  }.elsewhen(io.write.head.fire) {
-    // FetchPorts must be 1 or 2, and last.fire is depend on head.fire
-    val enqCnt = Mux(io.write.last.fire, FetchPorts.U, 1.U)
+  }.elsewhen(io.write.fire) {
+    // FetchPorts must be 1 or 2
+    val enqCnt = Mux(writeTwo, FetchPorts.U, 1.U)
     writePtr := writePtr + enqCnt
   }
 
@@ -99,8 +103,8 @@ class ICacheWayLookup(implicit p: Parameters) extends ICacheModule
   when(io.flush) {
     tailFtqIdx.value := 0.U
     tailFtqIdx.flag  := false.B
-  }.elsewhen(io.write.head.fire) {
-    tailFtqIdx := Mux(io.write.last.fire, io.write.last.bits.ftqIdx, io.write.head.bits.ftqIdx)
+  }.elsewhen(io.write.fire) {
+    tailFtqIdx := Mux(writeTwo, writeBlocks.last.bits.ftqIdx, writeBlocks.head.bits.ftqIdx)
   }
 
   // we can store only the first exception encountered, as exceptions must trigger a redirection (and thus a flush)
@@ -159,23 +163,21 @@ class ICacheWayLookup(implicit p: Parameters) extends ICacheModule
   // stall write if there is an exceptions to save power (i.e. wait for flush)
   // this will stall the prefetch pipe
   // also we disallow only 1 ready, to simplify PrefetchPipe
-  io.write.foreach(_.ready := numFreeEntries >= FetchPorts.U && !exceptionEntry.valid)
-  when(io.write.head.fire) {
-    entries(writePtr.value) := io.write.head.bits.entry
+  io.write.ready := numFreeEntries >= FetchPorts.U && !exceptionEntry.valid
+  when(io.write.fire) {
+    entries(writePtr.value) := writeBlocks.head.bits.entry
     if (FetchPorts > 1) {
-      when(io.write.last.fire) {
-        entries(writePtr.value + 1.U) := io.write.last.bits.entry
+      when(writeBlocks.last.valid) {
+        entries(writePtr.value + 1.U) := writeBlocks.last.bits.entry
       }
     }
-    // ftq/prefetchPipe ensure fetch blocks has the same exception, here we can consider only .head
-    when(io.write.head.bits.itlbException.hasException) {
+    // ftq/prefetchPipe ensure fetch blocks has the same exception, so there is only one exception entry
+    when(io.write.bits.exceptionEntry.itlbException.hasException) {
       exceptionEntry.valid := true.B
-      exceptionEntry.bits  := io.write.head.bits.exceptionEntry
+      exceptionEntry.bits  := io.write.bits.exceptionEntry
       exceptionPtr         := writePtr
     }
   }
-  // the second port (if FetchPorts == 2) must fire together with the first port
-  XSError(io.write.last.fire && !io.write.head.fire, "2-prefetch port fire without first port fire")
 
   /* *** perf *** */
   // tell ICache top if queue is empty
@@ -190,8 +192,8 @@ class ICacheWayLookup(implicit p: Parameters) extends ICacheModule
     0,
     PrefetchDepth
   )
-  XSPerfAccumulate("write", io.write.head.fire)
-  XSPerfAccumulate("empty_when_write", empty && io.write.head.fire)
+  XSPerfAccumulate("write", io.write.fire)
+  XSPerfAccumulate("empty_when_write", empty && io.write.fire)
   // exception stall cycles
   XSPerfAccumulate("waitingForExceptionRead", exceptionEntry.valid && !empty)
   XSPerfAccumulate("waitingForExceptionFlush", exceptionEntry.valid && empty)
```
