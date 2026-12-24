# Commit Log
- Issue: #7086
- Issue URL: https://github.com/OpenXiangShan/XiangShan/issues/7086
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6628
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6628
- Changed files: 39
- Additions: 1041
- Deletions: 300

## Files
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/BackendParams.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/Region.scala`
- `src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala`
- `src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala`
- `src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala`
- `src/main/scala/xiangshan/backend/dispatch/Dispatch.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnit.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala`
- `src/main/scala/xiangshan/backend/fu/FuConfig.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VStdWrapper.scala`
- `src/main/scala/xiangshan/backend/issue/EnqEntry.scala`
- `src/main/scala/xiangshan/backend/issue/EntryBundles.scala`
- `src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala`
- `src/main/scala/xiangshan/backend/issue/IssueQueue.scala`
- `src/main/scala/xiangshan/backend/rob/Rob.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`
- `src/main/scala/xiangshan/backend/vector/IssuePipe.scala`
- `src/main/scala/xiangshan/backend/vector/VLdMergeUnit.scala`
- `src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala`
- `src/main/scala/xiangshan/backend/vector/VecRegionModule.scala`
- `src/main/scala/xiangshan/backend/vector/fu/Func.scala`
- `src/main/scala/xiangshan/backend/vector/util/RegUtil.scala`
- `src/main/scala/xiangshan/mem/Bundles.scala`
- `src/main/scala/xiangshan/mem/MemBlock.scala`
- `src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala`
- `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`
- `src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/Bundles.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/StdExeUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/VStdExeUnit.scala`
- `src/main/scala/xiangshan/mem/vector/VldExcpGen.scala`
- `src/main/scala/xiangshan/mem/vector/VldMaskGen.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index e62f3589924..2e0e62b39aa 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -377,6 +377,7 @@ case class XSCoreParameters
           vlRD = VlRD(4, 0),
           v0WB = V0WB(4, 0),
           v0RD = V0RD(4, 0),
+          oldVdRD = VfRD(14, 0),
         ),
       ), numEntries = 20, numEnq = 2, numComp = 12),
       IssueBlockParams(Seq(
@@ -390,6 +391,7 @@ case class XSCoreParameters
           vlRD = VlRD(5, 0),
           v0WB = V0WB(5, 0),
           v0RD = V0RD(5, 0),
+          oldVdRD = VfRD(15, 0),
         ),
       ), numEntries = 20, numEnq = 2, numComp = 12),
       IssueBlockParams(Seq(
@@ -403,6 +405,7 @@ case class XSCoreParameters
           vlRD = VlRD(6, 0),
           v0WB = V0WB(6, 0),
           v0RD = V0RD(6, 0),
+          oldVdRD = VfRD(16, 0),
         ),
       ), numEntries = 20, numEnq = 2, numComp = 12),
       IssueBlockParams(Seq(
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index fdecd89c97a..a6d2c538169 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -296,6 +296,12 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
     // numSrc are different
     sink.bits.srcType.zip(source.bits.srcType).map(x => x._1 := x._2)
     sink.bits.psrc.zip(source.bits.psrc).map(x => x._1 := x._2)
+    sink.bits.oldVdPsrc.foreach(_ := source.bits.psrc(2)(VfPhyRegIdxWidth - 1, 0))
+    sink.bits.oldVdSrcState.foreach(_ := Mux(
+      SrcType.isVp(source.bits.srcType(2)),
+      source.bits.srcState(2),
+      SrcState.rdy,
+    ))
     sink.bits.srcState.zip(source.bits.srcState).map(x => x._1 := x._2)
     sink.bits.psrcV0.foreach(_ := source.bits.psrcV0)
     sink.bits.srcStateV0.foreach(_ := source.bits.srcStateV0)
@@ -361,6 +367,26 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
     x.io.fromVlWb := 0.U.asTypeOf(x.io.fromVlWb)
   }
   intRegion.io.fromIntWb := intRegion.io.toIntPreg
+  intRegion.io.fromVfWb.zip(vecRegion.out.vpWb).foreach { case (sink, source) =>
+    sink.wen := source.wen
+    sink.pdest := source.pdest
+    sink.data := source.data
+    sink.rfWen := false.B
+    sink.fpWen := false.B
+    sink.vecWen := source.wen
+    sink.v0Wen := false.B
+    sink.vlWen := false.B
+  }
+  intRegion.io.fromVlWb.zip(vecRegion.out.vlWb).foreach { case (sink, source) =>
+    sink.wen := source.wen
+    sink.pdest := source.pdest
+    sink.data := source.data
+    sink.rfWen := false.B
+    sink.fpWen := false.B
+    sink.vecWen := false.B
+    sink.v0Wen := false.B
+    sink.vlWen := source.wen
+  }
   fpRegion.in.fromTop.hartId := io.fromTop.hartId
   fpRegion.in.flush := ctrlBlock.io.toIssueBlock.flush
   fpRegion.in.fromDispatch.uops.flatten
@@ -491,15 +517,23 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
       sink.valid := source.toRob.valid
       sink.bits.fromOldExuOutput(source)
   }
-
   vecRegion.in.fromMem.v0Wb.flatten lazyZip io.mem.vecWriteback.flatten foreach {
     case (sink, source) =>
       sink.wen := source.toV0Rf.map(_.valid).getOrElse(false.B)
       sink.pdest := source.pdest
       sink.data := source.toV0Rf.map(_.bits).getOrElse(0.U)
   }
-
+  vecRegion.in.fromMem.vldToRVP zip io.mem.vecWriteback.flatten foreach {
+    case (sink, source) =>
+      sink.valid := source.vldToRVP.map(_.valid).getOrElse(false.B)
+      sink.bits := source.vldToRVP.map(_.bits).getOrElse(0.U)
+  }
+  vecRegion.in.fromMem.vldS3MergeInfo zip io.mem.vecWriteback.flatten foreach {
+    case (sink, source) =>
+      sink := source.vldMergeInfo.getOrElse(0.U.asTypeOf(sink))
+  }
   vecRegion.in.fromMem.vldS3WakeUp := io.mem.vldS3WakeUp
+  vecRegion.in.fromMem.sqDeqPtr := io.mem.sqDeqPtr
 
   vecRegion.in.diff.foreach(_.diffVlRat := ctrlBlock.io.diff_vl_rat.get)
   vecRegion.in.fromVecExcpMod.r := vecExcpMod.o.toVPRF.r
@@ -507,6 +541,7 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
 
   vecRegion.in.fromCSR.frm := csrio.fpu.frm
   vecRegion.in.fromCSR.vxrm := csrio.vpu.vxrm
+  vecRegion.in.fromCSR.vstart := csrio.vpu.vstart
 
   vecRegion.in.vlWb0WakeUp := vecRegion.out.vlWb0WakeUp
 
