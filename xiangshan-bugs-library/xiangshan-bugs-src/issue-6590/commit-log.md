# Commit Log
- Issue: #6590
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6590
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6590
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6590
- Changed files: 8
- Additions: 89
- Deletions: 7

## Files
- `src/main/scala/xiangshan/mem/Bundles.scala`
- `src/main/scala/xiangshan/mem/MemBlock.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala`
- `src/main/scala/xiangshan/mem/pipeline/Bundles.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/Bundles.scala b/src/main/scala/xiangshan/mem/Bundles.scala
index 5bc7e30df1b..a76fae2bd49 100644
--- a/src/main/scala/xiangshan/mem/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/Bundles.scala
@@ -63,6 +63,8 @@ object Bundles {
     val memBackTypeMM = Bool()
     val isHyper = Bool()
     val isForVSnonLeafPTE = Bool()
+    val specialModeEligible = Bool()
+    val specialModeRequest = Bool()
     val isvec = Bool()
     val isLastElem = Bool()
     val is128bit = Bool()
diff --git a/src/main/scala/xiangshan/mem/MemBlock.scala b/src/main/scala/xiangshan/mem/MemBlock.scala
index 68762322f36..2034352d0da 100644
--- a/src/main/scala/xiangshan/mem/MemBlock.scala
+++ b/src/main/scala/xiangshan/mem/MemBlock.scala
@@ -914,8 +914,10 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
 
     // Perf-only head/full qualifiers for MDP counters.
     newLoadUnits(i).io.perfRobHeadPtr := io.ooo_to_mem.lsqio.pendingPtr
+    newLoadUnits(i).io.robHeadPtr := io.ooo_to_mem.lsqio.pendingPtr
     newLoadUnits(i).io.perfLqHeadPtr := lsq.io.lqDeqPtr
     newLoadUnits(i).io.perfLqFull := lsq.io.lqFull
+    newLoadUnits(i).io.specialMode := lsq.io.specialMode
 
     // software prefetch to frontend (prefetch.i)
     io.ifetchPrefetch(i) <> newLoadUnits(i).io.swInstrPrefetch
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
index dd83fbd9b19..d4b5ecc4163 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
@@ -150,6 +150,7 @@ class LsqWrapper(implicit p: Parameters) extends XSModule
     // top-down
     val debugTopDown = new LoadQueueTopDownIO
     val replayAllocate = Output(Bool())
+    val specialMode = Output(Bool())
 
     val diffStore = OptionWrapper(debugEn, Flipped(new DiffStoreIO))
   })
@@ -330,6 +331,7 @@ class LsqWrapper(implicit p: Parameters) extends XSModule
 
   loadQueue.io.debugTopDown <> io.debugTopDown
   loadQueue.io.replayAllocate <> io.replayAllocate
+  io.specialMode := loadQueue.io.specialMode
 
   assert(!(loadQueue.io.uncache.resp.valid && storeQueue.io.toUncacheBuffer.resp.valid))
   assert(!(loadQueue.io.uncache.idResp.valid && storeQueue.io.toUncacheBuffer.idResp.valid))
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala
index fda5166245a..4774b414b8b 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala
@@ -223,6 +223,7 @@ class LoadQueue(implicit p: Parameters) extends XSModule
 
     val debugTopDown = new LoadQueueTopDownIO
     val replayAllocate = Output(Bool())
+    val specialMode = Output(Bool())
   })
 
   val loadQueueRAR = Module(new LoadQueueRAR)  //  read-after-read violation
@@ -322,6 +323,7 @@ class LoadQueue(implicit p: Parameters) extends XSModule
 
   loadQueueReplay.io.debugTopDown <> io.debugTopDown
   loadQueueReplay.io.replayAllocate <> io.replayAllocate
+  io.specialMode := loadQueueReplay.io.specialMode
 
   val full_mask = Cat(loadQueueRAR.io.lqFull, loadQueueRAW.io.lqFull, loadQueueReplay.io.lqFull)
   XSPerfAccumulate("full_mask_000", full_mask === 0.U)
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
index ee08b5183c8..be426f137c0 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
@@ -264,6 +264,8 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
 
     val debugTopDown = new LoadQueueTopDownIO
     val replayAllocate = Output(Bool())
+    // Global stuck-recovery mode for loads that remain at the ROB head.
+    val specialMode = Output(Bool())
   })
 
   println("LoadQueueReplay size: " + LoadQueueReplaySize)
@@ -783,6 +785,7 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
     replay_req(i).bits.vecTriggerMask.get := DontCare
     replay_req(i).bits.hasROBEntry := true.B
     replay_req(i).bits.missDbUpdated := s1_missDbUpdated
+    replay_req(i).bits.specialModeRequest := false.B
 
     XSError(replay_req(i).fire && !allocated(s1_replayIdx(i)), p"LoadQueueReplay: why replay an invalid entry ${s1_replayIdx(i)} ?")
   }
@@ -939,6 +942,16 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
         blocking(enqIndex) := !ffProducerReadyNow
       }
 
+      // A younger request entering LRQ while special mode is active was
+      // deliberately killed in LoadUnit and must not wait for a normal
+      // TLB wakeup. The request marker is carried through the LoadUnit pipeline, so
+      // no per-entry specialReplay state is needed here.
+      when (enq.bits.specialModeRequest &&
+            enq.bits.uop.robIdx =/= io.robHeadPtr &&
+            replayInfo.cause(LoadReplayCauses.C_TM)) {
+        blocking(enqIndex) := false.B
+      }
+
       // extra info
       replayCarryReg(enqIndex) := replayInfo.rep_carry
       replacementUpdated(enqIndex) := enq.bits.replacementUpdated
@@ -1019,6 +1032,41 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
   io.debugTopDown.robHeadLoadMSHR := rob_head_mshrfull_replay
   io.debugTopDown.robHeadOtherReplay := rob_head_other_replay
   io.replayAllocate := allocated.asUInt.orR
+
+  // Enter special mode after an aligned ROB-head request is written to the replay queue and
+  // the head remains in place for 2048 cycles. The mode is released by ROB-head movement.
+  private val specialCounterWidth = 12
+  private val specialThreshold = 2048
+  val specialCounter = RegInit(0.U(specialCounterWidth.W))
+  val specialModeReg = RegInit(false.B)
+  val specialRobIdx = Reg(new RobPtr)
+  val lastRobHeadPtr = RegNext(io.robHeadPtr)
+  val robHeadMoved = io.robHeadPtr =/= lastRobHeadPtr
+  val specialTrigger = io.enq.map { enq =>
+    enq.fire &&
+      !enq.bits.uop.robIdx.needFlush(io.redirect) &&
+      enq.bits.specialModeEligible &&
+      enq.bits.uop.robIdx === io.robHeadPtr
+  }.reduce(_ || _)
+
+  when (robHeadMoved) {
+    specialCounter := 0.U
+    specialModeReg := false.B
+  }.elsewhen (!specialModeReg) {
+    // An eligible S4 replay written by the LoadUnit starts the observation window.
+    // Once started, count every cycle until the ROB head moves.
+    when (specialTrigger || specialCounter =/= 0.U) {
+      when (specialCounter === (specialThreshold - 1).U) {
+        specialModeReg := true.B
+        specialRobIdx := io.robHeadPtr
+      }.otherwise {
+        specialCounter := specialCounter + 1.U
+      }
+    }
+  }
+  io.specialMode := RegNext(specialModeReg && io.robHeadPtr === specialRobIdx, false.B)
+  val specialModeEnter = specialModeReg && !RegNext(specialModeReg, false.B)
+  XSPerfAccumulate("replay_special_mode_enter", specialModeEnter)
   val perfValidCount = RegNext(PopCount(allocated))
 
   //  perf cnt
diff --git a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
index bb22d8e08c4..3f5f8624032 100644
--- a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
@@ -104,6 +104,7 @@ class LoadPipeBundle(
   val mshrId = Option.when(param.replayFromToLRQ)(UInt(log2Up(cfg.nMissEntries).W)) // valid when `handledByMSHR` is HIGH
   val replayQueueIdx = Option.when(param.replayFromToLRQ)(UInt(log2Up(LoadQueueReplaySize+1).W)) // valid when `entrance` is replay
   val cause = Option.when(param.replayFromToLRQ)(Vec(LoadReplayCauses.allCauses, Bool()))
+  val specialModeRequest = Bool()
   val fastReplayNukeFirst = Option.when(param.hasS2PreProcess)(Bool())// When stld_nuke and storeset hit occur simultaneously, stld_nuke should be handled first.
 
   val handledByMSHR = Option.when(param.replayToLRQ)(Bool())
@@ -176,6 +177,7 @@ class LoadPipeBundle(
     uncacheReplay.get := false.B
     ncReplay.get := false.B
     lrqAmbReplay.foreach(_ := false.B)
+    specialModeRequest := false.B
   }
   def DontCareVectorFields(): Unit = {
     elemIdx.get := 0.U
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index b2f4a1b70c3..1b1df83e2c7 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -503,6 +503,8 @@ class LoadUnitS1(param: ExeUnitParams)(
   val io = IO(new Bundle() {
     val redirect = Flipped(ValidIO(new Redirect))
     val kill = Input(Bool())
+    val specialMode = Input(Bool())
+    val robHeadPtr = Input(new RobPtr)
 
     // Tlb response
     val tlbResp = Flipped(DecoupledIO(new TlbResp(2))) // TODO: parameterize 2
@@ -601,6 +603,7 @@ class LoadUnitS1(param: ExeUnitParams)(
   val noQuery = in.noQuery.get
   val tlbHit = tlbResp.valid && !tlbResp.bits.miss && !noQuery
   val tlbMiss = tlbResp.valid && tlbResp.bits.miss
+  val specialRequest = io.specialMode && robIdx =/= io.robHeadPtr
   val paddrEffective = tlbHit || noQuery // hit or noQuery
   val pbmt = Mux(tlbHit, tlbResp.bits.pbmt.head, Pbmt.pma)
   val noQueryPAddr = Mux(io.uncacheBypassResp.valid, io.uncacheBypassResp.bits.paddr, in.paddr.get)
@@ -614,7 +617,7 @@ class LoadUnitS1(param: ExeUnitParams)(
   val gpf = tlbHit && tlbResp.bits.excp.head.gpf.ld
   val tlbException = pf || af || gpf
 
-  val killDCache = kill || tlbMiss || tlbException
+  val killDCache = kill || tlbMiss || tlbException || specialRequest
 
   assert(!(pipeIn.valid && !tlbResp.valid && !noQuery))
 
@@ -693,6 +696,7 @@ class LoadUnitS1(param: ExeUnitParams)(
   val exception = tlbException || bp
   val stageInfo = Wire(chiselTypeOf(pipeOut.bits))
   connectSamePort(stageInfo, in)
+  stageInfo.specialModeRequest := specialRequest
   stageInfo.uop.trigger := triggerAction
   stageInfo.uop.exceptionVec(breakPoint) := bp
   stageInfo.uop.exceptionVec(loadPageFault) := pf
@@ -735,7 +739,7 @@ class LoadUnitS1(param: ExeUnitParams)(
   io_pipeIn.get.ready := !pipeOutValid || kill || pipeOut.ready
 
   io.tlbResp.ready := true.B
-  io.tlbReqKill := kill
+  io.tlbReqKill := kill || specialRequest
   io.tlbPAddr := noQueryPAddr
 
   io.dcachePAddr := paddrDCache
@@ -804,6 +808,8 @@ class LoadUnitS2(param: ExeUnitParams)(
   val io = IO(new Bundle() {
     val redirect = Flipped(ValidIO(new Redirect))
     val kill = Input(Bool())
+    val specialMode = Input(Bool())
+    val robHeadPtr = Input(new RobPtr)
     val unalignTailValid = Output(Bool())
 
     // PMP result
@@ -998,6 +1004,7 @@ class LoadUnitS2(param: ExeUnitParams)(
   val storeFullForward = (~storeForwardMask & in.mask) === 0.U && !sqDataInvalid
   val fullForward = storeFullForward || dcacheFullForward
   val needDCacheAccess = !fullForward && !isUncache && !isUncacheReplay
+  val specialRequest = in.specialModeRequest
 
   // Uncache bypass
   afBypassDenied := io.uncacheBypassResp.valid && io.uncacheBypassResp.bits.nderr
@@ -1069,7 +1076,7 @@ class LoadUnitS2(param: ExeUnitParams)(
   val fastReplayNuke = cause(C_NK) &&  // TODO: use C_RAR or C_NK?
     !hasHigherPriorityCauses(VecInit(cause.patch(C_MA, Seq(cause(C_MA) && !fastReplayNukeFirst), 1)), C_RAR)
   val fastReplayEligible = !LoadEntrance.isFastReplay(entrance) &&
-    !isUnalign && !tlbMiss
+    !isUnalign && !tlbMiss && !specialRequest
   val fastReplay = fastReplayEligible && // 1.3.1, 1.3.3
     (fastReplayMSHRNack || fastReplayBankConflict || fastReplayNuke || fastReplayForwardFail) // 1.3.2
 
@@ -1108,7 +1115,7 @@ class LoadUnitS2(param: ExeUnitParams)(
     isUncache
   )
   cause(C_MA) := troubleMaker && uop.storeSetHit && sqAddrInvalid
-  cause(C_TM) := troubleMaker && tlbMiss
+  cause(C_TM) := (troubleMaker && tlbMiss || specialRequest)
   cause(C_FF) := troubleMaker && sqDataInvalid
   cause(C_DR) := troubleMaker && needDCacheAccess && mshrNack
   cause(C_DM) := troubleMaker && needDCacheAccess && dcacheMiss
@@ -1191,6 +1198,7 @@ class LoadUnitS2(param: ExeUnitParams)(
   stageInfo.shouldWriteback.get := shouldWriteback
   stageInfo.sqSbufferForwarded.get := sqSbufferForwarded
   stageInfo.sqSbufferFullForwarded.get := sqSbufferFullForwarded
+  stageInfo.specialModeRequest := specialRequest
 
   when (pipeIn.fire) { pipeOutBits := stageInfo }
 
@@ -1203,7 +1211,8 @@ class LoadUnitS2(param: ExeUnitParams)(
 
   io.unalignTailValid := pipeIn.valid && isUnalignTail
 
-  io.dcacheKill := kill || exception || isUncache || isUncacheReplay
+  io.dcacheKill := kill || exception || isUncache || isUncacheReplay ||
+    specialRequest
   io.dcacheResp.ready := true.B
 
   io.rarNukeQueryReq.valid := nukeQueryReqValid && pipeIn.valid
@@ -1572,6 +1581,13 @@ class LoadUnitS3(param: ExeUnitParams)(
   lqWrite.memBackTypeMM := !in.pmp.get.mmio
   lqWrite.isHyper := in.tlbException.get.isHyper
   lqWrite.isForVSnonLeafPTE := exceptionIsForVSnonLeafPTE
+  // An S4 request carrying a TLB/cache replay cause can start special-mode counting.
+  lqWrite.specialModeRequest := Mux(useS4HeadReplay, s4Head.specialModeRequest, in.specialModeRequest)
+  lqWrite.specialModeEligible := s4HeadValid && (
+    lqWriteCause(LoadReplayCauses.C_TM) ||
+    lqWriteCause(LoadReplayCauses.C_DR) ||
+    lqWriteCause(LoadReplayCauses.C_DM)
+  )
   lqWrite.isvec := isVector
   lqWrite.isLastElem := DontCare // TODO: remove this
   lqWrite.is128bit := MemorySize.sizeIs(_.Q)(in.size)
@@ -1985,6 +2001,8 @@ class LoadUnitDataPath(val param: ExeUnitParams)(implicit p: Parameters) extends
 class LoadUnitIO(val param: ExeUnitParams)(implicit p: Parameters) extends XSBundle {
   private val numMemChannels = p(XSCoreParamsKey).dcacheParametersOpt.get.numMemChannels
   val redirect = Flipped(ValidIO(new Redirect))
+  val specialMode = Input(Bool())
+  val robHeadPtr = Input(new RobPtr)
   // Request sources
   val ldin = Flipped(DecoupledIO(new ExuInput(param)))
   val replay = Flipped(DecoupledIO(new LoadReplayIO))
@@ -2095,6 +2113,8 @@ class NewLoadUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
 
   // S1
   s1.io.redirect := io.redirect
+  s1.io.specialMode := io.specialMode
+  s1.io.robHeadPtr := io.robHeadPtr
   s1.io.tlbResp <> io.tlb.resp
   io.tlb.req_kill := s1.io.tlbReqKill
   io.tlb.req.bits.pmp_addr := s1.io.tlbPAddr // TODO
@@ -2122,6 +2142,8 @@ class NewLoadUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
 
   // S2
   s2.io.redirect := io.redirect
+  s2.io.specialMode := io.specialMode
+  s2.io.robHeadPtr := io.robHeadPtr
   s2.io.pmp := io.pmp
   s2.io.tlbHint := io.tlbHint
   io.dcache.s2_kill := s2.io.dcacheKill
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index 54c7108bbfa..ae99be9899b 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -223,7 +223,7 @@ class StoreUnitS0(param: ExeUnitParams)(
   io.tlbReq.bits.debug.pc := uop.pc
   io.tlbReq.bits.debug.robIdx := uop.robIdx
   io.tlbReq.bits.debug.isFirstIssue := sink.bits.isFirstIssue
-  io.tlbReqKill := false.B
+  io.tlbReqKill := false.B // will be assigned in S1
 
   io.dcacheReq.valid := pipeIn.fire
   io.dcacheReq.bits.cmd := MemoryOpConstants.M_PFW
@@ -256,6 +256,7 @@ class StoreUnitS1(param: ExeUnitParams)(
 
     // Tlb response
     val tlbResp = Flipped(DecoupledIO(new TlbResp))
+    val tlbReqKill = Output(Bool())
 
     // DCache request: paddr and s1 kill signal
     val dcachePAddr = Output(UInt(PAddrBits.W))
@@ -490,6 +491,7 @@ class StoreUnitS1(param: ExeUnitParams)(
   io_pipeIn.get.ready := !pipeOutValid || kill || pipeOut.ready
 
   io.tlbResp.ready := true.B
+  io.tlbReqKill := kill
   io.dcachePAddr := paddr
   io.dcacheKill := killDCache
 
@@ -905,9 +907,9 @@ class NewStoreUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSM
   s0.io.prefetchReq <> io.prefetchReq
   s0.io.sqAddrReadyPtr := io.sqAddrReadyPtr
   io.tlb.req <> s0.io.tlbReq
-  io.tlb.req_kill := s0.io.tlbReqKill
   io.dcache.req <> s0.io.dcacheReq
   // s1
+  io.tlb.req_kill := s1.io.tlbReqKill
   s1.io.redirect := io.redirect
   s1.io.csrTrigger := io.csrTrigger
   s1.io.tlbResp <> io.tlb.resp
```
