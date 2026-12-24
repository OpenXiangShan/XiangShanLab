# Commit Log
- Issue: #4071
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/4071
- Issue state: closed
- Tested RTL commit: -
- Related PR: #4071
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/4071
- Changed files: 9
- Additions: 24
- Deletions: 3

## Files
- `coupledL2`
- `openLLC`
- `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala`
- `src/main/scala/xiangshan/cache/dcache/Uncache.scala`
- `src/main/scala/xiangshan/mem/MemCommon.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala`
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala`

## Diff
```diff
diff --git a/coupledL2 b/coupledL2
index d7c6d45d006..ba3587e26d1 160000
--- a/coupledL2
+++ b/coupledL2
@@ -1 +1 @@
-Subproject commit d7c6d45d006ace6ae878aa2b33e682601832fc7d
+Subproject commit ba3587e26d109940fc80a643f6fa35270d69003d
diff --git a/openLLC b/openLLC
index 84059288270..234c706fdee 160000
--- a/openLLC
+++ b/openLLC
@@ -1 +1 @@
-Subproject commit 84059288270622833c864e9d54dee448048e2fae
+Subproject commit 234c706fdee7ce80af004f377fa37f7b3fdf9565
diff --git a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
index dea9f41bfec..27ef63118dd 100644
--- a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
+++ b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
@@ -529,6 +529,7 @@ class UncacheWordReq(implicit p: Parameters) extends DCacheBundle
   val instrtype = UInt(sourceTypeWidth.W)
   val atomic = Bool()
   val nc = Bool()
+  val memBackTypeMM = Bool()
   val isFirstIssue = Bool()
   val replayCarry = new ReplayCarry(nWays)
 
diff --git a/src/main/scala/xiangshan/cache/dcache/Uncache.scala b/src/main/scala/xiangshan/cache/dcache/Uncache.scala
index cadc3e6a128..f9ede93a536 100644
--- a/src/main/scala/xiangshan/cache/dcache/Uncache.scala
+++ b/src/main/scala/xiangshan/cache/dcache/Uncache.scala
@@ -23,8 +23,11 @@ import utils._
 import utility._
 import xiangshan._
 import xiangshan.mem._
+import coupledL2.MemBackTypeMM
+import coupledL2.MemPageTypeNC
 import freechips.rocketchip.diplomacy.{IdRange, LazyModule, LazyModuleImp, TransferSizes}
 import freechips.rocketchip.tilelink.{TLArbiter, TLBundleA, TLBundleD, TLClientNode, TLEdgeOut, TLMasterParameters, TLMasterPortParameters}