@@ -583,6 +618,7 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   io.mem.redirect := ctrlBlock.io.redirect
   io.mem.intIssue.flatten.zip(intRegion.io.toMemExu.get.flatten).foreach { case (sink, source) =>
     connectExuInput(sink, source)
+    sink.bits.vstart.foreach(_ := csrio.vpu.vstart)
     val enableMdp = Constantin.createRecord("EnableMdp", true)
     sink.bits.pc.foreach(_ := source.bits.data.pc.get + (source.bits.ctrl.ftqOffset.get << instOffsetBits))
     sink.bits.loadWaitBit.foreach(_ := Mux(enableMdp, source.bits.loadWaitBit.get, false.B))
diff --git a/src/main/scala/xiangshan/backend/BackendParams.scala b/src/main/scala/xiangshan/backend/BackendParams.scala
index 12ac0a5b7a5..de4c0a990ab 100644
--- a/src/main/scala/xiangshan/backend/BackendParams.scala
+++ b/src/main/scala/xiangshan/backend/BackendParams.scala
@@ -272,6 +272,26 @@ case class BackendParams(
       .sortBy { case (port, _) => port }
   }
 
+  /**
+   * Get oldvd vector regfile read port params
+   *
+   * @return Seq[port -> Seq[(exuIdx, priority)] ]
+   */
+  def getOldVdRdPortParams: Seq[(Int, Seq[(Int, Int)])] = {
+    allRealExuParams
+      .filter(_.oldVdRD != null)
+      .map(x => x.oldVdRD -> x.exuIdx)
+      .groupBy { case (rdCfg, exuIdx) => rdCfg.port }
+      .map {
+        case (port, rdIdxSeq) =>
+          port -> rdIdxSeq.map { case (rd, exuIdx) => (exuIdx, rd.priority) }
+      }
+      .toSeq
+      .sortBy { case (port, _) => port }
+  }
+
+  def getOldVdRdPortIndices = getOldVdRdPortParams.map(_._1)
+
   /**
     * Get regfile write back port params
     *
@@ -330,6 +350,7 @@ case class BackendParams(
     dataCfg match {
       case VlData() => this.getVlRdPortParams.map(_._1)
       case V0Data() => this.getV0RdPortParams.map(_._1)
+      case VecData() => this.getRdPortParams(dataCfg).map(_._1) ++ this.getOldVdRdPortIndices
       case _ => this.getRdPortParams(dataCfg).map(_._1)
     }
   }
@@ -354,8 +375,8 @@ case class BackendParams(
     rdCfgs
   }
 
-  def getRdCfgsIntSch[T <: RdConfig](implicit tag: ClassTag[T]): Seq[Seq[Seq[RdConfig]]] = {
-    val rdCfgs: Seq[Seq[Seq[RdConfig]]] = intSchdParams.get.issueBlockParams.map(
+  def getRdCfgs[T <: RdConfig](schdBlockParams: SchdBlockParams)(implicit tag: ClassTag[T]): Seq[Seq[Seq[RdConfig]]] = {
+    val rdCfgs: Seq[Seq[Seq[RdConfig]]] = schdBlockParams.issueBlockParams.map(
       _.exuBlockParams.map(
         _.rfrPortConfigs.map(
           _.collectFirst { case x: T => x }
@@ -363,31 +384,20 @@ case class BackendParams(
         )
       )
     )
+
     rdCfgs
   }
 
+  def getRdCfgsIntSch[T <: RdConfig](implicit tag: ClassTag[T]): Seq[Seq[Seq[RdConfig]]] = {
+    this.getRdCfgs[T](intSchdParams.get)(tag)
+  }
+
   def getRdCfgsFltSch[T <: RdConfig](implicit tag: ClassTag[T]): Seq[Seq[Seq[RdConfig]]] = {
-    val rdCfgs: Seq[Seq[Seq[RdConfig]]] = fpSchdParams.get.issueBlockParams.map(
-      _.exuBlockParams.map(
-        _.rfrPortConfigs.map(
-          _.collectFirst { case x: T => x }
-            .getOrElse(NoRD())
-        )
-      )
-    )
-    rdCfgs
+    this.getRdCfgs[T](fpSchdParams.get)(tag)
   }
 
   def getRdCfgsVecSch[T <: RdConfig](implicit tag: ClassTag[T]): Seq[Seq[Seq[RdConfig]]] = {
-    val rdCfgs: Seq[Seq[Seq[RdConfig]]] = vecSchdParams.get.issueBlockParams.map(
-      _.exuBlockParams.map(
-        _.rfrPortConfigs.map(
-          _.collectFirst { case x: T => x }
-            .getOrElse(NoRD())
-        )
-      )
-    )
-    rdCfgs
+    this.getRdCfgs[T](vecSchdParams.get)(tag)
   }
 
   def getVlRdCfgs: Seq[Seq[Seq[VlRD]]] = {
@@ -445,6 +455,7 @@ case class BackendParams(
   def getFpRfReadSize = {
     this.fpPregParams.numRead.getOrElse(this.getRdPortIndices(FpData()).size)
   }
+
   /**
     * Get size of read ports of vec regfile
     *
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 63d29289990..c399d238666 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -27,6 +27,7 @@ import xiangshan.mem.VecMissalignedDebugBundle
 import utility._
 import xiangshan.backend.decode.opcode.{Latency, Opcode}
 import xiangshan.backend.decode.opcode.Opcode.Opcode
+import xiangshan.backend.vector.VLdMergeUnit.VldMergeInfo
 
 
 object Bundles {
@@ -82,24 +83,6 @@ object Bundles {
     sink.bits.selImm := 0.U
   }
 
-  def connectMemNewExuOutput(sink: DecoupledIO[NewExuOutput], source: DecoupledIO[ExuOutput]) = {
-    sink.valid := source.valid
-    source.ready := sink.ready
-    connectSamePort(sink.bits.toRob.bits, source.bits)
-    connectSamePort(sink.bits, source.bits)
-    sink.bits.toRob.valid             := source.valid
-    sink.bits.toIntRf.foreach(_.valid := source.bits.intWen.get)
-    sink.bits.toIntRf.foreach(_.bits  := source.bits.data(0))
-    sink.bits.toFpRf. foreach(_.valid := source.bits.fpWen.get)
-    sink.bits.toFpRf. foreach(_.bits  := source.bits.data(0))
-    sink.bits.toVecRf.foreach(_.valid := source.bits.vecWen.get)
-    sink.bits.toVecRf.foreach(_.bits  := source.bits.data(0))
-    sink.bits.toV0Rf. foreach(_.valid := source.bits.v0Wen.get)
-    sink.bits.toV0Rf. foreach(_.bits  := source.bits.data(0))
-    sink.bits.toVlRf. foreach(_.valid := source.bits.vlWen.get)
-    sink.bits.toVlRf. foreach(_.bits  := source.bits.data(0))
-  }
-
   def connectWriteBackRob(sink: WriteBackRobBundle, source: NewExuOutput) = {
     connectSamePort(sink, source.toRob.bits)
     connectSamePort(sink, source)
@@ -483,6 +466,8 @@ object Bundles {
     val robIdx    = new RobPtr
     val chanelIdx = UInt(log2Up(RenameWidth).W)
     val psrc      = Vec(numSrc, UInt(PhyRegIdxWidth.W))
+    val oldVdPsrc = Option.when(params.needOldVdLazyRead)(UInt(VfPhyRegIdxWidth.W))
+    val oldVdSrcState = Option.when(params.needOldVdLazyRead)(SrcState())
     val psrcV0    = Option.when(params.readV0Rf)(UInt(V0PhyRegIdxWidth.W))
     val psrcVl    = Option.when(params.readVlRf)(UInt(VlPhyRegIdxWidth.W))
     val pdest     = UInt(PhyRegIdxWidth.W)
@@ -519,14 +504,15 @@ object Bundles {
     val fuOpType = Opcode()
     val selImm   = Option.when(params.needImm)(SelImm())
     val imm      = Option.when(params.needImm)(UInt((params.deqImmTypesMaxLen).W))
-    val vm       = Option.when(params.inVfSchd)(Bool())
+    val vm       = Option.when(params.inVfSchd || params.needVPUCtrl)(Bool())
     val frm      = Option.when(params.needSrcFrm)(Frm())
     val oldVType = Option.when(params.writeVType)(VType())
     val vtype    = Option.when(params.readVlRf || params.inVfSchd)(VType())
     val fflagsWen = Option.when(params.writeFflags)(Bool())
-    val uopIdx   = Option.when(params.inVfSchd)(UopIdx())
-    val lastUop  = Option.when(params.inVfSchd)(Bool())
+    val uopIdx   = Option.when(params.inVfSchd || params.isMemAddrIQ)(UopIdx())
+    val lastUop  = Option.when(params.inVfSchd || params.isMemAddrIQ)(Bool())
     // from rename
+    val oldVdPsrc = Option.when(params.needOldVdLazyRead)(UInt(VfPhyRegIdxWidth.W))
     val rasAction = Option.when(params.needRasAction)(BranchAttribute.RasAction())
     // for mdp
     val storeSetHit    = Option.when(params.isLdAddrIQ || params.isStAddrIQ)(Bool())
@@ -549,15 +535,16 @@ object Bundles {
     val selImm   = Option.when(params.needImm)(SelImm())
     val imm      = Option.when(params.needImm)(UInt((params.deqImmTypesMaxLen).W))
     val frm      = Option.when(params.needSrcFrm)(Frm())
-    val vm       = Option.when(params.issueBlockParam.inVfSchd)(Bool())
+    val vm       = Option.when(params.issueBlockParam.inVfSchd || params.issueBlockParam.needVPUCtrl)(Bool())
     val vtype    = Option.when(params.readVlRf)(VType())
     val fflagsWen = Option.when(params.writeFflags)(Bool())
-    val uopIdx   = Option.when(params.issueBlockParam.inVfSchd)(UopIdx())
-    val lastUop  = Option.when(params.issueBlockParam.inVfSchd)(Bool())
+    val uopIdx   = Option.when(params.issueBlockParam.inVfSchd || params.issueBlockParam.isMemAddrIQ)(UopIdx())
+    val lastUop  = Option.when(params.issueBlockParam.inVfSchd || params.issueBlockParam.isMemAddrIQ)(Bool())
     // from rename
     val rasAction = Option.when(params.needRasAction)(BranchAttribute.RasAction())
     // psrc are used in datapath to generate regfile's bank Ren
     val psrc      = Vec(params.numRegSrc, UInt(params.rdPregIdxWidth.W))
+    val oldVdPsrc = Option.when(params.needOldVdLazyRead)(UInt(VfPhyRegIdxWidth.W))
     val psrcV0    = Option.when(params.readV0Rf)(UInt(V0PhyRegIdxWidth.W))
     val psrcVl    = Option.when(params.readVlRf)(UInt(VlPhyRegIdxWidth.W))
     // for mdp
@@ -654,6 +641,7 @@ object Bundles {
     val oldVType        = VType()
     val vtype           = VType()
     val vlsInstr        = Bool()
+    val vm              = Bool()
     val fflagsWen       = Bool()
     val isMove          = Bool()
     val isDropAmocasSta = Bool()
@@ -965,14 +953,15 @@ object Bundles {
     val exuSources     = Option.when(exuParams.isIQWakeUpSink)(Vec(exuParams.numRegSrc, ExuSource(exuParams)))
     val loadDependency = OptionWrapper(exuParams.needLoadDependency, Vec(LoadPipelineWidth, UInt(LoadDependencyWidth.W)))
     val isRVC          = Option.when(exuParams.needIsRVC)(Bool())
+    val oldVdPsrc      = Option.when(exuParams.needOldVdLazyRead)(UInt(VfPhyRegIdxWidth.W))
     val predTaken      = Option.when(exuParams.needTaken)(Bool())
     val fuOpType       = FuOpType()
     val selImm         = Option.when(exuParams.needImm)(SelImm())
     val imm            = Option.when(exuParams.needImm)(UInt(exuParams.deqImmTypesMaxLen.W))
     val frm            = Option.when(exuParams.needSrcFrm)(Frm())
-    val vm       = Option.when(iqParams.inVfSchd)(Bool())
-    val uopIdx   = Option.when(iqParams.inVfSchd)(UopIdx())
-    val lastUop  = Option.when(iqParams.inVfSchd)(Bool())
+    val vm       = Option.when(iqParams.inVfSchd || exuParams.needVPUCtrl)(Bool())
+    val uopIdx   = Option.when(iqParams.inVfSchd || exuParams.needVPUCtrl || exuParams.hasMemAddrFu)(UopIdx())
+    val lastUop  = Option.when(iqParams.inVfSchd || exuParams.needVPUCtrl)(Bool())
     val oldVType = Option.when(exuParams.writeVType)(VType())
     val vtype    = Option.when(exuParams.readVlRf)(VType())
     val fflagsWen = Option.when(exuParams.writeFflags)(Bool())
@@ -1024,6 +1013,7 @@ object Bundles {
       this.exuSources.foreach(_ := source.exuSources.get)
 
       this.loadDependency.foreach(_ := source.loadDependency.get)
+      this.oldVdPsrc.foreach(_ := 0.U)
 
       this.perfDebugInfo.foreach(_ := source.perfDebugInfo.get)
       this.debug_seqNum.foreach(_  := source.debug_seqNum.get)
@@ -1080,6 +1070,7 @@ object Bundles {
 
       this.lqIdx.foreach(_ := source.lqIdx.get)
       this.sqIdx.foreach(_ := source.sqIdx.get)
+      this.oldVdPsrc.foreach(_ := source.oldVdPsrc.get)
     }
   }
 
@@ -1158,6 +1149,7 @@ object Bundles {
     val src           = Vec(params.numRegSrc, UInt(params.srcDataBitsMax.W))
     val v0            = Option.when(params.readV0Rf)(V0())
     val vl            = Option.when(params.readVlRf)(Vl())
+    val vstart        = Option.when(params.readVstart)(Vl())
     val is0Lat        = Option.when(params.fuConfigs.map(x => x.latency.latencyVal.getOrElse(1) == 0 && !x.hasNoDataWB).reduce(_ || _))(Bool())
     val copySrc       = if(hasCopySrc) Some(Vec(params.numCopySrc, Vec(if(params.numRegSrc < 2) 1 else 2, UInt(params.srcDataBitsMax.W)))) else None
     val imm           = UInt(64.W)
@@ -1182,7 +1174,8 @@ object Bundles {
     val v0Wen         = if (params.needV0Wen)     Some(Bool())                        else None
     val vlWen         = if (params.needVlWen)     Some(Bool())                        else None
     val vm            = if (params.needVPUCtrl)   Some(Bool())                        else None
-    val uopIdx        = if (params.needVPUCtrl)   Some(UopIdx())                      else None
+    // Memory address EXUs need the uop index too: a vector memory uop selects its own element block with it.
+    val uopIdx        = if (params.needVPUCtrl || params.hasMemAddrFu) Some(UopIdx())  else None
     val lastUop       = if (params.needVPUCtrl)   Some(Bool())                        else None
     val frm           = if (params.needSrcFrm)    Some(Frm())                         else None
     val fflagsWen     = if (params.writeFflags)   Some(Bool())                       else None
@@ -1203,6 +1196,7 @@ object Bundles {
     // only vector load store need
     val lqIdx = OptionWrapper(params.hasLoadFu, new LqPtr)
     val sqIdx = OptionWrapper(params.hasLoadFu || params.hasStoreAddrFu || params.hasStdFu || params.hasVStdFu, new SqPtr)
+    val oldVdPsrc = Option.when(params.needOldVdLazyRead)(UInt(VfPhyRegIdxWidth.W))
     val dataSources = Vec(params.numRegSrc, DataSource())
     val exuSources = OptionWrapper(params.isIQWakeUpSink, Vec(params.numRegSrc, ExuSource(params)))
     val loadDependency = OptionWrapper(params.needLoadDependency, Vec(LoadPipelineWidth, UInt(LoadDependencyWidth.W)))
@@ -1245,6 +1239,7 @@ object Bundles {
       this.ssid          .foreach(_ := source.ssid.get)
       this.lqIdx         .foreach(_ := source.lqIdx.get)
       this.sqIdx         .foreach(_ := source.sqIdx.get)
+      this.oldVdPsrc     .foreach(_ := source.oldVdPsrc.get)
     }
 
     def toDynInst(): DynInst = {
@@ -1277,6 +1272,11 @@ object Bundles {
       uop.perfDebugInfo  := this.perfDebugInfo.getOrElse(0.U.asTypeOf(new PerfDebugInfo))
       uop.debug_seqNum   := this.debug_seqNum.getOrElse(0.U.asTypeOf(InstSeqNum()))
       uop.vtype          := this.vtype.getOrElse(0.U.asTypeOf(VType()))
+      uop.vm             := this.vm.getOrElse(false.B)
+      uop.uopIdx         := this.uopIdx.getOrElse(0.U)
+      this.oldVdPsrc.foreach { oldVdPsrc =>
+        uop.psrc(2) := oldVdPsrc
+      }
       uop.frm            := this.frm.getOrElse(0.U.asTypeOf(Frm()))
       uop.isRVC          := this.isRVC.getOrElse(false.B)
       uop.rasAction      := this.rasAction.getOrElse(0.U)
@@ -1300,7 +1300,8 @@ object Bundles {
     val vlWen          = Option.when(params.needVlWen)(Bool())
     val fflagsWen      = Option.when(params.writeFflags)(Bool())
     val vm             = Option.when(params.needVPUCtrl)(Bool())
-    val uopIdx         = Option.when(params.needVPUCtrl)(UopIdx())
+    // Kept in step with ExuInput.uopIdx: memory address EXUs select their element block with it.
+    val uopIdx         = Option.when(params.needVPUCtrl || params.hasMemAddrFu)(UopIdx())
     val lastUop        = Option.when(params.needVPUCtrl)(Bool())
     val frm            = Option.when(params.needSrcFrm)(Frm())
     val oldVType       = Option.when(params.writeVType)(VType())
@@ -1356,6 +1357,7 @@ object Bundles {
     val ssid           = Option.when(params.hasLoadExu || params.hasStoreAddrExu)(UInt(SSIDWidth.W))
     val lqIdx          = Option.when(params.hasLoadExu)(new LqPtr)
     val sqIdx          = Option.when(params.hasLoadExu || params.hasStoreAddrFu || params.hasStdFu || params.hasVStdFu)(new SqPtr)
+    val oldVdPsrc      = Option.when(params.needOldVdLazyRead)(UInt(VfPhyRegIdxWidth.W))
     val perfDebugInfo  = Option.when(backendParams.debugEn)(new PerfDebugInfo())
     val debug_seqNum   = Option.when(backendParams.debugEn)(InstSeqNum())
   }
@@ -1416,6 +1418,20 @@ object Bundles {
     val debug_seqNum = OptionWrapper(backendParams.debugEn, InstSeqNum())
   }
 
+  class VLoadMeta(implicit p: Parameters) extends XSBundle {
+    val vstart    = Vstart()
+    val vuopIdx   = UopIdx()
+    val nf        = Nf()
+    val vsew      = VSew()
+    val veew      = VEew()
+    val vlmul     = VLmul()
+    val isVecLoad = Bool()
+    val isVlm     = Bool()
+    val isStrided = Bool()
+    val isIndexed = Bool()
+    val isWhole   = Bool()
+  }
+
   class ExuOutputToRob(val params: ExeUnitParams)(implicit p: Parameters) extends Bundle {
     val robIdx       = new RobPtr
     val fflags       = Option.when(params.writeFflags)(UInt(5.W))
@@ -1429,6 +1445,7 @@ object Bundles {
     val replay       = Option.when(params.replayInst)(Bool())
     val lqIdx        = Option.when(params.hasLoadFu)(new LqPtr())
     val sqIdx        = Option.when(params.hasStoreAddrFu || params.hasStdFu || params.hasVStdFu)(new SqPtr())
+    val vLoadMeta    = Option.when(params.hasLoadFu)(new VLoadMeta())
   }
   class NewExuOutput(
     val params: ExeUnitParams,
@@ -1444,6 +1461,8 @@ object Bundles {
     val toVecRf        = Option.when(params.writeVecRf)(ValidIO(UInt(VLEN.W)))
     val toV0Rf         = Option.when(params.writeV0Rf)(ValidIO(UInt(params.destDataBitsMax.W)))
     val toVlRf         = Option.when(params.writeVlRf)(ValidIO(UInt(params.destDataBitsMax.W)))
+    val vldMergeInfo   = Option.when(params.needOldVdLazyRead)(ValidIO(new VldMergeInfo))
+    val vldToRVP       = Option.when(params.needOldVdLazyRead)(ValidIO(UInt(VfPhyRegIdxWidth.W)))
     val redirect       = Option.when(params.hasRedirect)(ValidIO(new Redirect))
     val isFromLoadUnit = Option.when(params.hasLoadFu)(Bool())
     val debug          = new DebugBundle
@@ -1499,6 +1518,11 @@ object Bundles {
         dst.valid := src.valid
         dst.bits  := src.bits.data
       }
+      res.vldMergeInfo.foreach(info => info := 0.U.asTypeOf(info))
+      res.vldToRVP.foreach { req =>
+        req.valid := false.B
+        req.bits := 0.U
+      }
       res.pdest := ((toIntRf, toFpRf) match {
         case (Some(int), Some(fp)) => Mux(int.valid, int.bits.pdest, fp.bits.pdest)
         case (Some(int), None)     => int.bits.pdest
@@ -1712,6 +1736,7 @@ object Bundles {
     val lqIdx         = Option.when(params.hasLoadFu)(new LqPtr())
     val sqIdx         = Option.when(params.hasStoreAddrFu || params.hasStdFu)(new SqPtr())
     val trigger       = Option.when(params.trigger)(TriggerAction())
+    val vLoadMeta     = Option.when(params.hasLoadFu)(new VLoadMeta())
     val data          = UInt(params.destDataBitsMax.W)
     val pdest         = UInt(params.wbPregIdxWidth.W)
     val vecWen        = Option.when(params.writeVecRf)(Bool())
diff --git a/src/main/scala/xiangshan/backend/Region.scala b/src/main/scala/xiangshan/backend/Region.scala
index 7cb0defe8c0..d16f98b7b5a 100644
--- a/src/main/scala/xiangshan/backend/Region.scala
+++ b/src/main/scala/xiangshan/backend/Region.scala
@@ -101,7 +101,7 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
       }
       if (iq.param.numIntSrc == 0) wakeUp.bits.rfWen := false.B
       if (iq.param.numFpSrc == 0) wakeUp.bits.fpWen := false.B
-      if (iq.param.numVfSrc == 0) wakeUp.bits.vecWen := false.B
+      if (iq.param.numVfSrc == 0 && !iq.param.needOldVdLazyRead) wakeUp.bits.vecWen := false.B
       if (iq.param.numV0Src == 0) wakeUp.bits.v0Wen := false.B
       if (iq.param.numVlSrc == 0) wakeUp.bits.vlWen := false.B
     }
@@ -111,7 +111,7 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
       connectSamePort(wakeUp.bits, wakeUpIn.bits)
       if (iq.param.numIntSrc == 0) wakeUp.bits.rfWen := false.B
       if (iq.param.numFpSrc == 0) wakeUp.bits.fpWen := false.B
-      if (iq.param.numVfSrc == 0) wakeUp.bits.vecWen := false.B
+      if (iq.param.numVfSrc == 0 && !iq.param.needOldVdLazyRead) wakeUp.bits.vecWen := false.B
       if (iq.param.numV0Src == 0) wakeUp.bits.v0Wen := false.B
       if (iq.param.numVlSrc == 0) wakeUp.bits.vlWen := false.B
     }
@@ -218,12 +218,26 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
     println(s"[Region] vec write int port = ${idxes}")
     val wakeupFromWB = MixedVecInit(idxes.map(x => io.fromIntWb(x)))
     val wakeupFromWBDelayed = RegNext(wakeupFromWB)
+    val wakeupFromVfWBDelayed = RegNext(io.fromVfWb)
+    val wakeupFromVlWBDelayed = RegNext(io.fromVlWb)
     issueQueues.map { case iq =>
       val vecExuIndices = params.backendParam.allExuParams.filter(x => x.isVfExeUnit || x.isMemExeUnit && x.needVecWen).map(_.exuIdx)
       println(s"[Region_int] vecExuIndices = ${vecExuIndices}")
-      val vecWBIndices = iq.io.wakeupFromWB.zipWithIndex.filter(x => x._1.bits.exuIndices.intersect(vecExuIndices).nonEmpty).map(_._2)
-      println(s"[Region_int] vecWBIndices = ${vecWBIndices}")
-      vecWBIndices.zip(wakeupFromWB).zip(wakeupFromWBDelayed).map { case ((i, source1), source2) =>
+      val vecExuIntWBIndices = iq.io.wakeupFromWB.zipWithIndex.filter { x =>
+        x._1.bits.dataConfig.isInstanceOf[IntData] && x._1.bits.exuIndices.intersect(vecExuIndices).nonEmpty
+      }.map(_._2)
+      println(s"[Region_int] vecExuIntWBIndices = ${vecExuIntWBIndices}")
+      vecExuIntWBIndices.zip(wakeupFromWB).zip(wakeupFromWBDelayed).map { case ((i, source1), source2) =>
+        connectWakeupWB(iq.io.wakeupFromWB(i), source1)
+        connectWakeupWB(iq.io.wakeupFromWBDelayed(i), source2)
+      }
+      val vfWBIndices = iq.io.wakeupFromWB.zipWithIndex.filter(_._1.bits.dataConfig.isInstanceOf[VecData]).map(_._2)
+      vfWBIndices.zip(io.fromVfWb).zip(wakeupFromVfWBDelayed).map { case ((i, source1), source2) =>
+        connectWakeupWB(iq.io.wakeupFromWB(i), source1)
+        connectWakeupWB(iq.io.wakeupFromWBDelayed(i), source2)
+      }
+      val vlWBIndices = iq.io.wakeupFromWB.zipWithIndex.filter(_._1.bits.dataConfig.isInstanceOf[VlData]).map(_._2)
+      vlWBIndices.zip(io.fromVlWb).zip(wakeupFromVlWBDelayed).map { case ((i, source1), source2) =>
         connectWakeupWB(iq.io.wakeupFromWB(i), source1)
         connectWakeupWB(iq.io.wakeupFromWBDelayed(i), source2)
       }
diff --git a/src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala b/src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala
index 2da915da45f..fe8beb28db2 100644
--- a/src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala
+++ b/src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala
@@ -121,8 +121,6 @@ class VecExcpDataMergeModule(implicit p: Parameters) extends XSModule {
   )
 
   private val sNoExcp_handleUntil = sNoExcp_maxVdIdx(3, 0) // [1, 8]
-  // strided vector load need 2 uop to move data, so skip these reg maps
-  private val sNoExcp_writeOffset = Mux(sNoExcp_vecExcpInfo.bits.isStride, 2.U, 1.U)
 
   private val sWaitRab_vecExcpInfo     = RegNextWithEnable(sNoExcp_vecExcpInfo)
 
@@ -340,8 +338,8 @@ class VecExcpDataMergeModule(implicit p: Parameters) extends XSModule {
             }
           }
         }.otherwise {
-          (1 until RabCommitWidth).map { idx =>
-            val vdIdx = idx - 1
+          (0 until RabCommitWidth).map { idx =>
+            val vdIdx = idx
             when(regWriteFromRabVec(idx).valid) {
               regMaps(vdIdx).lreg := regWriteFromRabVec(idx).bits.lreg
               regMaps(vdIdx).newPreg := regWriteFromRabVec(idx).bits.preg
@@ -361,8 +359,8 @@ class VecExcpDataMergeModule(implicit p: Parameters) extends XSModule {
             }
           }
         }.otherwise {
-          (0 until MaxLMUL + 1 - RabCommitWidth).map { idx =>
-            val vdIdx = idx - 1 + RabCommitWidth
+          (0 until MaxLMUL - RabCommitWidth).map { idx =>
+            val vdIdx = idx + RabCommitWidth
             when(regWriteFromRabVec(idx).valid) {
               regMaps(vdIdx).lreg := regWriteFromRabVec(idx).bits.lreg
               regMaps(vdIdx).newPreg := regWriteFromRabVec(idx).bits.preg
@@ -383,8 +381,8 @@ class VecExcpDataMergeModule(implicit p: Parameters) extends XSModule {
             }
           }
         }.otherwise {
-          (1 until RabCommitWidth).map { idx =>
-            val vdIdx = idx - 1
+          (0 until RabCommitWidth).map { idx =>
+            val vdIdx = idx
             when(regWriteFromRatVec(idx).valid) {
               regMaps(vdIdx).oldPreg := regWriteFromRatVec(idx).bits
               ratCommitted(vdIdx) := true.B
@@ -402,8 +400,8 @@ class VecExcpDataMergeModule(implicit p: Parameters) extends XSModule {
             }
           }
         }.otherwise {
-          (0 until MaxLMUL + 1 - RabCommitWidth).map { idx =>
-            val vdIdx = idx - 1 + RabCommitWidth
+          (0 until MaxLMUL - RabCommitWidth).map { idx =>
+            val vdIdx = idx + RabCommitWidth
             when(regWriteFromRatVec(idx).valid) {
               regMaps(vdIdx).oldPreg := regWriteFromRatVec(idx).bits
               ratCommitted(vdIdx) := true.B
@@ -651,4 +649,3 @@ class HWRange(w: Int) extends Bundle {
 object HWRange {
   def apply(w: Int)(_from: Bits, _until: Bits): HWRange = Wire(new HWRange(w)).apply(_from, _until)
 }
-
diff --git a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
index 9aba5eabc16..2e4f9847bd4 100644
--- a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
+++ b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
@@ -217,6 +217,7 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
     }
     exuInput.bits.vl.foreach { _ := fromDPs(exuIdx).bits.vl.get }
     exuInput.bits.v0.foreach { _ := fromDPs(exuIdx).bits.v0.get }
+    exuInput.bits.vstart.foreach { _ := 0.U }
 
     if (exuParm.hasBrhFu || exuParm.hasCSR || exuParm.hasFence) {
       val thisPcOffset = exuInput.bits.getPcOffset()
diff --git a/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala b/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
index 6daaac0bb0a..c7672ee50e9 100644
--- a/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
+++ b/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
@@ -429,6 +429,8 @@ object Opcode {
     def isAllUS   (op: UInt): Bool = Cat(Seq(US, WHOLE, MASK).map(_ === getMemOpType(op))).orR
     // vle, vse
     def isUStride (op: UInt): Bool = getMemOpType(op) === US
+    // vleff
+    def isFof     (op: UInt): Bool = op(4) && getMemOpType(op) === US
     // vlnr, vsnf
     def isWhole   (op: UInt): Bool = getMemOpType(op) === WHOLE
     // vlm, vsm
@@ -472,61 +474,61 @@ object Opcode {
      * Since segment number and the opcode are orthogonal, segment number will be passed separatedly in some field of bundle.
      */
 
-    val vle8        = Value(US    , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp
-    val vle16       = Value(US    , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp
-    val vle32       = Value(US    , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp
-    val vle64       = Value(US    , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp
-
-    val vle8ff      = Value(US    , nonH, nonX, isFof , VB, uopLoad) + VpWen + Src1Gp
-    val vle16ff     = Value(US    , nonH, nonX, isFof , VH, uopLoad) + VpWen + Src1Gp
-    val vle32ff     = Value(US    , nonH, nonX, isFof , VW, uopLoad) + VpWen + Src1Gp
-    val vle64ff     = Value(US    , nonH, nonX, isFof , VD, uopLoad) + VpWen + Src1Gp
-
-    val vlse8       = Value(CS    , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Gp
-    val vlse16      = Value(CS    , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Gp
-    val vlse32      = Value(CS    , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Gp
-    val vlse64      = Value(CS    , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Gp
-
-    val vlm         = Value(MASK  , nonH, nonX, nonFof, VB, uopLoad) + VpWen + VmWen + Src1Gp
-
-    val vlnre8      = Value(MASK  , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp
-    val vlnre16     = Value(MASK  , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp
-    val vlnre32     = Value(MASK  , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp
-    val vlnre64     = Value(MASK  , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp
-
-    val vluxei8e8   = Value(IUEI8 , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei8e16  = Value(IUEI8 , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei8e32  = Value(IUEI8 , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei8e64  = Value(IUEI8 , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei16e8  = Value(IUEI16, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei16e16 = Value(IUEI16, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei16e32 = Value(IUEI16, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei16e64 = Value(IUEI16, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei32e8  = Value(IUEI32, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei32e16 = Value(IUEI32, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei32e32 = Value(IUEI32, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei32e64 = Value(IUEI32, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei64e8  = Value(IUEI64, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei64e16 = Value(IUEI64, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei64e32 = Value(IUEI64, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vluxei64e64 = Value(IUEI64, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
-
-    val vloxei8e8   = Value(IOEI8 , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei8e16  = Value(IOEI8 , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei8e32  = Value(IOEI8 , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei8e64  = Value(IOEI8 , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei16e8  = Value(IOEI16, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei16e16 = Value(IOEI16, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei16e32 = Value(IOEI16, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei16e64 = Value(IOEI16, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei32e8  = Value(IOEI32, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei32e16 = Value(IOEI32, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei32e32 = Value(IOEI32, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei32e64 = Value(IOEI32, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei64e8  = Value(IOEI64, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei64e16 = Value(IOEI64, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei64e32 = Value(IOEI64, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp
-    val vloxei64e64 = Value(IOEI64, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp
+    val vle8        = Value(US    , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + VlRen
+    val vle16       = Value(US    , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + VlRen
+    val vle32       = Value(US    , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + VlRen
+    val vle64       = Value(US    , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + VlRen
+
+    val vle8ff      = Value(US    , nonH, nonX, isFof , VB, uopLoad) + VpWen + Src1Gp + VlRen
+    val vle16ff     = Value(US    , nonH, nonX, isFof , VH, uopLoad) + VpWen + Src1Gp + VlRen
+    val vle32ff     = Value(US    , nonH, nonX, isFof , VW, uopLoad) + VpWen + Src1Gp + VlRen
+    val vle64ff     = Value(US    , nonH, nonX, isFof , VD, uopLoad) + VpWen + Src1Gp + VlRen
+
+    val vlse8       = Value(CS    , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Gp + VlRen
+    val vlse16      = Value(CS    , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Gp + VlRen
+    val vlse32      = Value(CS    , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Gp + VlRen
+    val vlse64      = Value(CS    , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Gp + VlRen
+
+    val vlm         = Value(MASK  , nonH, nonX, nonFof, VB, uopLoad) + VpWen + VmWen + Src1Gp + VlRen
+
+    val vlnre8      = Value(MASK  , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + VlRen
+    val vlnre16     = Value(MASK  , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + VlRen
+    val vlnre32     = Value(MASK  , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + VlRen
+    val vlnre64     = Value(MASK  , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + VlRen
+
+    val vluxei8e8   = Value(IUEI8 , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei8e16  = Value(IUEI8 , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei8e32  = Value(IUEI8 , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei8e64  = Value(IUEI8 , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei16e8  = Value(IUEI16, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei16e16 = Value(IUEI16, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei16e32 = Value(IUEI16, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei16e64 = Value(IUEI16, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei32e8  = Value(IUEI32, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei32e16 = Value(IUEI32, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei32e32 = Value(IUEI32, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei32e64 = Value(IUEI32, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei64e8  = Value(IUEI64, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei64e16 = Value(IUEI64, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei64e32 = Value(IUEI64, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vluxei64e64 = Value(IUEI64, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+
+    val vloxei8e8   = Value(IOEI8 , nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei8e16  = Value(IOEI8 , nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei8e32  = Value(IOEI8 , nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei8e64  = Value(IOEI8 , nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei16e8  = Value(IOEI16, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei16e16 = Value(IOEI16, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei16e32 = Value(IOEI16, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei16e64 = Value(IOEI16, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei32e8  = Value(IOEI32, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei32e16 = Value(IOEI32, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei32e32 = Value(IOEI32, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei32e64 = Value(IOEI32, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei64e8  = Value(IOEI64, nonH, nonX, nonFof, VB, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei64e16 = Value(IOEI64, nonH, nonX, nonFof, VH, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei64e32 = Value(IOEI64, nonH, nonX, nonFof, VW, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
+    val vloxei64e64 = Value(IOEI64, nonH, nonX, nonFof, VD, uopLoad) + VpWen + Src1Gp + Src2Vp + VlRen
 
     private val prefetchI = bb"0000"
     private val prefetchR = bb"0001"
@@ -616,61 +618,56 @@ object Opcode {
      * Since segment number and the opcode are orthogonal, segment number will be passed separatedly in some field of bundle.
      */
 
-    val vse8        = Value(US    , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp
-    val vse16       = Value(US    , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp
-    val vse32       = Value(US    , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp
-    val vse64       = Value(US    , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp
+    val vse8        = Value(US    , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + VlRen
+    val vse16       = Value(US    , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + VlRen
+    val vse32       = Value(US    , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + VlRen
+    val vse64       = Value(US    , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + VlRen
 
-    val vse8ff      = Value(US    , nonH, nonX, isFof , VB, uopStore) + Src1Gp + Src3Vp
-    val vse16ff     = Value(US    , nonH, nonX, isFof , VH, uopStore) + Src1Gp + Src3Vp
-    val vse32ff     = Value(US    , nonH, nonX, isFof , VW, uopStore) + Src1Gp + Src3Vp
-    val vse64ff     = Value(US    , nonH, nonX, isFof , VD, uopStore) + Src1Gp + Src3Vp
+    val vsse8       = Value(CS    , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Gp + VlRen
+    val vsse16      = Value(CS    , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Gp + VlRen
+    val vsse32      = Value(CS    , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Gp + VlRen
+    val vsse64      = Value(CS    , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Gp + VlRen
 
-    val vsse8       = Value(CS    , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Gp
-    val vsse16      = Value(CS    , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Gp
-    val vsse32      = Value(CS    , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Gp
-    val vsse64      = Value(CS    , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Gp
-
-    val vsm         = Value(MASK  , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp
+    val vsm         = Value(MASK  , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + VlRen
 
     val vsnre8      = Value(MASK  , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp
     val vsnre16     = Value(MASK  , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp
     val vsnre32     = Value(MASK  , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp
     val vsnre64     = Value(MASK  , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp
 
-    val vsuxei8e8   = Value(IUEI8 , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei8e16  = Value(IUEI8 , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei8e32  = Value(IUEI8 , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei8e64  = Value(IUEI8 , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei16e8  = Value(IUEI16, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei16e16 = Value(IUEI16, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei16e32 = Value(IUEI16, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei16e64 = Value(IUEI16, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei32e8  = Value(IUEI32, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei32e16 = Value(IUEI32, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei32e32 = Value(IUEI32, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei32e64 = Value(IUEI32, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei64e8  = Value(IUEI64, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei64e16 = Value(IUEI64, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei64e32 = Value(IUEI64, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsuxei64e64 = Value(IUEI64, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
-
-    val vsoxei8e8   = Value(IOEI8 , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei8e16  = Value(IOEI8 , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei8e32  = Value(IOEI8 , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei8e64  = Value(IOEI8 , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei16e8  = Value(IOEI16, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei16e16 = Value(IOEI16, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei16e32 = Value(IOEI16, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei16e64 = Value(IOEI16, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei32e8  = Value(IOEI32, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei32e16 = Value(IOEI32, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei32e32 = Value(IOEI32, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei32e64 = Value(IOEI32, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei64e8  = Value(IOEI64, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei64e16 = Value(IOEI64, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei64e32 = Value(IOEI64, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp
-    val vsoxei64e64 = Value(IOEI64, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp
+    val vsuxei8e8   = Value(IUEI8 , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei8e16  = Value(IUEI8 , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei8e32  = Value(IUEI8 , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei8e64  = Value(IUEI8 , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei16e8  = Value(IUEI16, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei16e16 = Value(IUEI16, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei16e32 = Value(IUEI16, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei16e64 = Value(IUEI16, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei32e8  = Value(IUEI32, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei32e16 = Value(IUEI32, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei32e32 = Value(IUEI32, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei32e64 = Value(IUEI32, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei64e8  = Value(IUEI64, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei64e16 = Value(IUEI64, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei64e32 = Value(IUEI64, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsuxei64e64 = Value(IUEI64, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+
+    val vsoxei8e8   = Value(IOEI8 , nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei8e16  = Value(IOEI8 , nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei8e32  = Value(IOEI8 , nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei8e64  = Value(IOEI8 , nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei16e8  = Value(IOEI16, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei16e16 = Value(IOEI16, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei16e32 = Value(IOEI16, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei16e64 = Value(IOEI16, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei32e8  = Value(IOEI32, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei32e16 = Value(IOEI32, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei32e32 = Value(IOEI32, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei32e64 = Value(IOEI32, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei64e8  = Value(IOEI64, nonH, nonX, nonFof, VB, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei64e16 = Value(IOEI64, nonH, nonX, nonFof, VH, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei64e32 = Value(IOEI64, nonH, nonX, nonFof, VW, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
+    val vsoxei64e64 = Value(IOEI64, nonH, nonX, nonFof, VD, uopStore) + Src1Gp + Src3Vp + Src2Vp + VlRen
 
     // l1 cache op
     val cbo_zero  = IntIType(SCALAR, nonH, nonX, sign, CBO.zero , uopCbo) + NoSpec + BlockBack
diff --git a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
index 36044a650ce..e2ba9bb7daf 100644
--- a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
+++ b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
@@ -595,7 +595,16 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
         val thisSrcHasInt = allFuThisIQ.map(x => {x.srcData.map(xx => {if (j < xx.size) IntRegSrcDataSet.contains(xx(j)) else false}).reduce(_ || _)}).reduce(_ || _)
         val thisSrcHasFp  = allFuThisIQ.map(x => {x.srcData.map(xx => {if (j < xx.size) FpRegSrcDataSet.contains(xx(j))  else false}).reduce(_ || _)}).reduce(_ || _)
         val thisSrcHasVec = allFuThisIQ.map(x => {x.srcData.map(xx => {if (j < xx.size) VecRegSrcDataSet.contains(xx(j)) else false}).reduce(_ || _)}).reduce(_ || _)
-        val selSrcState = Seq(thisSrcHasInt || maskForStd, thisSrcHasFp || maskForStd, thisSrcHasVec || maskForVStd)
+        // Vector loads are scheduled by the integer issue queue.  Their
+        // third source slot carries oldVd, so it must use the VP busy-table
+        // state even though the FU source metadata does not classify it as a
+        // regular vector source.
+        val oldVdForVLoad = issue.needOldVdLazyRead && (j == 2)
+        val selSrcState = Seq(
+          thisSrcHasInt || maskForStd,
+          thisSrcHasFp || maskForStd,
+          thisSrcHasVec || maskForVStd || oldVdForVLoad,
+        )
         IQSelUop(temp).bits.srcState(j) := PriorityMux(oh, allSrcState)(j).zip(selSrcState).filter(_._2 == true).map(_._1).foldLeft(false.B)(_ || _).asUInt
       }
       IQSelUop(temp).bits.srcStateV0 := PriorityMux(oh, allSrcStateV0)
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
index 76101a6f935..b6264bc3a64 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
@@ -423,6 +423,7 @@ class ExeUnitImp(implicit p: Parameters, val exuParams: ExeUnitParams) extends X
   io.out.bits.toRob.bits.fflagsWen.   foreach(x => x := Mux1H(fuOutValidOH, fuOutBitsVec.map(_.ctrl.fflagsWen.getOrElse(false.B))))
   io.out.bits.toRob.bits.vxsat.       foreach(x => x := Mux1H(fuOutValidOH, fuOutresVec.map(_.vxsat.getOrElse(0.U.asTypeOf(io.out.bits.toRob.bits.vxsat.get)))))
   io.out.bits.toRob.bits.exceptionVec := ExceptSparseVec.mux1h(fuOutValidOH, fuOutBitsVec.map(_.ctrl.exceptionVec))
+  io.out.bits.toRob.bits.vLoadMeta.foreach(x => x := 0.U.asTypeOf(x))
   io.out.bits.toRob.bits.flushPipe.   foreach(x => x := Mux1H(fuOutValidOH, fuOutBitsVec.map(_.ctrl.flushPipe.getOrElse(0.U.asTypeOf(io.out.bits.toRob.bits.flushPipe.get)))))
   io.out.bits.toRob.bits.satpFlush.   foreach(x => x := Mux1H(fuOutValidOH, fuOutBitsVec.map(_.ctrl.satpFlush.getOrElse(0.U.asTypeOf(io.out.bits.toRob.bits.satpFlush.get)))))
   io.out.bits.toRob.bits.replay.      foreach(x => x := Mux1H(fuOutValidOH, fuOutBitsVec.map(_.ctrl.replay.getOrElse(0.U.asTypeOf(io.out.bits.toRob.bits.replay.get)))))
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
index 419b504e0b4..337a362f062 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
@@ -30,6 +30,7 @@ case class ExeUnitParams(
   v0WB          : V0WB = null,
   vlRD          : VlRD = null,
   vlWB          : VlWB = null,
+  oldVdRD       : VfRD = null,
 )(
   implicit
   val schdType: SchedulerType,
@@ -64,6 +65,7 @@ case class ExeUnitParams(
   val readVfRf: Boolean = numVfSrc > 0
   val readV0Rf: Boolean = fuConfigs.exists(_.readV0)
   val readVlRf: Boolean = fuConfigs.exists(_.readVl)
+  val readVstart: Boolean = hasLoadFu
   val writeIntRf: Boolean = fuConfigs.map(_.writeIntRf).reduce(_ || _)
   val writeFpRf: Boolean = fuConfigs.map(_.writeFpRf).reduce(_ || _)
   val writeVecRf: Boolean = fuConfigs.map(_.writeVecRf).reduce(_ || _)
@@ -104,6 +106,8 @@ case class ExeUnitParams(
   val needSrcFrm: Boolean = fuConfigs.map(_.needSrcFrm).reduce(_ || _)
   val needSrcVxrm: Boolean = fuConfigs.map(_.needSrcVxrm).reduce(_ || _)
   val needVPUCtrl: Boolean = fuConfigs.map(_.needVecCtrl).reduce(_ || _)
+  // Vector loads keep the old vector destination for the merge in VecRegion.
+  def needOldVdLazyRead = hasLoadFu && writeVecRf
   val writeVConfig: Boolean = fuConfigs.map(_.writeVlRf).reduce(_ || _)
   val writeVType: Boolean = fuConfigs.map(_.writeVType).reduce(_ || _)
   val needCriticalErrors: Boolean = fuConfigs.map(_.needCriticalErrors).reduce(_ || _)
diff --git a/src/main/scala/xiangshan/backend/fu/FuConfig.scala b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
index 89757ef88e4..375362aff3a 100644
--- a/src/main/scala/xiangshan/backend/fu/FuConfig.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
@@ -165,6 +165,7 @@ case class FuConfig (
   def needVecCtrl: Boolean = {
     import FuType._
     Seq(
+      ldu,
       vialu,
       vimac,
       vidiv,
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VStdWrapper.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VStdWrapper.scala
index 7ec92cea4ee..73afd99e265 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VStdWrapper.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VStdWrapper.scala
@@ -6,8 +6,13 @@ import xiangshan.backend.vector.fu.{Func, VecFuConfig}
 
 class VStdWrapper(cfg: VecFuConfig)(implicit p: Parameters) extends Func(cfg) {
   require(cfg.name == "vstd")
+  require(in.sqDeqPtr.isDefined && in.ex.head.bits.ctrl.sqIdx.isDefined)
 
   out.ex.zip(in.ex).foreach { case (outStage, inStage) =>
+    val cancel = !inStage.bits.ctrl.sqIdx.get.withInPhysicalQueue(in.sqDeqPtr.get)
+    when (cancel) {
+      outStage.valid := false.B
+    }
     outStage.bits.data.vstd.foreach { vstd =>
       vstd.fuType := cfg.fuType.U
       vstd.fuOpType := inStage.bits.ctrl.opcode
diff --git a/src/main/scala/xiangshan/backend/issue/EnqEntry.scala b/src/main/scala/xiangshan/backend/issue/EnqEntry.scala
index 35d32dcce5e..65bb911b619 100644
--- a/src/main/scala/xiangshan/backend/issue/EnqEntry.scala
+++ b/src/main/scala/xiangshan/backend/issue/EnqEntry.scala
@@ -137,6 +137,9 @@ class EnqEntry(isComp: Boolean)(implicit p: Parameters, params: IssueBlockParams
       srcStatusV0.srcState := entryReg.status.srcStatusV0.get.srcState | enqDelayOut1.srcV0WakeUpByWB.get
       srcStatusV0.dataSource.value := DataSource.reg // change it when support fast wakeup.
     }
+    currentStatus.srcStatusOldVd.foreach { case srcStatusOldVd =>
+      srcStatusOldVd.srcState := entryReg.status.srcStatusOldVd.get.srcState | enqDelayOut1.oldVdWakeUpByWB.get
+    }
   }
 
   if (params.hasIQWakeUp) {
diff --git a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
index 44a6abdcdb4..a50a6c1c488 100644
--- a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
+++ b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
@@ -7,7 +7,7 @@ import utils.MathUtils
 import utility.HasCircularQueuePtrHelper
 import xiangshan._
 import xiangshan.backend.Bundles._
-import xiangshan.backend.datapath.DataConfig.{V0Data, VlData}
+import xiangshan.backend.datapath.DataConfig.{V0Data, VecData, VlData}
 import xiangshan.backend.datapath.DataSource
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.vector.Bundles.{NumLsElem, VType}
@@ -25,6 +25,7 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val srcStatus             = Vec(params.numRegSrc, new SrcStatus)
     val srcStatusV0           = Option.when(params.readV0Rf)(new V0SrcStatus)
     val srcStatusVl           = Option.when(params.readVlRf)(new VlSrcStatus)
+    val srcStatusOldVd           = Option.when(params.needOldVdLazyRead)(new OldVdSrcStatus)
     //issue status
     val blocked               = Bool()
     val issued                = Bool()
@@ -35,7 +36,8 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     def srcReady: Bool        = {
       VecInit(srcStatus.map(_.srcState).map(SrcState.isReady)).asUInt.andR &&
         srcStatusVl.map(_.srcState).map(SrcState.isReady).getOrElse(true.B) &&
-        srcStatusV0.map(_.srcState).map(SrcState.isReady).getOrElse(true.B)
+        srcStatusV0.map(_.srcState).map(SrcState.isReady).getOrElse(true.B) &&
+        srcStatusOldVd.map(_.srcState).map(SrcState.isReady).getOrElse(true.B)
     }
 
     def canIssue: Bool        = {
@@ -73,6 +75,11 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val dataSource = DataSource()
   }
 
+  class OldVdSrcStatus(implicit p: Parameters, params: IssueBlockParams) extends XSBundle {
+    val psrc = UInt(VfPhyRegIdxWidth.W)
+    val srcState = SrcState()
+  }
+
   class StatusVecMemPart(implicit p:Parameters, params: IssueBlockParams) extends Bundle {
     val sqIdx                 = new SqPtr
     val lqIdx                 = new LqPtr
@@ -201,6 +208,7 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val srcV0WakeupByWB       = Bool()
     val vlWakeupByIntWb       = Bool()
     val vlWakeupByVfWb        = Bool()
+    val oldVdWakeupByWB       = Bool()
     val srcCancelVec          = Vec(params.numRegSrc, Bool())
     val srcLoadCancelVec      = Vec(params.numRegSrc, Bool())
     val srcLoadTransCancelVec = Vec(params.numRegSrc, Bool())
@@ -234,6 +242,13 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     common.srcLoadDependencyNext.zip(status.srcStatus.map(_.srcLoadDependency)).foreach { case (ldsNext, lds) =>
       ldsNext.zip(lds).foreach{ case (ldNext, ld) => ldNext := ld << 1 }
     }
+
+    common.oldVdWakeupByWB := status.srcStatusOldVd.map { srcStatusOldVd =>
+      commonIn.wakeUpFromWB
+        .filter(_.bits.dataConfig.isInstanceOf[VecData])
+        .map(bundle => bundle.bits.wakeUp(Seq((srcStatusOldVd.psrc, SrcType.vp)), bundle.valid).head)
+        .fold(false.B)(_ || _)
+    }.getOrElse(false.B)
     if(isEnq) {
       common.validRegNext     := Mux(commonIn.enq.valid && common.enqReady, true.B, Mux(common.clear, false.B, validReg))
     } else {
@@ -241,12 +256,10 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     }
 
     if (params.readVlRf) {
-      val wakeUpFromVl = VecInit(commonIn.wakeUpFromWB.filter(_.bits.dataConfig.isInstanceOf[VlData]).map{ bundle =>
+      val wakeUpFromVl = commonIn.wakeUpFromWB.filter(_.bits.dataConfig.isInstanceOf[VlData]).map{ bundle =>
         bundle.bits.wakeUpVl((status.srcStatusVl.get.psrc, SrcType.vp), bundle.valid)
-      })
-      val intSchdVlWbPort = p(XSCoreParamsKey).intSchdVlWbPort
-      // int wb is first bit of vlwb, which is after vfwb and v0wb
-      common.vlWakeupByIntWb  := wakeUpFromVl(intSchdVlWbPort)
+      }
+      common.vlWakeupByIntWb  := wakeUpFromVl.fold(false.B)(_ || _)
       // vf wb is second bit of wb
       common.vlWakeupByVfWb   := false.B
     } else {
@@ -308,10 +321,13 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     hasIQWakeupGet.srcWakeupByIQButCancel           := wakeupVec.map(x => VecInit(x.zip(cancelSel).map { case (wakeup, cancel) => wakeup && cancel }))
     hasIQWakeupGet.srcWakeupByIQWithoutCancel       := wakeupVec.map(x => VecInit(x))
     hasIQWakeupGet.wakeupLoadDependencyByIQVec      := commonIn.wakeUpFromIQ.map(_.bits.loadDependency).toSeq
+    val regSrcReadyBypass = VecInit(status.srcStatus.map(_.srcState).zip(hasIQWakeupGet.srcWakeupByIQWithoutCancel).map {
+      case (state, wakeupVec) => wakeupVec.asUInt.orR || SrcState.isReady(state)
+    }).asUInt.andR
+    val vlReadyBypass = status.srcStatusVl.map(src => SrcState.isReady(src.srcState)).getOrElse(true.B)
+    val oldVdReady = status.srcStatusOldVd.map(src => SrcState.isReady(src.srcState)).getOrElse(true.B)
     hasIQWakeupGet.canIssueBypass                   := validReg && !status.issued && !status.blocked &&
-      VecInit(status.srcStatus.map(_.srcState).zip(hasIQWakeupGet.srcWakeupByIQWithoutCancel).zipWithIndex.map { case ((state, wakeupVec), srcIdx) =>
-        wakeupVec.asUInt.orR | state
-      }).asUInt.andR
+      regSrcReadyBypass && vlReadyBypass && oldVdReady
   }
 
 
@@ -449,6 +465,11 @@ object EntryBundles extends HasCircularQueuePtrHelper {
           ),
         )
     }
+    entryUpdate.status.srcStatusOldVd.zip(status.srcStatusOldVd).foreach {
+      case (srcStatusOldVdNext, srcStatusOldVd) =>
+        srcStatusOldVdNext.psrc := srcStatusOldVd.psrc
+        srcStatusOldVdNext.srcState := srcStatusOldVd.srcState | common.oldVdWakeupByWB
+    }
 
     entryUpdate.status.blocked                        := false.B
     entryUpdate.status.issued                         := MuxCase(status.issued, Seq(
@@ -602,6 +623,7 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val srcWakeUpByWB: Vec[UInt]                            = Vec(params.numRegSrc, SrcState())
     val srcVlWakeUpByWB: Option[UInt]                       = Option.when(params.readVlRf)(SrcState())
     val srcV0WakeUpByWB: Option[UInt]                       = Option.when(params.readV0Rf)(SrcState())
+    val oldVdWakeUpByWB: Option[UInt]                       = Option.when(params.needOldVdLazyRead)(SrcState())
     val srcWakeUpByIQ: Vec[UInt]                            = Vec(params.numRegSrc, SrcState())
     val srcWakeUpByIQVec: Vec[Vec[Bool]]                    = Vec(params.numRegSrc, Vec(params.numWakeupFromIQ, Bool()))
     val srcCancelByLoad: Vec[Bool]                          = Vec(params.numRegSrc, Bool())
@@ -629,6 +651,12 @@ object EntryBundles extends HasCircularQueuePtrHelper {
           wakeup.bits.wakeUpV0((status.srcStatusV0.map(_.psrc).getOrElse(0.U), SrcType.v0), wakeup.valid)
       }.fold(false.B)(_ || _)
     )
+    enqDelayOut.oldVdWakeUpByWB.foreach { wakeup =>
+      wakeup := enqDelayIn.wakeUpFromWB
+        .filter(_.bits.dataConfig.isInstanceOf[VecData])
+        .map(bundle => bundle.bits.wakeUp(Seq((status.srcStatusOldVd.get.psrc, SrcType.vp)), bundle.valid).head)
+        .fold(false.B)(_ || _)
+    }
 
     if (params.hasIQWakeUp) {
       val wakeupVec: IndexedSeq[IndexedSeq[Bool]] = enqDelayIn.wakeUpFromIQ.map{ x =>
diff --git a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
index c46b3904eba..13f4f0c9485 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
@@ -74,6 +74,8 @@ case class IssueBlockParams(
 
   def needLoadDependency: Boolean = exuBlockParams.map(_.needLoadDependency).reduce(_ || _)
 
+  def needVPUCtrl: Boolean = exuBlockParams.exists(_.needVPUCtrl)
+
   def numExu: Int = exuBlockParams.count(!_.fakeUnit)
 
   def numIntSrc: Int = exuBlockParams.map(_.numIntSrc).max
@@ -104,6 +106,10 @@ case class IssueBlockParams(
 
   def readVlRf: Boolean = numVlSrc > 0
 
+  // Vector loads are issued from the integer scheduler, but may need the old
+  // vector destination later when the load result is merged in VecRegion.
+  def needOldVdLazyRead: Boolean = exuBlockParams.exists(exu => exu.hasLoadFu && exu.writeVecRf)
+
   def writeIntRf: Boolean = exuBlockParams.map(_.writeIntRf).reduce(_ || _)
 
   def writeFpRf: Boolean = exuBlockParams.map(_.writeFpRf).reduce(_ || _)
@@ -333,7 +339,11 @@ case class IssueBlockParams(
 
   def needWakeupFromFpWBPort = backendParam.allExuParams.filter(x => !wakeUpInExuSources.map(_.name).contains(x.name) && this.readFpRf).groupBy(x => x.getFpWBPort.getOrElse(FpWB(port = -1)).port).filter(_._1 != -1)
 
-  def needWakeupFromVfWBPort = backendParam.allExuParams.filter(x => !wakeUpInExuSources.map(_.name).contains(x.name) && this.readVecRf).groupBy(x => x.getVfWBPort.getOrElse(VfWB(port = -1)).port).filter(_._1 != -1)
+  def needWakeupFromVfWBPort = backendParam.allExuParams
+    .filter(x => (this.readVecRf || this.needOldVdLazyRead) &&
+      (this.needOldVdLazyRead || !wakeUpInExuSources.map(_.name).contains(x.name)))
+    .groupBy(x => x.getVfWBPort.getOrElse(VfWB(port = -1)).port)
+    .filter(_._1 != -1)
 
   def needWakeupFromV0WBPort = backendParam.allExuParams.filter(x => !wakeUpInExuSources.map(_.name).contains(x.name) && this.readV0Rf).groupBy(x => x.getV0WBPort.getOrElse(V0WB(port = -1)).port).filter(_._1 != -1)
 
@@ -486,7 +496,7 @@ case class IssueBlockParams(
       case _ => Seq()
     }
     val vfBundle = schdType match {
-      case VecScheduler() => needWakeupFromVfWBPort.map(x => ValidIO(new IssueQueueWBWakeUpBundle(x._2.map(_.exuIdx), backendParam, VecData()))).toSeq
+      case IntScheduler() | VecScheduler() => needWakeupFromVfWBPort.map(x => ValidIO(new IssueQueueWBWakeUpBundle(x._2.map(_.exuIdx), backendParam, VecData()))).toSeq
       case _ => Seq()
     }
     val v0Bundle = schdType match {
diff --git a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
index 2ed86070b58..24774ff7c86 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
@@ -7,6 +7,7 @@ import utility._
 import xiangshan._
 import xiangshan.backend.Bundles._
 import xiangshan.backend.issue.EntryBundles._
+import xiangshan.backend.datapath.DataConfig.VlData
 import xiangshan.backend.datapath.DataSource
 import xiangshan.backend.fu.{FuConfig, FuType}
 import xiangshan.backend.fu.FuConfig._
@@ -341,6 +342,11 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
           v0SrcStatus.psrc                                      := s0_enqBits(enqIdx).psrcV0.get
           v0SrcStatus.dataSource.value                          := DataSource.reg // Todo: update when support vl wake up
       }
+      enq.bits.status.srcStatusOldVd.foreach {
+        srcStatusOldVd =>
+          srcStatusOldVd.srcState                               := s0_enqBits(enqIdx).oldVdSrcState.get
+          srcStatusOldVd.psrc                                   := s0_enqBits(enqIdx).oldVdPsrc.get
+      }
       enq.bits.status.blocked                                   := false.B
       enq.bits.status.issued                                    := false.B
       enq.bits.status.firstIssue                                := true.B
@@ -391,6 +397,13 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
       entriesIO.wakeUpFromWB(i) := io.wakeupFromWB(i)
       entriesIO.wakeUpFromWBDelayed(i) := io.wakeupFromWBDelayed(i)
     }
+    val vlWBIndices = io.wakeupFromWB.zipWithIndex.filter(_._1.bits.dataConfig.isInstanceOf[VlData]).map(_._2)
+    if (params.readVlRf) {
+      vlWBIndices.map { case i =>
+        entriesIO.wakeUpFromWB(i) := io.wakeupFromWB(i)
+        entriesIO.wakeUpFromWBDelayed(i) := io.wakeupFromWBDelayed(i)
+      }
+    }
     if (params.inVfSchd){
       entriesIO.wakeUpFromWB                                    := io.wakeupFromWB
       entriesIO.wakeUpFromWBDelayed                             := io.wakeupFromWBDelayed
diff --git a/src/main/scala/xiangshan/backend/rob/Rob.scala b/src/main/scala/xiangshan/backend/rob/Rob.scala
index 6ec43ddbdcd..e25b5425769 100644
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -709,7 +709,12 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   val deqHasException = deqNeedFlushAndHitExceptionGenState && exceptionGenStateIsException && commit_w_delay
   val deqHasFlushPipe = deqNeedFlushAndHitExceptionGenState && exceptionDataRead.bits.flushPipe && !deqHasException && commit_w_delay
   val deqHasReplayInst = deqNeedFlushAndHitExceptionGenState && exceptionDataRead.bits.replayInst
-  val deqIsVlsException = deqHasException && deqExceptionUop.isVectorMemory && !exceptionDataRead.bits.isEnqExcp
+  val deqVecLoadExceptionNeedsMerge = deqHasException &&
+    exceptionDataRead.bits.vstartEn &&
+    exceptionDataRead.bits.isVecLoad &&
+    exceptionDataRead.bits.vstart =/= 0.U &&
+    !exceptionDataRead.bits.isEnqExcp
+  val deqIsVlsException = deqHasException && (deqExceptionUop.isVectorMemory || deqVecLoadExceptionNeedsMerge) && !exceptionDataRead.bits.isEnqExcp
   val deqIsVlsFlushPipe = deqHasFlushPipe && deqExceptionUop.isVectorMemory
   val deqCanException = deqHasException && (!deqIsVlsException || deqVlsCanCommit)
   val deqCanFlushPipe = deqHasFlushPipe && (!deqIsVlsFlushPipe || deqVlsCanCommit)
@@ -850,7 +855,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   out.exception.bits.crossPageIPFFix := RegEnable(exceptionDataRead.bits.crossPageIPFFix, exceptionHappen)
   out.exception.bits.isInterrupt := RegEnable(intrEnable, exceptionHappen)
   out.exception.bits.isHls := RegEnable(exceptionUop.isHls, exceptionHappen)
-  out.exception.bits.vls := RegEnable(exceptionUop.isVectorMemory, exceptionHappen)
+  out.exception.bits.vls := RegEnable(exceptionUop.isVectorMemory || deqVecLoadExceptionNeedsMerge, exceptionHappen)
   out.exception.bits.trigger := RegEnable(exceptionDataRead.bits.trigger, exceptionHappen)
 
   // A latter exception flushes itself but preserves its older former slot.
@@ -984,7 +989,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
 
   val resetVstart = dirtyVs && !in.vstartIsZero
 
-  vecExcpInfo.valid := exceptionHappen && !intrEnable && exceptionDataRead.bits.vstartEn && exceptionDataRead.bits.isVecLoad && !exceptionDataRead.bits.isEnqExcp
+  vecExcpInfo.valid := exceptionHappen && !intrEnable && deqVecLoadExceptionNeedsMerge
   when (exceptionHappen) {
     vecExcpInfo.bits.nf := exceptionDataRead.bits.nf
     vecExcpInfo.bits.vsew := exceptionDataRead.bits.vsew
@@ -1691,18 +1696,19 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     exc_wb.bits.trigger := (if (wb.bits.params.hasCSR) {
       Mux(wb.bits.exceptionVec(ExceptionNO.breakPoint), TriggerAction.Ebreak, trigger)
     } else trigger)
-    exc_wb.bits.vstartEn := false.B // Todo[Vector]: support vector ls exception
-    exc_wb.bits.vstart := 0.U // Todo[Vector]: support vector ls exception
-    exc_wb.bits.vuopIdx :=  0.U // Todo[Vector]: support vector ls exception
-    exc_wb.bits.isVecLoad := false.B // Todo[Vector]: support vector ls exception
-    exc_wb.bits.isVlm := false.B // Todo[Vector]: support vector ls exception
-    exc_wb.bits.isStrided := false.B // Todo[Vector]: remove it
-    exc_wb.bits.isIndexed := false.B // Todo[Vector]: remove it
-    exc_wb.bits.isWhole := false.B // Todo[Vector]: remove it
-    exc_wb.bits.nf := 0.U // Todo[Vector]: support vector ls exception
-    exc_wb.bits.vsew := 0.U // Todo[Vector]: support vector ls exception
-    exc_wb.bits.veew := 0.U // Todo[Vector]: support vector ls exception
-    exc_wb.bits.vlmul := 0.U // Todo[Vector]: support vector ls exception
+    val vLoadMeta = wb.bits.vLoadMeta
+    exc_wb.bits.vstartEn := (if (vLoadMeta.nonEmpty) wb.bits.exceptionVec.orR || TriggerAction.isDmode(trigger) else 0.U)
+    exc_wb.bits.vstart := vLoadMeta.map(_.vstart).getOrElse(0.U)
+    exc_wb.bits.vuopIdx := vLoadMeta.map(_.vuopIdx).getOrElse(0.U)
+    exc_wb.bits.isVecLoad := vLoadMeta.map(_.isVecLoad).getOrElse(false.B)
+    exc_wb.bits.isVlm := vLoadMeta.map(_.isVlm).getOrElse(false.B)
+    exc_wb.bits.isStrided := vLoadMeta.map(_.isStrided).getOrElse(false.B) // strided need two mode tmp vreg
+    exc_wb.bits.isIndexed := vLoadMeta.map(_.isIndexed).getOrElse(false.B) // indexed and nf=0 need non-sequential uopidx -> vdidx
+    exc_wb.bits.isWhole := vLoadMeta.map(_.isWhole).getOrElse(false.B) // indexed and nf=0 need non-sequential uopidx -> vdidx
+    exc_wb.bits.nf := vLoadMeta.map(_.nf).getOrElse(0.U)
+    exc_wb.bits.vsew := vLoadMeta.map(_.vsew).getOrElse(0.U)
+    exc_wb.bits.veew := vLoadMeta.map(_.veew).getOrElse(0.U)
+    exc_wb.bits.vlmul := vLoadMeta.map(_.vlmul).getOrElse(0.U)
   }
 
   val isCommit = out.commits.isCommit
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index e14865ba438..e38a8c2ad2a 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -107,6 +107,8 @@ class Exu(val param: ExuParam)(implicit val p: Parameters) extends Module with H
       if (fu.in.vxrm.nonEmpty) require(in.vxrm.nonEmpty, s"${fu.name} needs vxrm input, but it's not provided by exu")
       fu.in.frm.zip(effectiveFrm).foreach { case (sink, source) => sink := source }
       fu.in.vxrm.zip(in.vxrm).foreach { case (sink, source) => sink := source }
+      require(fu.in.sqDeqPtr.isDefined == fu.cfg.isVStd)
+      fu.in.sqDeqPtr.foreach(_ := in.sqDeqPtr.get)
   }
 
   private val isWidenEx = mgus.indices.map {
@@ -172,6 +174,7 @@ class Exu(val param: ExuParam)(implicit val p: Parameters) extends Module with H
       val fuOuts: Seq[ValidIO[Func.OutUop]] = fus.flatMap(_.out.ex.lift(i))
       out.valid := fuOuts.map(_.valid).orR
       out.bits :<#= fuOuts
+      out.bits.toRob.vLoadMeta.foreach(_ := 0.U.asTypeOf(new Bundles.VLoadMeta))
       out.bits.toVpRf.foreach(_.data := mgus(i).out.res.asUInt)
 
       out.bits.toRob.vxsat.foreach {
@@ -209,6 +212,7 @@ class Exu(val param: ExuParam)(implicit val p: Parameters) extends Module with H
 
   out.uop.valid := Cat(outFuUopEx.map(_.valid)).orR
   out.uop.bits := Mux1H(outFuUopEx.map(x => x.valid -> x.bits))
+  out.ex0VStdSuccess.foreach(_ := out.uop.valid)
   out.outFuLat.foreach { sink =>
     sink.zip(nonFixedLatFus).foreach { case (toWbBusyTable, fu) =>
       toWbBusyTable <> fu.outFuLat
@@ -247,10 +251,12 @@ object Exu {
     val vpWb0, vpWb1 = Vec(backendParams.getVfRfWriteSize, UInt(VLEN.W))
     val gpWb0 = Vec(backendParams.getIntRfWriteSize, UInt(XLEN.W))
     val fpWb0 = Vec(backendParams.getFpRfWriteSize, UInt(XLEN.W))
+    val sqDeqPtr = Option.when(param.hasVStd)(new SqPtr)
   }
 
   class Out(val param: ExuParam)(implicit p: Parameters) extends XSBundle {
     val uop = ValidIO(new Exu.OutUop(param))
+    val ex0VStdSuccess = Option.when(param.hasVStd)(Bool())
     val outFuLat = Option.when(param.hasNonFixedLatFu)(Vec(param.numNonFixedLatFu, Valid(UInt(WbFuBusyTable.NonFixedLatencyWidth.W))))
     val outFuWakeUp = Option.when(param.hasNonFixedLatFu)(Vec(param.numNonFixedLatFu, new VecIssueQueue.WakeUpBundle(backendParams.vpPregParams)))
   }
@@ -477,6 +483,7 @@ object Exu {
     val vxsat         = Option.when(param.needVxsatWen)(Bool())
     val exceptionVec  = ExceptSparseVec(param.exceptionOut)
     val trigger       = Option.when(param.needTrigger)(TriggerAction())
+    val vLoadMeta     = Option.when(param.hasLdu)(new Bundles.VLoadMeta())
     val debug         = Option.when(backendParams.debugEn)(new DebugBundle)
 
     def toWriteBackRobBundle(implicit p: Parameters): xiangshan.backend.Bundles.WriteBackRobBundle = {
@@ -493,6 +500,7 @@ object Exu {
       toRob.lqIdx         .foreach(x => x := 0.U.asTypeOf(x))
       toRob.sqIdx         .foreach(x => x := 0.U.asTypeOf(x))
       toRob.trigger       .foreach(x => x := 0.U.asTypeOf(x))
+      toRob.vLoadMeta.zip(this.vLoadMeta).foreach { case (sink, source) => sink := source }
       toRob.data          := 0.U
       toRob.pdest         := 0.U
       toRob.vecWen        .foreach(_ := false.B)
@@ -513,6 +521,7 @@ object Exu {
       this.vxsat       .foreach(_ := source.toRob.bits.vxsat       .get)
       this.exceptionVec := source.toRob.bits.exceptionVec
       this.trigger     .foreach(_ := source.toRob.bits.trigger     .get)
+      this.vLoadMeta.zip(source.toRob.bits.vLoadMeta).foreach { case (sink, source) => sink := source }
       this.debug.foreach { case x =>
         x.debug         := source.debug
         x.perfDebugInfo := source.perfDebugInfo.get
@@ -529,6 +538,7 @@ object Exu {
       this.vxsat       .foreach(x => x := 0.U.asTypeOf(x))
       this.exceptionVec.zeroInit()
       this.trigger     .foreach(x => x := 0.U.asTypeOf(x))
+      this.vLoadMeta   .foreach(x => x := 0.U.asTypeOf(x))
       this.debug       .foreach(x => x := source.ctrl.debug.get)
     }
   }
diff --git a/src/main/scala/xiangshan/backend/vector/IssuePipe.scala b/src/main/scala/xiangshan/backend/vector/IssuePipe.scala
index c7883334795..f2644c67283 100644
--- a/src/main/scala/xiangshan/backend/vector/IssuePipe.scala
+++ b/src/main/scala/xiangshan/backend/vector/IssuePipe.scala
@@ -15,7 +15,7 @@ import xiangshan.backend.regfile.PregParams
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.vector.VecIssueQueue.{RespBundle, BypassDelay}
 import xiangshan.backend.vector.datapath.VecImmExtractor
-import xiangshan.mem.StoreQueueDataWrite
+import xiangshan.mem.{SqPtr, StoreQueueDataWrite}
 import xiangshan.{HasXSParameter, Redirect, XSBundle, XSCoreParamsKey}
 
 class IssuePipe(
@@ -253,6 +253,8 @@ class IssuePipe(
   exu.in.vpWb1 := in.vpWb1
   exu.in.gpWb0 := in.gpWb0
   exu.in.fpWb0 := in.fpWb0
+  require(exu.in.sqDeqPtr.isDefined == in.sqDeqPtr.isDefined)
+  exu.in.sqDeqPtr.foreach(_ := in.sqDeqPtr.get)
 
   out.gpWbNext.foreach(_ := exu.out.uop.bits.toGpRf.get)
   out.fpWbNext.foreach(_ := exu.out.uop.bits.toFpRf.get)
@@ -260,6 +262,8 @@ class IssuePipe(
   out.v0WbNext.foreach(_ := exu.out.uop.bits.toV0Rf.get)
   out.robWbNext.valid := exu.out.uop.valid
   out.robWbNext.bits := exu.out.uop.bits.toRob
+  require(out.ex0VStdSuccess.isDefined == exu.out.ex0VStdSuccess.isDefined)
+  out.ex0VStdSuccess.foreach(_ := exu.out.ex0VStdSuccess.get)
   out.sqWbNext.foreach { sink =>
     sink.valid := exu.out.uop.valid
     sink.bits := exu.out.uop.bits.toSQ.get
@@ -344,6 +348,7 @@ object IssuePipe {
 
     val frm = Option.when(param.readFrm)(Frm())
     val vxrm = Option.when(param.readVxrm)(Vxrm())
+    val sqDeqPtr = Option.when(param.hasVStd)(new SqPtr)
   }
 
   class Out(val param: ExuParam)(implicit p: Parameters) extends XSBundle {
@@ -366,6 +371,7 @@ object IssuePipe {
     val v0WbNext: Option[Exu.ToRf] = Option.when(param.v0WB != null)(new Exu.ToRf(param.v0WB, backendParams.v0PregParams))
     val vlWb0Next: Option[Exu.ToRf] = Option.when(param.vlWB != null)(new Exu.ToRf(param.vlWB, backendParams.vlPregParams))
     val robWbNext: ValidIO[Exu.ToRob] = ValidIO(new Exu.ToRob(param))
+    val ex0VStdSuccess: Option[Bool] = Option.when(param.hasVStd)(Bool())
     val sqWbNext: Option[ValidIO[StoreQueueDataWrite]] = Option.when(param.hasVStd)(ValidIO(new StoreQueueDataWrite))
   }
 
diff --git a/src/main/scala/xiangshan/backend/vector/VLdMergeUnit.scala b/src/main/scala/xiangshan/backend/vector/VLdMergeUnit.scala
new file mode 100644
index 00000000000..a15e7b6a902
--- /dev/null
+++ b/src/main/scala/xiangshan/backend/vector/VLdMergeUnit.scala
@@ -0,0 +1,78 @@
+package xiangshan.backend.vector
+
+import chisel3._
+import chisel3.util._
+import org.chipsalliance.cde.config.Parameters
+import xiangshan.{XSBundle, XSModule}
+import xiangshan.backend.Bundles.UopIdx
+import xiangshan.backend.fu.vector.Bundles.{VEew, Vl}
+import yunsuan.vector.Common._
+import yunsuan.vector.v2.MergeUnit
+
+class VLdMergeUnit(implicit p: Parameters) extends XSModule {
+  val in = IO(Input(new VLdMergeUnit.In))
+  val out = IO(Output(new VLdMergeUnit.Out))
+
+  private val vlenb = VLEN / 8
+  private val mgu = Module(new MergeUnit(VLEN))
+  private val eewCases = 1 << VEew.width
+  private val byteCountWidth = log2Ceil(vlenb * (1 << UopIdx().getWidth) + 1)
+  private val byteCountShiftWidth = byteCountWidth + eewCases - 1
+  private val uopByteOffWidth = log2Ceil(vlenb)
+  private val vlByteWidth = log2Ceil(vlenb + 1)
+  private val vstartExt = in.vStart.pad(byteCountShiftWidth)
+  private val vstartBytesFull = Mux1H(UIntToOH(in.vldMergeInfo.eew), Seq.tabulate(eewCases) { x =>
+    (vstartExt << x)(byteCountShiftWidth - 1, 0)
+  })
+  private val vstartBlockIdx = vstartBytesFull(byteCountShiftWidth - 1, uopByteOffWidth)
+  private val vstartByteOff = vstartBytesFull(uopByteOffWidth - 1, 0)
+  private val uopIdxExt = in.vldMergeInfo.uopIdx.pad(vstartBlockIdx.getWidth)
+  private val vstartBytesInUop = Mux(
+    vstartBlockIdx > uopIdxExt,
+    vlenb.U(vlByteWidth.W),
+    Mux(vstartBlockIdx === uopIdxExt, vstartByteOff.pad(vlByteWidth), 0.U(vlByteWidth.W))
+  )
+  private val valid = in.vldMergeInfo.valid
+  private val begin = Mux(valid && in.vldMergeInfo.useVstart, vstartBytesInUop, 0.U(vlByteWidth.W))
+  private val mergeEnd = Mux(valid, in.vldMergeInfo.vlBytes, 0.U)
+
+  assert(!valid || begin <= vlenb.U, "VLdMergeUnit begin should be less than or equal to VLEN bytes")
+  assert(!valid || in.vldMergeInfo.vlBytes <= vlenb.U, "VLdMergeUnit vlBytes should be less than or equal to VLEN bytes")
+
+  mgu.in.valid := valid
+  mgu.in.ctrl.vma := valid && in.vldMergeInfo.vma
+  mgu.in.ctrl.vta := valid && in.vldMergeInfo.vta
+  mgu.in.data.mask := Mux(valid, in.vldMergeInfo.mask, 0.U)
+  mgu.in.data.begin := begin
+  mgu.in.data.end := mergeEnd
+  mgu.in.data.oldVd := in.oldVd.toByteVec
+  mgu.in.data.vd := in.vd.toByteVec
+
+  out.vd := mgu.out.res.asUInt
+
+}
+
+object VLdMergeUnit {
+  class In(implicit p: Parameters) extends XSBundle {
+    val vStart = Vl()
+    val vldMergeInfo = ValidIO(new VldMergeInfo())
+    val oldVd = UInt(VLEN.W)
+    val vd = UInt(VLEN.W)
+  }
+
+  class Out(implicit p: Parameters) extends XSBundle {
+    val vd = UInt(VLEN.W)
+  }
+
+  class VldMergeInfo(implicit p: Parameters) extends XSBundle {
+    val vlByteWidth = log2Ceil(VLENB) + 1
+
+    val uopIdx = UopIdx()
+    val mask = UInt(VLENB.W)
+    val vlBytes = UInt(vlByteWidth.W)
+    val eew = VEew()
+    val vma = Bool()
+    val vta = Bool()
+    val useVstart = Bool()
+  }
+}
diff --git a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
index 18f58f254e5..1b8f11ac7a2 100644
--- a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
@@ -188,12 +188,30 @@ class VecIssueQueue(
   private val fastEntryCancel = Wire(Vec(param.numFastEntry, Bool()))
   private val entryCancel: Seq[Bool] = enqEntryCancel ++ fastEntryCancel
 
+  /**
+    * For the vstd issue queue, an entry is not released when it is issued: it waits for
+    * ex0VStdSuccess. Matching uses the issued timer the same way as is0/is1.
+    */
+  private val vstdRespMatch: Seq[Bool] = if (param.hasVStd) {
+    entries.map { entry =>
+      entry.bits.status.issued &&
+        entry.bits.status.issuedTimer === IssuedTimer.maxValue
+    }
+  } else {
+    Seq.fill(entries.size)(false.B)
+  }
+
   for ((cancel, entry) <- entryCancel.zip(entries)) {
     cancel := Mux1H(Seq(
       in.resps.is0(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 0.U),
       in.resps.is1(entry.bits.status.deqPortIdx).fail -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 1.U),
     ))
   }
+  if (param.hasVStd) {
+    entryCancel.zip(vstdRespMatch).foreach { case (cancel, matchResp) =>
+      cancel := matchResp && !in.resps.ex0VStdSuccess.get
+    }
+  }
 
   private val enqEntrySuccess = Wire(Vec(param.numEnq, Bool()))
   private val fastEntrySuccess = Wire(Vec(param.numFastEntry, Bool()))
@@ -205,6 +223,11 @@ class VecIssueQueue(
       in.resps.is1(entry.bits.status.deqPortIdx).success -> (entry.bits.status.issued && entry.bits.status.issuedTimer === 1.U),
     ))
   }
+  if (param.hasVStd) {
+    entrySuccess.zip(vstdRespMatch).foreach { case (success, matchResp) =>
+      success := matchResp && in.resps.ex0VStdSuccess.get
+    }
+  }
 
   private val fastEntryEmptySel: Vec[ValidIO[UInt]] = EnqPolicy((~fastEntryValid).asUInt, param.numEnq)
   private val fastEntryEmptyValid = VecInit(fastEntryEmptySel.map(_.valid))
@@ -1145,6 +1168,7 @@ object VecIssueQueue {
   class InResp(implicit p: Parameters, param: IssueParam) extends XSBundle {
     val is0 = Vec(param.numDeq, new RespBundle)
     val is1 = Vec(param.numDeq, new RespBundle)
+    val ex0VStdSuccess = Option.when(param.hasVStd)(Bool())
   }
 
   class InWakeUp(implicit p: Parameters, param: IssueParam) extends XSBundle {
@@ -1331,7 +1355,7 @@ object VecIssueQueue {
     val srcState    = SrcState()
     val bypassDelay = BypassDelay()
   }
-  
+
   class RespBundle(implicit p: Parameters, param: IssueParam) extends XSBundle {
     val fail = Bool()
     val success = Bool()
@@ -1410,10 +1434,10 @@ object VecIssueQueue {
       enqOH.bits := selOH.asUInt
     }
   }
-  
+
   private val busyTableConflictLatencyOffset = 4
   private val busyTableInsertLatencyOffset = busyTableConflictLatencyOffset - 1
-  
+
 
   object EnqPolicy {
     def apply(canEnq: UInt, numEnq: Int): Vec[ValidIO[UInt]] = {
diff --git a/src/main/scala/xiangshan/backend/vector/VecRegionModule.scala b/src/main/scala/xiangshan/backend/vector/VecRegionModule.scala
index 7ac81f4561a..2fa44d4d53d 100644
--- a/src/main/scala/xiangshan/backend/vector/VecRegionModule.scala
+++ b/src/main/scala/xiangshan/backend/vector/VecRegionModule.scala
@@ -20,22 +20,23 @@ import chisel3.util._
 import difftest.{DiffPhyVecRegState, DifftestModule}
 import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import org.chipsalliance.cde.config.Parameters
-import utility._
+import utility.InstSeqNum
 import xiangshan._
 import xiangshan.backend.Bundles._
 import xiangshan.backend.Bundles.IssueQueueIQWakeUpBundle
 import xiangshan.backend.datapath.DataConfig._
-import xiangshan.backend.datapath.RdConfig.RdConfig
+import xiangshan.backend.datapath.RdConfig.{RdConfig, VfRD}
 import xiangshan.backend.fu.fpu.Bundles.Frm
-import xiangshan.backend.fu.vector.Bundles.Vxrm
+import xiangshan.backend.fu.vector.Bundles.{Vl, Vxrm}
 import xiangshan.backend.regfile.{FpRegFile, PregParams, VfRegFile}
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.vector.VecIssueQueue.{BypassDelay, WakeUpBundle}
 import xiangshan.backend.vector.VecRegionModule._
 import xiangshan.backend.vector.fu.VecFuConfig
+import xiangshan.backend.vector.util.RegUtil._
 import xiangshan.backend.float.FltIssueQueue.FltWakeUpBundle
 import xiangshan.backend.{ExcpModToVprf, VprfToExcpMod}
-import xiangshan.mem.StoreQueueDataWrite
+import xiangshan.mem.{SqPtr, StoreQueueDataWrite}
 
 class VecRegionModule(val regionParam: RegionParam)(implicit p: Parameters) extends LazyModule {
   override def shouldBeInlined: Boolean = false
@@ -216,6 +217,9 @@ class VecRegionImp(
     case (iq, i) =>
       iq.in.resps.is0 := issuePipes(i).map(_.out.is0Resp)
       iq.in.resps.is1 := issuePipes(i).map(_.out.is1Resp)
+      iq.in.resps.ex0VStdSuccess.foreach { resp =>
+        resp := issuePipes(i).map(_.out.ex0VStdSuccess.get).ensuring(_.size == 1).head
+      }
       iq.in.wakeup.gpWbVec := in.fromIntRegion.gpWbWakeUp
       iq.in.wakeup.fpWbVec := in.fromFltRegion.wbWakeUp
       iq.in.wakeup.vlWb0Vec.foreach(_ := in.vlWb0WakeUp)
@@ -259,6 +263,7 @@ class VecRegionImp(
 
       pipe.in.frm.foreach(_ := in.fromCSR.frm)
       pipe.in.vxrm.foreach(_ := in.fromCSR.vxrm)
+      pipe.in.sqDeqPtr.foreach(_ := in.fromMem.sqDeqPtr)
 
       pipe.in.vpWbM1 := vpWbDataPath.in.fromExus.flatten.flatten.sortBy(_.wbCfg.port).map(_.data)
       pipe.in.vpWb0 := vpWbDataPath.out.wb0.map(_.data)
@@ -272,6 +277,10 @@ class VecRegionImp(
   private val vldS4VpWb = Reg(chiselTypeOf(vldS3VpWb))
   private val vldS5VpWb = Reg(chiselTypeOf(vldS3VpWb))
   private val vldS6VpWb = Reg(chiselTypeOf(vldS3VpWb))
+  private val vldS3MergeInfo = in.fromMem.vldS3MergeInfo
+  private val vldS4MergeInfo = VecInit(vldS3MergeInfo.map(x => GatedRegNext(x, false.B)))
+  private val vldS5MergeInfo = VecInit(vldS4MergeInfo.map(x => GatedRegNext(x, false.B)))
+  private val vldS6MergeInfo = VecInit(vldS5MergeInfo.map(x => GatedRegNext(x, false.B)))
 
   private val vldS6RobWb: Seq[Seq[ValidIO[Exu.ToRob]]] = in.fromMem.vldS3RobWb.map { iqWB => iqWB.map {
     exuWB => Pipe(exuWB, 3)
@@ -337,12 +346,92 @@ class VecRegionImp(
   vpWen := vpWbDataPath.out.wb0.map(_.wen)
   vpWaddr := vpWbDataPath.out.wb0.map(_.pdest)
   vpWdata := vpWbDataPath.out.wb0.map(_.data)
-  vpRaddr := issuePipes
+  vpRaddr.foreach(_ := 0.U)
+
+  private val vldOldVdReadPortIds = backendParams.getOldVdRdPortIndices
+
+  require(
+    vldOldVdReadPortIds.size == backendParams.LdExuCnt,
+    s"Vector load old-vd read ports must be configured in Parameters.scala: " +
+      s"got ${vldOldVdReadPortIds.size}, expect ${backendParams.LdExuCnt}"
+  )
+
+  private val vpIssueRaddr = issuePipes
     .flatMap(_.flatMap(_.out.is1VpRdAddrNext))
     .groupBy(_.rdConfig.port)
     .toSeq
     .sortBy { case (port, raddr) => port }
-    .map { case (port, raddrSeq) => raddrSeq.ensuring(_.size == 1).head.addr }
+    .map { case (port, raddrSeq) => port -> raddrSeq.ensuring(_.size == 1).head.addr }
+  require(vpIssueRaddr.map(_._1).forall(_ < numVpReadPort))
+  require((vpIssueRaddr.map(_._1).toSet intersect vldOldVdReadPortIds.toSet).isEmpty)
+  for ((port, addr) <- vpIssueRaddr) {
+    vpRaddr(port) := addr
+  }
+
+  private val vldS4OldVdReadData = Wire(Vec(vldOldVdReadPortIds.size, Valid(UInt(VLEN.W))))
+  private val vldS5OldVdReadData = RegInit(0.U.asTypeOf(chiselTypeOf(vldS4OldVdReadData)))
+  private val vldS6OldVdReadData = RegInit(0.U.asTypeOf(chiselTypeOf(vldS4OldVdReadData)))
+  private val vldS4VStart = Wire(Vec(vldOldVdReadPortIds.size, Valid(Vl())))
+  private val vldS5VStart = RegInit(0.U.asTypeOf(chiselTypeOf(vldS4VStart)))
+  private val vldS6VStart = RegInit(0.U.asTypeOf(chiselTypeOf(vldS4VStart)))
+  for ((readPort, i) <- vldOldVdReadPortIds.zipWithIndex) {
+    val vldReadValid = in.fromMem.vldToRVP(i).valid
+    val vstartReadData = RegEnable(
+      Mux(in.fromMem.vldS3MergeInfo(i).bits.useVstart, in.fromCSR.vstart, 0.U.asTypeOf(Vl())),
+      0.U.asTypeOf(Vl()),
+      vldReadValid
+    )
+    vpRaddr(readPort) := Mux(vldReadValid, in.fromMem.vldToRVP(i).bits, 0.U)
+    vldS4OldVdReadData(i).valid := RegNext(vldReadValid, false.B)
+    vldS4OldVdReadData(i).bits := Mux(vldS4OldVdReadData(i).valid, vpRdata(readPort), 0.U)
+    vldS4VStart(i).valid := vldS4OldVdReadData(i).valid
+    vldS4VStart(i).bits := Mux(vldS4VStart(i).valid, vstartReadData, 0.U.asTypeOf(Vl()))
+  }
+  vldS5OldVdReadData := vldS4OldVdReadData
+  vldS6OldVdReadData := vldS5OldVdReadData
+  vldS5VStart := vldS4VStart
+  vldS6VStart := vldS5VStart
+  dontTouch(vldS4OldVdReadData)
+
+  private val vldS6VpWbMerged = Wire(chiselTypeOf(vldS6VpWb))
+  vldS6VpWbMerged := vldS6VpWb
+  private val vldMergeUnits = Seq.fill(backendParams.LdExuCnt)(Module(new VLdMergeUnit))
+  private val vldS6VpWbFlat = vldS6VpWb.flatten
+  require(
+    vldS6VpWbFlat.size == backendParams.LdExuCnt,
+    s"Vector load writeback ports must match load exu count: ${vldS6VpWbFlat.size} != ${backendParams.LdExuCnt}"
+  )
+  for (i <- vldMergeUnits.indices) {
+    val mgu = vldMergeUnits(i)
+    val wb = vldS6VpWbFlat(i)
+    val oldVd = vldS6OldVdReadData(i)
+    val mergeInfo = vldS6MergeInfo(i)
+    mgu.in.vStart := vldS6VStart(i).bits
+    mgu.in.vldMergeInfo := mergeInfo
+    mgu.in.oldVd := oldVd.bits
+    mgu.in.vd := wb.data
+    when(wb.wen) {
+      assert(oldVd.valid, "Vector load merge missing old vd data")
+    }
+  }
+  for ((mergedWb, mgu) <- vldS6VpWbMerged.flatten.zip(vldMergeUnits)) {
+    when(mergedWb.wen) {
+      mergedWb.data := mgu.out.vd
+    }
+  }
+
+  require(
+    vpWbDataPath.in.fromExus.flatten.flatten.size ==
+      (issuePipes.map(_.map(_.out.vpWbNext).collect { case x if x.nonEmpty => x.get }) ++
+        vldS6VpWbMerged).flatten.size
+  )
+
+  vpWbDataPath.in.fromExus.flatten.flatten
+    .zip(Seq(
+      issuePipes.map(_.map(_.out.vpWbNext).collect { case x if x.nonEmpty => x.get }),
+      vldS6VpWbMerged,
+    ).flatten.flatten)
+    .foreach { case (sink, source) => sink := source }
 
   vlWen := in.fromIntRegion.vlWb0Next.map(_.wen)
   vlWaddr := in.fromIntRegion.vlWb0Next.map(_.pdest)
@@ -406,7 +495,33 @@ class VecRegionImp(
       wakeup.delay := BypassDelay.delay0
   }
 
-  out.toVecExcpMod := 0.U.asTypeOf(out.toVecExcpMod)
+  val (fromVecExcp, toVecExcp) = (in.fromVecExcpMod, out.toVecExcpMod)
+  val vecExcpUseVpRdPorts = fromVecExcp.r.indices
+  val vecExcpUseVpWrPorts = fromVecExcp.w.indices
+  require(fromVecExcp.r.size <= numVpReadPort)
+  require(fromVecExcp.w.size <= numVpWritePort)
+
+  fromVecExcp.r.zip(toVecExcp.rdata).zip(vecExcpUseVpRdPorts).foreach {
+    case ((req, resp), readPort) =>
+      val readVp = req.valid && !req.bits.isV0
+      when(readVp) {
+        vpRaddr(readPort) := req.bits.addr
+      }
+      resp.valid := RegNext(req.valid)
+      resp.bits := Mux(
+        RegEnable(!req.bits.isV0, req.valid),
+        vpRdata(readPort),
+        0.U,
+      )
+  }
+
+  fromVecExcp.w.zip(vecExcpUseVpWrPorts).foreach { case (req, writePort) =>
+    when(req.valid && !req.bits.isV0) {
+      vpWen(writePort) := true.B
+      vpWaddr(writePort) := req.bits.newVdAddr
+      vpWdata(writePort) := req.bits.newVdData
+    }
+  }
 
   out.diff.foreach(_.diffVl := vlDiffReadData.get.head)
   vlDiffReadAddr.foreach(_ := in.diff.get.diffVlRat)
@@ -524,6 +639,7 @@ object VecRegionModule {
     val fromCSR = new Bundle {
       val vxrm = Vxrm()
       val frm = Frm()
+      val vstart = Vl()
     }
 
     val fromVecExcpMod = new ExcpModToVprf(maxMergeNumPerCycle * 2, maxMergeNumPerCycle)
@@ -538,8 +654,11 @@ object VecRegionModule {
 
     val vldS3WakeUp: Vec[WakeUpBundle] = Vec(backendParams.LdExuCnt, new WakeUpBundle(backendParams.vpPregParams))
     val vldS3VpWbNext: MixedVec[MixedVec[Exu.ToRf]] = intRegion.genExuToRfBundle(backendParams.vpPregParams)
+    val vldS3MergeInfo = Vec(backendParams.LdExuCnt, ValidIO(new VLdMergeUnit.VldMergeInfo))
     val vldS3RobWb: MixedVec[MixedVec[ValidIO[Exu.ToRob]]] = intRegion.genExuToRobBundle(ValidIO(_), _.needVpWen)
     val v0Wb: MixedVec[MixedVec[Exu.ToRf]] = intRegion.genExuToRfBundle(backendParams.v0PregParams)
+    val vldToRVP = Vec(backendParams.LdExuCnt, Valid(UInt(VfPhyRegIdxWidth.W)))
+    val sqDeqPtr = new SqPtr
   }
 
   class Out(implicit p: Parameters, param: RegionParam) extends XSBundle {
@@ -582,7 +701,7 @@ object VecRegionModule {
     val toMem = new OutToMem
 
     val toRob = new Bundle {
-      val writeback: MixedVec[MixedVec[ValidIO[Exu.ToRob]]] = param.genExuToRobBundle(ValidIO(_))
+      val writeback: MixedVec[MixedVec[ValidIO[Exu.ToRob]]] = param.genExuToRobBundle(ValidIO(_), _ => true)
       val vldWriteback: MixedVec[MixedVec[ValidIO[Exu.ToRob]]] = intRegion.genExuToRobBundle(ValidIO(_), _.needVpWen)
     }
     val gpWbNext: MixedVec[MixedVec[Exu.ToRf]] = param.genExuToRfBundle(backendParams.intPregParams)
diff --git a/src/main/scala/xiangshan/backend/vector/fu/Func.scala b/src/main/scala/xiangshan/backend/vector/fu/Func.scala
index 739d3db6f15..1847da0b393 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/Func.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/Func.scala
@@ -72,6 +72,7 @@ object Func {
     val vxrm = Option.when(cfg.needSrcVxrm)(Vxrm())
     val FmulToFadd = Option.when(cfg.isFAlu)(ValidIO(new FuncUnitFaluInputFromFmul))
     val busyTableEmpty = Option.when(cfg.isFdiv)(Bool())
+    val sqDeqPtr = Option.when(cfg.isVStd)(new SqPtr)
   }
 
   class Out(implicit val cfg: VecFuConfig, p: Parameters) extends XSBundle {
diff --git a/src/main/scala/xiangshan/backend/vector/util/RegUtil.scala b/src/main/scala/xiangshan/backend/vector/util/RegUtil.scala
new file mode 100644
index 00000000000..17d6b433ca4
--- /dev/null
+++ b/src/main/scala/xiangshan/backend/vector/util/RegUtil.scala
@@ -0,0 +1,62 @@
+package xiangshan.backend.vector.util
+
+import chisel3._
+import chisel3.experimental.BundleLiterals.AddBundleLiteralConstructor
+import chisel3.util.ValidIO
+
+object RegUtil {
+  /**
+   * Absolutely correct GatedRegNext methods.
+   *
+   * [[GatedRegNext]] use `reg or next` logic as gate signal. It has two benefits.
+   * 1. the reg is gated when there is an 1 signal in either reg or next
+   * 2. X state will be rewritten with 1 when the first 1 comes, so it's safe with no init.
+   */
+  private[vector] object GatedRegNext {
+    def apply(next: Bool, init: Bool): Bool = {
+      val reg = RegInit(Bool(), init)
+
+      when (reg || next) {
+        reg := next
+      }
+      reg
+    }
+
+    def apply(next: Bool): Bool = {
+      val reg = chisel3.Reg(Bool())
+
+      when (reg || next) {
+        reg := next
+      }
+      reg
+    }
+
+    def apply[T <: Data](next: ValidIO[T]): ValidIO[T] = {
+      val reg = Reg(chiselTypeOf(next))
+
+      when (reg.valid || next.valid) {
+        reg.valid := next.valid
+      }
+
+      when (next.valid) {
+        reg.bits := next.bits
+      }
+
+      reg
+    }
+
+    def apply[T <: Data](next: ValidIO[T], validInit: Bool): ValidIO[T] = {
+      val reg = RegInit(chiselTypeOf(next).Lit(_.valid -> validInit))
+
+      when (reg.valid || next.valid) {
+        reg.valid := next.valid
+      }
+
+      when (next.valid) {
+        reg.bits := next.bits
+      }
+
+      reg
+    }
+  }
+}
diff --git a/src/main/scala/xiangshan/mem/Bundles.scala b/src/main/scala/xiangshan/mem/Bundles.scala
index c2b2018d936..e7fcbc961af 100644
--- a/src/main/scala/xiangshan/mem/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/Bundles.scala
@@ -58,6 +58,8 @@ object Bundles {
     val paddr = UInt(PAddrBits.W)
     val gpaddr = UInt(XLEN.W)
     val mask = UInt((VLEN/8).W)
+    val vlBytes = UInt(log2Ceil(VLEN / 8 + 1).W)
+    val useVstart = Bool()
     val nc = Bool()
     val mmio = Bool()
     val memBackTypeMM = Bool()
diff --git a/src/main/scala/xiangshan/mem/MemBlock.scala b/src/main/scala/xiangshan/mem/MemBlock.scala
index 7b478b1a66e..cb2eeae69d5 100644
--- a/src/main/scala/xiangshan/mem/MemBlock.scala
+++ b/src/main/scala/xiangshan/mem/MemBlock.scala
@@ -225,8 +225,6 @@ class mem_to_ooo(implicit p: Parameters) extends MemBlockBundle {
 
   val lsqio = new Bundle {
     val vaddr = Output(UInt(XLEN.W))
-    val vstart = Output(UInt((log2Up(VLEN) + 1).W))
-    val vl = Output(UInt((log2Up(VLEN) + 1).W))
     val gpaddr = Output(UInt(XLEN.W))
     val isForVSnonLeafPTE = Output(Bool())
     val mmioBusy = Output(Bool())
@@ -1267,8 +1265,6 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   exceptionInfoGen.io.redirect          <> redirect
   exceptionInfoGen.io.fromCsr           <> tlbcsr
   io.mem_to_ooo.lsqio.vaddr             := RegNext(exceptionInfoGen.io.exceptionInfo.vaddr)
-  io.mem_to_ooo.lsqio.vl                := RegNext(exceptionInfoGen.io.exceptionInfo.vl)
-  io.mem_to_ooo.lsqio.vstart            := RegNext(exceptionInfoGen.io.exceptionInfo.vstart)
   io.mem_to_ooo.lsqio.isForVSnonLeafPTE := RegNext(exceptionInfoGen.io.exceptionInfo.isForVSnonLeafPTE)
   io.mem_to_ooo.lsqio.gpaddr            := RegNext(exceptionInfoGen.io.exceptionInfo.gpaddr)
 
@@ -1276,7 +1272,8 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     Seq(lsq.io.stExceptionInfo) ++ Seq(lsq.io.ldExceptionInfo) ++
     Seq(atomicsUnit.io.exceptionInfo)
 
-  exceptionInfoGen.io.req.zip(exceptionInfo).map{case (sink, source) =>
+  require(exceptionInfoGen.io.req.length == exceptionInfo.length)
+  exceptionInfoGen.io.req.zip(exceptionInfo).foreach { case (sink, source) =>
     sink := source
   }
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala b/src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala
index f5e5cd9b125..2a7f588d39a 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala
@@ -38,16 +38,12 @@ class MemExceptionInfo(implicit p: Parameters) extends XSBundle {
   val vaddr             = UInt(XLEN.W)
   val vaNeedExt         = Bool()
   val isHyper           = Bool()
-  val vstart            = UInt((log2Up(VLEN) + 1).W)
-  val vl                = UInt((log2Up(VLEN) + 1).W)
   val gpaddr            = UInt(XLEN.W)
   val isForVSnonLeafPTE = Bool()
 }
 
 class ExceptionOut(implicit p: Parameters) extends XSBundle {
   val vaddr             = Output(UInt(XLEN.W))
-  val vstart            = Output(UInt((log2Up(VLEN) + 1).W))
-  val vl                = Output(UInt((log2Up(VLEN) + 1).W))
   val gpaddr            = Output(UInt(XLEN.W))
   val isForVSnonLeafPTE = Output(Bool())
 }
@@ -203,8 +199,6 @@ class ExceptionInfoGen(implicit p: Parameters) extends XSModule with HasCircular
   private val exceptionVa = GenExceptionVa(tlbcsr.priv.dmode, tlbcsr.priv.virt || currentExcp.isHyper, currentExcp.vaNeedExt,
     tlbcsr.satp, tlbcsr.vsatp, tlbcsr.hgatp, currentExcp.vaddr)
 
-  io.exceptionInfo.vstart            := currentExcp.vstart
-  io.exceptionInfo.vl                := currentExcp.vl
   io.exceptionInfo.vaddr             := exceptionVa
   io.exceptionInfo.gpaddr            := currentExcp.gpaddr
   io.exceptionInfo.isForVSnonLeafPTE := currentExcp.isForVSnonLeafPTE
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
index 8d127b37aea..72501293e0d 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
@@ -108,6 +108,8 @@ class VecReplayInfo(implicit p: Parameters) extends XSBundle with HasVLSUParamet
   val vecActive = Bool()
   val is_first_ele = Bool()
   val mask = UInt((VLEN/8).W)
+  val vlBytes = UInt(log2Ceil(VLEN / 8 + 1).W)
+  val useVstart = Bool()
 }
 
 class AgeDetector(numEntries: Int, numEnq: Int, regOut: Boolean = true)(implicit p: Parameters) extends XSModule {
@@ -769,6 +771,9 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
       s1_vecReplay.mask,
       genVWmask(replay_req_vaddr, replay_req_size)
     )
+    replay_req(i).bits.vlByteMask.foreach(_ := DontCare)
+    replay_req(i).bits.vlBytes.foreach(_ := Mux(s1_vecReplay.isvec, s1_vecReplay.vlBytes, 0.U))
+    replay_req(i).bits.useVstart.foreach(_ := s1_vecReplay.isvec && s1_vecReplay.useVstart)
     replay_req(i).bits.occupySource := DontCare
     replay_req(i).bits.mshrId.get := s1_replayMSHRId
     replay_req(i).bits.replayQueueIdx.get := s1_replayIdx(i)
@@ -885,6 +890,8 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
       vecReplay(enqIndex).vecActive := enq.bits.vecActive
       vecReplay(enqIndex).is_first_ele := enq.bits.is_first_ele
       vecReplay(enqIndex).mask         := enq.bits.mask
+      vecReplay(enqIndex).vlBytes      := enq.bits.vlBytes
+      vecReplay(enqIndex).useVstart    := enq.bits.useVstart
 
       vaddr(enqIndex) := enq.bits.vaddr
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
index 4f66cfa3108..ded8b4ac1df 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
@@ -484,8 +484,6 @@ class LoadQueueUncache(implicit p: Parameters) extends XSModule
   io.exceptionInfo.bits.vaNeedExt    := true.B
   io.exceptionInfo.bits.isHyper      := exceptionEntry.isHyper
   io.exceptionInfo.bits.uopIdx       := 0.U.asTypeOf(io.exceptionInfo.bits.uopIdx)
-  io.exceptionInfo.bits.vl           := 0.U.asTypeOf(io.exceptionInfo.bits.vl)
-  io.exceptionInfo.bits.vstart       := 0.U.asTypeOf(io.exceptionInfo.bits.vstart)
 
   // rob, for commit-stuck detect
   io.rob.mmioBusy := mmioSelect
diff --git a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
index 395c0beedba..406c838abf7 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
@@ -1126,6 +1126,7 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
     writeBackToRob.trigger.foreach(_ := DontCare)
     writeBackToRob.isRVC.foreach(_ := DontCare)
     writeBackToRob.sqIdx.foreach(_ := io.rdataPtrExt.head)
+    writeBackToRob.vLoadMeta.foreach(_ := 0.U.asTypeOf(new xiangshan.backend.Bundles.VLoadMeta))
     // for difftest, ref will skip mmio store
     writeBackToRob.debugInfo := DontCare
     writeBackToRob.debugInfo.vaddr.foreach(_ := dataEntries.head.debugVaddr.get)
@@ -1147,8 +1148,6 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
     io.exceptionInfo.bits.isForVSnonLeafPTE := false.B
     io.exceptionInfo.bits.vaNeedExt    := true.B
     io.exceptionInfo.bits.uopIdx       := 0.U.asTypeOf(io.exceptionInfo.bits.uopIdx)
-    io.exceptionInfo.bits.vl           := 0.U.asTypeOf(io.exceptionInfo.bits.vl)
-    io.exceptionInfo.bits.vstart       := 0.U.asTypeOf(io.exceptionInfo.bits.vstart)
     io.exceptionInfo.bits.isHyper      := dataEntries.head.isHyper
 
     /*============================================ cacheable handle ==================================================*/
@@ -2002,7 +2001,6 @@ class PhysicalStoreQueue(implicit p: Parameters) extends PhysicalStoreQueueBase
     val byteStart     = storeAddrIn.bits.vaddr(VWordOffset - 1, 0)
     val byteOffset    = MemorySize.ByteOffset(storeAddrIn.bits.size)
     val isVecMemContinousOp = LSUOpType.isVecMemContinousOp(storeAddrIn.bits.uop.fuOpType)
-    val byteMaskFromSize = UIntToMask(MemorySize.CalculateSelectMask(0.U, byteOffset), VLENB)
 
     // !isLastRequest && cross16Byte means it is first request of cross 16B unalign  --> save paddr
     //  isLastRequest && cross16Byte means it is second request of cross 16B unalign --> not save paddr
@@ -2014,7 +2012,7 @@ class PhysicalStoreQueue(implicit p: Parameters) extends PhysicalStoreQueueBase
       // StoreQueue later rotates byteMask by address offset, so vector continuous stores keep it offset-free here.
       dataEntries(stWbIdx).byteMask  := Mux(
         isVecMemContinousOp,
-        byteMaskFromSize,
+        storeAddrIn.bits.mask,
         UIntToMask(MemorySize.CalculateSelectMask(byteStart, byteStart +& byteOffset), VLENB)
       )
       dataEntries(stWbIdx).size      := storeAddrIn.bits.size
diff --git a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
index 86c10422ba8..2424c9b306e 100644
--- a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
@@ -478,8 +478,6 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
   io.exceptionInfo.bits.vaNeedExt         := false.B
   io.exceptionInfo.bits.isHyper           := false.B
   io.exceptionInfo.bits.uopIdx            := 0.U.asTypeOf(io.exceptionInfo.bits.uopIdx)
-  io.exceptionInfo.bits.vl                := 0.U.asTypeOf(io.exceptionInfo.bits.vl)
-  io.exceptionInfo.bits.vstart            := 0.U.asTypeOf(io.exceptionInfo.bits.vstart)
 
   // Send TLB feedback to store issue queue
   // we send feedback right after we receives request
@@ -535,6 +533,7 @@ class AtomicsUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMo
   }
   io.out.toRob.bits.robIdx := uop.robIdx
   io.out.toRob.bits.exceptionVec := exceptionVec
+  io.out.toRob.bits.vLoadMeta.foreach(_ := 0.U.asTypeOf(new xiangshan.backend.Bundles.VLoadMeta))
   io.out.toRob.bits.trigger.foreach(_ := trigger)
   io.out.toRob.bits.isRVC.foreach(_ := uop.isRVC)
   io.out.toRob.bits.lqIdx.foreach(_ := uop.lqIdx)
diff --git a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
index a632dd83855..ff6b499617d 100644
--- a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
@@ -134,6 +134,9 @@ class LoadPipeBundle(
   val vecBaseVaddr = Option.when(param.hasVector)(UInt(VAddrBits.W))
   val vecVaddrOffset = Option.when(param.hasVector)(UInt(VAddrBits.W)) // only used in s1 & s2, to generate vstart
   val vecTriggerMask = Option.when(param.hasVector)(UInt((VLEN/8).W))
+  val vlByteMask = Option.when(param.hasVector)(UInt((VLEN / 8).W))
+  val vlBytes = Option.when(param.hasVector)(UInt(log2Ceil(VLEN / 8 + 1).W))
+  val useVstart = Option.when(param.hasVector)(Bool())
 
   // To optimize timing, part of the combinational logic is precomputed in advance
   // S1 -> S2
@@ -188,6 +191,9 @@ class LoadPipeBundle(
     vecBaseVaddr.get := 0.U
     vecVaddrOffset.get := 0.U
     vecTriggerMask.get := 0.U
+    vlByteMask.foreach(_ := 0.U)
+    vlBytes.foreach(_ := 0.U)
+    useVstart.foreach(_ := false.B)
   }
   def isFirstIssue(): Bool = {
     LoadEntrance.isScalarIssue(entrance) || LoadEntrance.isVectorIssue(entrance)
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index 56e30cf4392..e946360e4c5 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -23,15 +23,17 @@ import top.{ArgParser, Generator}
 import utility._
 import xiangshan._
 import xiangshan.ExceptionNO._
-import xiangshan.backend.Bundles.{ExuInput, ExuOutput, MemWakeUpBundle, MemWriteBack, NewExuOutput, UopIdx, connectSamePort}
+import xiangshan.backend.Bundles.{ExuInput, ExuOutput, MemWakeUpBundle, MemWriteBack, NewExuOutput, connectSamePort}
 import xiangshan.backend.fu.PMPRespBundle
 import xiangshan.backend.fu.FuConfig._
+import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.fpu.FPU
 import xiangshan.backend.ctrlblock.{DebugLsInfoBundle, LsTopdownInfo}
 import xiangshan.backend.fu.NewCSR._
 import xiangshan.backend.exu.ExeUnitParams
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.vector.VecIssueQueue
+import xiangshan.mem.vector.VldMaskGen
 import xiangshan.backend.vector.VecIssueQueue.BypassDelay
 import xiangshan.mem.Bundles._
 import xiangshan.mem.LoadReplayCauses._
@@ -39,6 +41,7 @@ import xiangshan.mem.LoadStage._
 import xiangshan.mem.prefetch._
 import xiangshan.cache._
 import xiangshan.cache.mmu._
+import xiangshan.mem.vector.VldExcpGen
 
 class LoadUnitS0(param: ExeUnitParams)(
   implicit p: Parameters,
@@ -89,6 +92,7 @@ class LoadUnitS0(param: ExeUnitParams)(
       val pc = Output(UInt(VAddrBits.W))
     })
   })
+  val vldMaskGen = Module(new VldMaskGen)
 
   /**
     * Request sources arbitration, in order of priority:
@@ -119,6 +123,11 @@ class LoadUnitS0(param: ExeUnitParams)(
   )
   val sink = Wire(DecoupledIO(new LoadStageIO))
 
+  private def vectorMaskGen(vaddr: UInt, fuOpType: UInt, vlByteMask: UInt): UInt = {
+    val size = LSUOpType.size(fuOpType)
+    genVWmask128(vaddr, size) & (vlByteMask << vaddr(3, 0))
+  }
+
   // 0. unalign tail inject from s1
   unalignTail <> io.unalignTail
   unalignTail.bits.occupySource := VecInit(sources.map(_.valid)).asUInt // for perf
@@ -126,6 +135,14 @@ class LoadUnitS0(param: ExeUnitParams)(
   // 1. high-priority replay from LRQ, including NC / MMIO replay
   val replay = Wire(new LoadStageIO)
   connectSamePort(replay, io.replay.bits)
+  replay.vlByteMask.foreach(_ := io.replay.bits.mask)
+  replay.vlBytes.foreach(_ := io.replay.bits.vlBytes.get)
+  replay.useVstart.foreach(_ := io.replay.bits.useVstart.get)
+  replay.mask := Mux(
+    io.replay.bits.accessType.isVector(),
+    vectorMaskGen(io.replay.bits.vaddr, io.replay.bits.uop.fuOpType, io.replay.bits.mask),
+    genVWmask(io.replay.bits.vaddr, LSUOpType.size(io.replay.bits.uop.fuOpType))
+  )
   replay.noQuery.get := io.replay.bits.uncacheReplay.get
   replay.DontCarePAddr()
   replay.DontCareUnalign() // assign later in sink
@@ -139,6 +156,9 @@ class LoadUnitS0(param: ExeUnitParams)(
   // 2. fast replay from s3
   fastReplay.valid := io.fastReplay.valid
   connectSamePort(fastReplay.bits, io.fastReplay.bits)
+  fastReplay.bits.vlByteMask.foreach(_ := io.fastReplay.bits.vlByteMask.get)
+  fastReplay.bits.vlBytes.foreach(_ := io.fastReplay.bits.vlBytes.get)
+  fastReplay.bits.useVstart.foreach(_ := io.fastReplay.bits.useVstart.get)
   fastReplay.bits.noQuery.get := true.B
   fastReplay.bits.entrance := io.fastReplay.bits.entrance | LoadEntrance.fastReplay.U
   fastReplay.bits.DontCareUnalign() // assign later in sink
@@ -179,15 +199,30 @@ class LoadUnitS0(param: ExeUnitParams)(
 
   // 6. loads issued from IQ
   val ldin = io.ldin.bits
+  val ldinUop = ldin.toDynInst()
   val ldinVAddr = ldin.src(0) + SignExt(ldin.imm(11, 0), VAddrBits)
   val ldinFullva = ldin.src(0) + SignExt(ldin.imm(11, 0), XLEN)
   val ldinSize = LSUOpType.size(ldin.fuOpType) // B, H, W, D, excluding of Q
+  val isVLoad = LSUOpType.isVecMemOp(ldin.fuOpType)
+  // vlnr (memOpType WHOLE) and vlm (memOpType MASK) load a whole register: the byte mask covers the
+  // whole uop and vl, vstart and v0 are ignored, so the vl-derived mask must not be applied to them.
+  val isWholeReg = LSUOpType.isWhole(ldin.fuOpType) || LSUOpType.isMasked(ldin.fuOpType)
+  vldMaskGen.in.vl := ldin.vl.get
+  vldMaskGen.in.vstart := ldin.vstart.get
+  vldMaskGen.in.vm := ldinUop.vm
+  vldMaskGen.in.isWhole := isWholeReg
+  vldMaskGen.in.v0Mask := ldin.v0.get(VldMaskGen.uopBytes - 1, 0)
+  vldMaskGen.in.eew := LSUOpType.vecElemSize(ldin.fuOpType)
+  vldMaskGen.in.uopIdx := ldinUop.uopIdx
+
+  val vectorMask = vectorMaskGen(ldinVAddr, ldin.fuOpType, vldMaskGen.out.mask)
+  val scalarMask = genVWmask(ldinVAddr, ldinSize)
   scalarIssue.valid := io.ldin.valid
   scalarIssue.bits.entrance := LoadEntrance.scalarIssue.U
   scalarIssue.bits.accessType.instrType := Mux(
     LSUOpType.isPrefetch(ldin.fuOpType),
     InstrType.prefetch.U, // software prefetch
-    InstrType.scalar.U
+    Mux(isVLoad, InstrType.vector.U, InstrType.scalar.U)
   )
   scalarIssue.bits.accessType.pftType := Mux( // valid only when instrType is prefetch
     ldin.fuOpType === LSUOpType.prefetch_i,
@@ -203,12 +238,19 @@ class LoadUnitS0(param: ExeUnitParams)(
   scalarIssue.bits.vaddr := ldinVAddr
   scalarIssue.bits.fullva := ldinFullva
   scalarIssue.bits.size := ldinSize
-  scalarIssue.bits.mask := Mux(LSUOpType.isPrefetch(ldin.fuOpType), 0.U, genVWmask128(ldinVAddr, ldinSize))
+  scalarIssue.bits.mask := Mux(
+    LSUOpType.isPrefetch(ldin.fuOpType),
+    0.U,
+    Mux(isVLoad, vectorMask, scalarMask)
+  )
   scalarIssue.bits.DontCarePAddr()
   scalarIssue.bits.noQuery.get := ldin.fuOpType === LSUOpType.prefetch_i // swInstr
   scalarIssue.bits.DontCareUnalign() // assign later in sink
   scalarIssue.bits.DontCareReplayFromLRQFields()
   scalarIssue.bits.DontCareVectorFields()
+  scalarIssue.bits.vlByteMask.get := vldMaskGen.out.mask
+  scalarIssue.bits.vlBytes.get := vldMaskGen.out.vlBytes
+  scalarIssue.bits.useVstart.get := vldMaskGen.out.useVstart
   scalarIssue.bits.hasROBEntry := true.B
   scalarIssue.bits.missDbUpdated := false.B
   scalarIssue.bits.occupySource := VecInit(sources.map(_.valid)).asUInt // for perf
@@ -654,12 +696,14 @@ class LoadUnitS1(param: ExeUnitParams)(
     */
   val unalignTailInjectValid = pipeIn.valid && in.unalignHead.get
   val unalignTail = Wire(io.unalignTail.bits.cloneType)
+  val scalarMask = genVWmask(vaddr, LSUOpType.size(fuOpType)) >> DCacheVWordBytes
+  val vectorMask = (genVWmask128(vaddr, LSUOpType.size(fuOpType)) >> DCacheVWordBytes) & ((in.vlByteMask.get << vaddr(3,0)) >> DCacheVWordBytes)
   connectSamePort(unalignTail, in)
   unalignTail.entrance := LoadEntrance.unalignTail.U
   unalignTail.vaddr := ((vaddr >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   unalignTail.fullva := ((in.fullva >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   unalignTail.size := MemorySize.QB.U
-  unalignTail.mask := genVWmask128(vaddr, LSUOpType.size(fuOpType)) >> DCacheVWordBytes
+  unalignTail.mask := Mux(accessType.isVector(), vectorMask, scalarMask)
   unalignTail.align.get := false.B
   unalignTail.unalignHead.get := false.B
   unalignTail.readWholeBank.get := true.B
@@ -1434,6 +1478,27 @@ class LoadUnitS3(param: ExeUnitParams)(
     s4HeadExceptionVec,
     s3ExceptionVec
   )
+  val vecLoadExceptionUop = Mux(isUnalignTail, s4Head.uop, uop)
+  val vecLoadExceptionVaddr = Mux(isUnalignTail, s4Head.vaddr, in.vaddr)
+  val vecLoadExceptionGpaddr = Mux(isUnalignTail, s4Head.gpaddr.get, in.gpaddr.get)
+  val vldExcpGen = Module(new VldExcpGen)
+  vldExcpGen.in.uopIdx := vecLoadExceptionUop.uopIdx
+  vldExcpGen.in.fuOpType := vecLoadExceptionUop.fuOpType
+  vldExcpGen.in.exceptionVec := exceptionVec
+  vldExcpGen.in.eew := LSUOpType.vecElemSize(vecLoadExceptionUop.fuOpType)
+  vldExcpGen.in.s3TriggerMask := in.vecTriggerMask.get
+  vldExcpGen.in.s4TriggerMask := Mux(s4HeadValid, s4Head.vecTriggerMask.get, 0.U)
+  vldExcpGen.in.s3Mask := in.mask
+  vldExcpGen.in.s4Mask := Mux(s4HeadValid, s4Head.mask, 0.U)
+  vldExcpGen.in.s3ExceptionVec := s3ExceptionVec
+  vldExcpGen.in.s4ExceptionVec := ExceptSparseVec.mux2(
+    s4HeadValid,
+    s4HeadExceptionVec,
+    ExceptSparseVec.zeros(LduCfg.exceptionOut)
+  )
+  vldExcpGen.in.vaddr := vecLoadExceptionVaddr
+  vldExcpGen.in.gpaddr := vecLoadExceptionGpaddr
+
   val exception = s4HeadValid && s4HeadHasException || s3Exception
   val exceptionFullva = Mux(s4HeadValid && s4HeadHasException, s4Head.fullva, in.fullva)
   val exceptionGpaddr = Mux(s4HeadValid && s4HeadHasException, s4Head.gpaddr.get, in.gpaddr.get)
@@ -1442,6 +1507,7 @@ class LoadUnitS3(param: ExeUnitParams)(
     s4Head.isForVSnonLeafPTE.get,
     in.isForVSnonLeafPTE.get
   )
+  val exceptionIsHyper = in.tlbException.get.isHyper
   val exceptionVaNeedExt = Mux(
     s4HeadValid && s4HeadHasException,
     s4Head.tlbException.get.vaNeedExt,
@@ -1530,6 +1596,7 @@ class LoadUnitS3(param: ExeUnitParams)(
   ldout.toRob.valid := ldoutValid
   ldout.toRob.bits.robIdx := uop.robIdx
   ldout.toRob.bits.exceptionVec extendFrom exceptionVec
+  ldout.toRob.bits.vLoadMeta.foreach(_ := 0.U.asTypeOf(new xiangshan.backend.Bundles.VLoadMeta))
   ldout.toRob.bits.lqIdx.get := uop.lqIdx
   ldout.toRob.bits.trigger.get := uop.trigger
   ldout.toRob.bits.isRVC.get := uop.isRVC
@@ -1546,10 +1613,41 @@ class LoadUnitS3(param: ExeUnitParams)(
   val vldout = Wire(new NewExuOutput(param))
   vldout := ldout.toNewExuOutputBundle()
   vldout.toRob.valid := vldoutValid
+  vldout.toRob.bits.exceptionVec extendFrom vldExcpGen.out.exceptionVec
+  vldout.toRob.bits.vLoadMeta.foreach { info =>
+    info.vstart := vldExcpGen.out.vstart
+    info.vuopIdx := vecLoadExceptionUop.uopIdx
+    info.nf := 0.U // Todo: nf - 1 of the instruction, non-zero only for segment loads
+    info.vsew := vecLoadExceptionUop.vtype.vsew
+    info.veew := LSUOpType.vecElemSize(vecLoadExceptionUop.fuOpType)
+    info.vlmul := vecLoadExceptionUop.vtype.vlmul
+    info.isVecLoad := true.B
+    info.isVlm := LSUOpType.isMasked(vecLoadExceptionUop.fuOpType)
+    info.isStrided := LSUOpType.isStrided(vecLoadExceptionUop.fuOpType)
+    info.isIndexed := LSUOpType.isIndexed(vecLoadExceptionUop.fuOpType)
+    info.isWhole := LSUOpType.isWhole(vecLoadExceptionUop.fuOpType)
+  }
+
+  val vldNormalWriteback = pipeIn.valid && endPipe && uop.vecWen && shouldWakeup
+  val vldVecRfWriteback = vldNormalWriteback || (vldoutValid && vldExcpGen.out.vstart =/= 0.U)
   vldout.toVecRf.foreach { case port =>
-    port.valid := uop.vecWen && pipeIn.valid && endPipe && shouldWakeup
+    port.valid := vldVecRfWriteback
     port.bits := DontCare
   }
+  vldout.vldToRVP.foreach { req =>
+    req.valid := vldVecRfWriteback
+    req.bits := uop.psrc(2)(VfPhyRegIdxWidth - 1, 0)
+  }
+  vldout.vldMergeInfo.foreach { info =>
+    info.valid := vldVecRfWriteback
+    info.bits.uopIdx := uop.uopIdx
+    info.bits.mask := in.vlByteMask.get
+    info.bits.vlBytes := in.vlBytes.get
+    info.bits.eew := LSUOpType.vecElemSize(uop.fuOpType)
+    info.bits.vma := uop.vtype.vma
+    info.bits.vta := uop.vtype.vta
+    info.bits.useVstart := in.useVstart.get
+  }
   vldout.toV0Rf.foreach { case port =>
     port.valid := uop.v0Wen && pipeIn.valid && endPipe && shouldWakeup
     port.bits := DontCare
@@ -1575,7 +1673,9 @@ class LoadUnitS3(param: ExeUnitParams)(
   lqWrite.fullva := exceptionFullva
   lqWrite.paddr := paddr
   lqWrite.gpaddr := exceptionGpaddr
-  lqWrite.mask := mask
+  lqWrite.mask := Mux(isVector, in.vlByteMask.get, mask)
+  lqWrite.vlBytes := Mux(isVector, in.vlBytes.get, 0.U)
+  lqWrite.useVstart := isVector && in.useVstart.get
   lqWrite.nc := in.nc.get || in.isNCReplay()
   lqWrite.mmio := in.mmio.get
   lqWrite.memBackTypeMM := !in.pmp.get.mmio
@@ -1684,18 +1784,16 @@ class LoadUnitS3(param: ExeUnitParams)(
   /**
     * Exception info
     */
-  val exceptionInfoValid = ldoutValid && !in.isMMIOReplay() // MMIO replay sends exceptionInfo independently
+  val exceptionInfoValid = (ldoutValid || vldoutValid) && !in.isMMIOReplay() // MMIO replay reports separately
   val exceptionInfo = Wire(new MemExceptionInfo)
   exceptionInfo.robIdx := robIdx
-  exceptionInfo.exceptionVec extendFrom exceptionVec
-  exceptionInfo.vaddr := exceptionFullva
-  exceptionInfo.gpaddr := exceptionGpaddr
+  exceptionInfo.uopIdx := uop.uopIdx
+  exceptionInfo.exceptionVec extendFrom ExceptSparseVec.mux2(uop.vecWen, vldExcpGen.out.exceptionVec, exceptionVec)
+  exceptionInfo.vaddr := Mux(uop.vecWen, vldExcpGen.out.vaddr, exceptionFullva)
+  exceptionInfo.gpaddr := Mux(uop.vecWen, vldExcpGen.out.gpaddr, exceptionGpaddr)
   exceptionInfo.isForVSnonLeafPTE := exceptionIsForVSnonLeafPTE
   exceptionInfo.vaNeedExt := exceptionVaNeedExt
-  exceptionInfo.isHyper := in.tlbException.get.isHyper
-  exceptionInfo.uopIdx := 0.U.asTypeOf(UopIdx())
-  exceptionInfo.vl := 0.U
-  exceptionInfo.vstart := 0.U
+  exceptionInfo.isHyper := exceptionIsHyper
 
   /**
     * Pipeline connect
@@ -1732,7 +1830,7 @@ class LoadUnitS3(param: ExeUnitParams)(
   io.lqWrite.valid := lqWriteValid
   io.lqWrite.bits := lqWrite
 
-  io.vldS3WakeUp.wen := vldout.toVecRf.get.valid
+  io.vldS3WakeUp.wen := vldNormalWriteback
   io.vldS3WakeUp.pdest := vldout.pdest
   io.vldS3WakeUp.delay := BypassDelay.delay0
 
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index aa7cb51fc9f..5dae30686f8 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -26,6 +26,7 @@ import xiangshan.backend.ctrlblock.DebugLsInfoBundle
 import xiangshan.backend.exu.ExeUnitParams
 import xiangshan.backend.fu.FuConfig._
 import xiangshan.backend.fu.PMPRespBundle
+import xiangshan.mem.vector.VldMaskGen
 import xiangshan.backend.fu.NewCSR._
 import xiangshan.backend.rob.RobPtr
 import xiangshan.cache._
@@ -86,6 +87,19 @@ class StoreUnitS0(param: ExeUnitParams)(
   val stinVAddr = stin.src(0) + SignExt(stin.imm(11,0), VAddrBits)
   val stinFullva = stin.src(0) + SignExt(stin.imm(11,0), XLEN)
   val stinSize = Cat(0.U, LSUOpType.size(stinUop.fuOpType))
+  // A unit-stride vector store only writes the bytes of the elements inside vl, while the size mask
+  // always covers the whole uop block (e.g. 16B for e8), so it must be limited to the active bytes.
+  // The mask (v0) input is not wired yet: the store path is only exercised with vm = 1 so far.
+  val stinMaskGen = Module(new VldMaskGen)
+  stinMaskGen.in.vl := stin.vl.get
+  stinMaskGen.in.vstart := 0.U
+  stinMaskGen.in.vm := true.B
+  stinMaskGen.in.isWhole := false.B
+  stinMaskGen.in.v0Mask := 0.U
+  stinMaskGen.in.eew := LSUOpType.vecElemSize(stinUop.fuOpType)
+  stinMaskGen.in.uopIdx := stinUop.uopIdx
+  val stinIsUStrideVecStore = LSUOpType.isUStride(stinUop.fuOpType)
+  val stinVlMask = stinMaskGen.out.mask
   scalarIssue.valid := io.stin.valid
   scalarIssue.bits.entrance := StoreEntrance.scalarIssue.U
   scalarIssue.bits.accessType.instrType := InstrType.scalar.U
@@ -98,7 +112,7 @@ class StoreUnitS0(param: ExeUnitParams)(
   scalarIssue.bits.mask := Mux(
     LSUOpType.isCboAll(stinUop.fuOpType),
     Fill(VLEN/8, 1.U(1.W)),
-    genVWmask128(stinVAddr, stinSize)
+    Mux(stinIsUStrideVecStore, stinVlMask, genVWmask128(stinVAddr, stinSize))
   ) // CBO operations always cover the whole cache line
   scalarIssue.bits.isFirstIssue := stin.isFirstIssue
   scalarIssue.bits.ssid.get := stinUop.ssid
@@ -812,6 +826,7 @@ class StoreUnitS3(param: ExeUnitParams)(
   io.stout.toRob.bits.sqIdx.foreach(_ := sxData.uop.sqIdx)
   io.stout.toRob.bits.lqIdx.foreach(_ := sxData.uop.lqIdx)
   io.stout.toRob.bits.exceptionVec extendFrom sxData.uop.exceptionVec.selectByFu(StaCfg)
+  io.stout.toRob.bits.vLoadMeta.foreach(_ := 0.U.asTypeOf(new xiangshan.backend.Bundles.VLoadMeta))
   io.stout.toRob.bits.debugInfo.isMMIO.foreach(_ := sxData.mmio.get)
   io.stout.toRob.bits.debugInfo.isNCIO.foreach(_ := sxData.nc.get && !sxData.memBackTypeMM.get)
   io.stout.toRob.bits.debugInfo.isPerfCnt.foreach(_ := false.B)
@@ -829,8 +844,6 @@ class StoreUnitS3(param: ExeUnitParams)(
   io.exceptionInfo.bits.vaNeedExt := sxData.tlbException.get.vaNeedExt
   io.exceptionInfo.bits.isHyper := sxData.tlbException.get.isHyper
   io.exceptionInfo.bits.uopIdx := 0.U.asTypeOf(io.exceptionInfo.bits.uopIdx)
-  io.exceptionInfo.bits.vl := 0.U.asTypeOf(io.exceptionInfo.bits.vl)
-  io.exceptionInfo.bits.vstart := 0.U.asTypeOf(io.exceptionInfo.bits.vstart)
 }
 
 class StoreUnitS4(param: ExeUnitParams)(
diff --git a/src/main/scala/xiangshan/mem/pipeline/StdExeUnit.scala b/src/main/scala/xiangshan/mem/pipeline/StdExeUnit.scala
index c1c78921251..25d20d02f9f 100644
--- a/src/main/scala/xiangshan/mem/pipeline/StdExeUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/StdExeUnit.scala
@@ -68,6 +68,7 @@ class StdExeUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMod
   io.out.toRob.bits.robIdx := io.in.bits.robIdx
   io.out.toRob.bits.isRVC.foreach(_ := DontCare)
   io.out.toRob.bits.sqIdx.foreach(_ := io.in.bits.sqIdx.get)
+  io.out.toRob.bits.vLoadMeta.foreach(_ := 0.U.asTypeOf(new VLoadMeta))
   io.out.toRob.bits.debugInfo := DontCare
   io.out.toRob.bits.debugInfo.perfDebugInfo.foreach(_ := io.in.bits.perfDebugInfo.get)
   io.out.toRob.bits.debugInfo.debug_seqNum.foreach(_ := io.in.bits.debug_seqNum.get)
@@ -83,6 +84,5 @@ class StdExeUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSMod
   io.sqData.bits.data := Mux(io.vstdIn.valid, io.vstdIn.bits.data, io.in.bits.src(0))
   io.sqData.bits.sqIdx := Mux(io.vstdIn.valid, io.vstdIn.bits.sqIdx, io.in.bits.sqIdx.get)
   io.sqData.bits.vecDebug.foreach(_ := io.vstdIn.bits.vecDebug.get) // DontCare for scalar stds
-
   XSPerfAccumulate("STD_out_of_range_issue", !(io.in.valid && s0IllegalIssue))
 }
diff --git a/src/main/scala/xiangshan/mem/pipeline/VStdExeUnit.scala b/src/main/scala/xiangshan/mem/pipeline/VStdExeUnit.scala
deleted file mode 100644
index eb98e7e80da..00000000000
--- a/src/main/scala/xiangshan/mem/pipeline/VStdExeUnit.scala
+++ /dev/null
@@ -1,53 +0,0 @@
-package xiangshan.mem.pipeline
-
-import chisel3._
-import chisel3.util.{DecoupledIO, ValidIO}
-import org.chipsalliance.cde.config.Parameters
-import xiangshan.XSModule
-import xiangshan.backend.Bundles
-import xiangshan.backend.Bundles.{ExuOutput, MemExuOutput, NewExuOutput}
-import xiangshan.backend.exu.ExeUnitParams
-import xiangshan.mem.StoreQueueDataWrite
-
-class VStdExeUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSModule {
-  import VStdExeUnit._
-
-  val in = IO(new In()(param, p))
-  val out = IO(new Out()(param, p))
-
-  out.wbToSQ match {
-    case wb =>
-      wb.valid := in.uop.valid
-      wb.bits match {
-        case bits =>
-          bits.fuType := in.uop.bits.fuType
-          bits.fuOpType := in.uop.bits.fuOpType
-          bits.data := in.uop.bits.src(0)
-          bits.sqIdx := in.uop.bits.sqIdx.get
-          bits.vecDebug.foreach(_.start := 0.U)
-          bits.vecDebug.foreach(_.offset := 0.U)
-      }
-  }
-
-  out.wbToBackend match {
-    case wb: NewExuOutput =>
-      wb := 0.U.asTypeOf(wb)
-      wb.toRob.valid := in.uop.valid
-      wb.toRob.bits.robIdx := in.uop.bits.robIdx
-      wb.toRob.bits.sqIdx.get := in.uop.bits.sqIdx.get
-      wb.perfDebugInfo.foreach(_ := in.uop.bits.perfDebugInfo.get)
-      wb.debug_seqNum.foreach(_ := in.uop.bits.debug_seqNum.get)
-      in.uop.ready := true.B
-  }
-}
-
-object VStdExeUnit {
-  class In(implicit val param: ExeUnitParams, p: Parameters) extends Bundle {
-    val uop: DecoupledIO[Bundles.ExuInput] = Flipped(DecoupledIO(param.genExuInputBundle))
-  }
-
-  class Out(implicit val param: ExeUnitParams, p: Parameters) extends Bundle {
-    val wbToSQ = ValidIO(new StoreQueueDataWrite)
-    val wbToBackend: NewExuOutput = new NewExuOutput(param)
-  }
-}
diff --git a/src/main/scala/xiangshan/mem/vector/VldExcpGen.scala b/src/main/scala/xiangshan/mem/vector/VldExcpGen.scala
new file mode 100644
index 00000000000..2b3f2e0153e
--- /dev/null
+++ b/src/main/scala/xiangshan/mem/vector/VldExcpGen.scala
@@ -0,0 +1,127 @@
+package xiangshan.mem.vector
+
+import chisel3._
+import chisel3.util._
+import org.chipsalliance.cde.config.Parameters
+import xiangshan._
+import xiangshan.ExceptionNO.{breakPoint, hardwareError, loadAccessFault, loadAddrMisaligned, loadGuestPageFault, loadPageFault}
+import xiangshan.backend.Bundles.UopIdx
+import xiangshan.backend.fu.FuConfig.LduCfg
+import xiangshan.backend.fu.vector.Bundles.{VEew, Vl}
+
+class VldExcpGen(implicit p: Parameters) extends XSModule {
+
+  val in = IO(Input(new VldExcpGen.In))
+  val out = IO(Output(new VldExcpGen.Out))
+
+  private val isVleff = LSUOpType.isFof(in.fuOpType)
+  private val isVle = LSUOpType.isUStride(in.fuOpType) && !isVleff
+
+  private val byteOffsetInBeat = in.vaddr(VldExcpGen.byteIdxWidth - 1, 0)
+
+  private val triggerActiveMask = VldExcpGen.getActiveMask(
+    in.s3TriggerMask,
+    in.s4TriggerMask,
+    byteOffsetInBeat
+  )
+
+  private val loadAddrMisalignedActiveMask = getExceptionActiveMask(loadAddrMisaligned)
+  private val loadAccessFaultActiveMask = getExceptionActiveMask(loadAccessFault)
+  private val loadPageFaultActiveMask = getExceptionActiveMask(loadPageFault)
+  private val loadGuestPageFaultActiveMask = getExceptionActiveMask(loadGuestPageFault)
+  private val hardwareErrorActiveMask = getExceptionActiveMask(hardwareError)
+
+  private val uopBaseByte = in.uopIdx << VldExcpGen.byteIdxWidth
+
+  private val rawBreakPoint = in.exceptionVec(breakPoint) && triggerActiveMask.orR
+  private val rawLoadAddrMisaligned = in.exceptionVec(loadAddrMisaligned) && loadAddrMisalignedActiveMask.orR
+  private val rawLoadAccessFault = in.exceptionVec(loadAccessFault) && loadAccessFaultActiveMask.orR
+  private val rawLoadPageFault = in.exceptionVec(loadPageFault) && loadPageFaultActiveMask.orR
+  private val rawLoadGuestPageFault = in.exceptionVec(loadGuestPageFault) && loadGuestPageFaultActiveMask.orR
+  private val rawHardwareError = in.exceptionVec(hardwareError) && hardwareErrorActiveMask.orR
+
+  private val hasBreakPoint = rawBreakPoint && canTakeVleffException(triggerActiveMask)
+  private val hasLoadAddrMisaligned = rawLoadAddrMisaligned && canTakeVleffException(loadAddrMisalignedActiveMask)
+  private val hasLoadAccessFault = rawLoadAccessFault && canTakeVleffException(loadAccessFaultActiveMask)
+  private val hasLoadPageFault = rawLoadPageFault && canTakeVleffException(loadPageFaultActiveMask)
+  private val hasLoadGuestPageFault = rawLoadGuestPageFault && canTakeVleffException(loadGuestPageFaultActiveMask)
+  private val hasHardwareError = rawHardwareError && canTakeVleffException(hardwareErrorActiveMask)
+
+  private val activeMask = MuxCase(0.U(VldExcpGen.vlenb.W), Seq(
+    rawBreakPoint -> triggerActiveMask,
+    rawLoadAddrMisaligned -> loadAddrMisalignedActiveMask,
+    rawLoadPageFault -> loadPageFaultActiveMask,
+    rawLoadGuestPageFault -> loadGuestPageFaultActiveMask,
+    rawLoadAccessFault -> loadAccessFaultActiveMask,
+    rawHardwareError -> hardwareErrorActiveMask
+  ))
+  private val hasActiveException = activeMask.orR
+
+  private val byteOffset = PriorityEncoder(activeMask)
+  private val vstart = (uopBaseByte + byteOffset) >> in.eew
+  private val vl = (uopBaseByte + byteOffset) >> in.eew
+  private val hasVleffNonFirstException = isVleff && hasActiveException && vl =/= 0.U
+  private val exceptionVaddr = in.vaddr +& byteOffset.pad(XLEN)
+  private val exceptionGpaddr = in.gpaddr +& byteOffset.pad(GPAddrBits)
+
+  out.vstart := Mux(hasActiveException, vstart, 0.U).asTypeOf(out.vstart)
+  out.vl.valid := hasVleffNonFirstException
+  out.vl.bits := Mux(hasVleffNonFirstException, vl, 0.U).asTypeOf(out.vl.bits)
+
+  out.vaddr := Mux(hasActiveException, exceptionVaddr(XLEN - 1, 0), in.vaddr)
+  out.gpaddr := Mux(hasActiveException, exceptionGpaddr(GPAddrBits - 1, 0), in.gpaddr)
+  out.exceptionVec := in.exceptionVec
+  out.exceptionVec(breakPoint) := hasBreakPoint
+  out.exceptionVec(loadAddrMisaligned) := hasLoadAddrMisaligned
+  out.exceptionVec(loadAccessFault) := hasLoadAccessFault
+  out.exceptionVec(loadPageFault) := hasLoadPageFault
+  out.exceptionVec(loadGuestPageFault) := hasLoadGuestPageFault
+  out.exceptionVec(hardwareError) := hasHardwareError
+
+  private def canTakeVleffException(mask: UInt): Bool = !isVleff || ((uopBaseByte + PriorityEncoder(mask)) >> in.eew === 0.U)
+
+  private def getExceptionActiveMask(exception: Int): UInt = VldExcpGen.getActiveMask(
+    Mux(in.s3ExceptionVec(exception), in.s3Mask, 0.U),
+    Mux(in.s4ExceptionVec(exception), in.s4Mask, 0.U),
+    byteOffsetInBeat
+  )
+
+  dontTouch(activeMask)
+  dontTouch(triggerActiveMask)
+  dontTouch(isVleff)
+  dontTouch(isVle)
+
+}
+
+object VldExcpGen {
+  def vlenb(implicit p: Parameters): Int = p(XSCoreParamsKey).VLEN / 8
+  def byteIdxWidth(implicit p: Parameters): Int = log2Ceil(vlenb)
+
+  class In(implicit p: Parameters) extends XSBundle {
+    val uopIdx = UopIdx()
+    val fuOpType = FuOpType()
+    val exceptionVec = ExceptSparseVec(LduCfg.exceptionOut)
+    val eew = VEew()
+    val s3TriggerMask = UInt(VldExcpGen.vlenb.W)
+    val s4TriggerMask = UInt(VldExcpGen.vlenb.W)
+    val s3Mask = UInt(VldExcpGen.vlenb.W)
+    val s4Mask = UInt(VldExcpGen.vlenb.W)
+    val s3ExceptionVec = ExceptSparseVec(LduCfg.exceptionOut)
+    val s4ExceptionVec = ExceptSparseVec(LduCfg.exceptionOut)
+    val vaddr             = UInt(XLEN.W)
+    val gpaddr            = UInt(GPAddrBits.W)
+  }
+
+  class Out(implicit p: Parameters) extends XSBundle {
+    val vstart = Vl()
+    val vl = Valid(Vl())
+    val vaddr = UInt(XLEN.W)
+    val gpaddr = UInt(GPAddrBits.W)
+    val exceptionVec = ExceptSparseVec(LduCfg.exceptionOut)
+  }
+
+  def getActiveMask(s3Mask: UInt, s4Mask: UInt, byteOffsetInBeat: UInt)(implicit p: Parameters): UInt = {
+    val mergeMask = (Cat(s3Mask, s4Mask) >> byteOffsetInBeat)(vlenb - 1, 0)
+    Mux(byteOffsetInBeat === 0.U, s3Mask, mergeMask)
+  }
+}
diff --git a/src/main/scala/xiangshan/mem/vector/VldMaskGen.scala b/src/main/scala/xiangshan/mem/vector/VldMaskGen.scala
new file mode 100644
index 00000000000..0e0deb6a324
--- /dev/null
+++ b/src/main/scala/xiangshan/mem/vector/VldMaskGen.scala
@@ -0,0 +1,91 @@
+package xiangshan.mem.vector
+
+import chisel3._
+import chisel3.util._
+import org.chipsalliance.cde.config.Parameters
+import xiangshan._
+import xiangshan.backend.fu.vector.Bundles.{VEew, Vl}
+import xiangshan.backend.Bundles.UopIdx
+
+class VldMaskGen(implicit p: Parameters) extends XSModule {
+  private val maxBytes = VldMaskGen.uopBytes * (1 << UopIdx().getWidth)
+  private val byteCountWidth = log2Ceil(maxBytes + 1)
+  private val maxBytesLog2 = log2Ceil(maxBytes)
+  private val eewCases = 1 << VEew.width
+
+  val in = IO(Input(new VldMaskGen.In()))
+  val out = IO(Output(new VldMaskGen.Out()))
+  private val byteCountShiftWidth = byteCountWidth + eewCases - 1
+  private val vstartExt = in.vstart.pad(byteCountShiftWidth)
+  private val vlExt = in.vl.pad(byteCountShiftWidth)
+
+  private val eewOH = UIntToOH(in.eew)
+  private val uopIdxOH = UIntToOH(in.uopIdx)
+
+  private val vlBytesFullMask = Mux1H(eewOH, Seq.tabulate(eewCases)(x => countToMask(vlExt << x)))
+  private val vstartBytesFullMask = Mux1H(eewOH, Seq.tabulate(eewCases)(x => countToMask(vstartExt << x)))
+  private val activeBytesFullMask = vlBytesFullMask & ~vstartBytesFullMask
+  private val activeBytesUopMask = Mux1H(uopIdxOH, Seq.tabulate(uopIdxOH.getWidth)(x =>
+    activeBytesFullMask((x + 1) * VldMaskGen.uopBytes - 1, x * VldMaskGen.uopBytes)
+  ))
+  private val vstartBytesUopMask = Mux1H(uopIdxOH, Seq.tabulate(uopIdxOH.getWidth)(x =>
+    vstartBytesFullMask((x + 1) * VldMaskGen.uopBytes - 1, x * VldMaskGen.uopBytes)
+  ))
+  private val v0BytesUopMask = Mux(in.vm, Fill(VldMaskGen.uopBytes, 1.U), in.v0Mask)
+  // Whole-register loads/stores (vlnr/vlm, memOpType MASK) ignore vl, so each uop covers its whole
+  // register, but they are not exempt from vstart: the elements before vstart stay untouched.
+  out.mask := Mux(in.isWhole, Fill(VldMaskGen.uopBytes, 1.U), activeBytesUopMask) &
+    ~vstartBytesUopMask & v0BytesUopMask
+
+  private val vlBytesFull = Mux1H(eewOH, Seq.tabulate(eewCases)(x => (vlExt << x)(byteCountShiftWidth - 1, 0)))
+  private val uopByteOffWidth = log2Ceil(VldMaskGen.uopBytes)
+  private val vlBlockIdx = vlBytesFull(byteCountShiftWidth - 1, uopByteOffWidth)
+  private val vlByteOff  = vlBytesFull(uopByteOffWidth - 1, 0)
+  private val uopIdxExt  = in.uopIdx.pad(vlBlockIdx.getWidth)
+
+  private val vlBytesInUop = Mux(
+    vlBlockIdx > uopIdxExt,
+    VldMaskGen.uopBytes.U(VldMaskGen.vlBytesWidth.W),
+    Mux(vlBlockIdx === uopIdxExt, vlByteOff.pad(VldMaskGen.vlBytesWidth), 0.U)
+  )
+
+  out.vlBytes := Mux(in.isWhole, VldMaskGen.uopBytes.U(VldMaskGen.vlBytesWidth.W), vlBytesInUop)
+
+  private def prefixOrFromLSB(source: UInt): UInt = {
+    require(source.getWidth == maxBytes)
+    var result = source
+    var shift = 1
+    while (shift < maxBytes) {
+      result = result | (result << shift)(maxBytes - 1, 0)
+      shift = shift << 1
+    }
+    result
+  }
+
+  private def countToMask(count: UInt): UInt = {
+    val isFull = count(count.getWidth - 1, maxBytesLog2).orR
+    val countOH = UIntToOH(count(maxBytesLog2 - 1, 0), maxBytes)
+    Fill(maxBytes, isFull) | ~prefixOrFromLSB(countOH)
+  }
+  out.useVstart := in.vstart =/= 0.U
+}
+
+object VldMaskGen{
+  def uopBytes(implicit p: Parameters): Int = p(XSCoreParamsKey).VLEN / 8
+  def vlBytesWidth(implicit p: Parameters): Int = log2Ceil(uopBytes + 1)
+  class In(implicit p: Parameters) extends XSBundle {
+    val vl = Vl()
+    val vstart = Vl()
+    val vm = Bool()
+    val isWhole = Bool()
+    val v0Mask = UInt(uopBytes.W)
+    val eew = VEew()
+    val uopIdx = UopIdx()
+  }
+
+  class Out(implicit p: Parameters) extends XSBundle {
+    val mask = UInt(uopBytes.W)
+    val vlBytes = UInt(vlBytesWidth.W)
+    val useVstart = Bool()
+  }
+}
```
