# Commit Log
- Issue: #6709
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6709
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6709
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6709
- Changed files: 9
- Additions: 233
- Deletions: 27

## Files
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/TopDownGen.scala`
- `src/main/scala/xiangshan/backend/float/FltIssuePipe.scala`
- `src/main/scala/xiangshan/backend/float/FltIssueQueue.scala`
- `src/main/scala/xiangshan/backend/float/FltRegionModule.scala`
- `src/main/scala/xiangshan/backend/rob/Rob.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index 5221f94ef3e..1ec49274eed 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -625,8 +625,11 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   ctrlBlock.io.robio.robHeadLsIssue := io.mem.intIssue.flatten.map(deq =>
     deq.fire && deq.bits.robIdx === ctrlBlock.io.robio.robDeqPtr
   ).reduce(_ || _)
-  ctrlBlock.io.robio.topdownIQInfoVec.foreach(x => x := 0.U.asTypeOf(x))
-  // (_ := intRegion.io.topdownIQInfoVec.get ++ fpRegion.io.topdownIQInfoVec.get)
+  ctrlBlock.io.robio.topdownIQInfoVec.foreach { iqInfo =>
+    val source = intRegion.io.topdownIQInfoVec.get ++ fpRegion.out.topdownIQInfoVec.get
+    require(iqInfo.size == source.size, s"ROB TopDown IQ entries: ${iqInfo.size}, Int + FP entries: ${source.size}")
+    iqInfo := source
+  }
 
   // mem io
   io.mem.robLsqIO <> ctrlBlock.io.robio.lsq
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index e79f3e76756..2b8f2792f41 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -365,7 +365,7 @@ object Bundles {
     val st   = 4.U(3.W)
 
     val all = Seq(og0, og1, ld, st)
-    val num = all.length
+    val num = all.length + 1
 
     def isnone(cancelSource: UInt): Bool = cancelSource === none
     def isog0(cancelSource: UInt): Bool = cancelSource === og0
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index 921a88cc72c..708210972ef 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -469,6 +469,7 @@ class CtrlBlockImp(
   decode.in.fromCSR := io.fromCSR.toDecode
   decode.in.redirect.valid := s1_s3_redirect.valid || s2_s4_pendingRedirectValid
   decode.in.redirect.bits := Mux(s1_s3_redirect.valid, s1_s3_redirect.bits, s2_s4_redirect.bits)
+  decode.in.isResumeVType := rob.out.toDecode.isResumeVType
 
   io.frontend.toIBuf.resumingVType := rob.out.toDecode.isResumeVType
   io.frontend.toIBuf.walkToArchVType := rob.out.toDecode.walkToArchVType
@@ -495,6 +496,9 @@ class CtrlBlockImp(
   /** Valid receiving signals of instructions to be decoded, Registers in vector of DecodeWidth */
   val decodeBufValid = RegInit(VecInit(Seq.fill(DecodeWidth)(false.B)))
 
+  /** Reasons for the empty slots following the instructions held in the decode buffer. */
+  val decodeBufReason = Reg(chiselTypeOf(io.frontend.stallReason.reason))
+
   /** Insts input from frontend, in vector of DecodeWidth */
   val decodeFromFrontend = io.frontend.cfVec
 
@@ -553,6 +557,21 @@ class CtrlBlockImp(
       decodeBufBits(i).connectCtrlFlow(decodeFromFrontend(i.U + decodeFromFrontendAcceptNum).bits)
     }
   }
+  for (i <- 0 until DecodeWidth) {
+    when(decodeBufValid(0) && decodeBufNotAccept.asUInt.orR) {
+      decodeBufReason(i) := Mux(
+        decodeBufAcceptNum + i.U < DecodeWidth.U,
+        decodeBufReason(decodeBufAcceptNum + i.U),
+        BackendOtherCoreStall.id.U
+      )
+    }.elsewhen(!decodeBufValid(0) && decodeFromFrontendNotAccept.asUInt.orR) {
+      decodeBufReason(i) := Mux(
+        decodeFromFrontendAcceptNum + i.U < DecodeWidth.U,
+        io.frontend.stallReason.reason(decodeFromFrontendAcceptNum + i.U),
+        BackendOtherCoreStall.id.U
+      )
+    }
+  }
   /** Insts input from frontend, in vector of DecodeWidth */
   val decodeConnectFromFrontend = Wire(Vec(DecodeWidth, new DecodeInUop))
   decodeConnectFromFrontend.zip(decodeFromFrontend).map(x => x._1.connectCtrlFlow(x._2.bits))
@@ -606,7 +625,7 @@ class CtrlBlockImp(
   }
 
   decode.in.fusion := 0.U.asTypeOf(decode.in.fusion) // Todo
-  decode.stallReason.in <> io.frontend.stallReason
+  decode.stallReason.in.reason := Mux(decodeBufValid(0), decodeBufReason, io.frontend.stallReason.reason)
 
   // snapshot check
   class CFIRobIdx extends Bundle {
@@ -670,6 +689,7 @@ class CtrlBlockImp(
   }
 
   private val decodePipeRename = Wire(Vec(RenameWidth, DecoupledIO(new DecodeOutUop)))
+  decode.in.toRenameValid := decodePipeRename.map(_.valid)
   for (i <- 0 until RenameWidth) {
     PipelineConnect(decode.out.uop(i), decodePipeRename(i), rename.io.in(i).ready,
       s1_s3_redirect.valid || s2_s4_pendingRedirectValid, moduleName = Some("decodePipeRenameModule"))
diff --git a/src/main/scala/xiangshan/backend/TopDownGen.scala b/src/main/scala/xiangshan/backend/TopDownGen.scala
index 41054d2f455..130d1b7e32f 100644
--- a/src/main/scala/xiangshan/backend/TopDownGen.scala
+++ b/src/main/scala/xiangshan/backend/TopDownGen.scala
@@ -11,7 +11,7 @@ class TopDownGen(implicit p: Parameters) extends XSModule
   val io = IO(new TopDownGenIO)
 
   val uopsIssued = io.intTopDown.uopsIssued || io.fpTopDown.uopsIssued || io.vecTopDown.uopsIssued
-  val uopsIssuedCnt = io.intTopDown.uopsIssuedCnt + io.vecTopDown.uopsIssuedCnt
+  val uopsIssuedCnt = io.intTopDown.uopsIssuedCnt +& io.fpTopDown.uopsIssuedCnt +& io.vecTopDown.uopsIssuedCnt
   val noStoreIssued = io.intTopDown.noStoreIssued
 
   val fewUopsIssued = (0 until p(XSCoreParamsKey).fewUops).map(_.U === uopsIssuedCnt).reduce(_ || _)
diff --git a/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala b/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala
index 27cd78e4fc4..62b4b6d61f9 100644
--- a/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala
+++ b/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala
@@ -6,6 +6,7 @@ import chisel3.util._
 import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import org.chipsalliance.cde.config.Parameters
 import utility.{PerfCCT, XSPerfAccumulate}
+import xiangshan.backend.Bundles.IQCancelSource
 import xiangshan.backend.datapath.DataConfig.FpData
 import xiangshan.backend.datapath.RdConfig._
 import xiangshan.backend.fu.FuType
@@ -140,14 +141,26 @@ class FltIssuePipe(
   XSPerfAccumulate("fma_src3_cancel_is1", is1FmaM4NoM2Cancel)
   XSPerfAccumulate("load_fma_src3_cancel_ex0", ex0LoadM4Cancel)
   XSPerfAccumulate("load_fma_src3_cancel_ex1", ex1LoadM4Cancel)
+  val is0LoadCancel = Wire(Vec(param.numRegSrc, Bool()))
   is0Resp.srcCancel.zipWithIndex.map { case (srcCancel, srcIdx) =>
+    is0LoadCancel(srcIdx) := is0.valid && ldWBPort.zip(ldCancelVecRegNext).map { case (wbIdx, ldCancel) =>
+      is0.bits.bypassSource(srcIdx).idx === wbIdx.U && is0.bits.bypassDelay(srcIdx) === BypassDelay.delay2 && ldCancel
+    }.reduce(_ || _)
     srcCancel := fltExuWBPort.zip(in.ex0RespFailLat1).map { case (wbIdx, ex0RespFail) =>
       is0.bits.bypassSource(srcIdx).idx === wbIdx.U && is0.bits.bypassDelay(srcIdx) === BypassDelay.delay0 && ex0RespFail
     }.reduce(_ || _) ||
-    is0.valid && ldWBPort.zip(ldCancelVecRegNext).map { case (wbIdx, ldCancel) =>
-      is0.bits.bypassSource(srcIdx).idx === wbIdx.U && is0.bits.bypassDelay(srcIdx) === BypassDelay.delay2 && ldCancel
-    }.reduce(_ || _) || (if (srcIdx == 2) is0FmaM4NoM2Cancel else false.B)
+    is0LoadCancel(srcIdx) || (if (srcIdx == 2) is0FmaM4NoM2Cancel else false.B)
+  }
+  is0Resp.debugCancelSource.foreach { source =>
+    val loadCancel = is0LoadCancel.asUInt.orR ||
+      (is0FmaM4NoM2Cancel && is0.bits.fmaSrc3LoadM4.get)
+    source := Mux(is0Resp.fail, Mux(loadCancel, IQCancelSource.ld, IQCancelSource.og0), IQCancelSource.none)
   }
+  is1Resp.debugCancelSource.foreach(_ := Mux(is1Resp.fail, IQCancelSource.ld, IQCancelSource.none))
+  // EX0 resource rejection uses the late issue-cancel class; the other EX0 and EX1 failures are load cancellations.
+  ex0Resp.debugCancelSource.foreach(_ := Mux(ex0Resp.fail,
+    Mux(ex0Resp.srcCancel.asUInt.orR, IQCancelSource.ld, IQCancelSource.og1), IQCancelSource.none))
+  ex1Resp.debugCancelSource.foreach(_ := Mux(ex1Resp.fail, IQCancelSource.ld, IQCancelSource.none))
   is1RespSrcCancelNext.zipWithIndex.map { case (srcCancel, srcIdx) =>
     srcCancel := is0.valid && ldWBPort.zip(ldCancelVec).map { case (wbIdx, ldCancel) =>
       is0.bits.bypassSource(srcIdx).idx === wbIdx.U && is0.bits.bypassDelay(srcIdx) === BypassDelay.delay1 && ldCancel
diff --git a/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala b/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
index 0d66f1cdc3a..96c186c8237 100644
--- a/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
@@ -5,16 +5,17 @@ import chisel3.experimental.BundleLiterals.AddBundleLiteralConstructor
 import chisel3.util._
 import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import org.chipsalliance.cde.config.Parameters
-import utility.{PerfCCT, SelectOne, XSPerfAccumulate}
+import utility.{PerfCCT, PerfCounterOptionsKey, SelectOne, XSPerfAccumulate}
 import xiangshan._
-import xiangshan.backend.Bundles.UopIdx
+import xiangshan.backend.Bundles.{IQCancelSource, TopdownIQInfo, UopIdx}
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.issue.{AgeDetector, NewAgeDetector}
 import xiangshan.backend.regfile.PregParams
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.float.FltIssueQueue._
 import xiangshan.backend.vector.IssueParam
-import xiangshan.backend.vector.VecIssueQueue.{Entry, Enq, Deq, Status, SrcStatus, BypassDelay}
+import xiangshan.backend.vector.VecIssueQueue
+import xiangshan.backend.vector.VecIssueQueue.{Enq, Deq, Status, SrcStatus, BypassDelay}
 import yunsuan.encoding.Opcode.Opcodes.FMacOpcode
 
 
@@ -197,13 +198,27 @@ class FltIssueQueue(
   private val fastEntryCancel = Wire(Vec(param.numFastEntry, Bool()))
   private val entryCancel: Seq[Bool] = enqEntryCancel ++ fastEntryCancel
   private val fltExuWBPort = param.backendParams.getFltRegionParam.issueParams.map(_.fpWbPortIds.head)
+  private val entryCancelSourceNext = Option.when(backendParams.debugEn)(Wire(Vec(param.numEntry, IQCancelSource())))
   for (((cancel, entry, srcCancel), entryIdx) <- entryCancel.lazyZip(entries).lazyZip(entrySrcCancel).zipWithIndex) {
-    cancel := Mux1H(Seq(
-      in.resps.is0(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 0.U),
-      in.resps.is1(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 1.U),
-      in.resps.ex0(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 2.U),
-      in.resps.ex1(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 3.U),
-      )) || entryFmaM4Cancel(entryIdx) || entryLoadM4NoM2Cancel(entryIdx) || entryLoadM4Cancel(entryIdx)
+    val status = entry.bits.status
+    val deqPortIdx = status.deqPortIdx
+    val issueFail = Seq(in.resps.is0(deqPortIdx), in.resps.is1(deqPortIdx),
+      in.resps.ex0(deqPortIdx), in.resps.ex1(deqPortIdx)).zipWithIndex.map { case (resp, timer) =>
+      status.issued && status.issuedTimer === timer.U && resp.fail
+    }
+    cancel := issueFail.reduce(_ || _) || entryFmaM4Cancel(entryIdx) ||
+      entryLoadM4NoM2Cancel(entryIdx) || entryLoadM4Cancel(entryIdx)
+    entry.bits.debugLastIssueCancelSource.foreach { _ =>
+      val pipeCancelSource = Mux1H(issueFail.zip(Seq(in.resps.is0(deqPortIdx), in.resps.is1(deqPortIdx),
+        in.resps.ex0(deqPortIdx), in.resps.ex1(deqPortIdx))).map { case (fail, resp) =>
+        fail -> resp.debugCancelSource.get
+      })
+      val loadCancel = entryLoadM4NoM2Cancel(entryIdx) || entryLoadM4Cancel(entryIdx)
+      val cancelSource = Mux(loadCancel, IQCancelSource.ld,
+        Mux(issueFail.reduce(_ || _), pipeCancelSource, IQCancelSource.og0))
+      entryCancelSourceNext.get(entryIdx) :=
+        Mux(entry.valid && status.issued && cancel, cancelSource, entry.bits.debugLastIssueCancelSource.get)
+    }
     srcCancel.zipWithIndex.map { case (srccancel, srcidx) =>
       val issuedSrcCancel =
         in.resps.is0(entry.bits.status.deqPortIdx).srcCancel(srcidx) && entry.bits.status.issued && entry.bits.status.issuedTimer === 0.U ||
@@ -264,6 +279,8 @@ class FltIssueQueue(
     enq.valid := inEnq.valid
     enq.bits.payload.fromEnq(inEnqBits)
     enq.bits.status.fromEnq(inEnqBits)
+    enq.bits.debugLastIssueCancelSource.foreach(_ := IQCancelSource.none)
+    enq.bits.perfLoadM4Woken.foreach(_ := false.B)
   }
 
   // NewAgeDetector can be used here, because the 2nd port has uop only if the 1st port has uop.
@@ -337,6 +354,7 @@ class FltIssueQueue(
   for (((etyKeepNext: ValidIO[Entry], ety: ValidIO[Entry]), enqIdx) <- (enqEntriesKeepNext lazyZip enqEntries).zipWithIndex) {
     // Connect all bundles by default
     etyKeepNext := ety
+    etyKeepNext.bits.debugLastIssueCancelSource.foreach(_ := entryCancelSourceNext.get(enqIdx))
     // Invalid the entry if it is issued successfully or is flushed
     etyKeepNext.valid := ety.valid && !enqEntrySuccess(enqIdx) && !enqEntryFlush(enqIdx) && !fastEntryEmptySel(enqIdx).valid
     // Change the connection of status
@@ -378,6 +396,7 @@ class FltIssueQueue(
   for (((etyKeepNext: ValidIO[Entry], ety: ValidIO[Entry]), fastIdx) <- (fastEntriesKeepNext lazyZip fastEntries).zipWithIndex) {
     // Connect all bundles by default
     etyKeepNext := ety
+    etyKeepNext.bits.debugLastIssueCancelSource.foreach(_ := entryCancelSourceNext.get(enqEntries.size + fastIdx))
     // Invalid the entry if it is issued successfully
     etyKeepNext.valid := ety.valid && !fastEntrySuccess(fastIdx) && !fastEntryFlush(fastIdx)
     // Change the connection of status
@@ -432,6 +451,28 @@ class FltIssueQueue(
   XSPerfAccumulate("fma_src3_issue_m4", PopCount(out.deq.map(d => d.valid && d.bits.fmaSrc3Wait.get === 2.U)))
   XSPerfAccumulate("fma_src3_issue_m4_d1", PopCount(out.deq.map(d => d.valid && d.bits.fmaSrc3Wait.get === 1.U)))
 
+  private val entryLoadM4PerfEvents = entries.zip(enqEntriesKeepNext ++ fastEntriesKeepNext).zipWithIndex.map {
+    case ((entry, keepNext), entryIdx) =>
+      // Include wakeup-to-issue in the same cycle. Unlike the functional M4
+      // timing state, this provenance survives M2 confirmation and entry moves.
+      // Ordinary M2/D1 wakeups and source cancellation take priority over M4.
+      val loadM4Wake = entryFmaM4LoadWake(entryIdx) && keepNext.bits.status.fmaSrc3Wait.get === 2.U
+      val woken = entry.bits.perfLoadM4Woken.getOrElse(false.B) || loadM4Wake
+      val valid = entry.valid && !entry.bits.status.robIdx.needFlush(in.flush)
+      val issue = valid && woken && entryDeqSel(entryIdx)
+      // Source cancellation also covers entries that have not issued yet.
+      // Merge all causes before counting, and retire the provenance on the
+      // first cancel so a later pipeline/IQ indication cannot count it again.
+      val cancel = valid && woken && (entryCancel(entryIdx) || entrySrcCancel(entryIdx).asUInt.orR)
+      val issued = entry.bits.status.issued || entryDeqSel(entryIdx)
+      keepNext.bits.perfLoadM4Woken.foreach(_ := woken && !cancel)
+      (issue, cancel && !issued, cancel && issued)
+  }
+  XSPerfAccumulate("load_fma_src3_m4_issue", PopCount(entryLoadM4PerfEvents.map(_._1)))
+  XSPerfAccumulate("load_fma_src3_m4_cancel_total", PopCount(entryLoadM4PerfEvents.map(e => e._2 || e._3)))
+  XSPerfAccumulate("load_fma_src3_m4_cancel_before_issue", PopCount(entryLoadM4PerfEvents.map(_._2)))
+  XSPerfAccumulate("load_fma_src3_m4_cancel_after_issue", PopCount(entryLoadM4PerfEvents.map(_._3)))
+
   private val deqPrevValid = RegInit(VecInit(Seq.fill(param.numDeq)(false.B)))
   private val deqPrevRobIdx = RegInit(VecInit(Seq.fill(param.numDeq)(0.U.asTypeOf(new RobPtr))))
   private val deqPrevChanelIdx = RegInit(VecInit(Seq.fill(param.numDeq)(0.U(log2Up(RenameWidth).W))))
@@ -495,6 +536,17 @@ class FltIssueQueue(
   out.canAccept := PopCount(fastEntries.map(!_.valid)) >= 2.U
   // Todo: optimize it
   out.validNum := PopCount(entries.map(_.valid))
+  out.debugEnqHasIssued.foreach(_ := enqEntries.map(e => e.valid && e.bits.status.issued).reduce(_ && _))
+  out.topdownIQInfoVec.foreach { infoVec =>
+    infoVec.zip(entries).foreach { case (info, entry) =>
+      info.valid := entry.valid
+      info.bits.robIdx := entry.bits.status.robIdx
+      info.bits.fuType := entry.bits.status.fuType
+      info.bits.srcReady := entry.bits.status.srcReady
+      info.bits.issued := entry.bits.status.issued
+      info.bits.cancelSource := entry.bits.debugLastIssueCancelSource.get
+    }
+  }
 
   private def handleSrcWakeUp(
     entryIdx              : Int,
@@ -672,6 +724,12 @@ object FltIssueQueue {
     lazy val module = new FltIssueQueue(this)
   }
 
+  class Entry(implicit p: Parameters, param: IssueParam) extends VecIssueQueue.Entry {
+    val debugLastIssueCancelSource = Option.when(param.backendParams.debugEn)(IQCancelSource())
+    // Track one load-M4 wakeup episode until cancellation or entry retirement.
+    val perfLoadM4Woken = Option.when(p(PerfCounterOptionsKey).enablePerfPrint)(Bool())
+  }
+
   class WbFuBusyTableReadBundle(implicit p: Parameters, param: IssueParam) extends XSBundle {
     private val intWbPortIds = param.intWbPortIds
     private val fpWbPortIds = param.fpWbPortIds
@@ -734,6 +792,8 @@ object FltIssueQueue {
     val canAccept: Bool = Bool()
 
     val validNum: UInt = UInt(log2Ceil(param.numEntry + 1).W)
+    val debugEnqHasIssued = Option.when(backendParams.debugEn)(Bool())
+    val topdownIQInfoVec = Option.when(backendParams.debugEn)(Vec(param.numEntry, ValidIO(new TopdownIQInfo())))
   }
 
   def connectWbFuBusyTableIn(
@@ -803,6 +863,7 @@ object FltIssueQueue {
     val fail = Bool()
     val success = Bool()
     val srcCancel = Vec(param.numRegSrc, Bool())
+    val debugCancelSource = Option.when(backendParams.debugEn)(IQCancelSource())
   }
 
   class InResp(implicit p: Parameters, param: IssueParam) extends XSBundle {
diff --git a/src/main/scala/xiangshan/backend/float/FltRegionModule.scala b/src/main/scala/xiangshan/backend/float/FltRegionModule.scala
index 7cd682dd9c0..13a4d31380d 100644
--- a/src/main/scala/xiangshan/backend/float/FltRegionModule.scala
+++ b/src/main/scala/xiangshan/backend/float/FltRegionModule.scala
@@ -20,11 +20,13 @@ import chisel3.util._
 import difftest.{DiffPhyFpRegState, DifftestModule}
 import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import org.chipsalliance.cde.config.Parameters
+import difftest.plugin.topdown.TopdownIQInfoCollect
 import xiangshan._
-import xiangshan.backend.Bundles.IssueQueueDeqOg1Payload
+import xiangshan.backend.Bundles.{IssueQueueDeqOg1Payload, TopdownIQExtendedInfo, connectSamePort}
 import xiangshan.backend.datapath.DataConfig._
 import xiangshan.backend.datapath.{FpRFReadArbiter, RFRdArbParams}
 import xiangshan.backend.fu.fpu.Bundles.Frm
+import xiangshan.backend.fu.FuType
 import xiangshan.backend.regfile.FpRegFile
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.float.FltRegionModule._
@@ -318,13 +320,12 @@ class FltRegionImp(
 
   out.toDispatch.IQValidNumVec := issueQueues.filterNot(_.param.hasVStd).map(_.out.validNum)
   out.toDispatch.debug.foreach(_.IQValidNumVec := issueQueues.filterNot(_.param.hasVStd).map(_.out.validNum))
-  out.toDispatch.debug.foreach(_.IQEnqHasIssuedVec.foreach(_ := 0.U))
+  out.toDispatch.debug.foreach(_.IQEnqHasIssuedVec := issueQueues.filterNot(_.param.hasVStd).map(_.out.debugEnqHasIssued.get))
   for ((iq, i) <- issueQueues.filterNot(_.param.hasVStd).zipWithIndex) {
     out.toDispatch.canAccept(i).foreach(_ := iq.out.canAccept)
   }
-  // TODO
-  out.toDispatch.debugIQValidNumVec.foreach(_ := 0.U.asTypeOf(out.toDispatch.debugIQValidNumVec.get))
-  out.toDispatch.debugIQEnqHasIssuedVec.foreach(_ := 0.U.asTypeOf(out.toDispatch.debugIQEnqHasIssuedVec.get))
+  out.toDispatch.debugIQValidNumVec.foreach(_ := issueQueues.map(_.out.validNum))
+  out.toDispatch.debugIQEnqHasIssuedVec.foreach(_ := issueQueues.map(_.out.debugEnqHasIssued.get))
   out.toDispatch.wakeUpFp := fpWbM2WakeupToDispatch
   out.toDispatch.wakeUpFpIs1Lat := fpWbM2WakeUpIs1Lat
   val wakeupF2I = Wire(new FltWakeUpBundle(backendParams.intPregParams))
@@ -383,7 +384,58 @@ class FltRegionImp(
   }
   out.toVecRegion.wb0 := fpWbDataPath.out.wb0.map(_.data)
   out.toRob.debugIQDeqRobIdxVec.foreach(_ := 0.U.asTypeOf(out.toRob.debugIQDeqRobIdxVec.get))
-  out.toTopDownMod := 0.U.asTypeOf(out.toTopDownMod)
+  val issuedLastCycle = issueQueues.flatMap(_.out.deq).map(deq => RegNext(deq.valid, false.B))
+  out.toTopDownMod.uopTopDown.uopsIssued := issuedLastCycle.reduce(_ || _)
+  out.toTopDownMod.uopTopDown.uopsIssuedCnt := PopCount(issuedLastCycle)
+  out.toTopDownMod.uopTopDown.noStoreIssued := true.B
+
+  if (backendParams.debugEn) {
+    val topdownIQInfoVec = issueQueues.flatMap(_.out.topdownIQInfoVec.get)
+    val configuredEntryNum = param.issueParams.map(_.numEntries).sum
+    val physicalEntryNum = param.issueParams.map(_.numEntry).sum
+    require(param.issueParams.forall(iq => iq.numEntries >= iq.numEntry))
+    require(topdownIQInfoVec.size == physicalEntryNum)
+    require(out.topdownIQInfoVec.get.size == configuredEntryNum)
+
+    // The new FP IQ has no slow-entry storage; keep its configured ROB slots invalid.
+    val topdownIQInfoCollect = Module(new TopdownIQInfoCollect(physicalEntryNum))
+    val allIssueParams = backendParams.allIssueParams.filter(_.StdCnt == 0)
+    val allFuConfigs = allIssueParams.flatMap(_.exuBlockParams.flatMap(_.fuConfigs)).distinct.sortBy(_.fuType.id)
+    val fuConfigsInIssueParams = allIssueParams.map(_.allExuParams.flatMap(_.fuConfigs).toSet)
+    val fuMapPipelineNum = allFuConfigs.map { fu =>
+      val iqCount = fuConfigsInIssueParams.count(_.contains(fu))
+      (if (fu.fuType == FuType.stu) iqCount * 2 else iqCount).asUInt
+    }
+    topdownIQInfoCollect.io.in.zip(topdownIQInfoVec).foreach { case (sink, source) =>
+      sink.valid := source.valid
+      sink.robIdx := source.bits.robIdx.value
+      sink.robFlag := source.bits.robIdx.flag
+      sink.srcReady := source.bits.srcReady
+      sink.pipeNum := Mux1H(allFuConfigs.zip(fuMapPipelineNum).map { case (fu, count) =>
+        source.bits.fuType(fu.fuType.id) -> count
+      })
+      sink.cancelSource := source.bits.cancelSource
+      sink.futype := OHToUInt(source.bits.fuType)
+      sink.issued := source.bits.issued
+    }
+    val extendedInfo = out.topdownIQInfoVec.get
+    var configuredOffset = 0
+    var physicalOffset = 0
+    for (iq <- issueQueues) {
+      for (entryIdx <- 0 until iq.param.numEntry) {
+        val sink = extendedInfo(configuredOffset + entryIdx)
+        val source = iq.out.topdownIQInfoVec.get(entryIdx)
+        sink.valid := source.valid
+        connectSamePort(sink.bits, source.bits)
+        sink.bits.idealIssueTime := topdownIQInfoCollect.io.out(physicalOffset + entryIdx).idealIssueTime
+      }
+      for (entryIdx <- iq.param.numEntry until iq.param.numEntries) {
+        extendedInfo(configuredOffset + entryIdx) := 0.U.asTypeOf(ValidIO(new TopdownIQExtendedInfo))
+      }
+      configuredOffset += iq.param.numEntries
+      physicalOffset += iq.param.numEntry
+    }
+  }
   out.fpWb := fpWbDataPath.out.wb0
 
   require(
@@ -553,6 +605,7 @@ object FltRegionModule {
     val toTopDownMod = new Bundle {
       val uopTopDown = new UopTopDown
     }
+    val topdownIQInfoVec = Option.when(backendParams.debugEn)(Vec(param.issueParams.map(_.numEntries).sum, ValidIO(new TopdownIQExtendedInfo)))
     val gpWbNext: MixedVec[MixedVec[Exu.ToRf]] = param.genExuToRfBundle(backendParams.intPregParams)
     val fpWbNext: MixedVec[MixedVec[Exu.ToRf]] = param.genExuToRfBundle(backendParams.fpPregParams)
 
diff --git a/src/main/scala/xiangshan/backend/rob/Rob.scala b/src/main/scala/xiangshan/backend/rob/Rob.scala
index 37426ecf16c..98baa2a6859 100644
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -2101,7 +2101,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
         robEntries(i).topdownCancelTimeVec.foreach(_.zipWithIndex.foreach{ case (cancelTime, index) =>
           val cancelMatch = topdownCancelSrcUpdate === index.asUInt
           cancelTime := Mux(hasWriteBack, 0.U,
-            Mux(topdownCanceled && cancelMatch, robEntries(i).topdownCancelTimeVec.get(index) + robEntries(i).topdownLastIssueTime.get,
+            Mux(topdownCanceled && cancelMatch, robEntries(i).topdownCancelTimeVec.get(index) + robEntries(i).topdownLastIssueTime.get + 1.U,
               robEntries(i).topdownCancelTimeVec.get(index) +& (cancelMatch & topdownCancelTimeUpdate)))
         })
       }
@@ -2144,7 +2144,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
       val cancelTimeVec = deqEntry.topdownCancelTimeVec.get
       val cancelTimeFixVec = deqEntry.topdownCancelTimeFixVec.get
       val fixedCancelTimeVec = cancelTimeVec.zip(cancelTimeFixVec).map{ case (time, fix) =>
-        Mux(time < fix, 0.U, time - fix)
+        Mux(time < fix, 0.U, Mux((time === fix) && time.orR, 1.U, time - fix))
       }
       val maxCancelTime = fixedCancelTimeVec.reduce{ (a,b) => Mux(a > b, a, b)}
       val maxCancelTimeVec = VecInit(fixedCancelTimeVec.map(_ === maxCancelTime)).asUInt
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
index 3fec52b97ca..88637f65564 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
@@ -6,7 +6,9 @@ import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import org.chipsalliance.cde.config.Parameters
 import utility._
 import xiangshan._
+import xiangshan.TopDownCounters._
 import xiangshan.backend.Bundles._
+import xiangshan.backend.{PipelineStallReason, StoreBubbleReason}
 import xiangshan.backend.decode.isa.Extensions._
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.vector.Bundles.{Vl, Vstart}
@@ -37,9 +39,11 @@ class DecodeStageImp(
 
   val stallReason = IO(new Bundle {
     val in = Flipped(new StallReasonIO(DecodeWidth))
-    val out = new StallReasonIO(DecodeWidth)
+    val out = new StallReasonIO(RenameWidth)
   })
 
+  require(DecodeWidth == RenameWidth)
+
   // io alias
   private val outReadys = out.uop.map(_.ready)
   private val inValids  = in.mop.map(_.valid)
@@ -217,8 +221,58 @@ class DecodeStageImp(
   }
 
   out.toFrontend.canAccept := !in.redirect.valid && out.uop.head.ready
+  dontTouch(out.toFrontend.canAccept)
+
+  val inValidVec = in.mop.map(_.valid)
+  val inReadyVec = in.mop.map(_.ready)
+  val outFireVec = out.uop.map(_.ready).zip(in.toRenameValid).map { case (ready, valid) => ready && valid }
+  val outAllFire = outFireVec.zip(in.toRenameValid).map { case (fire, valid) => !valid || fire }.reduce(_ && _)
+  val outHasValidAllFire = in.toRenameValid.reduce(_ || _) && outAllFire
+
+  val frontendStall = !inValidVec.reduce(_ || _)
+  val frontendBubble = !inValidVec.reduce(_ && _) && !frontendStall
+  val decodeStall = !inReadyVec.head
+  val debugRedirect = RegEnable(in.redirect.bits, in.redirect.valid)
+  val decodeStallReason = MuxCase(BackendOtherCoreStall.id.U, Seq(
+    (in.isResumeVType && debugRedirect.debugIsCtrl) -> ControlRecoveryStall.id.U,
+    (in.isResumeVType && debugRedirect.debugIsMemVio) -> MemVioRecoveryStall.id.U,
+    in.isResumeVType -> OtherRecoveryStall.id.U,
+  ))
+  val redirectReason = MuxCase(OtherRedirectStall.id.U, Seq(
+    in.redirect.bits.debugIsCtrl -> ControlRedirectStall.id.U,
+    in.redirect.bits.debugIsMemVio -> MemVioRedirectStall.id.U,
+  ))
 
-  stallReason.out.reason := stallReason.in.reason
+  for (i <- 0 until RenameWidth) {
+    val frontendReason = Mux(
+      stallReason.in.reason(i) === NoStall.id.U,
+      FrontendOtherCoreStall.id.U,
+      stallReason.in.reason(i)
+    )
+    val bubbleStore = Module(new StoreBubbleReason(log2Ceil(NumStallReasons.id)))
+    // A buffered UOP tail can leave output slots empty even when all MOP inputs are empty.
+    val bufferedUopTail = frontendStall && outValid && !out.uop(i).valid
+    bubbleStore.io.bubbleValid := !inValidVec(i) && (frontendBubble || bufferedUopTail)
+    bubbleStore.io.bubbleReason := frontendReason
+    bubbleStore.io.redirect := in.redirect.valid
+    bubbleStore.io.reasonFire := outHasValidAllFire && !decodeStall
+
+    val reasonPipe = Module(new PipelineStallReason(log2Ceil(NumStallReasons.id)))
+    reasonPipe.io.rightFire := outFireVec(i)
+    reasonPipe.io.rightHasFire := outHasValidAllFire
+    reasonPipe.io.prePipeStall := frontendStall
+    reasonPipe.io.prePipeStallReason := frontendReason
+    reasonPipe.io.prePipeBubble := bubbleStore.io.outReasonValid
+    reasonPipe.io.prePipeBubbleReason := bubbleStore.io.outReason
+    reasonPipe.io.redirect := in.redirect.valid
+    reasonPipe.io.redirectReason := redirectReason
+    reasonPipe.io.currentPipeStall := decodeStall
+    reasonPipe.io.currentPipeStallReason := decodeStallReason
+    reasonPipe.io.currentPipeBubble := false.B
+    reasonPipe.io.currentPipeBubbleReason := NoStall.id.U
+
+    stallReason.out.reason(i) := reasonPipe.io.outReason
+  }
 
   val perfEvents = Seq()
   generatePerfEvent()
@@ -227,6 +281,8 @@ class DecodeStageImp(
 object DecodeStage {
   class In(implicit p: Parameters) extends XSBundle {
     val redirect = Input(ValidIO(new Redirect))
+    val isResumeVType = Input(Bool())
+    val toRenameValid = Input(Vec(RenameWidth, Bool()))
 
     // The ready of mop means this mop is accepted by DecodeStage
     // Ready signal depends on valid
```
