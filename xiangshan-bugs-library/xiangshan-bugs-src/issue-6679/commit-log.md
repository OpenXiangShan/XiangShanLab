# Commit Log
- Issue: #6679
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6679
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6679
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6679
- Changed files: 9
- Additions: 354
- Deletions: 28

## Files
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/Region.scala`
- `src/main/scala/xiangshan/backend/float/FltExu.scala`
- `src/main/scala/xiangshan/backend/float/FltIssuePipe.scala`
- `src/main/scala/xiangshan/backend/float/FltIssueQueue.scala`
- `src/main/scala/xiangshan/backend/float/FltRegionModule.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/FMUL.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`
- `src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index b50a06385da..633ea2f65d2 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -397,6 +397,11 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   fpRegion.in.fromIntRegion.fpWbM3Wakeup.head.wen := intRegion.io.cross.I2FWakeupOut.get.valid && intRegion.io.cross.I2FWakeupOut.get.bits.fpWen
   fpRegion.in.fromIntRegion.fpWbM3Wakeup.head.pdest := intRegion.io.cross.I2FWakeupOut.get.bits.pdest
   fpRegion.in.fromIntRegion.fpWbM3Wakeup.head.loadDependency := 0.U.asTypeOf(fpRegion.in.fromIntRegion.fpWbM3Wakeup.head.loadDependency)
+  fpRegion.in.fromIntRegion.loadFpWbM4Wakeup.zip(intRegion.io.loadFpWbM4Wakeup.get).foreach {
+    case (sink, source) =>
+      sink.valid := source.valid
+      sink.bits := source.bits
+  }
   fpRegion.fromIntIQ <> intRegion.io.intIQOut.get
   fpRegion.in.fromIntRegion.fromIntIQDeqOg1Payload <> intRegion.io.intIQDeqOg1PayloadOut.get
   fpRegion.in.fromVecRegion := vecRegion.out.toFltRegion
diff --git a/src/main/scala/xiangshan/backend/Region.scala b/src/main/scala/xiangshan/backend/Region.scala
index 3676104b2cc..8822904fdbf 100644
--- a/src/main/scala/xiangshan/backend/Region.scala
+++ b/src/main/scala/xiangshan/backend/Region.scala
@@ -526,6 +526,12 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
     }
     val toMem = Wire(io.toMemExu.get.cloneType)
     io.toMemExu.get <> toMem
+    // A load which writes the FP register file can wake an FMA src2 four
+    // cycles before its normal s3 writeback. Capture the event at the OG1 to
+    // memory-pipeline transfer below, rather than inferring it from the
+    // integer IQ deq interface (which is an earlier OG0/deqDelay stage).
+    val loadM4Candidates: Array[Seq[(Bool, UInt)]] =
+      Array.fill[Seq[(Bool, UInt)]](backendParams.getFpRfWriteSize)(Seq.empty)
     val firstMemExu = bypassNetwork.io.toExus.int.indexWhere(x => x.map(xx => xx.bits.params.isMemExeUnit).reduce(_ || _))
     println(s"[Regin_int] firstMemExu = $firstMemExu")
     for (i <- toMem.indices) {
@@ -534,6 +540,13 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
         val shouldLdCancel = LoadShouldCancel(toMemExuInput.bits.ctrl.loadDependency, io.ldCancel)
         toMemExuInput.ready := true.B
         val toMemValidAfterCancel = toMemExuInput.valid && !(toMemExuInput.bits.robIdx.needFlush(flushCopyRegVec.last) || shouldLdCancel)
+        val exuParams = toMemExuInput.bits.params
+        if (exuParams.hasLoadFu && exuParams.writeFpRf) {
+          val fpPort = exuParams.getFpWBPort.get.port
+          val fpWen = toMemExuInput.bits.ctrl.fpWen.getOrElse(false.B)
+          loadM4Candidates(fpPort) = loadM4Candidates(fpPort) :+
+            ((toMemExuInput.fire && toMemValidAfterCancel && fpWen, toMemExuInput.bits.toRF.pdest))
+        }
         toMem(i)(j).valid := RegNext(toMemValidAfterCancel)
         toMem(i)(j).bits := RegNext(toMemExuInput.bits)
         if (toMem(i)(j).bits.params.hasLoadFu){
@@ -562,6 +575,17 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
         }
       }
     }
