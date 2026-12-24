# Commit Log
- Issue: #7186
- Issue URL: https://github.com/OpenXiangShan/XiangShan/issues/7186
- Issue state: open
- Tested RTL commit: -
- Related PR: #6895
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6895
- Changed files: 7
- Additions: 77
- Deletions: 55

## Files
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/ctrlblock/RedirectGenerator.scala`
- `src/main/scala/xiangshan/backend/rename/Rename.scala`
- `src/main/scala/xiangshan/backend/rob/Rob.scala`
- `src/main/scala/xiangshan/backend/rob/RobEnqPtrWrapper.scala`
- `src/main/scala/xiangshan/backend/rob/RobPtr.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index 43d98bdd397..3268eb7b709 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -199,7 +199,13 @@ class Redirect(implicit p: Parameters) extends FrontendRedirect {
   def hasBackendFault: Bool = backendIGPF || backendIPF || backendIAF
 
   // for backend and memory
+
+  // Last retained logical slot, Set by central preprocessing; needFlush flushes slots strictly after it.
+  val robIdxForFlush = new RobPtr
+  // Downstream consumer for robidx:
+  // Snapshot flush/selection, ROB deqHitRedirectReg/redirectAll, CSR TrapTvalMod and debug PC lookup/assertions.
   val robIdx = new RobPtr
+
   val interrupt: Bool = Bool()
   val isMisPred: Bool = Bool()
   val isFromLoad: Bool = Bool()
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index 708210972ef..f726c0a57d1 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -128,8 +128,17 @@ class CtrlBlockImp(
   private val s0_robFlushPcInfo = rob.out.flushPcInfo
   private val s1_robFlushRedirect = Wire(Valid(new Redirect))
   private val s1_robFlushPcInfo = Wire(chiselTypeOf(rob.out.flushPcInfo))
+  // Normalize ROB flushes before the broadcast register, matching RedirectGenerator.
+  // Fold flushItself into one retained-slot boundary so downstream flush/recovery logic
+  // avoids repeating level/former/latter decoding on the redirect path.
+  private val s0_robFlushWithBoundary = WireInit(s0_robFlushRedirect)
+  s0_robFlushWithBoundary.bits.robIdxForFlush := Mux(
+    s0_robFlushRedirect.bits.flushItself(),
+    s0_robFlushRedirect.bits.robIdx.prevSlot,
+    s0_robFlushRedirect.bits.robIdx
+  )
   s1_robFlushRedirect.valid := GatedValidRegNext(s0_robFlushRedirect.valid, false.B)
-  s1_robFlushRedirect.bits := RegEnable(s0_robFlushRedirect.bits, s0_robFlushRedirect.valid)
+  s1_robFlushRedirect.bits := RegEnable(s0_robFlushWithBoundary.bits, s0_robFlushRedirect.valid)
   s1_robFlushPcInfo := RegEnable(s0_robFlushPcInfo, s0_robFlushRedirect.valid)
 
   println(s"[CtrlBlock] pcMem read port for \"robFlush\": ${pcMemRdIndexes("robFlush").head}.")
@@ -192,7 +201,7 @@ class CtrlBlockImp(
   val vecScheNonStoreWbData = vfScheWbData.filterNot(_.bits.params.hasStoreFu)
   val storeWbData = io.fromWB.wbData.filter(_.bits.params.hasStoreFu)
   val i2vWbData = intScheWbData.filter(_.bits.params.writeVecRf)
-  private val delayedNotFlushedWriteBackNums = wbData.map(x => {
+  private val delayedNotFlushedWriteBackNums = wbData.map(x => {  // not used in ROB
     val valid = x.valid
     val oldestRedirect = findOldestRedirect(findOldestRedirect(s2_s4_redirect, s3_s5_redirect), s1_s3_redirect)
     val killedByOlder = x.bits.robIdx.needFlush(oldestRedirect)
diff --git a/src/main/scala/xiangshan/backend/ctrlblock/RedirectGenerator.scala b/src/main/scala/xiangshan/backend/ctrlblock/RedirectGenerator.scala
index 241ca64ff66..083e4830962 100644
--- a/src/main/scala/xiangshan/backend/ctrlblock/RedirectGenerator.scala
+++ b/src/main/scala/xiangshan/backend/ctrlblock/RedirectGenerator.scala
@@ -31,10 +31,21 @@ class RedirectGenerator(implicit p: Parameters) extends XSModule
   val allRedirect: Vec[ValidIO[Redirect]] = VecInit(oldestExuRedirect, loadRedirect)
   val oldestOneHot = Redirect.selectOldestRedirect(allRedirect)
   val flushAfter = RegInit(0.U.asTypeOf(ValidIO(new Redirect)))
-  val needFlushVec = VecInit(allRedirect.map(_.bits.robIdx.needFlush(flushAfter) || robFlush.valid))
+  val needFlushVec = VecInit(allRedirect.map { candidate =>
+    candidate.bits.robIdx.needFlushRaw(flushAfter) || robFlush.valid
+  })
   val oldestValid = VecInit(oldestOneHot.zip(needFlushVec).map { case (v, f) => v && !f }).asUInt.orR
   val oldestRedirect = Mux1H(oldestOneHot, allRedirect)
-  val s1_redirect_bits_reg = RegEnable(oldestRedirect.bits, oldestValid)
+  // Normalize the selected EXU/load redirect before registering and broadcasting it.
+  // Fold flushItself into the retained-slot boundary once, so downstream flush checks
+  // only need an age comparison and recovery logic shares the same boundary.
+  val oldestRedirectWithBoundary = WireInit(oldestRedirect.bits)
+  oldestRedirectWithBoundary.robIdxForFlush := Mux(
+    oldestRedirect.bits.flushItself(),
+    oldestRedirect.bits.robIdx.prevSlot,
+    oldestRedirect.bits.robIdx
+  )
+  val s1_redirect_bits_reg = RegEnable(oldestRedirectWithBoundary, oldestValid)
   val s1_redirect_valid_reg = GatedValidRegNext(oldestValid)
   val s1_redirect_onehot = VecInit(oldestOneHot.map(x => GatedValidRegNext(x)))
 
diff --git a/src/main/scala/xiangshan/backend/rename/Rename.scala b/src/main/scala/xiangshan/backend/rename/Rename.scala
index 56fa3906f6a..20d82500f87 100644
--- a/src/main/scala/xiangshan/backend/rename/Rename.scala
+++ b/src/main/scala/xiangshan/backend/rename/Rename.scala
@@ -338,7 +338,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
   }) // number of physical ROB entries allocated by the emitted uops
   val robIdxHead = RegInit(RobPtr(false.B, 0.U))
   val robIdxHeadNext = Mux(io.redirect.valid,
-      Mux(io.redirect.bits.robIdx.isFormer && io.redirect.bits.flushItself(), io.redirect.bits.robIdx.asFormer, io.redirect.bits.robIdx.addEntries(1.U).asFormer), // redirect: move ptr to given rob index
+      io.redirect.bits.robIdxForFlush.addEntries(1.U).asFormer, // redirect: allocate after the retained entry
            Mux(canOut, robIdxHead.addEntries(validCount).asFormer, // instructions successfully entered next stage: increase robIdx
                       /* default */  robIdxHead)) // no instructions passed by this cycle: stick to old value
   robIdxHead := robIdxHeadNext
diff --git a/src/main/scala/xiangshan/backend/rob/Rob.scala b/src/main/scala/xiangshan/backend/rob/Rob.scala
index a97b41a99d2..8a12256a603 100644
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -195,14 +195,10 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
         robEntries(i).formerTraceBlockInPipe.itype := youngestFormerUop.traceBlockInPipe.itype
         robEntries(i).formerTraceBlockInPipe.ilastsize := youngestFormerUop.traceBlockInPipe.ilastsize
       }
-    }.elsewhen(in.redirect.valid && in.redirect.bits.robIdx.value === i.U){
+    }.elsewhen(in.redirect.valid && in.redirect.bits.robIdxForFlush.value === i.U){
       val entryPairType = robEntries(i).entryPairType
-      val redirectIsFormer = in.redirect.bits.robIdx.isFormer
-      val redirectFlushItSelf = in.redirect.bits.flushItself()
-      val downgradeToFormer = CompressType.isNotNORMAL(entryPairType) && (
-        redirectIsFormer && !redirectFlushItSelf ||
-        !redirectIsFormer && redirectFlushItSelf
-      )
+      val downgradeToFormer = in.redirect.bits.robIdxForFlush.isFormer &&
+        CompressType.isNotNORMAL(entryPairType)
       when(downgradeToFormer) {
         robEntries(i).entryPairType := CompressType.NORMAL
         robEntries(i).noCompressReason := NoCompressReason.flushedHalf
@@ -1151,15 +1147,11 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   pendingBackPtr.isFormer := false.B
 
   val flushesHeadEntry = in.redirect.valid &&
-    in.redirect.bits.robIdx.isSameEntry(deqPtr) &&
-    in.redirect.bits.robIdx.isFormer &&
-    in.redirect.bits.flushItself()
+    deqPtr.asFormer.isAfterSlot(in.redirect.bits.robIdxForFlush)
   val clearsHeadLatter = in.redirect.valid &&
-    in.redirect.bits.robIdx.isSameEntry(deqPtr) &&
-    CompressType.isNotNORMAL(pendingEntry.entryPairType) && (
-      in.redirect.bits.robIdx.isFormer && !in.redirect.bits.flushItself() ||
-      !in.redirect.bits.robIdx.isFormer && in.redirect.bits.flushItself()
-    )
+    in.redirect.bits.robIdxForFlush.isSameEntry(deqPtr) &&
+    in.redirect.bits.robIdxForFlush.isFormer &&
+    CompressType.isNotNORMAL(pendingEntry.entryPairType)
   val resetsPendingSlot = flushesHeadEntry || clearsHeadLatter
   // Entry validity is cleared by redirectValidReg one cycle after the redirect.
   // Keep the former slot selected until that delayed clear has taken effect.
@@ -1256,6 +1248,13 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     Mux(in.snpt.useSnpt, snapshots(in.snpt.snptSelect)(0), deqPtrVec_next(0)),
     Mux((state === s_walk) && !walkFinished, walkPtrVec_next.head, walkPtrTrue)
   )
+  when(in.redirect.valid) {
+    assert(walkPtrTrue_next.isFormer, "ROB walk must start at a former slot")
+    when(robEntries(deqPtr.value).valid) {
+      assert(!in.redirect.bits.robIdx.isBeforeSlot(deqPtr.asFormer),
+        "Redirect event must not precede the valid ROB head")
+    }
+  }
   walkPtrHead := walkPtrVec_next.head
   walkPtrVec := walkPtrVec_next
   walkPtrTrue := walkPtrTrue_next
@@ -1282,12 +1281,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
 
   val redirectWalkDistance = distanceBetween(in.redirect.bits.robIdx, deqPtrVec_next(0))
   when(in.redirect.valid) {
-    // TODO: lastWalkPtr points the last valid entry
-    lastWalkPtr := Mux(
-      in.redirect.bits.robIdx.isFormer && in.redirect.bits.flushItself(),
-      in.redirect.bits.robIdx.subEntries(1.U).asFormer,
-      in.redirect.bits.robIdx
-    )
+    lastWalkPtr := in.redirect.bits.robIdxForFlush
   }
 
 
@@ -1308,10 +1302,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   val redirectEnd = Reg(UInt(log2Up(RobSize).W))
   val redirectAll = RegInit(false.B)
   when(in.redirect.valid){
-    redirectBegin := Mux(in.redirect.bits.robIdx.isFormer && in.redirect.bits.flushItself(),
-      Mux(in.redirect.bits.robIdx.value === 0.U, (RobSize - 1).U, in.redirect.bits.robIdx.value - 1.U),
-      in.redirect.bits.robIdx.value
-    )
+    redirectBegin := in.redirect.bits.robIdxForFlush.value
     redirectEnd := enqPtr.value
     // Only former+flushItself removes the redirect entry itself.  A latter-slot
     // redirect must retain the former slot even when the physical range wraps.
@@ -1459,17 +1450,13 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     val isFirstEnq = !robEntries(i).valid && instCanEnqFlag
     val realDestEnqNum = PopCount(enqNeedWriteRFSeq.zip(uopCanEnqSeq).map { case (writeFlag, valid) => writeFlag && valid })
     val entryPairType = robEntries(i).entryPairType
-    val redirectIsFormer = in.redirect.bits.robIdx.isFormer
-    val redirectFlushItSelf = in.redirect.bits.flushItself()
     when(isFirstEnq){
       robEntries(i).realDestSize := realDestEnqNum
     }.elsewhen(robEntries(i).valid && Cat(uopCanEnqSeq).orR){
       robEntries(i).realDestSize := robEntries(i).realDestSize + realDestEnqNum
-    }.elsewhen(in.redirect.valid && in.redirect.bits.robIdx.value === i.U){
-      val clearsLatter = CompressType.isNotNORMAL(entryPairType) && (
-        redirectIsFormer && !redirectFlushItSelf ||
-        !redirectIsFormer && redirectFlushItSelf
-      )
+    }.elsewhen(in.redirect.valid && in.redirect.bits.robIdxForFlush.value === i.U){
+      val clearsLatter = in.redirect.bits.robIdxForFlush.isFormer &&
+        CompressType.isNotNORMAL(entryPairType)
       when(clearsLatter && (CompressType.isCC(entryPairType) || CompressType.isCS(entryPairType))){
         robEntries(i).realDestSize := robEntries(i).complexSlotHasDest
       }.elsewhen(clearsLatter && CompressType.isSC(entryPairType)){
@@ -1499,12 +1486,10 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
 
     val redirectHitThisEntry = robEntries(i).valid &&
       in.redirect.valid &&
-      in.redirect.bits.robIdx.value === i.U
+      in.redirect.bits.robIdxForFlush.value === i.U
     val redirectClearsLatter = redirectHitThisEntry &&
-      CompressType.isNotNORMAL(entryPairType) && (
-        in.redirect.bits.robIdx.isFormer && !in.redirect.bits.flushItself() ||
-        !in.redirect.bits.robIdx.isFormer && in.redirect.bits.flushItself()
-      )
+      in.redirect.bits.robIdxForFlush.isFormer &&
+      CompressType.isNotNORMAL(entryPairType)
     val enqEntryPairType = Mux1H(enqOH, in.enq.req.map(_.bits.entryPairType))
     val nextPackedUopState = calcNextPackedUopState(
       entryValid = robEntries(i).valid,
@@ -1576,13 +1561,11 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
 
     val redirectHitThisEntry = needUpdate(i).valid &&
       in.redirect.valid &&
-      in.redirect.bits.robIdx.value === needUpdateRobIdx(i)
+      in.redirect.bits.robIdxForFlush.value === needUpdateRobIdx(i)
     val entryPairType = robBanksRdata(i).entryPairType
     val redirectClearsLatter = redirectHitThisEntry &&
-      CompressType.isNotNORMAL(entryPairType) && (
-        in.redirect.bits.robIdx.isFormer && !in.redirect.bits.flushItself() ||
-        !in.redirect.bits.robIdx.isFormer && in.redirect.bits.flushItself()
-      )
+      in.redirect.bits.robIdxForFlush.isFormer &&
+      CompressType.isNotNORMAL(entryPairType)
     val enqEntryPairType = Mux1H(enqHeadOH, in.enq.req.map(_.bits.entryPairType))
     val nextPackedUopState = calcNextPackedUopState(
       entryValid = needUpdate(i).valid,
diff --git a/src/main/scala/xiangshan/backend/rob/RobEnqPtrWrapper.scala b/src/main/scala/xiangshan/backend/rob/RobEnqPtrWrapper.scala
index 6550e958225..88ba894155d 100644
--- a/src/main/scala/xiangshan/backend/rob/RobEnqPtrWrapper.scala
+++ b/src/main/scala/xiangshan/backend/rob/RobEnqPtrWrapper.scala
@@ -45,11 +45,7 @@ class RobEnqPtrWrapper(implicit p: Parameters) extends XSModule with HasCircular
 
   for ((ptr, i) <- enqPtrVec.zipWithIndex) {
     when(in.redirect.valid) {
-      ptr := Mux(
-        in.redirect.bits.robIdx.isFormer && in.redirect.bits.flushItself(),
-        in.redirect.bits.robIdx.addEntries(i.U).asFormer,
-        in.redirect.bits.robIdx.addEntries((i + 1).U).asFormer
-      )
+      ptr := in.redirect.bits.robIdxForFlush.addEntries((i + 1).U).asFormer
     }.otherwise {
       ptr := ptr.addEntries(dispatchNum).asFormer
     }
diff --git a/src/main/scala/xiangshan/backend/rob/RobPtr.scala b/src/main/scala/xiangshan/backend/rob/RobPtr.scala
index 5ee5330febf..2ff813817db 100644
--- a/src/main/scala/xiangshan/backend/rob/RobPtr.scala
+++ b/src/main/scala/xiangshan/backend/rob/RobPtr.scala
@@ -84,13 +84,30 @@ class RobPtr(entries: Int) extends CircularQueuePtr[RobPtr](
     ptr
   }
 
-  def needFlush(redirect: Valid[Redirect]): Bool = {
-    val flushItself = redirect.bits.flushItself() && isSameSlot(redirect.bits.robIdx)
-    redirect.valid && (flushItself || isAfterSlot(redirect.bits.robIdx))
+  def prevSlot: RobPtr = {
+    val ptr = Wire(new RobPtr(entries))
+    ptr := this
+    ptr.isFormer := !this.isFormer
+    when(this.isFormer) {
+      val wrap = this.value === 0.U
+      ptr.value := Mux(wrap, (entries - 1).U, this.value - 1.U)
+      ptr.flag := this.flag ^ wrap
+    }
+    ptr
   }
 
+  def needFlush(redirect: Valid[Redirect]): Bool =
+    redirect.valid && isAfterSlot(redirect.bits.robIdxForFlush)
+
   def needFlush(redirect: Seq[Valid[Redirect]]): Bool = VecInit(redirect.map(needFlush)).asUInt.orR
 
+  // using original robidx
+  def needFlushRaw(redirect: Valid[Redirect]): Bool =
+    redirect.valid && (
+      isAfterSlot(redirect.bits.robIdx) ||
+      redirect.bits.flushItself() && isSameSlot(redirect.bits.robIdx)
+    )
+
   def lineHeadPtr(implicit p: Parameters): RobPtr = {
     val CommitWidth = p(XSCoreParamsKey).CommitWidth
     val out = Wire(new RobPtr)
```
