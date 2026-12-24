# Commit Log
- Issue: #7044
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7044
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7044
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7044
- Changed files: 5
- Additions: 33
- Deletions: 36

## Files
- `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala`
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
- `src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala
index 347a0e25cfe..c20943a1957 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala
@@ -303,14 +303,14 @@ class MemTrigger(memType: Boolean = MemType.LOAD)(override implicit val p: Param
 
   class MemTriggerIO extends BaseTriggerIO{
     val isCbo = OptionWrapper(memType == MemType.STORE, Input(Bool()))
-    val isPrf = OptionWrapper(memType == MemType.LOAD,  Input(Bool()))
+    val isPrf = Input(Bool())
   }
 
   override lazy val io = IO(new MemTriggerIO)
 
   override def getTriggerHitVec(): Vec[Bool] = {
     val triggerHitVec = WireInit(VecInit(Seq.fill(TriggerNum)(false.B)))
-    val isPrf = io.isPrf.getOrElse(false.B)
+    val isPrf = io.isPrf
     for (i <- 0 until TriggerNum) {
       triggerHitVec(i) := !tdataVec(i).select && !debugMode && !isPrf && TriggerCmp(
       vaddr,
diff --git a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
index e1e88c03f9b..b8ce437a9ae 100644
--- a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
+++ b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
@@ -619,7 +619,7 @@ class TlbReadResult(nDups: Int)(implicit p: Parameters) extends TlbBundle {
 class TlbResp(nDups: Int = 1)(implicit p: Parameters) extends TlbBundle {
   val paddr = Vec(nDups, Output(UInt(PAddrBits.W)))
   val gpaddr = Vec(nDups, Output(UInt(XLEN.W)))
-  val fullva = Output(UInt(XLEN.W)) // For pointer masking
+  val fullva = Output(UInt(XLEN.W)) // Pointer-masked effective virtual address
   val pbmt = Vec(nDups, Output(UInt(ptePbmtLen.W)))
   val miss = Output(Bool())
   val fastMiss = Output(Bool())
diff --git a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
index 86c10422ba8..2c6c96155a5 100644
--- a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
@@ -113,6 +113,7 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
   val paddr = Reg(UInt())
   val gpaddr = Reg(UInt())
   val vaddr = rs1
+  val fullva = io.dtlb.resp.bits.fullva
 
   val is_mmio = Reg(Bool())
   val isForVSnonLeafPTE = Reg(Bool())
@@ -219,7 +220,7 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
   val store_hit = Wire(Vec(TriggerNum, Bool()))
   for (j <- 0 until TriggerNum) {
     store_hit(j) := !tdata(j).select && !debugMode && isNotLr && TriggerCmp(
-      vaddr,
+      fullva,
       tdata(j).tdata2,
       tdata(j).matchType,
       tEnableVec(j) && tdata(j).store
@@ -229,7 +230,7 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
   val load_hit = Wire(Vec(TriggerNum, Bool()))
   for (j <- 0 until TriggerNum) {
     load_hit(j) := !tdata(j).select && !debugMode && isNotSc && TriggerCmp(
-      vaddr,
+      fullva,
       tdata(j).tdata2,
       tdata(j).matchType,
       tEnableVec(j) && tdata(j).load
@@ -275,20 +276,8 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
       exceptionVec(storeGuestPageFault) := io.dtlb.resp.bits.excp(0).gpf.st
       exceptionVec(loadGuestPageFault)  := io.dtlb.resp.bits.excp(0).gpf.ld
 
-      exceptionVec(breakPoint) := triggerBreakpoint
-      trigger                  := triggerAction
-
       when (!io.dtlb.resp.bits.miss) {
-        when (!addrAligned || triggerBreakpoint) {
-          // NOTE: when addrAligned or trigger fire, do not need to wait tlb actually
-          // check for miss aligned exceptions, tlb exception are checked next cycle for timing
-          // if there are exceptions, no need to execute it
-          state := s_finish
-          out_valid := true.B
-          atom_override_xtval := true.B
-        }.otherwise {
-          state := s_pm
-        }
+        state := s_pm
       }
     }
   }
@@ -298,13 +287,16 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
     val pmp = WireInit(io.pmpResp)
     is_mmio := Pbmt.isIO(pbmtReg) || (Pbmt.isPMA(pbmtReg) && pmp.mmio)
 
-    // NOTE: only handle load/store exception here, if other exception happens, don't send here
     val exception_va = exceptionVec(storePageFault) || exceptionVec(loadPageFault) ||
       exceptionVec(storeGuestPageFault) || exceptionVec(loadGuestPageFault) ||
       exceptionVec(storeAccessFault) || exceptionVec(loadAccessFault)
     val exception_pa_mmio_nc = pmp.mmio || Pbmt.isIO(pbmtReg) || Pbmt.isNC(pbmtReg)
     val exception_pa = pmp.st || pmp.ld || exception_pa_mmio_nc
-    when (exception_va || exception_pa) {
+    val addrMisaligned = exceptionVec(loadAddrMisaligned) || exceptionVec(storeAddrMisaligned)
+    val skipPm = triggerBreakpoint || addrMisaligned
+    exceptionVec(breakPoint) := triggerBreakpoint
+    trigger                  := triggerAction
+    when (skipPm || exception_va || exception_pa) {
       state := s_finish
       out_valid := true.B
       atom_override_xtval := true.B
@@ -312,14 +304,16 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
       // if sbuffer has been flushed, go to query dcache, otherwise wait for sbuffer.
       state := Mux(sbuffer_empty, s_cache_req, s_wait_flush_sbuffer_resp);
     }
-    // update storeAccessFault bit
-    exceptionVec(loadAccessFault) := exceptionVec(loadAccessFault) ||
-      (pmp.ld || exception_pa_mmio_nc) && isLr
-    exceptionVec(storeAccessFault) := exceptionVec(storeAccessFault) || pmp.st ||
-      (pmp.ld || exception_pa_mmio_nc) && !isLr
-    // if used atomic access mmio region, should report *accessFault first.
-    exceptionVec(loadAddrMisaligned)  := exceptionVec(loadAddrMisaligned) && !exception_pa_mmio_nc
-    exceptionVec(storeAddrMisaligned) := exceptionVec(storeAddrMisaligned) && !exception_pa_mmio_nc
+    when (!skipPm) {
+      // update storeAccessFault bit
+      exceptionVec(loadAccessFault) := exceptionVec(loadAccessFault) ||
+        (pmp.ld || exception_pa_mmio_nc) && isLr
+      exceptionVec(storeAccessFault) := exceptionVec(storeAccessFault) || pmp.st ||
+        (pmp.ld || exception_pa_mmio_nc) && !isLr
+      // if used atomic access mmio region, should report *accessFault first.
+      exceptionVec(loadAddrMisaligned)  := exceptionVec(loadAddrMisaligned) && !exception_pa_mmio_nc
+      exceptionVec(storeAddrMisaligned) := exceptionVec(storeAddrMisaligned) && !exception_pa_mmio_nc
+    }
   }
 
   when (state === s_wait_flush_sbuffer_resp) {
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index 56e30cf4392..05aacaf7790 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -631,12 +631,12 @@ class LoadUnitS1(param: ExeUnitParams)(
   loadTrigger.io.fromCsrTrigger.tEnableVec := io.csrTrigger.tEnableVec
   loadTrigger.io.fromCsrTrigger.triggerCanRaiseBpExp := io.csrTrigger.triggerCanRaiseBpExp
   loadTrigger.io.fromCsrTrigger.debugMode := io.csrTrigger.debugMode
-  loadTrigger.io.fromLoadStore.vaddr := vaddr
+  loadTrigger.io.fromLoadStore.vaddr := fullva(VAddrBits - 1, 0)
   loadTrigger.io.fromLoadStore.isVectorUnitStride := accessType.isVector() && VlduType.isUnitStride(fuOpType)
   loadTrigger.io.fromLoadStore.mask := mask
-  loadTrigger.io.isPrf.get := accessType.isPrefetch()
+  loadTrigger.io.isPrf := accessType.isPrefetch()
 
-  val triggerAction = loadTrigger.io.toLoadStore.triggerAction
+  val triggerAction = Mux(noQuery, TriggerAction.None, loadTrigger.io.toLoadStore.triggerAction)
   val bp = TriggerAction.isBreakpoint(triggerAction)
   val vecVaddrOffset = Mux(
     bp,
@@ -1434,6 +1434,7 @@ class LoadUnitS3(param: ExeUnitParams)(
     s4HeadExceptionVec,
     s3ExceptionVec
   )
+  val triggerAction = Mux(s4HeadValid && s4HeadHasException, s4Head.uop.trigger, uop.trigger)
   val exception = s4HeadValid && s4HeadHasException || s3Exception
   val exceptionFullva = Mux(s4HeadValid && s4HeadHasException, s4Head.fullva, in.fullva)
   val exceptionGpaddr = Mux(s4HeadValid && s4HeadHasException, s4Head.gpaddr.get, in.gpaddr.get)
@@ -1531,7 +1532,7 @@ class LoadUnitS3(param: ExeUnitParams)(
   ldout.toRob.bits.robIdx := uop.robIdx
   ldout.toRob.bits.exceptionVec extendFrom exceptionVec
   ldout.toRob.bits.lqIdx.get := uop.lqIdx
-  ldout.toRob.bits.trigger.get := uop.trigger
+  ldout.toRob.bits.trigger.get := triggerAction
   ldout.toRob.bits.isRVC.get := uop.isRVC
   ldout.toRob.bits.debugInfo.isMMIO.foreach(_ := in.isMMIOReplay())
   ldout.toRob.bits.debugInfo.isNCIO.foreach(_ := in.isNCReplay() && in.pmp.get.mmio)
@@ -1571,6 +1572,7 @@ class LoadUnitS3(param: ExeUnitParams)(
   // TODO: remove useless fields after old LoadUnit is removed
   lqWrite.uop := uop
   lqWrite.uop.exceptionVec extendFrom exceptionVec
+  lqWrite.uop.trigger := triggerAction
   lqWrite.vaddr := vaddr
   lqWrite.fullva := exceptionFullva
   lqWrite.paddr := paddr
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index aa7cb51fc9f..8bebc0855e7 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -358,13 +358,14 @@ class StoreUnitS1(param: ExeUnitParams)(
   storeTrigger.io.fromCsrTrigger.tEnableVec := io.csrTrigger.tEnableVec
   storeTrigger.io.fromCsrTrigger.triggerCanRaiseBpExp := io.csrTrigger.triggerCanRaiseBpExp
   storeTrigger.io.fromCsrTrigger.debugMode := io.csrTrigger.debugMode
-  storeTrigger.io.fromLoadStore.vaddr := vaddr
+  storeTrigger.io.fromLoadStore.vaddr := fullva(VAddrBits - 1, 0)
   storeTrigger.io.fromLoadStore.mask := mask
   storeTrigger.io.fromLoadStore.isVectorUnitStride := isVectorUnitStride
   storeTrigger.io.isCbo.get := isCbo
+  storeTrigger.io.isPrf := isHwPrefetch
 
   val triggerAction = storeTrigger.io.toLoadStore.triggerAction
-  val isBreakPoint = TriggerAction.isBreakpoint(triggerAction)
+  val bp = TriggerAction.isBreakpoint(triggerAction)
 
   // Unalign tail inject to s0
   val unalignTailInjectValid = fire && isUnalignHead
@@ -476,9 +477,9 @@ class StoreUnitS1(param: ExeUnitParams)(
   // pointer-masked address from the TLB, reported in tval on a store fault
   stageInfo.fullva := fullva
   stageInfo.needRSReplay.get := needRSReplay
-  stageInfo.hasException.get := hasException || isBreakPoint
+  stageInfo.hasException.get := hasException || bp
   stageInfo.uop.trigger := triggerAction
-  stageInfo.uop.exceptionVec(breakPoint) := isBreakPoint
+  stageInfo.uop.exceptionVec(breakPoint) := bp
   stageInfo.uop.exceptionVec(storePageFault) := pf
   stageInfo.uop.exceptionVec(storeGuestPageFault) := gpf
   stageInfo.uop.exceptionVec(storeAccessFault) := af
```
