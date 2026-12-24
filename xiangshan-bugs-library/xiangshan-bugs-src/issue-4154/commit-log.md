# Commit Log
- Issue: #4154
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/4154
- Issue state: closed
- Tested RTL commit: -
- Related PR: #4154
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/4154
- Changed files: 8
- Additions: 221
- Deletions: 101

## Files
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/MemBlock.scala`
- `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala`
- `src/main/scala/xiangshan/cache/dcache/Uncache.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala`
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index 4b11cee1c17..c48398b9d20 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -816,6 +816,7 @@ trait HasXSParameter {
   def VSegmentBufferSize = coreParams.VSegmentBufferSize
   def VFOFBufferSize = coreParams.VFOFBufferSize
   def UncacheBufferSize = coreParams.UncacheBufferSize
+  def UncacheBufferIndexWidth = log2Up(UncacheBufferSize)
   def EnableLoadToLoadForward = coreParams.EnableLoadToLoadForward
   def EnableFastForward = coreParams.EnableFastForward
   def EnableLdVioCheckAfterReset = coreParams.EnableLdVioCheckAfterReset
diff --git a/src/main/scala/xiangshan/backend/MemBlock.scala b/src/main/scala/xiangshan/backend/MemBlock.scala
index 795eec60ced..01eb3fe9014 100644
--- a/src/main/scala/xiangshan/backend/MemBlock.scala
+++ b/src/main/scala/xiangshan/backend/MemBlock.scala
@@ -1366,6 +1366,7 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   val s_idle :: s_scalar_uncache :: s_vector_uncache :: Nil = Enum(3)
   val uncacheState = RegInit(s_idle)
   val uncacheReq = Wire(Decoupled(new UncacheWordReq))
+  val uncacheIdResp = uncache.io.lsq.idResp
   val uncacheResp = Wire(Decoupled(new UncacheWordResp))
 
   uncacheReq.bits := DontCare
@@ -1375,6 +1376,8 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   uncacheResp.valid := false.B
   uncacheResp.ready := false.B
   lsq.io.uncache.req.ready := false.B
+  lsq.io.uncache.idResp.valid := false.B
+  lsq.io.uncache.idResp.bits := DontCare
   lsq.io.uncache.resp.valid := false.B
   lsq.io.uncache.resp.bits := DontCare
 
@@ -1411,10 +1414,12 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     uncacheReq <> lsq.io.uncache.req
   }
   when (io.ooo_to_mem.csrCtrl.uncache_write_outstanding_enable) {
-    uncacheResp <> lsq.io.uncache.resp
+    lsq.io.uncache.resp <> uncacheResp
+    lsq.io.uncache.idResp <> uncacheIdResp
   }.otherwise {
     when (uncacheState === s_scalar_uncache) {
-      uncacheResp <> lsq.io.uncache.resp
+      lsq.io.uncache.resp <> uncacheResp
+      lsq.io.uncache.idResp <> uncacheIdResp
     }
   }
   // delay dcache refill for 1 cycle for better timing
diff --git a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
index c584dfe2a9f..48904748e30 100644
--- a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
+++ b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
@@ -539,11 +539,18 @@ class UncacheWordReq(implicit p: Parameters) extends DCacheBundle
   }
 }
 
+class UncacheIdResp(implicit p: Parameters) extends DCacheBundle {
+  val mid = UInt(uncacheIdxBits.W)
+  val sid = UInt(UncacheBufferIndexWidth.W)
+  val is2lq = Bool()
+  val nc = Bool()
+}
+
 class UncacheWordResp(implicit p: Parameters) extends DCacheBundle
 {
   val data      = UInt(XLEN.W)
   val data_delayed = UInt(XLEN.W)
-  val id        = UInt(uncacheIdxBits.W) // resp identified signals
+  val id        = UInt(UncacheBufferIndexWidth.W) // resp identified signals
   val nc        = Bool() // resp identified signals
   val is2lq     = Bool() // resp identified signals
   val miss      = Bool()
@@ -564,6 +571,7 @@ class UncacheWordResp(implicit p: Parameters) extends DCacheBundle
 class UncacheWordIO(implicit p: Parameters) extends DCacheBundle
 {
   val req  = DecoupledIO(new UncacheWordReq)
+  val idResp = Flipped(ValidIO(new UncacheIdResp))
   val resp = Flipped(DecoupledIO(new UncacheWordResp))
 }
 
diff --git a/src/main/scala/xiangshan/cache/dcache/Uncache.scala b/src/main/scala/xiangshan/cache/dcache/Uncache.scala
index f401f259e50..1e881a30cc8 100644
--- a/src/main/scala/xiangshan/cache/dcache/Uncache.scala
+++ b/src/main/scala/xiangshan/cache/dcache/Uncache.scala
@@ -29,18 +29,37 @@ import freechips.rocketchip.diplomacy.{IdRange, LazyModule, LazyModuleImp, Trans
 import freechips.rocketchip.tilelink.{TLArbiter, TLBundleA, TLBundleD, TLClientNode, TLEdgeOut, TLMasterParameters, TLMasterPortParameters}
 import coupledL2.{MemBackTypeMMField, MemPageTypeNCField}
 
+trait HasUncacheBufferParameters extends HasXSParameter with HasDCacheParameters {
+
+  def doMerge(oldData: UInt, oldMask: UInt, newData:UInt, newMask: UInt):(UInt, UInt) = {
+    val resData = VecInit((0 until DataBytes).map(j =>
+      Mux(newMask(j), newData(8*(j+1)-1, 8*j), oldData(8*(j+1)-1, 8*j))
+    )).asUInt
+    val resMask = newMask | oldMask
+    (resData, resMask)
+  }
+
+  def INDEX_WIDTH = log2Up(UncacheBufferSize)
+  def BLOCK_OFFSET = log2Up(XLEN / 8)
+  def getBlockAddr(x: UInt) = x >> BLOCK_OFFSET
+}
+
+abstract class UncacheBundle(implicit p: Parameters) extends XSBundle with HasUncacheBufferParameters
+
+abstract class UncacheModule(implicit p: Parameters) extends XSModule with HasUncacheBufferParameters
+
+
 class UncacheFlushBundle extends Bundle {
   val valid = Output(Bool())
   val empty = Input(Bool())
 }
 
-class UncacheEntry(implicit p: Parameters) extends DCacheBundle {
+class UncacheEntry(implicit p: Parameters) extends UncacheBundle {
   val cmd = UInt(M_SZ.W)
   val addr = UInt(PAddrBits.W)
   val vaddr = UInt(VAddrBits.W)
   val data = UInt(XLEN.W)
   val mask = UInt(DataBytes.W)
-  val id = UInt(uncacheIdxBits.W)
   val nc = Bool()
   val atomic = Bool()
   val memBackTypeMM = Bool()
@@ -57,7 +76,6 @@ class UncacheEntry(implicit p: Parameters) extends DCacheBundle {
     vaddr := x.vaddr
     data := x.data
     mask := x.mask
-    id := x.id
     nc := x.nc
     memBackTypeMM := x.memBackTypeMM
     atomic := x.atomic
@@ -66,6 +84,18 @@ class UncacheEntry(implicit p: Parameters) extends DCacheBundle {
     // fwd_mask := 0.U
   }
 
+  def update(x: UncacheWordReq): Unit = {
+    val (resData, resMask) = doMerge(data, mask, x.data, x.mask)
+    // mask -> get the first position as 1 -> for address align
+    val (resOffset, resFlag) = PriorityEncoderWithFlag(resMask)
+    data := resData
+    mask := resMask
+    when(resFlag){
+      addr := (getBlockAddr(addr) << BLOCK_OFFSET) | resOffset
+      vaddr := (getBlockAddr(vaddr) << BLOCK_OFFSET) | resOffset
+    }
+  }
+
   def update(x: TLBundleD): Unit = {
     when(cmd === MemoryOpConstants.M_XRD) {
       data := x.data
@@ -78,7 +108,7 @@ class UncacheEntry(implicit p: Parameters) extends DCacheBundle {
   //   fwd_mask := forwardMask
   // }
 
-  def toUncacheWordResp(): UncacheWordResp = {
+  def toUncacheWordResp(eid: UInt): UncacheWordResp = {
     // val resp_fwd_data = VecInit((0 until DataBytes).map(j =>
     //   Mux(fwd_mask(j), fwd_data(8*(j+1)-1, 8*j), data(8*(j+1)-1, 8*j))
     // )).asUInt
@@ -86,7 +116,7 @@ class UncacheEntry(implicit p: Parameters) extends DCacheBundle {
     val r = Wire(new UncacheWordResp)
     r := DontCare
     r.data := resp_fwd_data
-    r.id := id
+    r.id := eid
     r.nderr := resp_nderr
     r.nc := nc
     r.is2lq := cmd === MemoryOpConstants.M_XRD
@@ -113,10 +143,10 @@ class UncacheEntryState(implicit p: Parameters) extends DCacheBundle {
   }
 
   def isValid(): Bool = valid
-  def isInflight(): Bool = inflight
-  def isWaitReturn(): Bool = waitReturn
-  def isWaitSame(): Bool = waitSame
-  def can2Uncache(): Bool = valid && !inflight && !waitSame && !waitReturn
+  def isInflight(): Bool = valid && inflight
+  def isWaitReturn(): Bool = valid && waitReturn
+  def isWaitSame(): Bool = valid && waitSame
+  def can2Bus(): Bool = valid && !inflight && !waitSame && !waitReturn
   def can2Lsq(): Bool = valid && waitReturn
   
   def setValid(x: Bool): Unit = { valid := x}
@@ -168,9 +198,9 @@ class Uncache()(implicit p: Parameters) extends LazyModule with HasXSParameter {
 class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
   with HasTLDump
   with HasXSParameter
+  with HasUncacheBufferParameters
   with HasPerfEvents
 {
-  private val INDEX_WIDTH = log2Up(UncacheBufferSize)
   println(s"Uncahe Buffer Size: $UncacheBufferSize entries")
   val io = IO(new UncacheIO)
 
@@ -201,16 +231,8 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
   val entries = Reg(Vec(UncacheBufferSize, new UncacheEntry))
   val states = RegInit(VecInit(Seq.fill(UncacheBufferSize)(0.U.asTypeOf(new UncacheEntryState))))
   val fence = RegInit(Bool(), false.B)
-  val s_idle :: s_refill_req :: s_refill_resp :: s_send_resp :: Nil = Enum(4)
+  val s_idle :: s_inflight :: s_wait_return :: Nil = Enum(3)
   val uState = RegInit(s_idle)
-  
-  def sizeMap[T <: Data](f: Int => T) = VecInit((0 until UncacheBufferSize).map(f))
-  def isStore(e: UncacheEntry): Bool = e.cmd === MemoryOpConstants.M_XWR
-  def isStore(x: UInt): Bool = x === MemoryOpConstants.M_XWR
-  def addrMatch(x: UncacheEntry, y: UncacheWordReq): Bool = x.addr(PAddrBits - 1, 3) === y.addr(PAddrBits - 1, 3)
-  def addrMatch(x: UncacheWordReq, y: UncacheEntry): Bool = x.addr(PAddrBits - 1, 3) === y.addr(PAddrBits - 1, 3)
-  def addrMatch(x: UncacheEntry, y: UncacheEntry): Bool = x.addr(PAddrBits - 1, 3) === y.addr(PAddrBits - 1, 3)
-  def addrMatch(x: UInt, y: UInt): Bool = x(PAddrBits - 1, 3) === y(PAddrBits - 1, 3)
 
   // drain buffer
   val empty = Wire(Bool())
@@ -222,27 +244,60 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
   val q0_canSent = Wire(Bool())
 
 
+  /******************************************************************
+   * Functions
+   ******************************************************************/
+  def sizeMap[T <: Data](f: Int => T) = VecInit((0 until UncacheBufferSize).map(f))
+  def sizeForeach[T <: Data](f: Int => Unit) = (0 until UncacheBufferSize).map(f)
+  def isStore(e: UncacheEntry): Bool = e.cmd === MemoryOpConstants.M_XWR
+  def isStore(x: UInt): Bool = x === MemoryOpConstants.M_XWR
+  def addrMatch(x: UncacheEntry, y: UncacheWordReq) : Bool = getBlockAddr(x.addr) === getBlockAddr(y.addr)
+  def addrMatch(x: UncacheWordReq, y: UncacheEntry) : Bool = getBlockAddr(x.addr) === getBlockAddr(y.addr)
+  def addrMatch(x: UncacheEntry, y: UncacheEntry) : Bool = getBlockAddr(x.addr) === getBlockAddr(y.addr)
+  def addrMatch(x: UInt, y: UInt) : Bool = getBlockAddr(x) === getBlockAddr(y)
+
+  def continueAndAlign(mask: UInt): Bool = {
+    val res =
+      PopCount(mask) === 1.U ||
+      mask === 0b00000011.U ||
+      mask === 0b00001100.U ||
+      mask === 0b00110000.U ||
+      mask === 0b11000000.U ||
+      mask === 0b00001111.U ||
+      mask === 0b11110000.U ||
+      mask === 0b11111111.U
+    res
+  }
+
+  def canMergePrimary(x: UncacheWordReq, e: UncacheEntry): Bool = {
+    // vaddr same, properties same
+    getBlockAddr(x.vaddr) === getBlockAddr(e.vaddr) && 
+      x.cmd === e.cmd && x.nc && e.nc &&
+      x.memBackTypeMM === e.memBackTypeMM && !x.atomic && !e.atomic &&
+      continueAndAlign(x.mask | e.mask)
+  }
+
+  def canMergeSecondary(eid: UInt): Bool = {
+    // old entry is not inflight and senting
+    !states(eid).isInflight() && !(q0_canSent && q0_canSentIdx === eid)
+  }
+
   /******************************************************************
    * uState for non-outstanding
    ******************************************************************/
 
   switch(uState){
     is(s_idle){
-      when(req.fire){
-        uState := s_refill_req
-      }
-    }
-    is(s_refill_req){
       when(mem_acquire.fire){
-        uState := s_refill_resp
+        uState := s_inflight
       }
     }
-    is(s_refill_resp){
+    is(s_inflight){
       when(mem_grant.fire){
-        uState := s_send_resp
+        uState := s_wait_return
       }
     }
-    is(s_send_resp){
+    is(s_wait_return){
       when(resp.fire){
         uState := s_idle
       }
@@ -257,51 +312,55 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
    *    e1 alloc
    *
    *  Version 1 (better performance)
-   *    solved in one cycle for achieving the original performance.
+   *    e0: solved in one cycle for achieving the original performance.
+   *    e1: return idResp to set sid for handshake
    ******************************************************************/
 
-  /**
-    TODO lyq: how to merge
-    1. same addr
-    2. same cmd
-    3. valid
-    FIXME lyq: not merge now due to the following issues
-    1. load cann't be merged
-    2. how to merge store and response precisely
-  */
-
+  /* e0: merge/alloc */
   val e0_fire = req.fire
   val e0_req_valid = req.valid
   val e0_req = req.bits
-  /**
-    TODO lyq: block or wait or forward?
-    NOW: strict block by same address; otherwise: exhaustive consideration is needed.
-      - ld->ld wait
-      - ld->st forward
-      - st->ld forward
-      - st->st block
-  */
-  val e0_existSame = sizeMap(j => e0_req_valid && states(j).isValid() && addrMatch(e0_req, entries(j))).asUInt.orR
+
+  val e0_rejectVec = Wire(Vec(UncacheBufferSize, Bool()))
+  val e0_mergeVec = Wire(Vec(UncacheBufferSize, Bool()))
+  val e0_allocWaitSameVec = Wire(Vec(UncacheBufferSize, Bool()))
+  sizeForeach(i => {
+    val valid = e0_req_valid && states(i).isValid()
+    val isAddrMatch = addrMatch(e0_req, entries(i))
+    val canMerge1 = canMergePrimary(e0_req, entries(i))
+    val canMerge2 = canMergeSecondary(i.U)
+    e0_rejectVec(i) := valid && isAddrMatch && !canMerge1
+    e0_mergeVec(i) := valid && isAddrMatch && canMerge1 && canMerge2
+    e0_allocWaitSameVec(i) := valid && isAddrMatch && canMerge1 && !canMerge2
+  })
+  assert(PopCount(e0_mergeVec) <= 1.U, "Uncache buffer should not merge multiple entries")
+
   val e0_invalidVec = sizeMap(i => !states(i).isValid())
+  val e0_reject = do_uarch_drain || !e0_invalidVec.asUInt.orR || e0_rejectVec.reduce(_ || _)
+  val (e0_mergeIdx, e0_canMerge) = PriorityEncoderWithFlag(e0_mergeVec)
   val (e0_allocIdx, e0_canAlloc) = PriorityEncoderWithFlag(e0_invalidVec)
-  val e0_alloc = e0_canAlloc && !e0_existSame && e0_fire
-  req_ready := e0_invalidVec.asUInt.orR && !e0_existSame && !do_uarch_drain
+  val e0_allocWaitSame = e0_allocWaitSameVec.reduce(_ || _)
+  val e0_sid = Mux(e0_canMerge, e0_mergeIdx, e0_allocIdx)
 
-  when (e0_alloc) {
+  // e0_fire is used to guarantee that it will not be rejected
+  when(e0_canMerge && e0_fire){
+    entries(e0_mergeIdx).update(e0_req)
+  }.elsewhen(e0_canAlloc && e0_fire){
     entries(e0_allocIdx).set(e0_req)
     states(e0_allocIdx).setValid(true.B)
-
-    // judge whether wait same block: e0 & q0
-    val waitSameVec = sizeMap(j =>
-      e0_req_valid && states(j).isValid() && states(j).isInflight() && addrMatch(e0_req, entries(j))
-    )
-    val waitQ0 = q0_canSent && addrMatch(e0_req, q0_entry)
-    when (waitSameVec.reduce(_ || _) || waitQ0) {
+    when(e0_allocWaitSame){
       states(e0_allocIdx).setWaitSame(true.B)
     }
-
   }
 
+  req_ready := !e0_reject
+
+  /* e1: return accept */
+  io.lsq.idResp.valid := RegNext(e0_fire)
+  io.lsq.idResp.bits.mid := RegEnable(e0_req.id, e0_fire)
+  io.lsq.idResp.bits.sid := RegEnable(e0_sid, e0_fire)
+  io.lsq.idResp.bits.is2lq := RegEnable(!isStore(e0_req.cmd), e0_fire)
+  io.lsq.idResp.bits.nc := RegEnable(e0_req.nc, e0_fire)
 
   /******************************************************************
    * Uncache Req
@@ -316,8 +375,8 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
    ******************************************************************/
 
   val q0_canSentVec = sizeMap(i =>
-    (io.enableOutstanding || uState === s_refill_req) &&
-    states(i).can2Uncache()
+    (io.enableOutstanding || uState === s_idle) &&
+    states(i).can2Bus()
   )
   val q0_res = PriorityEncoderWithFlag(q0_canSentVec)
   q0_canSentIdx := q0_res._1
@@ -394,7 +453,7 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
   val r0_canSentVec = sizeMap(i => states(i).can2Lsq())
   val (r0_canSentIdx, r0_canSent) = PriorityEncoderWithFlag(r0_canSentVec)
   resp.valid := r0_canSent
-  resp.bits := entries(r0_canSentIdx).toUncacheWordResp()
+  resp.bits := entries(r0_canSentIdx).toUncacheWordResp(r0_canSentIdx)
   when(resp.fire){
     states(r0_canSentIdx).updateReturn()
   }
@@ -410,22 +469,17 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
 
 
   /******************************************************************
-   * Load Data Forward
-   *
-   * 0. ld in ldu pipeline
-   *    f0: vaddr match, mask & data select, fast resp
-   *    f1: paddr match, resp
-   *
-   * 1. ld in buffer (in "Enter Buffer")
-   *    ld(en) -> st(in): ld entry.update, state.updateUncacheResp
-   *    st(en) -> ld(in): ld entry.update, state.updateUncacheResp
-   *    NOW: strict block by same address; there is no such forward.
-   *
+   * Load Data Forward to loadunit
+   *  f0: vaddr match, fast resp
+   *  f1: mask & data select, merge; paddr match; resp
+   *      NOTE: forward.paddr from dtlb, which is far from uncache f0
    ******************************************************************/
 
   val f0_validMask = sizeMap(i => isStore(entries(i)) && states(i).isValid())
   val f0_fwdMaskCandidates = VecInit(entries.map(e => e.mask))
   val f0_fwdDataCandidates = VecInit(entries.map(e => e.data))
+  val f1_fwdMaskCandidates = sizeMap(i => RegEnable(entries(i).mask, f0_validMask(i)))
+  val f1_fwdDataCandidates = sizeMap(i => RegEnable(entries(i).data, f0_validMask(i)))
   val f1_tagMismatchVec = Wire(Vec(LoadPipelineWidth, Bool()))
   f1_needDrain := f1_tagMismatchVec.asUInt.orR && !empty
 
@@ -433,24 +487,36 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
     val f0_fwdValid = forward.valid
     val f1_fwdValid = RegNext(f0_fwdValid)
 
-    // f0 vaddr match
+    /* f0 */
+    // vaddr match
     val f0_vtagMatches = sizeMap(w => addrMatch(entries(w).vaddr, forward.vaddr))
-    val f0_validTagMatches = sizeMap(w => f0_vtagMatches(w) && f0_validMask(w) && f0_fwdValid)
-    // f0 select
-    val f0_fwdMask = shiftMaskToHigh(
+    val f0_flyTagMatches = sizeMap(w => f0_vtagMatches(w) && f0_validMask(w) && f0_fwdValid && states(i).inflight)
+    val f0_idleTagMatches = sizeMap(w => f0_vtagMatches(w) && f0_validMask(w) && f0_fwdValid && !states(i).inflight)
+    // ONLY for fast use to get better timing
+    val f0_flyMaskFast = shiftMaskToHigh(
       forward.vaddr,
-      Mux1H(f0_validTagMatches, f0_fwdMaskCandidates)
+      Mux1H(f0_flyTagMatches, f0_fwdMaskCandidates)
     ).asTypeOf(Vec(VDataBytes, Bool()))
-    val f0_fwdData = shiftDataToHigh(
+    val f0_idleMaskFast = shiftMaskToHigh(
       forward.vaddr,
-      Mux1H(f0_validTagMatches, f0_fwdDataCandidates)
-    ).asTypeOf(Vec(VDataBytes, UInt(8.W)))
-
-    // f1 paddr match
-    val f1_fwdMask = RegEnable(f0_fwdMask, f0_fwdValid)
-    val f1_fwdData = RegEnable(f0_fwdData, f0_fwdValid)
-    // forward.paddr from dtlb, which is far from uncache
-    val f1_ptagMatches = sizeMap(w => addrMatch(RegEnable(entries(w).addr, f0_fwdValid), RegEnable(forward.paddr, f0_fwdValid)))
+      Mux1H(f0_idleTagMatches, f0_fwdMaskCandidates)
+    ).asTypeOf(Vec(VDataBytes, Bool()))
+
+    /* f1 */
+    val f1_flyTagMatches = RegEnable(f0_flyTagMatches, f0_fwdValid)
+    val f1_idleTagMatches = RegEnable(f0_idleTagMatches, f0_fwdValid)
+    val f1_fwdPAddr = RegEnable(forward.paddr, f0_fwdValid)
+    // select
+    val f1_flyMask = Mux1H(f1_flyTagMatches, f1_fwdMaskCandidates)
+    val f1_flyData = Mux1H(f1_flyTagMatches, f1_fwdDataCandidates)
+    val f1_idleMask = Mux1H(f1_idleTagMatches, f1_fwdMaskCandidates)
+    val f1_idleData = Mux1H(f1_idleTagMatches, f1_fwdDataCandidates)
+    // merge old(inflight) and new(idle)
+    val (f1_fwdDataTmp, f1_fwdMaskTmp) = doMerge(f1_flyData, f1_flyMask, f1_idleData, f1_idleMask)
+    val f1_fwdMask = shiftMaskToHigh(f1_fwdPAddr, f1_fwdMaskTmp).asTypeOf(Vec(VDataBytes, Bool()))
+    val f1_fwdData = shiftDataToHigh(f1_fwdPAddr, f1_fwdDataTmp).asTypeOf(Vec(VDataBytes, UInt(8.W)))
+    // paddr match and mismatch judge 
+    val f1_ptagMatches = sizeMap(w => addrMatch(RegEnable(entries(w).addr, f0_fwdValid), f1_fwdPAddr))
     f1_tagMismatchVec(i) := sizeMap(w =>
       RegEnable(f0_vtagMatches(w), f0_fwdValid) =/= f1_ptagMatches(w) && RegEnable(f0_validMask(w), f0_fwdValid) && f1_fwdValid
     ).asUInt.orR
@@ -462,12 +528,12 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
         RegEnable(forward.paddr, f0_fwdValid)
       )
     }
-    // f1 output
+    // response
     forward.addrInvalid := false.B // addr in ubuffer is always ready
     forward.dataInvalid := false.B // data in ubuffer is always ready
     forward.matchInvalid := f1_tagMismatchVec(i) // paddr / vaddr cam result does not match
     for (j <- 0 until VDataBytes) {
-      forward.forwardMaskFast(j) := f0_fwdMask(j)
+      forward.forwardMaskFast(j) := f0_flyMaskFast(j) || f0_idleMaskFast(j)
 
       forward.forwardData(j) := f1_fwdData(j)
       forward.forwardMask(j) := false.B
@@ -497,12 +563,20 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
   mem_grant.bits.dump(mem_grant.fire)
 
   /* Performance Counters */
+  XSPerfAccumulate("e0_reject", e0_reject && e0_req_valid)
+  XSPerfAccumulate("e0_total_enter", e0_fire)
+  XSPerfAccumulate("e0_merge", e0_fire && e0_canMerge)
+  XSPerfAccumulate("e0_alloc_simple", e0_fire && e0_canAlloc && !e0_allocWaitSame)
+  XSPerfAccumulate("e0_alloc_wait_same", e0_fire && e0_canAlloc && e0_allocWaitSame)
+  XSPerfAccumulate("q0_acquire", q0_canSent)
+  XSPerfAccumulate("q0_acquire_store", q0_canSent && q0_isStore)
+  XSPerfAccumulate("q0_acquire_load", q0_canSent && !q0_isStore)
   XSPerfAccumulate("uncache_memBackTypeMM", io.lsq.req.fire && io.lsq.req.bits.memBackTypeMM)
   XSPerfAccumulate("uncache_mmio_store", io.lsq.req.fire && isStore(io.lsq.req.bits.cmd) && !io.lsq.req.bits.nc)
   XSPerfAccumulate("uncache_mmio_load", io.lsq.req.fire && !isStore(io.lsq.req.bits.cmd) && !io.lsq.req.bits.nc)
   XSPerfAccumulate("uncache_nc_store", io.lsq.req.fire && isStore(io.lsq.req.bits.cmd) && io.lsq.req.bits.nc)
   XSPerfAccumulate("uncache_nc_load", io.lsq.req.fire && !isStore(io.lsq.req.bits.cmd) && io.lsq.req.bits.nc)
-  XSPerfAccumulate("uncache_outstanding", uState =/= s_refill_req && mem_acquire.fire)
+  XSPerfAccumulate("uncache_outstanding", uState =/= s_idle && mem_acquire.fire)
   XSPerfAccumulate("forward_count", PopCount(io.forward.map(_.forwardMask.asUInt.orR)))
   XSPerfAccumulate("forward_vaddr_match_failed", PopCount(f1_tagMismatchVec))
 
@@ -511,7 +585,7 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
     ("uncache_mmio_load", io.lsq.req.fire && !isStore(io.lsq.req.bits.cmd) && !io.lsq.req.bits.nc),
     ("uncache_nc_store", io.lsq.req.fire && isStore(io.lsq.req.bits.cmd) && io.lsq.req.bits.nc),
     ("uncache_nc_load", io.lsq.req.fire && !isStore(io.lsq.req.bits.cmd) && io.lsq.req.bits.nc),
-    ("uncache_outstanding", uState =/= s_refill_req && mem_acquire.fire),
+    ("uncache_outstanding", uState =/= s_idle && mem_acquire.fire),
     ("forward_count", PopCount(io.forward.map(_.forwardMask.asUInt.orR))),
     ("forward_vaddr_match_failed", PopCount(f1_tagMismatchVec))
   )
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
index cf84ba152d3..d547a183f79 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
@@ -271,7 +271,9 @@ class LsqWrapper(implicit p: Parameters) extends XSModule with HasDCacheParamete
   loadQueue.io.uncache.req.ready := false.B
   storeQueue.io.uncache.req.ready := false.B
   loadQueue.io.uncache.resp.valid := false.B
+  loadQueue.io.uncache.idResp.valid := false.B
   storeQueue.io.uncache.resp.valid := false.B
+  storeQueue.io.uncache.idResp.valid := false.B
   when(pendingstate === s_idle){
     when(loadQueue.io.uncache.req.valid){
       io.uncache.req <> loadQueue.io.uncache.req
@@ -287,11 +289,17 @@ class LsqWrapper(implicit p: Parameters) extends XSModule with HasDCacheParamete
   } .otherwise {
     io.uncache.resp <> storeQueue.io.uncache.resp
   }
+  when(io.uncache.idResp.bits.is2lq) {
+    loadQueue.io.uncache.idResp <> io.uncache.idResp
+  }.otherwise {
+    storeQueue.io.uncache.idResp <> io.uncache.idResp
+  }
 
   loadQueue.io.debugTopDown <> io.debugTopDown
   loadQueue.io.noUopsIssed := io.noUopsIssued
 
   assert(!(loadQueue.io.uncache.resp.valid && storeQueue.io.uncache.resp.valid))
+  assert(!(loadQueue.io.uncache.idResp.valid && storeQueue.io.uncache.idResp.valid))
   when (!io.uncacheOutstanding) {
     assert(!((loadQueue.io.uncache.resp.valid || storeQueue.io.uncache.resp.valid) && pendingstate === s_idle))
   }
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
index f33f748a8cc..289202d46b2 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
@@ -43,6 +43,8 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
     val rob = Flipped(new RobLsqIO)
     // mmio select
     val mmioSelect = Output(Bool())
+    // slaveId
+    val slaveId = ValidIO(UInt(UncacheBufferIndexWidth.W))
 
     /* transaction */
     // from ldu
@@ -59,8 +61,9 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   })
 
   val req_valid = RegInit(false.B)
-  val isNC = RegInit(false.B)
   val req = Reg(new LqWriteBundle)
+  val slaveAccept = RegInit(false.B)
+  val slaveId = Reg(UInt(UncacheBufferIndexWidth.W))
 
   val s_idle :: s_req :: s_resp :: s_wait :: Nil = Enum(4)
   val uncacheState = RegInit(s_idle)
@@ -68,6 +71,7 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   val nderr = RegInit(false.B)
   
   val writeback = Mux(req.nc, io.ncOut.fire, io.mmioOut.fire)
+  val slaveAck = req_valid && io.uncache.idResp.valid && io.uncache.idResp.bits.mid === entryIndex.U
 
   /**
     * Flush
@@ -87,12 +91,18 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   /* enter req */
   when (flush) {
     req_valid := false.B
+    slaveAccept := false.B
   } .elsewhen (io.req.valid) {
     req_valid := true.B
+    slaveAccept := false.B
     req := io.req.bits
     nderr := false.B
+  } .elsewhen(slaveAck) {
+    slaveAccept := true.B
+    slaveId := io.uncache.idResp.bits.sid
   } .elsewhen (writeback) {
     req_valid := false.B
+    slaveAccept := false.B
   }
   XSError(!flush && io.req.valid && req_valid, p"LoadQueueUncache: You can not write an valid entry: $entryIndex")
 
@@ -143,6 +153,8 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   io.rob.mmio := DontCare
   io.rob.uop := DontCare
   io.mmioSelect := (uncacheState =/= s_idle) && req.mmio
+  io.slaveId.valid := slaveAccept
+  io.slaveId.bits := slaveId
 
   /* uncahce req */
   io.uncache.req.valid     := uncacheState === s_req
@@ -298,6 +310,8 @@ class LoadQueueUncache(implicit p: Parameters) extends XSModule
       e.io.req.valid := false.B
       e.io.req.bits := DontCare
       e.io.uncache.req.ready := false.B
+      e.io.uncache.idResp.valid := false.B
+      e.io.uncache.idResp.bits := DontCare
       e.io.uncache.resp.valid := false.B
       e.io.uncache.resp.bits := DontCare
       e.io.ncOut.ready := false.B
@@ -445,8 +459,13 @@ class LoadQueueUncache(implicit p: Parameters) extends XSModule
 
       }
 
+      // uncache idResp
+      when(i.U === io.uncache.idResp.bits.mid) {
+        e.io.uncache.idResp <> io.uncache.idResp
+      }
+
       // uncache resp
-      when (i.U === io.uncache.resp.bits.id) {
+      when (e.io.slaveId.valid && e.io.slaveId.bits === io.uncache.resp.bits.id) {
         e.io.uncache.resp <> io.uncache.resp
       }
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 62cd8f05156..3ea5d6d062a 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -294,15 +294,16 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   val commitCount = WireInit(0.U(log2Ceil(CommitWidth + 1).W))
   val scommit = GatedRegNext(io.rob.scommit)
   val mmioReq = Wire(chiselTypeOf(io.uncache.req))
+  val ncWaitRespPtrReg = RegInit(0.U(uncacheIdxBits.W)) // it's valid only in non-outstanding situation
   val ncReq = Wire(chiselTypeOf(io.uncache.req))
   val ncResp = Wire(chiselTypeOf(io.uncache.resp))
   val ncDoReq = Wire(Bool())
+  val ncSlaveAck = Wire(Bool())
+  val ncSlaveAckMid = Wire(UInt(uncacheIdxBits.W))
   val ncDoResp = Wire(Bool())
   val ncReadNextTrigger = Mux(io.uncacheOutstanding, ncDoReq, ncDoResp)
-  // ncDoReq is double RegNexted, as ubuffer data write takes 3 cycles.
-  // TODO lyq: to eliminate coupling by passing signals through ubuffer
-  val ncDeqTrigger = Mux(io.uncacheOutstanding, RegNext(RegNext(ncDoReq)), ncDoResp)
-  val ncPtr = Mux(io.uncacheOutstanding, RegNext(RegNext(io.uncache.req.bits.id)), io.uncache.resp.bits.id)
+  val ncDeqTrigger = Mux(io.uncacheOutstanding, ncSlaveAck, ncDoResp)
+  val ncPtr = Mux(io.uncacheOutstanding, ncSlaveAckMid, ncWaitRespPtrReg)
 
   // store can be committed by ROB
   io.rob.mmio := DontCare
@@ -874,6 +875,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     is(nc_idle) {
       when(nc(rptr0) && allocated(rptr0) && committed(rptr0) && !mmio(rptr0) && !isVec(rptr0)) {
         ncState := nc_req
+        ncWaitRespPtrReg := rptr0
       }
     }
     is(nc_req) {
@@ -894,6 +896,8 @@ class StoreQueue(implicit p: Parameters) extends XSModule
 
   ncDoReq := io.uncache.req.fire && io.uncache.req.bits.nc
   ncDoResp := ncResp.fire
+  ncSlaveAck := io.uncache.idResp.valid && io.uncache.idResp.bits.nc
+  ncSlaveAckMid := io.uncache.idResp.bits.mid
 
   ncReq.valid := ncState === nc_req
   ncReq.bits := DontCare
diff --git a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
index 8ee32392ee9..4ce2c4549dc 100644
--- a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
@@ -1201,9 +1201,10 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   // * ecc data error is slow to generate, so we will not use it until load stage 3
   // * in load stage 3, an extra signal io.load_error will be used to
   // * if pbmt =/= 0, mmio is up to pbmt; otherwise, it's up to pmp
+  val s2_tlb_hit = RegNext(!io.tlb.resp.bits.miss && io.tlb.resp.valid && s1_valid)
   val s2_mmio = !s2_prf &&
     !s2_exception && !s2_in.tlbMiss &&
-    Mux(Pbmt.isUncache(s2_pbmt), s2_in.mmio, s2_pmp.mmio)
+    Mux(Pbmt.isUncache(s2_pbmt), s2_in.mmio, s2_tlb_hit && s2_pmp.mmio)
   val s2_uncache = !s2_prf && !s2_exception && !s2_in.tlbMiss && s2_actually_uncache
 
   val s2_full_fwd      = Wire(Bool())
```