+import coupledL2.{MemBackTypeMMField, MemPageTypeNCField}
 
 class UncacheFlushBundle extends Bundle {
   val valid = Output(Bool())
@@ -40,6 +43,7 @@ class UncacheEntry(implicit p: Parameters) extends DCacheBundle {
   val id = UInt(uncacheIdxBits.W)
   val nc = Bool()
   val atomic = Bool()
+  val memBackTypeMM = Bool()
 
   val resp_nderr = Bool()
 
@@ -55,6 +59,7 @@ class UncacheEntry(implicit p: Parameters) extends DCacheBundle {
     mask := x.mask
     id := x.id
     nc := x.nc
+    memBackTypeMM := x.memBackTypeMM
     atomic := x.atomic
     resp_nderr := false.B
     // fwd_data := 0.U
@@ -151,7 +156,8 @@ class Uncache()(implicit p: Parameters) extends LazyModule with HasXSParameter {
     clients = Seq(TLMasterParameters.v1(
       "uncache",
       sourceId = IdRange(0, idRange)
-    ))
+    )),
+    requestFields = Seq(MemBackTypeMMField(), MemPageTypeNCField())
   )
   val clientNode = TLClientNode(Seq(clientParameters))
 
@@ -345,6 +351,8 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
 
   mem_acquire.valid := q0_canSent
   mem_acquire.bits := Mux(q0_isStore, q0_store, q0_load)
+  mem_acquire.bits.user.lift(MemBackTypeMM).foreach(_ := q0_entry.memBackTypeMM)
+  mem_acquire.bits.user.lift(MemPageTypeNC).foreach(_ := q0_entry.nc)
   when(mem_acquire.fire){
     states(q0_canSentIdx).setInflight(true.B)
 
@@ -489,6 +497,7 @@ class UncacheImp(outer: Uncache)extends LazyModuleImp(outer)
   mem_grant.bits.dump(mem_grant.fire)
 
   /* Performance Counters */
+  XSPerfAccumulate("uncache_memBackTypeMM", io.lsq.req.fire && io.lsq.req.bits.memBackTypeMM)
   XSPerfAccumulate("uncache_mmio_store", io.lsq.req.fire && isStore(io.lsq.req.bits.cmd) && !io.lsq.req.bits.nc)
   XSPerfAccumulate("uncache_mmio_load", io.lsq.req.fire && !isStore(io.lsq.req.bits.cmd) && !io.lsq.req.bits.nc)
   XSPerfAccumulate("uncache_nc_store", io.lsq.req.fire && isStore(io.lsq.req.bits.cmd) && io.lsq.req.bits.nc)
diff --git a/src/main/scala/xiangshan/mem/MemCommon.scala b/src/main/scala/xiangshan/mem/MemCommon.scala
index d366620a624..4f28c9d65a4 100644
--- a/src/main/scala/xiangshan/mem/MemCommon.scala
+++ b/src/main/scala/xiangshan/mem/MemCommon.scala
@@ -119,6 +119,7 @@ class LsPipelineBundle(implicit p: Parameters) extends XSBundle
   val af = Bool()
   val nc = Bool()
   val mmio = Bool()
+  val memBackTypeMM = Bool() // 1: main memory, 0: IO
   val atomic = Bool()
   val hasException = Bool()
 
@@ -213,6 +214,7 @@ class LdPrefetchTrainBundle(implicit p: Parameters) extends LsPipelineBundle {
     if (latch) af := RegEnable(input.af, enable) else af := input.af
     if (latch) nc := RegEnable(input.nc, enable) else nc := input.nc
     if (latch) mmio := RegEnable(input.mmio, enable) else mmio := input.mmio
+    if (latch) memBackTypeMM := RegEnable(input.memBackTypeMM, enable) else memBackTypeMM := input.memBackTypeMM
     if (latch) forwardMask := RegEnable(input.forwardMask, enable) else forwardMask := input.forwardMask
     if (latch) forwardData := RegEnable(input.forwardData, enable) else forwardData := input.forwardData
     if (latch) isPrefetch := RegEnable(input.isPrefetch, enable) else isPrefetch := input.isPrefetch
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
index 3b235727000..532e57b6092 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
@@ -157,6 +157,7 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   io.uncache.req.bits.replayCarry := DontCare
   io.uncache.req.bits.atomic := req.atomic
   io.uncache.req.bits.nc := req.nc
+  io.uncache.req.bits.memBackTypeMM := req.memBackTypeMM
 
   io.uncache.resp.ready := true.B
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 992996466c1..310b9fcfba6 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -262,6 +262,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   val nc = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // nc: inst is a nc inst
   val mmio = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // mmio: inst is an mmio inst
   val atomic = RegInit(VecInit(List.fill(StoreQueueSize)(false.B)))
+  val memBackTypeMM = RegInit(VecInit(List.fill(StoreQueueSize)(false.B)))
   val prefetch = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // need prefetch when committing this store to sbuffer?
   val isVec = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // vector store instruction
   val vecLastFlow = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // last uop the last flow of vector store instruction
@@ -536,6 +537,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
       pending(stWbIndexReg) := io.storeAddrInRe(i).mmio
       mmio(stWbIndexReg) := io.storeAddrInRe(i).mmio
       atomic(stWbIndexReg) := io.storeAddrInRe(i).atomic
+      memBackTypeMM(stWbIndexReg) := io.storeAddrInRe(i).memBackTypeMM
       hasException(stWbIndexReg) := io.storeAddrInRe(i).hasException
       waitStoreS2(stWbIndexReg) := false.B
     }
@@ -853,6 +855,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   mmioReq.bits.data := shiftDataToLow(paddrModule.io.rdata(0), dataModule.io.rdata(0).data)
   mmioReq.bits.mask := shiftMaskToLow(paddrModule.io.rdata(0), dataModule.io.rdata(0).mask)
   mmioReq.bits.atomic := atomic(GatedRegNext(rdataPtrExtNext(0)).value)
+  mmioReq.bits.memBackTypeMM := memBackTypeMM(GatedRegNext(rdataPtrExtNext(0)).value)
   mmioReq.bits.nc := false.B
   mmioReq.bits.id := rdataPtrExt(0).value
 
@@ -898,6 +901,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   ncReq.bits.data := shiftDataToLow(paddrModule.io.rdata(0), dataModule.io.rdata(0).data)
   ncReq.bits.mask := shiftMaskToLow(paddrModule.io.rdata(0), dataModule.io.rdata(0).mask)
   ncReq.bits.atomic := atomic(GatedRegNext(rdataPtrExtNext(0)).value)
+  ncReq.bits.memBackTypeMM := memBackTypeMM(GatedRegNext(rdataPtrExtNext(0)).value)
   ncReq.bits.nc := true.B
   ncReq.bits.id := rptr0
 
diff --git a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
index ee44a974e81..c87602f3fd3 100644
--- a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
@@ -1164,6 +1164,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   // will be force writebacked to rob
   val s2_exception_vec = WireInit(s2_in.uop.exceptionVec)
   val s2_actually_uncache = Pbmt.isPMA(s2_pbmt) && s2_pmp.mmio || s2_in.nc || s2_in.mmio
+  val s2_memBackTypeMM = !s2_pmp.mmio
   when (!s2_in.delayedLoadError) {
     s2_exception_vec(loadAccessFault) := s2_vecActive && (
       s2_in.uop.exceptionVec(loadAccessFault) ||
@@ -1335,6 +1336,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   s2_out.uop.fpWen           := s2_in.uop.fpWen
   s2_out.nc                  := s2_in.nc
   s2_out.mmio                := s2_mmio
+  s2_out.memBackTypeMM       := s2_memBackTypeMM
   s2_out.uop.flushPipe       := false.B
   s2_out.uop.exceptionVec    := s2_real_exceptionVec
   s2_out.forwardMask         := s2_fwd_mask
diff --git a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
index b8080d446df..21f8e9e7aac 100644
--- a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
@@ -437,6 +437,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   val s2_exception = RegNext(s1_feedback.bits.hit) &&
                     (s2_trigger_debug_mode || ExceptionNO.selectByFu(s2_out.uop.exceptionVec, StaCfg).asUInt.orR)
   val s2_mmio = (s2_in.mmio || (Pbmt.isPMA(s2_pbmt) && s2_pmp.mmio)) && RegNext(s1_feedback.bits.hit)
+  val s2_memBackTypeMM = !s2_pmp.mmio
   val s2_actually_uncache = (Pbmt.isPMA(s2_pbmt) && s2_pmp.mmio || s2_in.nc || s2_in.mmio) && RegNext(s1_feedback.bits.hit)
   val s2_uncache = !s2_exception && !s2_in.tlbMiss && s2_actually_uncache
   s2_kill := ((s2_mmio && !s2_exception) && !s2_in.isvec && !s2_frm_mabuf) || s2_in.uop.robIdx.needFlush(io.redirect)
@@ -445,6 +446,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   s2_out.af     := s2_out.uop.exceptionVec(storeAccessFault)
   s2_out.mmio   := s2_mmio && !s2_exception
   s2_out.atomic := s2_in.atomic || Pbmt.isPMA(s2_pbmt) && s2_pmp.atomic
+  s2_out.memBackTypeMM := s2_memBackTypeMM
   s2_out.uop.exceptionVec(storeAccessFault) := (s2_in.uop.exceptionVec(storeAccessFault) ||
                                                 s2_pmp.st ||
                                                 ((s2_in.isvec || s2_frm_mabuf) && s2_actually_uncache && RegNext(s1_feedback.bits.hit))
```
