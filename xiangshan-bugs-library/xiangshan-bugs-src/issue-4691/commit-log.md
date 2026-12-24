# Commit Log
- Issue: #4691
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/4691
- Issue state: closed
- Tested RTL commit: -
- Related PR: #4691
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/4691
- Changed files: 19
- Additions: 141
- Deletions: 32

## Files
- `src/main/scala/top/XSNoCTop.scala`
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/XSCore.scala`
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/rob/Rob.scala`
- `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala`
- `src/main/scala/xiangshan/cache/dcache/Uncache.scala`
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala`
- `src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala`
- `src/main/scala/xiangshan/cache/mmu/L2TLB.scala`
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
- `src/main/scala/xiangshan/frontend/Frontend.scala`
- `src/main/scala/xiangshan/frontend/icache/ICache.scala`
- `src/main/scala/xiangshan/frontend/icache/ICacheMissUnit.scala`
- `src/main/scala/xiangshan/frontend/icache/InstrUncache.scala`
- `src/main/scala/xiangshan/mem/MemBlock.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/top/XSNoCTop.scala b/src/main/scala/top/XSNoCTop.scala
index a6189b36772..a237cfef56f 100644
--- a/src/main/scala/top/XSNoCTop.scala
+++ b/src/main/scala/top/XSNoCTop.scala
@@ -187,7 +187,7 @@ class XSNoCTop()(implicit p: Parameters) extends BaseXSSoc
     dontTouch(io)
 
     /*
-     SoC control the sequence of power on/off with isolation/reset/clock
+     SoC Control the sequence of power on/off with isolation/reset/clock
      */
     val soc_rst_n = io.lp.map(_.i_cpu_sw_rst_n).getOrElse(true.B)
     val soc_iso_en = io.lp.map(_.i_cpu_iso_en).getOrElse(false.B)
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index 6d0778a02e9..fb594d5f53c 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -464,6 +464,11 @@ class LoadCancelIO(implicit p: Parameters) extends XSBundle {
   val ld2Cancel = Bool()
 }
 