+    io.loadFpWbM4Wakeup.get.zip(loadM4Candidates).foreach { case (wakeup, candidates) =>
+      if (candidates.nonEmpty) {
+        wakeup.valid := candidates.map(_._1).foldLeft(false.B)(_ || _)
+        wakeup.bits := Mux1H(candidates.map { case (valid, pdest) => valid -> pdest })
+        assert(PopCount(candidates.map(_._1)) <= 1.U,
+          "multiple load M4 wakeups targeting one FP write port")
+      } else {
+        wakeup.valid := false.B
+        wakeup.bits := 0.U
+      }
+    }
     io.exuOut.flatten.zip((exuBlock.io.out ++ io.memIntWriteback.get).flatten).map { case (sink, source) =>
       sink.valid := source.valid
       sink.bits := source.bits
@@ -970,6 +994,11 @@ class RegionIO(val params: SchdBlockParams)(implicit p: Parameters) extends XSBu
   val wakeupFromF2I = Option.when(params.isIntSchd)(Flipped(ValidIO(new IssueQueueIQWakeUpBundle(params.backendParam.getExuIdxF2I, params.backendParam))))
   val cross = new ExuCrossRegion(params)
   val toMemExu = Option.when(params.isIntSchd || params.isVecSchd)(params.genNewExuInputBundle(DecoupledIO(_), _.hasMemFu))
+  // Accepted OG1 load transfers which write an FP physical register. The
+  // vector is indexed by the global FP register-file write port.
+  val loadFpWbM4Wakeup = Option.when(params.isIntSchd)(
+    Output(Vec(backendParams.getFpRfWriteSize, ValidIO(UInt(backendParams.fpPregParams.addrWidth.W))))
+  )
   //to Mem, wake up LoadQueueReplay
   val wakeupToLRQ = Option.when(params.isIntSchd)(intSchdParam.genMemWakeupLRQBundle)
   val wakeupToLRQCancel = Option.when(params.isIntSchd)(intSchdParam.genMemWakeupCancelBundle)
diff --git a/src/main/scala/xiangshan/backend/float/FltExu.scala b/src/main/scala/xiangshan/backend/float/FltExu.scala
index be072d46ce4..57926297004 100644
--- a/src/main/scala/xiangshan/backend/float/FltExu.scala
+++ b/src/main/scala/xiangshan/backend/float/FltExu.scala
@@ -27,6 +27,7 @@ import xiangshan.backend.float.FltIssueQueue.FltWakeUpBundle
 import xiangshan.mem.{SqPtr, StoreQueueDataWrite}
 import yunsuan.vector.Common.{SewOH, VSew, _}
 import yunsuan.vector.v2.MergeUnit
+import utility.XSPerfAccumulate
 
 class FltExu(val param: ExuParam)(implicit val p: Parameters) extends Module with HasXSParameter {
   override def desiredName: String = param.name
@@ -49,6 +50,22 @@ class FltExu(val param: ExuParam)(implicit val p: Parameters) extends Module wit
     VecInit.fill(numOfEx)(ValidIO(new Exu.ExStage(param)).Lit(_.valid -> false.B))
   )
 
+  // A load-M4 consumer can already be inside this execution pipe when the
+  // load reaches s3 and asserts ldCancel.  Keep this cancellation path
+  // separate from the ordinary FMA/FMUL M4 confirmation protocol: only a
+  // source explicitly tagged as load-produced M4 is killed here.
+  private val ldWBPort = param.backendParams.getIntRegionParam.issueParams
+    .filter(_.hasLdu).map(_.fpWbPortIds.head)
+  private def loadM4Cancel(uop: Exu.InUop): Bool = {
+    // The marker survives the ordinary load M2 wakeup.  fmaSrc3Wait is only
+    // the FMUL1 bypass selector and may already be zero when s3 cancels.
+    val tagged = uop.bypassCtrl.fmaSrc3LoadM4.get
+    val matches = ldWBPort.zip(in.ldCancel).map { case (wbIdx, cancel) =>
+      uop.bypassCtrl.bypassSource(2).idx === wbIdx.U && cancel
+    }
+    tagged && (if (matches.nonEmpty) matches.reduce(_ || _) else false.B)
+  }
+
   val inEx = Wire(ValidIO(new Exu.ExStage(param)))
   inEx.valid := in.uop.valid
   inEx.bits :<#= in.uop.bits
@@ -57,6 +74,12 @@ class FltExu(val param: ExuParam)(implicit val p: Parameters) extends Module wit
   ex.zip(inEx +: ex).zipWithIndex.foreach {
     case ((sink: ValidIO[Exu.ExStage], source: ValidIO[Exu.ExStage]), stageIdx) =>
       sink.valid := source.valid && !source.bits.ctrl.robIdx.needFlush(in.flush)
+      if (stageIdx == 1) {
+        sink.valid := source.valid && !source.bits.ctrl.robIdx.needFlush(in.flush) && !(loadM4Cancel(source.bits) && source.bits.bypassCtrl.fmaSrc3Wait.get === 1.U)
+      }
+      else if (stageIdx == 2) {
+        sink.valid := source.valid && !source.bits.ctrl.robIdx.needFlush(in.flush) && !(loadM4Cancel(source.bits) && source.bits.bypassCtrl.fmaSrc3Wait.get === 2.U)
+      }
       when(source.valid) {
         sink.bits := source.bits
         if (stageIdx == 0) {
@@ -70,13 +93,24 @@ class FltExu(val param: ExuParam)(implicit val p: Parameters) extends Module wit
   )
   dontTouch(exFadd)
   val fmulToFadd = fus.find(_.cfg.isFmul).get.out.FmulToFadd.get
-  exFadd(0).valid := fmulToFadd.valid || inEx.valid && FuType.isFalu(inEx.bits.ctrl.fuType)
-  when(fmulToFadd.valid){
+  val fmul1Src3Wait = ex(1).bits.bypassCtrl.fmaSrc3Wait.get
+  val fmul1Src3Port = ex(1).bits.bypassCtrl.bypassSource(2).idx(log2Ceil(backendParams.getFpRfWriteSize) - 1, 0)
+  // An M4-issued consumer reaches fmul1 alongside the producer's wb0Next.
+  // Issuing one cycle later instead uses wb0; ordinary issues retain src2S1.
+  val fmul1Src3 = Mux(fmul1Src3Wait === 2.U, in.fpWb0Next(fmul1Src3Port),
+    Mux(fmul1Src3Wait === 1.U, in.fpWb0(fmul1Src3Port), fmulToFadd.src2))
+  XSPerfAccumulate("fma_src3_fmul1_bypass", fmulToFadd.valid && fmul1Src3Wait =/= 0.U)
+  val fmulToFaddLoadM4Cancel = ex(1).valid && loadM4Cancel(ex(1).bits) && ex(1).bits.bypassCtrl.fmaSrc3Wait.get === 2.U
+  val fmulToFaddValid = fmulToFadd.valid && !ex(1).bits.ctrl.robIdx.needFlush(in.flush) && !fmulToFaddLoadM4Cancel
+  exFadd(0).valid := fmulToFaddValid || inEx.valid && FuType.isFalu(inEx.bits.ctrl.fuType)
+  when(fmulToFaddValid){
     exFadd(0).bits.data.src(0) := fmulToFadd.fpA
-    exFadd(0).bits.data.src(1) := fmulToFadd.src2
+    exFadd(0).bits.data.src(1) := fmul1Src3
     exFadd(0).bits.ctrl := ex(1).ctrl
+    exFadd(0).bits.bypassCtrl := ex(1).bypassCtrl
     exFadd(0).bits.fuSel := VecInit(param.fuConfigs.map(_.isFAlu.B))
     exFadd(0).bits.ctrl.latency := 1.U
+    exFadd(0).bits.debug.foreach(_ := ex(1).bits.debug.get)
   }.elsewhen(inEx.valid) {
     exFadd(0).bits := inEx.bits
     exFadd(0).bits.data.src := bypass.out.src
@@ -115,8 +149,8 @@ class FltExu(val param: ExuParam)(implicit val p: Parameters) extends Module wit
       fu.in.frm.foreach(_ := 0.U) // frm is in ctrl and in is1Next
       if (fu.cfg.isFAlu) {
         val fmulToFadd = fus.find(_.cfg.isFmul).get.out.FmulToFadd.get
-        fu.in.FmulToFadd.get.valid := RegNext(fmulToFadd.valid)
-        fu.in.FmulToFadd.get.bits := RegNext(Mux(fmulToFadd.valid, fmulToFadd.bits, 0.U.asTypeOf(fmulToFadd.bits)))
+        fu.in.FmulToFadd.get.valid := RegNext(fmulToFaddValid)
+        fu.in.FmulToFadd.get.bits := RegNext(Mux(fmulToFaddValid, fmulToFadd.bits, 0.U.asTypeOf(fmulToFadd.bits)))
         fu.in.ex.zip(exFadd).foreach { case (sink, soure) =>
           sink.valid := soure.valid
           sink.bits <#=: soure.bits
@@ -186,6 +220,9 @@ object FltExu {
   class In(val param: ExuParam)(implicit p: Parameters) extends XSBundle {
     val flush = ValidIO(new Redirect)
     val uop = ValidIO(new Exu.InUop(param))
+    // Raw load-cancel pulse.  Unlike the delayed IQ cancel, this is needed
+    // while a load-M4 consumer is already in the execution pipe.
+    val ldCancel = Vec(backendParams.LdExuCnt, Bool())
     val frm = Option.when(param.readFrm)(Frm())
     val fpRdData = Vec(param.numRegSrc, UInt(XLEN.W))
     val fpWb0Next = Vec(backendParams.getFpRfWriteSize, UInt(XLEN.W))
diff --git a/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala b/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala
index 666d9918582..cf4ced14452 100644
--- a/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala
+++ b/src/main/scala/xiangshan/backend/float/FltIssuePipe.scala
@@ -5,7 +5,7 @@ import chisel3.experimental.BundleLiterals.AddBundleLiteralConstructor
 import chisel3.util._
 import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import org.chipsalliance.cde.config.Parameters
-import utility.PerfCCT
+import utility.{PerfCCT, XSPerfAccumulate}
 import xiangshan.backend.datapath.DataConfig.{FpData, IntData, VecData}
 import xiangshan.backend.datapath.RdConfig._
 import xiangshan.backend.fu.{FuConfig, FuType}
@@ -17,7 +17,7 @@ import xiangshan.backend.vector.VecIssueQueue
 import xiangshan.backend.vector.datapath.VecImmExtractor
 import xiangshan.backend.vector.ExuParam
 import xiangshan.backend.vector.fu.VecFuConfig
-import xiangshan.backend.float.FltIssueQueue.FltWakeUpBundle
+import xiangshan.backend.float.FltIssueQueue.{FltEarlyWakeUpBundle, FltWakeUpBundle}
 import xiangshan.backend.float.FltIssueQueue.FltRespBundle
 import xiangshan.backend.vector.Exu
 import xiangshan.backend.vector.IssuePipe.{RfReadAddrBundle, RfReadDataBundle}
@@ -25,6 +25,7 @@ import xiangshan.backend.vector.VecIssueQueue.{BypassDelay, RespBundle, WakeUpBu
 import xiangshan.mem.StoreQueueDataWrite
 import xiangshan.{HasXSParameter, LoadCancelIO, Redirect, XSBundle}
 import xiangshan.backend.vector.Decoder.DecodeFields.VecDecodeChannel.{Frm => VecFrm}
+import yunsuan.encoding.Opcode.Opcodes.FMacOpcode
 
 class FltIssuePipe(
   override val wrapper: FltIssuePipe.LazyMod
@@ -46,6 +47,8 @@ class FltIssuePipe(
   val is1    : ValidIO[VecIssueQueue.Deq] = RegInit(chiselTypeOf(is0Next).Lit(_.valid -> false.B))
   val ex0Next: ValidIO[Exu.InUop]         = Wire(ValidIO(new Exu.InUop(param)))
   val ex0    : ValidIO[Exu.InUop]         = RegInit(ValidIO(new Exu.InUop(param)).Lit(_.valid -> false.B))
+  val ex0Deq : ValidIO[VecIssueQueue.Deq] = RegInit(chiselTypeOf(is0Next).Lit(_.valid -> false.B))
+  val ex1Deq : ValidIO[VecIssueQueue.Deq] = RegInit(chiselTypeOf(is0Next).Lit(_.valid -> false.B))
 
   dontTouch(is0Next)
   dontTouch(is0)
@@ -57,6 +60,7 @@ class FltIssuePipe(
   val is0Resp = out.is0Resp
   val is1Resp = out.is1Resp
   val ex0Resp = out.ex0Resp
+  val ex1Resp = out.ex1Resp
 
   is0.bits.debug.foreach(x => PerfCCT.updateInstPos(x.seqNum, PerfCCT.InstPos.AtIssueArb.id.U, is0.valid, clock, reset))
   is1.bits.debug.foreach(x => PerfCCT.updateInstPos(x.seqNum, PerfCCT.InstPos.AtIssueReadReg.id.U, is1.valid, clock, reset))
@@ -94,28 +98,71 @@ class FltIssuePipe(
   val ex0RespSrcCancelNext = Wire(Vec(param.numRegSrc, Bool()))
   val ex0RespFail = RegInit(false.B)
   val ex0RespSuccess = RegInit(false.B)
+  val ex0LoadM4Cancel = Wire(Bool())
   ex0RespSrcCancel := ex0RespSrcCancelNext
   ex0RespFail := is1.valid && ex0RespSrcCancelNext.reduce(_ || _)
   out.ex0RespFailLat1Next := is1.valid && is1.bits.latency === 1.U && ex0RespSrcCancelNext.reduce(_ || _)
   ex0RespSuccess := ex0Next.valid && !ex0RespSrcCancelNext.reduce(_ || _)
   val exu: FltExu = Module(new FltExu(param))
   val fdivEx0Fail = if (exu.out.outFuBusy.nonEmpty) ex0.valid && FuType.isFdiv(ex0.bits.ctrl.fuType) && exu.out.outFuBusy.get.head else false.B
-  ex0Resp.fail := ex0RespFail || fdivEx0Fail
-  ex0Resp.success := ex0RespSuccess && !fdivEx0Fail
-  ex0Resp.srcCancel := ex0RespSrcCancel
+  ex0Resp.fail := ex0RespFail || fdivEx0Fail || ex0LoadM4Cancel
+  ex0Resp.success := ex0RespSuccess && !fdivEx0Fail && !ex0LoadM4Cancel && !(ex0Deq.bits.fmaSrc3LoadM4.get && ex0Deq.bits.fmaSrc3Wait.get === 2.U)
+  ex0Resp.srcCancel := VecInit(ex0RespSrcCancel.zipWithIndex.map { case (cancel, srcIdx) =>
+    if (srcIdx == 2) cancel || ex0LoadM4Cancel else cancel
+  })
   val ldCancelVec = VecInit(in.ldCancel.map(_.ld2Cancel))
   val ldCancelVecRegNext = RegNext(ldCancelVec) // for issue and ldCancel at same cycle in IQ
   val ldWBPort = param.backendParams.getIntRegionParam.issueParams.filter(_.hasLdu).map(_.fpWbPortIds.head)
   println(s"ldWBPort = $ldWBPort")
   val fltExuWBPort = param.backendParams.getFltRegionParam.issueParams.map(_.fpWbPortIds.head)
   println(s"fltExuWBPort = $fltExuWBPort")
+  private def isLoadM4IS0(loadM4: Bool, wait: UInt): Bool = loadM4 && wait === 1.U
+  private def isLoadM4IS1(loadM4: Bool, wait: UInt): Bool = loadM4 && wait === 2.U
+  private def loadM4Cancel(sourceIdx: UInt, cancelVec: Seq[Bool]): Bool = {
+    val matches = ldWBPort.zip(cancelVec).map { case (wbIdx, cancel) =>
+      sourceIdx === wbIdx.U && cancel
+    }
+    if (matches.nonEmpty) matches.reduce(_ || _) else false.B
+  }
+  private def src3M2Confirmed(uop: VecIssueQueue.Deq): Bool = {
+    val wake = in.fpWbM2Vec(uop.bypassSource(2).idx(log2Ceil(backendParams.getFpRfWriteSize) - 1, 0))
+    wake.wen && wake.pdest === uop.psrc(2)
+  }
+  // M4 is two cycles ahead of M2. A consumer issued at M4 reaches is1
+  // when M2 is due; one issued a cycle later reaches is0 on that cycle.
+
+  ex0Deq.valid := ex0Next.valid
+  ex0Deq.bits := is1.bits
+  ex1Deq.valid := ex0Deq.valid && !ex0Resp.fail
+  ex1Deq.bits := ex0Deq.bits
+
+  val is0FmaM4NoM2Cancel = is0.valid && is0.bits.fmaSrc3Wait.get === 1.U && !src3M2Confirmed(is0.bits)
+  val is1FmaM4NoM2Cancel = is1.valid && is1.bits.fmaSrc3Wait.get === 2.U && !src3M2Confirmed(is1.bits)
+  ex0LoadM4Cancel := ex0Deq.valid && isLoadM4IS0(ex0Deq.bits.fmaSrc3LoadM4.get, ex0Deq.bits.fmaSrc3Wait.get) && loadM4Cancel(ex0Deq.bits.bypassSource(2).idx, ldCancelVec)
+  val ex1LoadM4Cancel = ex1Deq.valid && isLoadM4IS1(ex1Deq.bits.fmaSrc3LoadM4.get, ex1Deq.bits.fmaSrc3Wait.get) && loadM4Cancel(ex1Deq.bits.bypassSource(2).idx, ldCancelVec)
+  val ex1LoadM4 = ex1Deq.valid && isLoadM4IS1(ex1Deq.bits.fmaSrc3LoadM4.get, ex1Deq.bits.fmaSrc3Wait.get)
+  dontTouch(is0FmaM4NoM2Cancel)
+  dontTouch(is1FmaM4NoM2Cancel)
+  dontTouch(ex0LoadM4Cancel)
+  dontTouch(ex1LoadM4Cancel)
+  dontTouch(ex1LoadM4)
+
+  ex1Resp.fail := ex1LoadM4Cancel
+  ex1Resp.success := ex1LoadM4 && !ex1LoadM4Cancel
+  ex1Resp.srcCancel := VecInit((0 until param.numRegSrc).map { srcIdx =>
+    if (srcIdx == 2) ex1LoadM4Cancel else false.B
+  })
+  XSPerfAccumulate("fma_src3_cancel_is0", is0FmaM4NoM2Cancel)
+  XSPerfAccumulate("fma_src3_cancel_is1", is1FmaM4NoM2Cancel)
+  XSPerfAccumulate("load_fma_src3_cancel_ex0", ex0LoadM4Cancel)
+  XSPerfAccumulate("load_fma_src3_cancel_ex1", ex1LoadM4Cancel)
   is0Resp.srcCancel.zipWithIndex.map { case (srcCancel, srcIdx) =>
     srcCancel := fltExuWBPort.zip(in.ex0RespFailLat1).map { case (wbIdx, ex0RespFail) =>
       is0.bits.bypassSource(srcIdx).idx === wbIdx.U && is0.bits.bypassDelay(srcIdx) === BypassDelay.delay0 && ex0RespFail
     }.reduce(_ || _) ||
     is0.valid && ldWBPort.zip(ldCancelVecRegNext).map { case (wbIdx, ldCancel) =>
       is0.bits.bypassSource(srcIdx).idx === wbIdx.U && is0.bits.bypassDelay(srcIdx) === BypassDelay.delay2 && ldCancel
-    }.reduce(_ || _)
+    }.reduce(_ || _) || (if (srcIdx == 2) is0FmaM4NoM2Cancel else false.B)
   }
   is1RespSrcCancelNext.zipWithIndex.map { case (srcCancel, srcIdx) =>
     srcCancel := is0.valid && ldWBPort.zip(ldCancelVec).map { case (wbIdx, ldCancel) =>
@@ -144,13 +191,15 @@ class FltIssuePipe(
 
   out.is0FpRdAddr.zip(is0FpRdAddrReqSrcIdx).foreach {
     case (readBundle, srcIdx) =>
-      val readRf = is1Next.bits.bypassDelay(srcIdx) >= BypassDelay.delay2
+      val lateSrc3 = if (srcIdx == 2) is1Next.bits.fmaSrc3Wait.get =/= 0.U else false.B
+      val readRf = is1Next.bits.bypassDelay(srcIdx) >= BypassDelay.delay2 && !lateSrc3
       readBundle.ren := is1Next.valid && is1Next.bits.fpRen(srcIdx) && readRf
       readBundle.addr := is1Next.bits.psrc(srcIdx)
       readBundle.robIdx := is1Next.bits.robIdx
   }
 
-  is1Next.valid := is0.valid && !is0Flush && !is0Failed && !is1RespSrcCancelNext.reduce(_ || _)
+  is1Next.valid := is0.valid && !is0Flush && !is0Failed &&
+    !is1RespSrcCancelNext.reduce(_ || _) && !is0FmaM4NoM2Cancel
   is1Next.bits := is0.bits
   is1Next.bits.loadDependency.get.zip(is0.bits.loadDependency.get).foreach( x => x._1.zip(x._2).map(xx => xx._1 := (xx._2 << 1)))
 
@@ -168,7 +217,8 @@ class FltIssuePipe(
     is1.bits.vtype.get.vsew
   ))
 
-  ex0Next.valid := is1.valid && !is1Flush && !ex0RespSrcCancelNext.reduce(_ || _)
+  ex0Next.valid := is1.valid && !is1Flush &&
+    !ex0RespSrcCancelNext.reduce(_ || _) && !is1FmaM4NoM2Cancel
   ex0Next.bits.ctrl.fromIssueDeq(is1.bits)
   ex0Next.bits.ctrl.frm.foreach(_ := Mux(is1.bits.frm.get === VecFrm.DYN, in.frm.get, is1.bits.frm.get))
   ex0Next.bits.data.imm.foreach(_ := is1.bits.imm.get)
@@ -192,6 +242,9 @@ class FltIssuePipe(
 
   exu.in.flush := in.flush
   exu.in.uop := ex0Next
+  exu.in.ldCancel.zip(in.ldCancel).foreach { case (sink, source) =>
+    sink := source.ld2Cancel
+  }
   exu.in.busyTableEmpty.foreach(_ := in.busyTableEmpty.get)
   exu.in.frm.zip(in.frm).foreach { case (sink, source) => sink := source }
   for ((rdCfgs, srcIdx) <- param.readPortCfgs.zipWithIndex) {
@@ -220,14 +273,28 @@ class FltIssuePipe(
 
   private val ex0Flush: Bool = ex0.bits.ctrl.robIdx.needFlush(in.flush)
   private val is0WakeupValid: Bool =
-    is1Next.valid && is0FixedLatFpWen && is0.bits.latency === 1.U
+    is1Next.valid && is0FixedLatFpWen && is0.bits.latency === 1.U && !is0FmaM4NoM2Cancel
   private val is1WakeupValid: Bool =
-    ex0Next.valid && is1FixedLatFpWen && is1.bits.latency === 2.U
+    ex0Next.valid && is1FixedLatFpWen && is1.bits.latency === 2.U && !is1FmaM4NoM2Cancel
   private val ex0WakeupValid: Bool =
-    ex0.valid && !ex0Flush && ex0FixedLatFpWen && ex0.bits.ctrl.latency === 3.U
+    ex0.valid && !ex0Flush && ex0FixedLatFpWen && ex0.bits.ctrl.latency === 3.U && !ex0LoadM4Cancel
   private val ex0F2IWakeupValid: Bool =
     ex0.valid && !ex0Flush && ex0FixedLatGpWen && ex0.bits.ctrl.latency === 3.U
 
+  // M4 is combinational from the stage where each operation is four cycles
+  // from writeback. The older is1 FMA wins if both candidates target this
+  // pipe's single M4 output in the same cycle.
+  private val fmaM4WakeupValid = ex0Next.valid && is1.bits.fpWen &&
+    FuType.isFmul(is1.bits.fuType) && FMacOpcode.isOP3(is1.bits.opcode) && !is1.bits.fmaSrc3LoadM4.get && !is1FmaM4NoM2Cancel
+  private val fmulM4WakeupValid = is1Next.valid && is0.bits.fpWen && is0.bits.latency === 2.U &&
+    FuType.isFmul(is0.bits.fuType) && FMacOpcode.isFmul(is0.bits.opcode)
+  out.fpWbM4Wakeup.wen := fmaM4WakeupValid || fmulM4WakeupValid
+  out.fpWbM4Wakeup.pdest := Mux(fmaM4WakeupValid, is1.bits.pdest, is0.bits.pdest)
+  out.fpWbM4Wakeup.isLoad := false.B
+  XSPerfAccumulate("fma_m4_wakeup", fmaM4WakeupValid)
+  XSPerfAccumulate("fmul_m4_wakeup", fmulM4WakeupValid && !fmaM4WakeupValid)
+  XSPerfAccumulate("fmul_m4_wakeup_arb_lost", fmulM4WakeupValid && fmaM4WakeupValid)
+
   private val nonFixedLatWakeUp = Wire(new FltWakeUpBundle(backendParams.fpPregParams))
   if (exu.out.outFuWakeUp.isEmpty) {
     nonFixedLatWakeUp := 0.U.asTypeOf(nonFixedLatWakeUp)
@@ -248,6 +315,7 @@ class FltIssuePipe(
   val fpWbM2Wakeup = Reg(new FltWakeUpBundle(backendParams.fpPregParams))
   val fpWbM2WakeupIs1Lat = Reg(Bool())
   out.fpWbM2Wakeup := fpWbM2Wakeup
+  out.fpWbM2Wakeup.wen := fpWbM2Wakeup.wen && !ex1LoadM4Cancel
   out.fpWbM2WakeupIs1Lat := fpWbM2WakeupIs1Lat
   out.wakeupF2I.foreach{ x =>
     x.wen := ex0F2IWakeupValid
@@ -293,6 +361,7 @@ object FltIssuePipe {
     val is0WtFail = Bool()
     val ldCancel = Vec(backendParams.LdExuCnt, Input(new LoadCancelIO))
     val ex0RespFailLat1 = Vec(backendParams.getFltRegionParam.getFpWriteSize, Bool())
+    val fpWbM2Vec = Vec(backendParams.getFpRfWriteSize, new FltWakeUpBundle(backendParams.fpPregParams))
     val is1FpRdDataNext: MixedVec[RfReadDataBundle] = param.genRfRdDataBundle(backendParams.fpPregParams)
     val fpWb0Next = Vec(backendParams.getFpRfWriteSize, UInt(XLEN.W))
     val fpWb0 = Vec(backendParams.getFpRfWriteSize, UInt(XLEN.W))
@@ -306,9 +375,11 @@ object FltIssuePipe {
     val is0Resp = new FltRespBundle()(p, param.getIssueParam())
     val is1Resp = new FltRespBundle()(p, param.getIssueParam())
     val ex0Resp = new FltRespBundle()(p, param.getIssueParam())
+    val ex1Resp = new FltRespBundle()(p, param.getIssueParam())
     val ex0RespFailLat1Next = Bool()
     val is0FpRdAddr: MixedVec[RfReadAddrBundle] = param.genRfRdAddrBundle(backendParams.fpPregParams)
     val fpWbM2Wakeup = new FltWakeUpBundle(backendParams.fpPregParams)
+    val fpWbM4Wakeup = new FltEarlyWakeUpBundle(backendParams.fpPregParams)
     val fpWbM2WakeupIs1Lat = Bool()
     val wakeupF2I = Option.when(param.needGpWen)(new FltWakeUpBundle(backendParams.gpPregParams))
     val busyTableF2I = Option.when(param.needGpWen)(UInt(3.W)) // f2i latency = 3
diff --git a/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala b/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
index 8dbebcbc2eb..c13df4f5542 100644
--- a/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
@@ -5,7 +5,7 @@ import chisel3.experimental.BundleLiterals.AddBundleLiteralConstructor
 import chisel3.util._
 import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import org.chipsalliance.cde.config.Parameters
-import utility.{PerfCCT, SelectOne}
+import utility.{PerfCCT, SelectOne, XSPerfAccumulate}
 import utils.NamedUInt
 import xiangshan._
 import xiangshan.backend.Bundles.{DispatchOutUop, IssueQueueInDebug, RegionInUop, UopIdx}
@@ -23,6 +23,7 @@ import xiangshan.backend.vector.ExuParam
 import xiangshan.backend.vector.VecRegionModule
 import xiangshan.backend.vector.VecIssueQueue.{Entry, Enq, Deq, Status, SrcStatus, BypassDelay, RespBundle, WakeUpBundle}
 import xiangshan.mem.SqPtr
+import yunsuan.encoding.Opcode.Opcodes.FMacOpcode
 
 
 class FltIssueQueue(
@@ -116,6 +117,63 @@ class FltIssueQueue(
   private val enqEntrySrcCancel = Wire(Vec(param.numEnq, Vec(param.numRegSrc, Bool())))
   private val fastEntrySrcCancel = Wire(Vec(param.numFastEntry, Vec(param.numRegSrc, Bool())))
   private val entrySrcCancel = enqEntrySrcCancel ++ fastEntrySrcCancel
+  private val ldWBPort = param.backendParams.getIntRegionParam.issueParams.filter(_.hasLdu).map(_.fpWbPortIds.head)
+  private val ldCancel = in.ldCancel.map(_.ld2Cancel)
+
+  private val entryFmaM4Matches = entries.map { entry =>
+    val src = entry.bits.status.srcStatus(2)
+    in.wakeup.fpWbM4Vec.map(w => w.wen && w.pdest === src.psrc)
+  }
+  private val entryFmaM4LoadMatches = entries.map { entry =>
+    val src = entry.bits.status.srcStatus(2)
+    in.wakeup.fpWbM4Vec.map(w => w.wen && w.isLoad && w.pdest === src.psrc)
+  }
+  private val entryFmaM4Wake = VecInit(entries.zip(entryFmaM4Matches).map { case (entry, matches) =>
+    val src = entry.bits.status.srcStatus(2)
+    entry.valid && !entry.bits.status.robIdx.needFlush(in.flush) &&
+      FuType.isFmul(entry.bits.payload.fuType) && FMacOpcode.isOP3(entry.bits.payload.opcode) &&
+      src.fpRen && !src.srcState && matches.reduce(_ || _)
+  })
+  private val entryFmaM4LoadWake = VecInit(entries.zip(entryFmaM4LoadMatches).map { case (entry, matches) =>
+    val src = entry.bits.status.srcStatus(2)
+    entry.valid && !entry.bits.status.robIdx.needFlush(in.flush) &&
+      FuType.isFmul(entry.bits.payload.fuType) && FMacOpcode.isOP3(entry.bits.payload.opcode) &&
+      src.fpRen && !src.srcState && matches.reduce(_ || _)
+  })
+  private val entryFmaM2Confirm = VecInit(entries.map { entry =>
+    val src = entry.bits.status.srcStatus(2)
+    val wake = in.wakeup.fpWbM2Vec(src.bypassSource.idx(log2Ceil(backendParams.getFpRfWriteSize) - 1, 0))
+    wake.wen && wake.pdest === src.psrc
+  })
+  private val entryFmaM4Cancel = VecInit(entries.zip(entryFmaM2Confirm).map { case (entry, confirmed) =>
+    entry.valid && !entry.bits.status.fmaSrc3LoadM4.get && entry.bits.status.fmaSrc3Wait.get === 1.U && !confirmed
+  })
+  // A load-M4 wakeup is speculative until the normal M2 wakeup arrives.  If
+  // that confirmation is missing in the same window, cancel the source and
+  // the issue state just like a producer-M4 cancellation, but keep this path
+  // separate from the later raw load-cancel protocol.
+  private val entryLoadM4NoM2Cancel = VecInit(entries.zip(entryFmaM2Confirm).map { case (entry, confirmed) =>
+    entry.valid && entry.bits.status.fmaSrc3LoadM4.get && entry.bits.status.fmaSrc3Wait.get === 1.U && !confirmed
+  })
+  // A load may be replay-cancelled after its ordinary M2 wakeup.  This is a
+  // source cancellation for an entry that has not issued yet; issued entries
+  // are stopped in FltIssuePipe using the raw (undelayed) cancel signal.
+  private val entryLoadM4Cancel = VecInit(entries.zipWithIndex.map { case (entry, entryIdx) =>
+    val src = entry.bits.status.srcStatus(2)
+    // The normal load wakeup is speculative until s3.  Keep this marker
+    // through the ordinary M2 confirmation so the delayed IQ-side cancel can
+    // still invalidate an entry that has already become ready or issued.
+    entry.valid && entry.bits.status.fmaSrc3LoadM4.get &&
+      entry.bits.status.fmaSrc3LoadM4CancelWait.get === 4.U && ldWBPort.zip(ldCancel).map { case (wbIdx, cancel) =>
+      src.bypassSource.idx === wbIdx.U && cancel
+    }.foldLeft(false.B)(_ || _)
+  })
+
+  XSPerfAccumulate("fma_src3_m4_wakeup", PopCount(entryFmaM4Wake))
+  XSPerfAccumulate("fma_src3_m4_cancel", PopCount(entryFmaM4Cancel))
+  XSPerfAccumulate("load_fma_src3_m4_no_m2_cancel", PopCount(entryLoadM4NoM2Cancel))
+  XSPerfAccumulate("load_fma_src3_m4_wakeup", PopCount(entryFmaM4LoadWake))
+  XSPerfAccumulate("load_fma_src3_m4_cancel", PopCount(entryLoadM4Cancel))
   private val enqEntryCanIssue = VecInit(enqEntries.zipWithIndex.map {
     case (ety, enqIdx) =>
       entryCanIssueWithWakeUp(
@@ -154,29 +212,31 @@ class FltIssueQueue(
   private val enqEntryCancel = Wire(Vec(param.numEnq, Bool()))
   private val fastEntryCancel = Wire(Vec(param.numFastEntry, Bool()))
   private val entryCancel: Seq[Bool] = enqEntryCancel ++ fastEntryCancel
-  private val ldWBPort = param.backendParams.getIntRegionParam.issueParams.filter(_.hasLdu).map(_.fpWbPortIds.head)
   private val fltExuWBPort = param.backendParams.getFltRegionParam.issueParams.map(_.fpWbPortIds.head)
-  private val ldCancel = in.ldCancel.map(_.ld2Cancel)
   private val entriesKeepNext = enqEntriesKeepNext ++ fastEntriesKeepNext
-  for ((cancel, entry, srcCancel) <- entryCancel.lazyZip(entries).lazyZip(entrySrcCancel)) {
+  for (((cancel, entry, srcCancel), entryIdx) <- entryCancel.lazyZip(entries).lazyZip(entrySrcCancel).zipWithIndex) {
     cancel := Mux1H(Seq(
       in.resps.is0(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 0.U),
       in.resps.is1(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 1.U),
       in.resps.ex0(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 2.U),
-      ))
+      in.resps.ex1(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 3.U),
+      )) || entryFmaM4Cancel(entryIdx) || entryLoadM4NoM2Cancel(entryIdx) || entryLoadM4Cancel(entryIdx)
     srcCancel.zipWithIndex.map { case (srccancel, srcidx) =>
       val issuedSrcCancel =
         in.resps.is0(entry.bits.status.deqPortIdx).srcCancel(srcidx) && entry.bits.status.issued && entry.bits.status.issuedTimer === 0.U ||
         in.resps.is1(entry.bits.status.deqPortIdx).srcCancel(srcidx) && entry.bits.status.issued && entry.bits.status.issuedTimer === 1.U ||
-        in.resps.ex0(entry.bits.status.deqPortIdx).srcCancel(srcidx) && entry.bits.status.issued && entry.bits.status.issuedTimer === 2.U
+        in.resps.ex0(entry.bits.status.deqPortIdx).srcCancel(srcidx) && entry.bits.status.issued && entry.bits.status.issuedTimer === 2.U ||
+        in.resps.ex1(entry.bits.status.deqPortIdx).srcCancel(srcidx) && entry.bits.status.issued && entry.bits.status.issuedTimer === 3.U
       val srcStatus = entry.bits.status.srcStatus(srcidx)
       val notIssuedSrcCancelByLoad = !entry.bits.status.issued && ldWBPort.zip(ldCancel).map{ case (idx, ldcancel) =>
         srcStatus.bypassSource.idx === idx.U && srcStatus.bypassDelay === BypassDelay.delay2 && ldcancel
       }.reduce(_ || _)
+      val loadM4SrcCancel = if (srcidx == 2) entryLoadM4Cancel(entryIdx) else false.B
       val notIssuedSrcCancelByFltExu = !entry.bits.status.issued && fltExuWBPort.zip(in.resps.ex0RespFailLat1).map { case (idx, fltExuCancel) =>
         srcStatus.bypassSource.idx === idx.U && srcStatus.bypassDelay === BypassDelay.delay0 && fltExuCancel
       }.reduce(_ || _)
-      srccancel := issuedSrcCancel || notIssuedSrcCancelByLoad || notIssuedSrcCancelByFltExu
+      srccancel := issuedSrcCancel || notIssuedSrcCancelByLoad || loadM4SrcCancel || notIssuedSrcCancelByFltExu ||
+        (if (srcidx == 2) entryFmaM4Cancel(entryIdx) || entryLoadM4NoM2Cancel(entryIdx) else false.B)
       dontTouch(issuedSrcCancel)
       dontTouch(notIssuedSrcCancelByLoad)
       dontTouch(notIssuedSrcCancelByFltExu)
@@ -192,6 +252,7 @@ class FltIssueQueue(
       in.resps.is0(entry.bits.status.deqPortIdx).success -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 0.U),
       in.resps.is1(entry.bits.status.deqPortIdx).success -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 1.U),
       in.resps.ex0(entry.bits.status.deqPortIdx).success -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 2.U),
+      in.resps.ex1(entry.bits.status.deqPortIdx).success -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 3.U),
     ))
   }
 
@@ -404,7 +465,12 @@ class FltIssueQueue(
   for ((deq: ValidIO[Deq], valid, deqEty) <- out.deq lazyZip deqValidVec lazyZip deqEntries) {
     deq.valid := valid
     deq.bits.fromEntry(deqEty)
+    when(deq.valid && deq.bits.fmaSrc3Wait.get =/= 0.U) {
+      assert(FuType.isFmul(deq.bits.fuType) && FMacOpcode.isOP3(deq.bits.opcode) && deq.bits.fpRen(2))
+    }
   }
+  XSPerfAccumulate("fma_src3_issue_m4", PopCount(out.deq.map(d => d.valid && d.bits.fmaSrc3Wait.get === 2.U)))
+  XSPerfAccumulate("fma_src3_issue_m4_d1", PopCount(out.deq.map(d => d.valid && d.bits.fmaSrc3Wait.get === 1.U)))
 
   private val deqPrevValid = RegInit(VecInit(Seq.fill(param.numDeq)(false.B)))
   private val deqPrevRobIdx = RegInit(VecInit(Seq.fill(param.numDeq)(0.U.asTypeOf(new RobPtr))))
@@ -485,8 +551,9 @@ class FltIssueQueue(
     val scalarD1WakeUp: Bool = fpD1WakeUp
     val delayWakeUp: Bool = scalarD1WakeUp
     val srcCancel: Bool = entrySrcCancel(entryIdx)(srcIdx)
+    val earlyWake = if (srcIdx == 2) entryFmaM4Wake(entryIdx) && !srcCancel else false.B
 
-    statusNext.srcState := Mux(wakeUp || scalarD1WakeUp, true.B, Mux(srcCancel, false.B, status.srcState))
+    statusNext.srcState := Mux(wakeUp || scalarD1WakeUp, true.B, Mux(srcCancel, false.B, status.srcState || earlyWake))
 
     when (!wakeUp && !delayWakeUp) {
       if (isKeep) {
@@ -527,6 +594,16 @@ class FltIssueQueue(
         ).reduce(_ ++ _).map { case (wakeUpMath, loadDependency) => wakeUpMath -> loadDependency }
       )
     }
+    when(earlyWake && !wakeUp && !delayWakeUp) {
+      // Ordinary bypass/cancel logic must not interpret M4 as an M2 wakeup.
+      statusNext.bypassDelay := BypassDelay.delay3
+      statusNext.bypassSource.idx := Mux(
+        entryFmaM4LoadWake(entryIdx),
+        OHToUInt(VecInit(entryFmaM4LoadMatches(entryIdx))),
+        OHToUInt(VecInit(entryFmaM4Matches(entryIdx))),
+      )
+      statusNext.loadDependency.foreach(_ := 0.U.asTypeOf(statusNext.loadDependency.get))
+    }
   }
 
   private def enqNextUpdate(
@@ -575,6 +652,43 @@ class FltIssueQueue(
         )
     }
 
+    val src3NormalWake = (fpWbM2WakeUpMatchVec(2) ++ fpWbM2D1WakeUpMatchVec(2)).reduce(_ || _)
+    val src3Wait = statusSource.fmaSrc3Wait.get
+    statusSink.fmaSrc3Wait.get := Mux(src3Wait =/= 0.U, src3Wait - 1.U, 0.U)
+    when(entryFmaM4Wake(entryIdx) && !entrySrcCancel(entryIdx)(2)) {
+      statusSink.fmaSrc3Wait.get := 2.U
+    }
+    when(src3NormalWake || entrySrcCancel(entryIdx)(2)) {
+      statusSink.fmaSrc3Wait.get := 0.U
+    }
+
+    val loadM4Wake = entryFmaM4LoadWake(entryIdx) && !entrySrcCancel(entryIdx)(2)
+    val loadM4Cancel = entryLoadM4Cancel(entryIdx)
+    val loadM4Wait = statusSource.fmaSrc3LoadM4CancelWait.get
+    val src2Cancel: Bool = entrySrcCancel(entryIdx)(2)
+    statusSink.fmaSrc3LoadM4.get := Mux(
+      loadM4Cancel || src2Cancel || src3NormalWake || (statusSource.fmaSrc3LoadM4.get && loadM4Wait === 1.U),
+      false.B,
+      Mux(loadM4Wake, true.B, statusSource.fmaSrc3LoadM4.get),
+    )
+    statusSink.fmaSrc3LoadM4CancelWait.get := Mux(
+      loadM4Cancel || src2Cancel || src3NormalWake || (statusSource.fmaSrc3LoadM4.get && loadM4Wait === 1.U),
+      0.U,
+      Mux(
+        loadM4Wake,
+        FltIssueQueue.LoadM4CancelWindow.U,
+        Mux(loadM4Wait =/= 0.U, loadM4Wait - 1.U, 0.U),
+      ),
+    )
+
+    // The load cancel has priority over an M2 wakeup for this source.  An
+    // issued entry must re-enter the IQ with src2 unavailable and wait for a
+    // replayed load wakeup.
+    when (loadM4Cancel) {
+      statusSink.srcStatus(2).srcState := false.B
+      statusSink.fmaSrc3Wait.get := 0.U
+    }
+
     statusSink.issued := Mux1H(Seq(
       deqSel -> true.B,
       cancel -> false.B,
@@ -603,7 +717,8 @@ class FltIssueQueue(
     val srcReadyOrWake = VecInit(status.srcStatus.zipWithIndex.map {
       case (srcStatus, srcIdx) =>
         val fpWake = fpWbM2WakeUpMatchVec(srcIdx).map(_ && srcStatus.fpRen).foldLeft(false.B)(_ || _)
-        Mux(fpWake, true.B, Mux(entrySrcCancel(entryIdx)(srcIdx), false.B, srcStatus.srcState))
+        val earlyWake = if (srcIdx == 2) entryFmaM4Wake(entryIdx) else false.B
+        Mux(fpWake, true.B, Mux(entrySrcCancel(entryIdx)(srcIdx), false.B, srcStatus.srcState || earlyWake))
     }).asUInt.andR
 
     val srcCanIssue = srcReadyOrWake
@@ -612,6 +727,11 @@ class FltIssueQueue(
 }
 
 object FltIssueQueue {
+  // The raw s3 cancel is followed by a one-cycle-delayed IQ cancel.  A
+  // generous bounded window keeps the load provenance live across both while
+  // allowing it to age out if the load completes normally.
+  val LoadM4CancelWindow = 7
+
   class LazyMod (implicit p: Parameters, val param: IssueParam) extends LazyModule with HasXSParameter {
     override def shouldBeInlined: Boolean = false
 
@@ -761,10 +881,12 @@ object FltIssueQueue {
     val is0 = Vec(param.numDeq, new FltRespBundle)
     val is1 = Vec(param.numDeq, new FltRespBundle)
     val ex0 = Vec(param.numDeq, new FltRespBundle)
+    val ex1 = Vec(param.numDeq, new FltRespBundle)
     val ex0RespFailLat1 = Vec(backendParams.getFltRegionParam.getFpWriteSize, Bool())
   }
 
   class InWakeUp(implicit p: Parameters, param: IssueParam) extends XSBundle {
+    val fpWbM4Vec = Vec(backendParams.getFpRfWriteSize, new FltEarlyWakeUpBundle(backendParams.fpPregParams))
     val fpWbM2Vec = Vec(backendParams.getFpRfWriteSize, new FltWakeUpBundle(backendParams.fpPregParams))
     val fpWbM2D1Vec = Vec(backendParams.getFpRfWriteSize, new FltWakeUpBundle(backendParams.fpPregParams))
   }
@@ -905,6 +1027,14 @@ object FltIssueQueue {
     }
   }
 
+  class FltEarlyWakeUpBundle(val pregParams: PregParams)(implicit p: Parameters) extends XSBundle {
+    val wen = Bool()
+    val pdest = UInt(pregParams.addrWidth.W)
+    // True only for the load-produced M4 wakeup.  FMA/FMUL producers use
+    // the same bundle but must retain their original cancellation protocol.
+    val isLoad = Bool()
+  }
+
   class FltWakeUpBundle(val pregParams: PregParams)(implicit p: Parameters) extends XSBundle {
     val wen = Bool()
     val pdest = UInt(pregParams.addrWidth.W)
diff --git a/src/main/scala/xiangshan/backend/float/FltRegionModule.scala b/src/main/scala/xiangshan/backend/float/FltRegionModule.scala
index ec695ef6308..e58e46254bb 100644
--- a/src/main/scala/xiangshan/backend/float/FltRegionModule.scala
+++ b/src/main/scala/xiangshan/backend/float/FltRegionModule.scala
@@ -37,7 +37,7 @@ import xiangshan.mem.StoreQueueDataWrite
 import xiangshan.backend.vector.{Exu, ExuParam, IssueParam, IssuePipe, RegionParam, VecIssueQueue, VecRegionModule}
 import xiangshan.backend.vector.VecIssueQueue.{BypassDelay, Enq, WakeUpBundle}
 import xiangshan.backend.fu.vector.Bundles.Vxrm
-import xiangshan.backend.float.FltIssueQueue.FltWakeUpBundle
+import xiangshan.backend.float.FltIssueQueue.{FltEarlyWakeUpBundle, FltWakeUpBundle}
 import xiangshan.backend.float.FltWbDataPath
 import xiangshan.backend.datapath.RdConfig._
 import xiangshan.backend.issue.IntScheduler
@@ -163,6 +163,32 @@ class FltRegionImp(
   val writeFpRfIssueParams = backendParams.allIssueParams.filter(_.writeFpRf)
   assert(writeFpRfIssueParams.size == fpWbM2WakeupOBeforeArbiter.size)
   val fpWbM2WakeUp = Wire(Vec(backendParams.getFpRfWriteSize, new FltWakeUpBundle(backendParams.fpPregParams)))
+  // M4 wakeups from the floating-point pipes are indexed by the global FP
+  // register-file write port.  Keep the load-produced path separate until
+  // the final arbitration so the consumer can retain its load provenance.
+  val fpWbM4WakeUp = Wire(Vec(backendParams.getFpRfWriteSize, new FltEarlyWakeUpBundle(backendParams.fpPregParams)))
+  val fpWbM4FltWakeUp = Wire(Vec(backendParams.getFpRfWriteSize, new FltEarlyWakeUpBundle(backendParams.fpPregParams)))
+  val fpWbM4LoadWakeUp = Wire(Vec(backendParams.getFpRfWriteSize, new FltEarlyWakeUpBundle(backendParams.fpPregParams)))
+  for ((wake, port) <- fpWbM4FltWakeUp.zipWithIndex) {
+    val sources = issuePipes.flatten.filter(_.param.getFpWriteCfg.exists(_.port == port)).map(_.out.fpWbM4Wakeup)
+    wake := 0.U.asTypeOf(wake)
+    if (sources.nonEmpty) {
+      wake := Mux1H(sources.map(w => w.wen -> w))
+      assert(PopCount(sources.map(_.wen)) <= 1.U, "Multiple FMA M4 wakeups on one FP write port")
+    }
+  }
+  // The integer Region emits this event at the OG1 -> memory-pipeline
+  // transfer. Keep it separate from ordinary floating-point M4 producers
+  // until the final per-port arbitration so IQ can retain load provenance.
+  for ((wake, source) <- fpWbM4LoadWakeUp.zip(in.fromIntRegion.loadFpWbM4Wakeup)) {
+    wake := 0.U.asTypeOf(wake)
+    wake.wen := source.valid
+    wake.pdest := source.bits
+    wake.isLoad := source.valid
+  }
+  for (((wake, fltWake), loadWake) <- fpWbM4WakeUp.zip(fpWbM4FltWakeUp).zip(fpWbM4LoadWakeUp)) {
+    wake := Mux(fltWake.wen, fltWake, loadWake)
+  }
   val fpWbM2WakeUpIs1Lat = Wire(Vec(backendParams.getFpRfWriteSize, Bool()))
   fpWbM2WakeUpIs1Lat := fpWbM2WakeUpThisRegionIs1Lat ++ Seq.fill(fpWbM2WakeUpIs1Lat.size - fpWbM2WakeUpThisRegionIs1Lat.size)(false.B)
   for (wbPortIdx <- 0 until backendParams.getFpRfWriteSize) {
@@ -191,8 +217,10 @@ class FltRegionImp(
       iq.in.resps.is0 := issuePipes(i).map(_.out.is0Resp)
       iq.in.resps.is1 := issuePipes(i).map(_.out.is1Resp)
       iq.in.resps.ex0 := issuePipes(i).map(_.out.ex0Resp)
+      iq.in.resps.ex1 := issuePipes(i).map(_.out.ex1Resp)
       iq.in.resps.ex0RespFailLat1 := ex0RespFailLat1
       iq.in.wakeup.fpWbM2Vec := fpWbM2WakeUp
+      iq.in.wakeup.fpWbM4Vec := fpWbM4WakeUp
       iq.in.wakeup.fpWbM2D1Vec := fpWbM2D1Vec
       iq.in.ldCancel := ldCancelToIQ
   }
@@ -205,6 +233,7 @@ class FltRegionImp(
       pipe.in.is0WtFail := false.B // Todo
       pipe.in.ldCancel := in.fromMem.ldCancel
       pipe.in.ex0RespFailLat1 := ex0RespFailLat1
+      pipe.in.fpWbM2Vec := fpWbM2WakeUp
       pipe.in.frm.foreach(_ := in.fromCSR.frm)
       pipe.in.fpWb0Next := fpWbDataPath.out.wb0Next.map(_.data)
       pipe.in.fpWb0 := fpWbDataPath.out.wb0.map(_.data)
@@ -477,6 +506,7 @@ object FltRegionModule {
       val wakeupFromI2F = new WakeUpBundle(backendParams.fpPregParams)
       val fpWbNext: MixedVec[MixedVec[Exu.ToRf]] = intRegion.genExuToRfBundle(backendParams.fpPregParams)
       val fpWbM3Wakeup = Vec(backendParams.getIntRegionParam.getFpWriteSize, new FltWakeUpBundle(backendParams.fpPregParams))
+      val loadFpWbM4Wakeup = Vec(backendParams.getFpRfWriteSize, ValidIO(UInt(backendParams.fpPregParams.addrWidth.W)))
       val busyTableI2F = Input(UInt(3.W))
       val fromIntIQDeqOg1Payload: MixedVec[MixedVec[IssueQueueDeqOg1Payload]] =
         Input(MixedVec(backendParams.schdParams(IntScheduler()).issueBlockParams.map(_.genIssueDeqOg1PayloadBundle)))
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/FMUL.scala b/src/main/scala/xiangshan/backend/fu/wrapper/FMUL.scala
index ad33627d926..b9242bde0c3 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/FMUL.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/FMUL.scala
@@ -37,7 +37,7 @@ class FMulFlt(cfg: VecFuConfig)(implicit p: Parameters) extends FltFixLatFunc(cf
   // fma results to falu
   val outToFaluFromFmul = out.FmulToFadd.get
   //dirty code fuOpType, in valid next cycle outToFaluFromFmul valid
-  outToFaluFromFmul.valid := RegNext(in.ex.head.valid && FMacOpcode.isOP3(ex0ctrl.opcode))
+  outToFaluFromFmul.valid := in.ex(1).valid && FMacOpcode.isOP3(in.ex(1).bits.ctrl.opcode)
   outToFaluFromFmul.bits.FMULToFALUCtrl := fmul.io.outToFADD.FMULToFADDCtrl
   outToFaluFromFmul.bits.fpAAppend := fmul.io.outToFADD.fpAAppend
   outToFaluFromFmul.bits.fpA := fmul.io.outToFADD.fpA
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index d5f3fa3e7e4..e14865ba438 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -445,6 +445,8 @@ object Exu {
     val vpRen = Vec(param.numRegSrc, Bool())
     val bypassSource = Vec(param.numRegSrc, new BypassSource)
     val bypassDelay  = Vec(param.numRegSrc, BypassDelay())
+    val fmaSrc3Wait = Option.when(param.isFltExeUnit)(UInt(2.W))
+    val fmaSrc3LoadM4 = Option.when(param.isFltExeUnit)(Bool())
 
     def fromIssueDeq(deq: VecIssueQueue.Deq): Unit = {
       this.gpRen := deq.gpRen
@@ -452,6 +454,8 @@ object Exu {
       this.vpRen := deq.vpRen
       this.bypassSource := deq.bypassSource
       this.bypassDelay := deq.bypassDelay
+      this.fmaSrc3Wait.foreach(_ := deq.fmaSrc3Wait.get)
+      this.fmaSrc3LoadM4.foreach(_ := deq.fmaSrc3LoadM4.get)
     }
   }
 
diff --git a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
index 68f1eef097f..fe7dfdf3d83 100644
--- a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
@@ -1051,6 +1051,10 @@ object VecIssueQueue {
     val bypassDelay  = Vec(exuParam.numRegSrc, BypassDelay())
     val bypassSource = Vec(exuParam.numRegSrc, new BypassSource)
 
+    // 2: issued with M4, 1: issued one cycle after M4, 0: ordinary issue.
+    val fmaSrc3Wait = Option.when(exuParam.isFltExeUnit)(UInt(2.W))
+    val fmaSrc3LoadM4 = Option.when(exuParam.isFltExeUnit)(Bool())
+
     val gpWen        = Bool()
     val fpWen        = Bool()
     val vpWen        = Bool()
@@ -1099,6 +1103,8 @@ object VecIssueQueue {
 
       this.bypassDelay := entry.status.srcStatus.map(_.bypassDelay)
       this.bypassSource := entry.status.srcStatus.map(_.bypassSource)
+      this.fmaSrc3Wait.foreach(_ := entry.status.fmaSrc3Wait.get)
+      this.fmaSrc3LoadM4.foreach(_ := entry.status.fmaSrc3LoadM4.get)
 
       this.gpWen := entry.payload.gpWen.getOrElse(false.B)
       this.fpWen := entry.payload.fpWen.getOrElse(false.B)
@@ -1165,6 +1171,17 @@ object VecIssueQueue {
     val issuedTimer = IssuedTimer()
     val deqPortIdx  = UInt(1.W)
 
+    // M4 installs 2; the following cycle decrements to 1. At 1, M2 is due.
+    // Keep this in the entry so enqueue-to-fast-entry transfers preserve it.
+    val fmaSrc3Wait = Option.when(param.inFltRegion)(UInt(2.W))
+    // Provenance for the load early-wakeup path. Keep it separate from the
+    // ordinary FMA M4 timing state and its M2 confirmation logic.
+    val fmaSrc3LoadM4 = Option.when(param.inFltRegion)(Bool())
+    // Independent countdown for the load's post-M2 s3 cancellation window.
+    // This is intentionally separate from fmaSrc3Wait, which controls the
+    // FMUL1 data-bypass timing carried by a dequeued uop.
+    val fmaSrc3LoadM4CancelWait = Option.when(param.inFltRegion)(UInt(3.W))
+
     def srcReady: Bool = VecInit(srcStatus.map(_.srcState)).asUInt.andR &&
       srcStatusV0.map(_.srcState).getOrElse(true.B) &&
       srcStatusVl.map(_.srcState).getOrElse(true.B)
@@ -1218,6 +1235,9 @@ object VecIssueQueue {
       this.firstIssue := true.B
       this.issuedTimer := IssuedTimer.init
       this.deqPortIdx := 0.U // Todo
+      this.fmaSrc3Wait.foreach(_ := 0.U)
+      this.fmaSrc3LoadM4.foreach(_ := false.B)
+      this.fmaSrc3LoadM4CancelWait.foreach(_ := 0.U)
     }
   }
```