+class WfiReqBundle extends Bundle {
+  val wfiReq = Output(Bool())
+  val wfiSafe = Input(Bool())
+}
+
 class FrontendToCtrlIO(implicit p: Parameters) extends XSBundle {
   // to backend end
   val cfVec = Vec(DecodeWidth, DecoupledIO(new CtrlFlow))
@@ -473,6 +478,8 @@ class FrontendToCtrlIO(implicit p: Parameters) extends XSBundle {
   // from backend
   val toFtq = Flipped(new CtrlToFtqIO)
   val canAccept = Input(Bool())
+
+  val wfi = Flipped(new WfiReqBundle)
 }
 
 class SatpStruct(implicit p: Parameters) extends XSBundle {
diff --git a/src/main/scala/xiangshan/XSCore.scala b/src/main/scala/xiangshan/XSCore.scala
index 2a700f5ee10..1c87a12dca7 100644
--- a/src/main/scala/xiangshan/XSCore.scala
+++ b/src/main/scala/xiangshan/XSCore.scala
@@ -272,6 +272,7 @@ class XSCoreImp(outer: XSCoreBase) extends LazyModuleImp(outer)
   io.resetInFrontend := memBlock.io.resetInFrontendBypass.toL2Top
   memBlock.io.traceCoreInterfaceBypass.fromBackend <> backend.io.traceCoreInterface
   io.traceCoreInterface <> memBlock.io.traceCoreInterfaceBypass.toL2Top
+  memBlock.io.wfi <> backend.io.mem.wfi
   memBlock.io.topDownInfo.fromL2Top.l2Miss := io.topDownInfo.l2Miss
   memBlock.io.topDownInfo.fromL2Top.l3Miss := io.topDownInfo.l3Miss
   memBlock.io.topDownInfo.toBackend.noUopsIssued := backend.io.topDownInfo.noUopsIssued
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index 616790665b8..2a20de3f1da 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -264,6 +264,8 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   ctrlBlock.io.lqCanAccept := io.mem.lqCanAccept
   ctrlBlock.io.sqCanAccept := io.mem.sqCanAccept
 
+  io.mem.wfi <> ctrlBlock.io.toMem.wfi
+
   io.mem.lsqEnqIO <> ctrlBlock.io.toMem.lsqEnqIO
   ctrlBlock.io.fromMemToDispatch.scommit := io.mem.sqDeq
   ctrlBlock.io.fromMemToDispatch.lcommit := io.mem.lqDeq
@@ -1023,6 +1025,7 @@ class BackendMemIO(implicit p: Parameters, params: BackendParams) extends XSBund
   val isStoreException = Output(Bool())
   val isVlsException = Output(Bool())
 
+  val wfi = new WfiReqBundle
   // ATTENTION: The issue ports' sequence order should be the same as IQs' deq config
   private [backend] def issueUops: Seq[DecoupledIO[MemExuInput]] = {
     issueSta ++
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index 78aaabab88b..911cf10af6b 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -764,6 +764,12 @@ class CtrlBlockImp(
   io.robio.exception := rob.io.exception
   io.robio.exception.bits.pc := s1_robFlushPc
 
+  // wfi
+  io.frontend.wfi.wfiReq := rob.io.wfi.wfiReq
+  rob.io.wfi.safeFromFrontend := io.frontend.wfi.wfiSafe
+  io.toMem.wfi.wfiReq := rob.io.wfi.wfiReq
+  rob.io.wfi.safeFromMem := io.toMem.wfi.wfiSafe
+
   // rob to mem block
   io.robio.lsq <> rob.io.lsq
 
@@ -874,6 +880,7 @@ class CtrlBlockIO()(implicit p: Parameters, params: BackendParams) extends XSBun
   //toMem
   val toMem = new Bundle {
     val lsqEnqIO = Flipped(new LsqEnqIO)
+    val wfi = new WfiReqBundle
   }
   val toDispatch = new Bundle {
     val wakeUpInt = Flipped(backendParams.intSchdParams.get.genIQWakeUpOutValidBundle)
@@ -933,7 +940,6 @@ class CtrlBlockIO()(implicit p: Parameters, params: BackendParams) extends XSBun
       val vtype = Output(ValidIO(VType()))
       val hasVsetvl = Output(Bool())
     }
-
     // store event difftest information
     val storeDebugInfo = Vec(EnsbufferWidth, new Bundle {
       val robidx = Input(new RobPtr)
diff --git a/src/main/scala/xiangshan/backend/rob/Rob.scala b/src/main/scala/xiangshan/backend/rob/Rob.scala
index f2a9e13cdc4..fe91c38eec8 100644
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -88,6 +88,11 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     val robFull = Output(Bool())
     val headNotReady = Output(Bool())
     val cpu_halt = Output(Bool())
+    val wfi = new Bundle {
+      val wfiReq = Output(Bool())
+      val safeFromMem = Input(Bool())
+      val safeFromFrontend = Input(Bool())
+    }
     val wfi_enable = Input(Bool())
     val toDecode = new Bundle {
       val isResumeVType = Output(Bool())
@@ -400,7 +405,9 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   // io.csr.wfiEvent will be asserted if the WFI can resume execution, and we change the state to s_wfi_idle.
   // It does not affect how interrupts are serviced. Note that WFI is noSpecExec and it does not trigger interrupts.
   val hasWFI = RegInit(false.B)
-  io.cpu_halt := hasWFI
+  val wfiSafe = io.wfi.safeFromMem && io.wfi.safeFromFrontend
+  io.wfi.wfiReq := hasWFI
+  io.cpu_halt := hasWFI && wfiSafe
   // WFI Timeout: 2^20 = 1M cycles
   val wfi_cycles = RegInit(0.U(20.W))
   if (wfiResume) {
diff --git a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
index d3829138376..9811fdfb364 100644
--- a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
+++ b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
@@ -822,6 +822,7 @@ class DCacheIO(implicit p: Parameters) extends DCacheBundle {
   val cmoOpReq = Flipped(DecoupledIO(new CMOReq))
   val cmoOpResp = DecoupledIO(new CMOResp)
   val l1Miss = Output(Bool())
+  val wfi = Flipped(new WfiReqBundle)
 }
 
 private object ArbiterCtrl {
@@ -1026,6 +1027,7 @@ class DCacheImp(outer: DCache) extends LazyModuleImp(outer) with HasDCacheParame
   mainPipe.io.replace_block := missQueue.io.replace_block
   mainPipe.io.sms_agt_evict_req <> io.sms_agt_evict_req
   io.memSetPattenDetected := missQueue.io.memSetPattenDetected
+  io.wfi <> missQueue.io.wfi
 
   // l1 dcache controller
   outer.cacheCtrlOpt.foreach {
@@ -1561,7 +1563,6 @@ class DCacheImp(outer: DCache) extends LazyModuleImp(outer) with HasDCacheParame
   //----------------------------------------
   // wb
   // add a queue between MainPipe and WritebackUnit to reduce MainPipe stalls due to WritebackUnit busy
-
   wb.io.req <> mainPipe.io.wb
   bus.c     <> wb.io.mem_release
   // wb.io.release_wakeup := refillPipe.io.release_wakeup
diff --git a/src/main/scala/xiangshan/cache/dcache/Uncache.scala b/src/main/scala/xiangshan/cache/dcache/Uncache.scala
index 1b71496df46..9a5eb2ad2b3 100644
--- a/src/main/scala/xiangshan/cache/dcache/Uncache.scala
+++ b/src/main/scala/xiangshan/cache/dcache/Uncache.scala
@@ -174,6 +174,7 @@ class UncacheIO(implicit p: Parameters) extends DCacheBundle {
   val flush = Flipped(new UncacheFlushBundle)
   val lsq = Flipped(new UncacheWordIO)
   val forward = Vec(LoadPipelineWidth, Flipped(new LoadForwardQueryIO))
+  val wfi = Flipped(new WfiReqBundle)
 }
 
 // convert DCacheIO to TileLink
@@ -233,6 +234,7 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
   val states = RegInit(VecInit(Seq.fill(UncacheBufferSize)(0.U.asTypeOf(new UncacheEntryState))))
   val s_idle :: s_inflight :: s_wait_return :: Nil = Enum(3)
   val uState = RegInit(s_idle)
+  val noPending = RegInit(VecInit(Seq.fill(UncacheBufferSize)(true.B)))
 
   // drain buffer
   val empty = Wire(Bool())
@@ -417,12 +419,13 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
 
   val q0_isStore = q0_entry.cmd === MemoryOpConstants.M_XWR
 
-  mem_acquire.valid := q0_canSent
+  mem_acquire.valid := q0_canSent && !io.wfi.wfiReq
   mem_acquire.bits := Mux(q0_isStore, q0_store, q0_load)
   mem_acquire.bits.user.lift(MemBackTypeMM).foreach(_ := q0_entry.memBackTypeMM)
   mem_acquire.bits.user.lift(MemPageTypeNC).foreach(_ := q0_entry.nc)
   when(mem_acquire.fire){
     states(q0_canSentIdx).setInflight(true.B)
+    noPending(q0_canSentIdx) := false.B
 
     // q0 should judge whether wait same block
     (0 until UncacheBufferSize).map(j =>
@@ -454,6 +457,7 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
     val id = mem_grant.bits.source
     entries(id).update(mem_grant.bits)
     states(id).updateUncacheResp()
+    noPending(id) := true.B
     assert(refill_done, "Uncache response should be one beat only!")
 
     // remove state of wait same block
@@ -464,6 +468,7 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
     )
   }
 
+  io.wfi.wfiSafe := GatedValidRegNext(noPending.asUInt.andR && io.wfi.wfiReq)
   /******************************************************************
    * Return to LSQ
    ******************************************************************/
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
index ae8513136c5..87665b8a1c0 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
@@ -294,6 +294,7 @@ class CMOUnit(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModule {
     val req_chanA = DecoupledIO(new TLBundleA(edge.bundle))
     val resp_chanD = Flipped(DecoupledIO(new TLBundleD(edge.bundle)))
     val resp_to_lsq = DecoupledIO(new CMOResp)
+    val wfi = Flipped(new WfiReqBundle)
   })
 
   val s_idle :: s_sreq :: s_wresp :: s_lsq_resp :: Nil = Enum(4)
@@ -301,6 +302,7 @@ class CMOUnit(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModule {
   val state_next = WireInit(state)
   val req = RegEnable(io.req.bits, io.req.fire)
   val nderr = RegInit(false.B)
+  val no_pending = RegInit(true.B)
 
   state := state_next
 
@@ -314,12 +316,14 @@ class CMOUnit(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModule {
     is(s_sreq) {
       when (io.req_chanA.fire) {
         state_next := s_wresp
+        no_pending := false.B
       }
     }
     is(s_wresp) {
       when (io.resp_chanD.fire) {
         state_next := s_lsq_resp
         nderr := io.resp_chanD.bits.denied || io.resp_chanD.bits.corrupt
+        no_pending := true.B
       }
     }
     is(s_lsq_resp) {
@@ -331,7 +335,7 @@ class CMOUnit(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModule {
 
   io.req.ready := state === s_idle
 
-  io.req_chanA.valid := state === s_sreq
+  io.req_chanA.valid := state === s_sreq && !io.wfi.wfiReq
   io.req_chanA.bits := edge.CacheBlockOperation(
     fromSource = (cfg.nMissEntries + 1).U,
     toAddress = req.address,
@@ -340,6 +344,7 @@ class CMOUnit(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModule {
   )._2
 
   io.resp_chanD.ready := state === s_wresp
+  io.wfi.wfiSafe := GatedValidRegNext(no_pending && io.wfi.wfiReq)
 
   io.resp_to_lsq.valid := state === s_lsq_resp
   io.resp_to_lsq.bits.address := req.address
@@ -439,6 +444,8 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
     val nMaxPrefetchEntry = Input(UInt(64.W))
     val matched = Output(Bool())
     val l1Miss = Output(Bool())
+
+    val wfi = Flipped(new WfiReqBundle)
   })
 
   assert(!RegNext(io.primary_valid && !io.primary_ready))
@@ -466,6 +473,8 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
   val w_refill_resp = RegInit(true.B)
   val w_l2hint = RegInit(true.B)
 
+  val no_pending = RegInit(true.B)
+
   val mainpipe_req_fired = RegInit(true.B)
 
   val release_entry = s_grantack && w_mainpipe_resp && w_refill_resp
@@ -539,6 +548,8 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
     w_l2hint := false.B
     mainpipe_req_fired := false.B
 
+    no_pending := !io.acquire_fired_by_pipe_reg
+
     when(miss_req_pipe_reg_bits.isFromStore) {
       req_store_mask := miss_req_pipe_reg_bits.store_mask
       for (i <- 0 until blockRows) {
@@ -599,6 +610,7 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
 
   when (io.mem_acquire.fire) {
     s_acquire := true.B
+    no_pending := false.B
   }
 
   // merge data refilled by l2 and store data, update miss queue entry, gen refill_req
@@ -618,6 +630,7 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
 
   val hasData = RegInit(true.B)
   val isDirty = RegInit(false.B)
+  io.wfi.wfiSafe := GatedValidRegNext(no_pending && io.wfi.wfiReq)
   when (io.mem_grant.fire) {
     w_grantfirst := true.B
     grant_param := io.mem_grant.bits.param
@@ -638,6 +651,7 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
         }
       }
       w_grantlast := w_grantlast || refill_done
+      no_pending := no_pending || refill_done
       hasData := true.B
     }.otherwise {
       // Grant
@@ -646,6 +660,7 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
         refill_and_store_data(i) := new_data(i)
       }
       w_grantlast := true.B
+      no_pending := true.B
       hasData := false.B
     }
 
@@ -787,7 +802,9 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
 
   // if the entry has a pending merge req, wait for it
   // Note: now, only wait for store, because store may acquire T
-  io.mem_acquire.valid := !s_acquire && !(io.miss_req_pipe_reg.merge && !io.miss_req_pipe_reg.cancel && miss_req_pipe_reg_bits.isFromStore)
+  io.mem_acquire.valid := !s_acquire &&
+    !(io.miss_req_pipe_reg.merge && !io.miss_req_pipe_reg.cancel && miss_req_pipe_reg_bits.isFromStore) &&
+    !io.wfi.wfiReq
   val grow_param = req.req_coh.onAccess(req.cmd)._2
   val acquireBlock = edge.AcquireBlock(
     fromSource = io.id,
@@ -998,6 +1015,8 @@ class MissQueue(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
       }
     }
 
+    val wfi = Flipped(new WfiReqBundle)
+
     val debugTopDown = new DCacheTopDownIO
     val l1Miss = Output(Bool())
   })
@@ -1164,8 +1183,11 @@ class MissQueue(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
         e.io.l2_hint.valid := false.B
         e.io.l2_hint.bits := DontCare
       }
+
+      e.io.wfi.wfiReq := io.wfi.wfiReq
   }
 
+  cmo_unit.io.wfi.wfiReq := io.wfi.wfiReq
   cmo_unit.io.req <> io.cmo_req
   io.cmo_resp <> cmo_unit.io.resp_to_lsq
   when (io.mem_grant.valid && io.mem_grant.bits.opcode === TLMessages.CBOAck) {
@@ -1174,6 +1196,7 @@ class MissQueue(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
     cmo_unit.io.resp_chanD.valid := false.B
     cmo_unit.io.resp_chanD.bits := DontCare
   }
+  io.wfi.wfiSafe := (Seq(cmo_unit.io.wfi.wfiSafe) ++ entries.map(_.io.wfi.wfiSafe)).reduce(_&&_)
 
   io.req.ready := accept
   io.refill_to_ldq.valid := Cat(entries.map(_.io.refill_to_ldq.valid)).orR
@@ -1182,7 +1205,7 @@ class MissQueue(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
   io.refill_info.valid := VecInit(entries.zipWithIndex.map{ case(e,i) => e.io.refill_info.valid && io.mainpipe_info.s2_valid && io.mainpipe_info.s2_miss_id === i.U}).asUInt.orR
   io.refill_info.bits := Mux1H(entries.zipWithIndex.map{ case(e,i) => (io.mainpipe_info.s2_miss_id === i.U) -> e.io.refill_info.bits })
 
-  acquire_from_pipereg.valid := miss_req_pipe_reg.can_send_acquire(io.req.valid, io.req.bits)
+  acquire_from_pipereg.valid := miss_req_pipe_reg.can_send_acquire(io.req.valid, io.req.bits) && !io.wfi.wfiReq
   acquire_from_pipereg.bits := miss_req_pipe_reg.get_acquire(io.l2_pf_store_only)
 
   XSPerfAccumulate("acquire_fire_from_pipereg", acquire_from_pipereg.fire)
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala
index afe12aa626d..17ab2c7f02a 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala
@@ -262,6 +262,8 @@ class WritebackEntry(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModu
     assert(!req.dirty || req.hasData)
   }
 
+  val (_, _, release_done, release_count) = edge.count(io.mem_release)
+
   io.mem_release.valid := busy
   io.mem_release.bits  := Mux(req.voluntary,
     Mux(req.hasData, voluntaryReleaseData, voluntaryRelease),
@@ -270,8 +272,6 @@ class WritebackEntry(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModu
 
   when (io.mem_release.fire) {remain_clr := PriorityEncoderOH(remain_dup_1)}
 
-  val (_, _, release_done, _) = edge.count(io.mem_release)
-
   when(state === s_release_req && release_done){
     state := Mux(req.voluntary, s_release_resp, s_invalid)
     when(req.voluntary){
@@ -410,4 +410,5 @@ class WritebackQueue(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModu
   )
   generatePerfEvent()
 
-}
\ No newline at end of file
+}
+
diff --git a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala b/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
index cf0a8007949..c03d060b7fa 100644
--- a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
@@ -382,6 +382,11 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
     assert(!flush_latch(i) || waiting_resp(i)) // when sfence_latch wait for mem resp, waiting_resp should be true
   }
 
+  val wfiReq = DelayN(io.wfi.wfiReq, 1)
+
+  // When no left pending response from L2, can be safe to enter wfi
+  io.wfi.wfiSafe := DelayN(wfiReq && !waiting_resp.reduce(_ || _), 1)
+
   val llptw_out = llptw.io.out
   val llptw_mem = llptw.io.mem
   llptw_mem.flush_latch := flush_latch.take(l2tlbParams.llptwsize)
@@ -398,7 +403,7 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   if (HasBitmapCheck) {
     mem_arb.io.in(3) <> bitmap.get.io.mem.req
   }
-  mem_arb.io.out.ready := mem.a.ready && !flush
+  mem_arb.io.out.ready := mem.a.ready && !flush && !wfiReq
 
   // // assert, should not send mem access at same addr for twice.
   // val last_resp_vpn = RegEnable(cache.io.refill.bits.req_info_dup(0).vpn, cache.io.refill.valid)
@@ -436,7 +441,7 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
     lgSize     = log2Up(l2tlbParams.blockBytes).U
   )._2
   mem.a.bits := memRead
-  mem.a.valid := mem_arb.io.out.valid && !flush
+  mem.a.valid := mem_arb.io.out.valid && !flush && !wfiReq
   mem.a.bits.user.lift(ReqSourceKey).foreach(_ := MemReqSource.PTW.id.U)
   mem.d.ready := true.B
   // mem -> data buffer
diff --git a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
index 18fef418b8b..61c8a470777 100644
--- a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
+++ b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
@@ -1326,6 +1326,7 @@ class L2TLBIO(implicit p: Parameters) extends PtwBundle {
   val hartId = Input(UInt(hartIdLen.W))
   val tlb = Vec(PtwWidth, Flipped(new TlbPtwIO))
   val sfence = Input(new SfenceBundle)
+  val wfi = Flipped(new WfiReqBundle)
   val csr = new Bundle {
     val tlb = Input(new TlbCsrBundle)
     val distribute_csr = Flipped(new DistributedCSRIO)
diff --git a/src/main/scala/xiangshan/frontend/Frontend.scala b/src/main/scala/xiangshan/frontend/Frontend.scala
index 999e90d4f00..528913192c4 100644
--- a/src/main/scala/xiangshan/frontend/Frontend.scala
+++ b/src/main/scala/xiangshan/frontend/Frontend.scala
@@ -168,6 +168,14 @@ class FrontendInlinedImp(outer: FrontendInlined) extends LazyModuleImp(outer)
   icache.io.ftqPrefetch <> ftq.io.toPrefetch
   icache.io.softPrefetch <> io.softPrefetch
 
+  // wfi (backend-icache, backend-instrUncache)
+  // DelayN for better timing, FIXME: maybe 1 cycle is not enough, to be evaluated
+  private val wfiReq = DelayN(io.backend.wfi.wfiReq, 1)
+  icache.io.wfi.wfiReq       := wfiReq
+  instrUncache.io.wfi.wfiReq := wfiReq
+  // return safe only when both icache & instrUncache are safe, also only when has wfiReq (like, safe := wfiReq.fire)
+  io.backend.wfi.wfiSafe := DelayN(wfiReq && icache.io.wfi.wfiSafe && instrUncache.io.wfi.wfiSafe, 1)
+
   // IFU-Ftq
   ifu.io.ftqInter.fromFtq <> ftq.io.toIfu
   ftq.io.toIfu.req.ready := ifu.io.ftqInter.fromFtq.req.ready && icache.io.fetch.req.ready
diff --git a/src/main/scala/xiangshan/frontend/icache/ICache.scala b/src/main/scala/xiangshan/frontend/icache/ICache.scala
index 8837d0ac9a5..a628d70e884 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICache.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICache.scala
@@ -561,6 +561,8 @@ class ICacheIO(implicit p: Parameters) extends ICacheBundle {
   // flush
   val fencei: Bool = Input(Bool())
   val flush:  Bool = Input(Bool())
+  // wfi
+  val wfi: WfiReqBundle = Flipped(new WfiReqBundle)
 
   // perf
   val perfInfo: ICachePerfInfo = Output(new ICachePerfInfo)
@@ -688,6 +690,7 @@ class ICacheImp(outer: ICache) extends LazyModuleImp(outer) with HasICacheParame
   missUnit.io.hartId := io.hartId
   missUnit.io.fencei := io.fencei
   missUnit.io.flush  := io.flush
+  missUnit.io.wfi <> io.wfi
   missUnit.io.fetch_req <> mainPipe.io.mshr.req
   missUnit.io.prefetch_req <> prefetcher.io.MSHRReq
   missUnit.io.mem_grant.valid := false.B
diff --git a/src/main/scala/xiangshan/frontend/icache/ICacheMissUnit.scala b/src/main/scala/xiangshan/frontend/icache/ICacheMissUnit.scala
index efbc5a7f7ec..d0221d428ea 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICacheMissUnit.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICacheMissUnit.scala
@@ -100,6 +100,7 @@ class MSHRAcquire(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheBundle
 class ICacheMSHRIO(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheBundle {
   val fencei:    Bool                       = Input(Bool())
   val flush:     Bool                       = Input(Bool())
+  val wfi:       WfiReqBundle               = Flipped(new WfiReqBundle)
   val invalid:   Bool                       = Input(Bool())
   val req:       DecoupledIO[ICacheMissReq] = Flipped(DecoupledIO(new ICacheMissReq))
   val acquire:   DecoupledIO[MSHRAcquire]   = DecoupledIO(new MSHRAcquire(edge))
@@ -156,7 +157,7 @@ class ICacheMSHR(edge: TLEdgeOut, isFetch: Boolean, ID: Int)(implicit p: Paramet
   }
 
   // send request to L2
-  io.acquire.valid := valid && !issue && !io.flush && !io.fencei
+  io.acquire.valid := valid && !issue && !io.flush && !io.fencei && !io.wfi.wfiReq
   private val getBlock = edge.Get(
     fromSource = ID.U,
     toAddress = Cat(blkPaddr, 0.U(blockOffBits.W)),
@@ -182,14 +183,18 @@ class ICacheMSHR(edge: TLEdgeOut, isFetch: Boolean, ID: Int)(implicit p: Paramet
   io.resp.bits.blkPaddr := blkPaddr
   io.resp.bits.vSetIdx  := vSetIdx
   io.resp.bits.way      := way
+
+  // we are safe to enter wfi if we have no pending response from L2
+  io.wfi.wfiSafe := !(valid && issue)
 }
 
 class ICacheMissUnitIO(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheBundle {
   // difftest
   val hartId: Bool = Input(Bool())
   // control
-  val fencei: Bool = Input(Bool())
-  val flush:  Bool = Input(Bool())
+  val fencei: Bool         = Input(Bool())
+  val flush:  Bool         = Input(Bool())
+  val wfi:    WfiReqBundle = Flipped(new WfiReqBundle)
   // fetch
   val fetch_req:  DecoupledIO[ICacheMissReq] = Flipped(DecoupledIO(new ICacheMissReq))
   val fetch_resp: Valid[ICacheMissResp]      = ValidIO(new ICacheMissResp)
@@ -252,8 +257,9 @@ class ICacheMissUnit(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheModu
 
   private val fetchMSHRs = (0 until nFetchMshr).map { i =>
     val mshr = Module(new ICacheMSHR(edge, true, i))
-    mshr.io.flush  := false.B
-    mshr.io.fencei := io.fencei
+    mshr.io.flush      := false.B
+    mshr.io.fencei     := io.fencei
+    mshr.io.wfi.wfiReq := io.wfi.wfiReq
     mshr.io.req <> fetchDemux.io.out(i)
     mshr.io.lookUps(0).info.valid := io.fetch_req.valid
     mshr.io.lookUps(0).info.bits  := io.fetch_req.bits
@@ -266,8 +272,9 @@ class ICacheMissUnit(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheModu
 
   private val prefetchMSHRs = (0 until nPrefetchMshr).map { i =>
     val mshr = Module(new ICacheMSHR(edge, false, nFetchMshr + i))
-    mshr.io.flush  := io.flush
-    mshr.io.fencei := io.fencei
+    mshr.io.flush      := io.flush
+    mshr.io.fencei     := io.fencei
+    mshr.io.wfi.wfiReq := io.wfi.wfiReq
     mshr.io.req <> prefetchDemux.io.out(i)
     mshr.io.lookUps(0).info.valid := io.fetch_req.valid
     mshr.io.lookUps(0).info.bits  := io.fetch_req.bits
@@ -416,6 +423,9 @@ class ICacheMissUnit(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheModu
   io.fetch_resp.bits.data     := respDataReg.asUInt
   io.fetch_resp.bits.corrupt  := corrupt_r
 
+  // we are safe to enter wfi if all entries have no pending response from L2
+  io.wfi.wfiSafe := allMSHRs.map(_.io.wfi.wfiSafe).reduce(_ && _)
+
   /**
     ******************************************************************************
     * performance counter
diff --git a/src/main/scala/xiangshan/frontend/icache/InstrUncache.scala b/src/main/scala/xiangshan/frontend/icache/InstrUncache.scala
index c48c828c8c3..4aa753a6959 100644
--- a/src/main/scala/xiangshan/frontend/icache/InstrUncache.scala
+++ b/src/main/scala/xiangshan/frontend/icache/InstrUncache.scala
@@ -31,6 +31,7 @@ import freechips.rocketchip.tilelink.TLMasterParameters
 import freechips.rocketchip.tilelink.TLMasterPortParameters
 import org.chipsalliance.cde.config.Parameters
 import utils._
+import xiangshan.WfiReqBundle
 import xiangshan.frontend._
 
 class InsUncacheReq(implicit p: Parameters) extends ICacheBundle {
@@ -51,7 +52,8 @@ class InstrMMIOEntryIO(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheBu
   val mmio_acquire: DecoupledIO[TLBundleA] = DecoupledIO(new TLBundleA(edge.bundle))
   val mmio_grant:   DecoupledIO[TLBundleD] = Flipped(DecoupledIO(new TLBundleD(edge.bundle)))
 
-  val flush: Bool = Input(Bool())
+  val flush: Bool         = Input(Bool())
+  val wfi:   WfiReqBundle = Flipped(new WfiReqBundle)
 }
 
 // One miss entry deals with one mmio request
@@ -76,6 +78,9 @@ class InstrMMIOEntry(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheModu
 
   io.mmio_grant.ready := false.B
 
+  // we are safe to enter wfi if we have no pending response from L2
+  io.wfi.wfiSafe := state =/= s_refill_resp
+
   private val needFlush = RegInit(false.B)
 
   when(io.flush && (state =/= s_invalid) && (state =/= s_send_resp))(needFlush := true.B)
@@ -94,7 +99,7 @@ class InstrMMIOEntry(edge: TLEdgeOut)(implicit p: Parameters) extends ICacheModu
 
   when(state === s_refill_req) {
     val address_aligned = req.addr(req.addr.getWidth - 1, log2Ceil(mmioBusBytes))
-    io.mmio_acquire.valid := true.B
+    io.mmio_acquire.valid := !io.wfi.wfiReq // if there is a pending wfi request, we should not send new requests to L2
     io.mmio_acquire.bits := edge.Get(
       fromSource = io.id,
       toAddress = Cat(address_aligned, 0.U(log2Ceil(mmioBusBytes).W)),
@@ -147,6 +152,7 @@ class InstrUncacheIO(implicit p: Parameters) extends ICacheBundle {
   val req:   DecoupledIO[InsUncacheReq]  = Flipped(DecoupledIO(new InsUncacheReq))
   val resp:  DecoupledIO[InsUncacheResp] = DecoupledIO(new InsUncacheResp)
   val flush: Bool                        = Input(Bool())
+  val wfi:   WfiReqBundle                = Flipped(new WfiReqBundle)
 }
 
 class InstrUncache()(implicit p: Parameters) extends LazyModule with HasICacheParameters {
@@ -195,6 +201,8 @@ class InstrUncacheImp(outer: InstrUncache)
     entry.io.id    := i.U(log2Up(cacheParams.nMMIOs).W)
     entry.io.flush := io.flush
 
+    entry.io.wfi.wfiReq := io.wfi.wfiReq
+
     // entry req
     entry.io.req.valid := (i.U === entry_alloc_idx) && req.valid
     entry.io.req.bits  := req.bits
@@ -220,5 +228,9 @@ class InstrUncacheImp(outer: InstrUncache)
 
   req.ready := req_ready
   resp <> resp_arb.io.out
+
   TLArbiter.lowestFromSeq(edge, mmio_acquire, entries.map(_.io.mmio_acquire))
+
+  // we are safe to enter wfi if all entries have no pending response from L2
+  io.wfi.wfiSafe := entries.map(_.io.wfi.wfiSafe).reduce(_ && _)
 }
diff --git a/src/main/scala/xiangshan/mem/MemBlock.scala b/src/main/scala/xiangshan/mem/MemBlock.scala
index 2c695d3f90c..aa9f7510577 100644
--- a/src/main/scala/xiangshan/mem/MemBlock.scala
+++ b/src/main/scala/xiangshan/mem/MemBlock.scala
@@ -361,6 +361,8 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
       val toL2Top     = new TraceCoreInterface
     }
 
+    val wfi = Flipped(new WfiReqBundle)
+
     val topDownInfo = new Bundle {
       val fromL2Top = Input(new TopDownFromL2Top)
       val toBackend = Flipped(new TopDownInfo)
@@ -612,6 +614,8 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   atomicsUnit.io.hartId := io.hartId
 
   dcache.io.lqEmpty := lsq.io.lqEmpty
+  dcache.io.wfi.wfiReq := io.wfi.wfiReq
+  lsq.io.wfi.wfiReq := io.wfi.wfiReq
 
   // load/store prefetch to l2 cache
   prefetcherOpt.foreach(sms_pf => {
@@ -658,6 +662,9 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   ptw.io.sfence <> sfence
   ptw.io.csr.tlb <> tlbcsr
   ptw.io.csr.distribute_csr <> csrCtrl.distribute_csr
+  ptw.io.wfi.wfiReq := io.wfi.wfiReq
+
+  io.wfi.wfiSafe := dcache.io.wfi.wfiSafe && uncache.io.wfi.wfiSafe && lsq.io.wfi.wfiSafe && ptw.io.wfi.wfiSafe
 
   val perfEventsPTW = if (!coreParams.softPTW) {
     ptw.getPerfEvents
@@ -1375,6 +1382,7 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   // Uncache
   uncache.io.enableOutstanding := io.ooo_to_mem.csrCtrl.uncache_write_outstanding_enable
   uncache.io.hartId := io.hartId
+  uncache.io.wfi.wfiReq := io.wfi.wfiReq
   lsq.io.uncacheOutstanding := io.ooo_to_mem.csrCtrl.uncache_write_outstanding_enable
 
   // Lsq
@@ -2063,7 +2071,6 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     ) << instOffsetBits)
   }
 
-
   io.mem_to_ooo.storeDebugInfo := DontCare
   // store event difftest information
   if (env.EnableDifftest) {
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
index 3443913df1c..b394328ab08 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
@@ -128,7 +128,7 @@ class LsqWrapper(implicit p: Parameters) extends XSModule with HasDCacheParamete
     val force_write = Output(Bool())
     val lqEmpty = Output(Bool())
     val rarValidCount = Output(UInt())
-
+    val wfi = Flipped(new WfiReqBundle)
     // top-down
     val debugTopDown = new LoadQueueTopDownIO
     val noUopsIssued = Input(Bool())
@@ -141,6 +141,7 @@ class LsqWrapper(implicit p: Parameters) extends XSModule with HasDCacheParamete
 
   storeQueue.io.hartId := io.hartId
   storeQueue.io.uncacheOutstanding := io.uncacheOutstanding
+  storeQueue.io.wfi <> io.wfi
 
   if (backendParams.debugEn){ dontTouch(loadQueue.io.tlbReplayDelayCycleCtrl) }
 
@@ -254,7 +255,7 @@ class LsqWrapper(implicit p: Parameters) extends XSModule with HasDCacheParamete
   val s_idle :: s_load :: s_store :: Nil = Enum(3)
   val pendingstate = RegInit(s_idle)
   val selectLq = (loadQueue.io.uncache.req.valid && !storeQueue.io.uncache.req.valid) || (
-    loadQueue.io.uncache.req.valid && storeQueue.io.uncache.req.valid && 
+    loadQueue.io.uncache.req.valid && storeQueue.io.uncache.req.valid &&
     loadQueue.io.uncache.req.bits.robIdx < storeQueue.io.uncache.req.bits.robIdx
   )
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 01a9d39b3b2..c0945bec83f 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -200,6 +200,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     val sqDeq = Output(UInt(log2Ceil(EnsbufferWidth + 1).W))
     val force_write = Output(Bool())
     val maControl   = Flipped(new StoreMaBufToSqControlIO)
+    val wfi = Flipped(new WfiReqBundle)
     val generateFromSBuffer = Input(new GenerateInfoFromSBuffer)
   })
 
@@ -258,7 +259,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
 
   // state & misc
   val allocated = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // sq entry has been allocated
-  val completed = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) 
+  val completed = RegInit(VecInit(List.fill(StoreQueueSize)(false.B)))
   val addrvalid = RegInit(VecInit(List.fill(StoreQueueSize)(false.B)))
   val datavalid = RegInit(VecInit(List.fill(StoreQueueSize)(false.B)))
   val allvalid  = VecInit((0 until StoreQueueSize).map(i => addrvalid(i) && datavalid(i)))
@@ -278,6 +279,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   // val vec_robCommit = Reg(Vec(StoreQueueSize, Bool())) // vector store committed by rob
   // val vec_secondInv = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // Vector unit-stride, second entry is invalid
   val vecExceptionFlag = RegInit(0.U.asTypeOf(Valid(new DynInst)))
+  val noPending = RegInit(true.B)
 
   // ptr
   val enqPtrExt = RegInit(VecInit((0 until io.enq.req.length).map(_.U.asTypeOf(new SqPtr))))
@@ -341,7 +343,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   // deqPtrExtNext traces which inst is about to leave store queue
   val deqPtrExtNext = Wire(Vec(EnsbufferWidth, new SqPtr))
   val sqDeqCnt = WireInit(0.U(log2Ceil(EnsbufferWidth + 1).W))
-  val readyDeqVec = WireInit(VecInit((0 until EnsbufferWidth).map(i => 
+  val readyDeqVec = WireInit(VecInit((0 until EnsbufferWidth).map(i =>
     allocated(deqPtrExt(i).value) && completed(deqPtrExt(i).value)
   )))
   for (i <- 0 until EnsbufferWidth) {
@@ -840,11 +842,13 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     }
     is(s_req) {
       when (mmioDoReq) {
+        noPending := false.B
         mmioState := s_resp
       }
     }
     is(s_resp) {
       when(io.uncache.resp.fire && !io.uncache.resp.bits.nc) {
+        noPending := true.B
         mmioState := s_wb
 
         when (io.uncache.resp.bits.nderr || io.cmoOpResp.bits.nderr) {
@@ -869,7 +873,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     }
   }
 
-  mmioReq.valid := mmioState === s_req && !LSUOpType.isCbo(uop(deqPtr).fuOpType)
+  mmioReq.valid := mmioState === s_req && !LSUOpType.isCbo(uop(deqPtr).fuOpType) && !io.wfi.wfiReq
   mmioReq.bits := DontCare
   mmioReq.bits.cmd  := MemoryOpConstants.M_XWR
   mmioReq.bits.addr := paddrModule.io.rdata(0) // data(deqPtr) -> rdata(0)
@@ -885,7 +889,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     * NC Store
     * (1) req: when it has been commited, it can be sent to lower level.
     * (2) resp: because SQ data forward is required, it can only be deq when ncResp is received
-    * 
+    *
     * NOTE: nc_req_ack is used to make sure that the request is written by the ubuffer and
     * the ubuffer can forward the required data
     */
@@ -929,7 +933,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   ncSlaveAck := io.uncache.idResp.valid && io.uncache.idResp.bits.nc
   ncSlaveAckMid := io.uncache.idResp.bits.mid
 
-  ncReq.valid := ncState === nc_req
+  ncReq.valid := ncState === nc_req && !io.wfi.wfiReq
   ncReq.bits := DontCare
   ncReq.bits.cmd  := MemoryOpConstants.M_XWR
   ncReq.bits.addr := paddrModule.io.rdata(0)
@@ -983,22 +987,26 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     io.uncache.req.valid := false.B
 
     when (io.cmoOpReq.fire) {
+      noPending := false.B
       mmioState := s_resp
     }
 
     when (mmioState === s_resp) {
       when (io.cmoOpResp.fire) {
+        noPending := true.B
         mmioState := s_wb
       }
     }
   }
 
-  io.cmoOpReq.valid := deqCanDoCbo && cboFlushedSb && (mmioState === s_req)
+  io.cmoOpReq.valid := deqCanDoCbo && cboFlushedSb && (mmioState === s_req) && !io.wfi.wfiReq
   io.cmoOpReq.bits.opcode  := cmoOpCode
   io.cmoOpReq.bits.address := cboMmioAddr
 
   io.cmoOpResp.ready := deqCanDoCbo && (mmioState === s_resp)
 
+  io.wfi.wfiSafe := GatedValidRegNext(noPending && io.wfi.wfiReq)
+
   io.flushSbuffer.valid := deqCanDoCbo && !cboFlushedSb && (mmioState === s_req) && !io.flushSbuffer.empty || cboZeroFlushSb
 
   when(deqCanDoCbo && !cboFlushedSb && (mmioState === s_req) && io.flushSbuffer.empty) {
@@ -1308,7 +1316,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     // ---
     // Only sqNeedDeq can move the ptr.
     // ---
-    // however, `completed` is register, when it turn true, the data has already been written to sbuffer    
+    // however, `completed` is register, when it turn true, the data has already been written to sbuffer
     val ptr = dataBuffer.io.deq(i).bits.sqPtr.value
     when (io.sbuffer(i).fire && io.sbuffer(i).bits.sqNeedDeq) {
```
