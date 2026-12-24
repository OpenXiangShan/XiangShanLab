# Commit Log
- Issue: #6479
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6479
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6479
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6479
- Changed files: 40
- Additions: 129
- Deletions: 1366

## Files
- `src/main/scala/xiangshan/backend/BackendParams.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/Region.scala`
- `src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala`
- `src/main/scala/xiangshan/backend/datapath/DataPath.scala`
- `src/main/scala/xiangshan/backend/datapath/Og2ForVector.scala`
- `src/main/scala/xiangshan/backend/datapath/VldMergeUnit.scala`
- `src/main/scala/xiangshan/backend/datapath/WbArbiter.scala`
- `src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala`
- `src/main/scala/xiangshan/backend/dispatch/Dispatch.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala`
- `src/main/scala/xiangshan/backend/fu/FuConfig.scala`
- `src/main/scala/xiangshan/backend/fu/FuType.scala`
- `src/main/scala/xiangshan/backend/fu/util/DebugCSR.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VIPU.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VPUSubModule.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VPerm.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VecSrcTypeModule.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VIPU.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VPPU.scala`
- `src/main/scala/xiangshan/backend/issue/EnqEntry.scala`
- `src/main/scala/xiangshan/backend/issue/Entries.scala`
- `src/main/scala/xiangshan/backend/issue/EntryBundles.scala`
- `src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala`
- `src/main/scala/xiangshan/backend/issue/IssueQueue.scala`
- `src/main/scala/xiangshan/backend/issue/OthersEntry.scala`
- `src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala`
- `src/main/scala/xiangshan/backend/rename/Rename.scala`
- `src/main/scala/xiangshan/backend/rob/ExceptionGen.scala`
- `src/main/scala/xiangshan/backend/rob/Rob.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`
- `src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala`
- `src/main/scala/xiangshan/mem/MemBlock.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`
- `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`
- `src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala`
- `src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala`
- `src/main/scala/xiangshan/mem/prefetch/PrefetcherWrapper.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/BackendParams.scala b/src/main/scala/xiangshan/backend/BackendParams.scala
index 81a5a3e1ec6..702ad0ba789 100644
--- a/src/main/scala/xiangshan/backend/BackendParams.scala
+++ b/src/main/scala/xiangshan/backend/BackendParams.scala
@@ -117,8 +117,6 @@ case class BackendParams(
   def StdCnt = allSchdParams.map(_.StdCnt).sum
   def LduCnt = allSchdParams.map(_.LduCnt).sum
   def HyuCnt = allSchdParams.map(_.HyuCnt).sum
-  def VlduCnt = allSchdParams.map(_.VlduCnt).sum
-  def VstuCnt = allSchdParams.map(_.VstuCnt).sum
   def LsExuCnt = StaCnt + LduCnt + HyuCnt
   val LdExuCnt = LduCnt + HyuCnt
   val StaExuCnt = StaCnt + HyuCnt
@@ -736,7 +734,7 @@ object BackendV2SchdParams {
       IssueBlockParams(Seq(
         ExeUnitParams(
           "VFEX0",
-          Seq(VialuCfg, VfaluCfg, VfmaCfg, VimacCfg, VppuCfg, VipuCfg, VfcvtCfg, VSetRvfWvfCfg, VmoveCfg),
+          Seq(VialuCfg, VfaluCfg, VfmaCfg, VimacCfg, VfcvtCfg, VSetRvfWvfCfg, VmoveCfg),
           Seq(VfWB(port = 0, 0), V0WB(port = 0, 0), IntWB(port = 7, 0), FpWB(port = 6, 0)),
           Seq(Seq(VfRD(0, 0)), Seq(VfRD(1, 0)), Seq(VfRD(2, 0)), Seq(V0RD(0, 0))),
           vlWB = VlWB(port = vfSchdVlWbPort, 0),
@@ -752,26 +750,6 @@ object BackendV2SchdParams {
           vlRD = VlRD(1, 0),
         ),
       ), numEntries = 16, numEnq = 2, numComp = 12),
-      IssueBlockParams(Seq(
-        ExeUnitParams(
-          "VLSU0",
-          Seq(VlduCfg, VstuCfg, VseglduCfg, VsegstuCfg),
-          Seq(VfWB(2, 0), V0WB(2, 0)),
-          Seq(Seq(VfRD(6, 0)), Seq(VfRD(7, 0)), Seq(VfRD(8, 0)), Seq(V0RD(2, 0))),
-          vlWB = VlWB(port = 2, 0),
-          vlRD = VlRD(2, 0),
-        ),
-      ), numEntries = 16, numEnq = 2, numComp = 12),
-      IssueBlockParams(Seq(
-        ExeUnitParams(
-          "VLSU1",
-          Seq(VlduCfg, VstuCfg),
-          Seq(VfWB(3, 0), V0WB(3, 0)),
-          Seq(Seq(VfRD(9, 0)), Seq(VfRD(10, 0)), Seq(VfRD(11, 0)), Seq(V0RD(3, 0))),
-          vlWB = VlWB(port = 3, 0),
-          vlRD = VlRD(3, 0),
-        ),
-      ), numEntries = 16, numEnq = 2, numComp = 12),
     ),
       numPregs = numPregsVec,
       numDeqOutside = 0,
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 25353a7c82b..3bec796b6a7 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -469,7 +469,6 @@ object Bundles {
     val pdest     = UInt(PhyRegIdxWidth.W)
     val pdestV0   = Option.when(params.writeV0Rf)(UInt(V0PhyRegIdxWidth.W)) // Todo: merge it with pdestVl
     val pdestVl   = Option.when(params.writeVlRf)(UInt(VlPhyRegIdxWidth.W)) // Todo: reuse psrc to store it
-    val numLsElem = Option.when(params.isVecMemIQ)(NumLsElem())
     val rasAction = Option.when(params.needRasAction)(BranchAttribute.RasAction())
     // for mdp
     val storeSetHit       = Option.when(params.isLdAddrIQ || params.isStAddrIQ)(Bool())
@@ -510,7 +509,6 @@ object Bundles {
     val uopIdx   = Option.when(params.inVfSchd)(UopIdx())
     val lastUop  = Option.when(params.inVfSchd)(Bool())
     // from rename
-    val numLsElem = Option.when(params.isVecMemIQ)(NumLsElem())
     val rasAction = Option.when(params.needRasAction)(BranchAttribute.RasAction())
     // for mdp
     val storeSetHit    = Option.when(params.isLdAddrIQ || params.isStAddrIQ)(Bool())
@@ -539,7 +537,6 @@ object Bundles {
     val uopIdx   = Option.when(params.issueBlockParam.inVfSchd)(UopIdx())
     val lastUop  = Option.when(params.issueBlockParam.inVfSchd)(Bool())
     // from rename
-    val numLsElem = Option.when(params.issueBlockParam.isVecMemIQ)(NumLsElem())
     val rasAction = Option.when(params.needRasAction)(BranchAttribute.RasAction())
     // psrc are used in datapath to generate regfile's bank Ren
     val psrc      = Vec(params.numRegSrc, UInt(params.rdPregIdxWidth.W))
@@ -1026,7 +1023,6 @@ object Bundles {
     val oldVType = Option.when(exuParams.writeVType)(VType())
     val vtype    = Option.when(exuParams.readVlRf)(VType())
     val fflagsWen = Option.when(exuParams.writeFflags)(Bool())
-    val numLsElem = Option.when(iqParams.isVecMemIQ)(NumLsElem())
     val rasAction = Option.when(exuParams.needRasAction)(BranchAttribute.RasAction())
     val storeSetHit    = Option.when(exuParams.hasLoadExu || exuParams.hasStoreAddrExu)(Bool())
     val waitForRobIdx  = Option.when(iqParams.isLdAddrIQ)(new RobPtr)
@@ -1091,7 +1087,6 @@ object Bundles {
       this.oldVType.foreach(_ := 0.U.asTypeOf(VType()))
       this.vtype.foreach(_ := 0.U.asTypeOf(VType()))
       this.fflagsWen.foreach(_ := false.B)
-      this.numLsElem.foreach(_ := 0.U.asTypeOf(NumLsElem()))
       this.rasAction.foreach(_ := 0.U)
       this.storeSetHit.foreach(_ := false.B)
       this.waitForRobIdx.foreach(_ := 0.U.asTypeOf(new RobPtr))
@@ -1120,7 +1115,6 @@ object Bundles {
       this.vpu.foreach(_ := source.vpu.get)
       this.fflagsWen.foreach(_ := source.fflagsWen.get)
 
-      this.numLsElem.foreach(_ := source.numLsElem.get)
       this.rasAction.foreach(_ := source.rasAction.get)
 
       this.storeSetHit.foreach(_ := source.storeSetHit.get)
@@ -1250,9 +1244,8 @@ object Bundles {
     val loadWaitStrict = OptionWrapper(params.hasLoadExu, Bool()) // load inst will not be executed until ALL former store addr calcuated
     val ssid           = OptionWrapper(params.hasLoadExu || params.hasStoreAddrExu, UInt(SSIDWidth.W))
     // only vector load store need
-    val numLsElem      = OptionWrapper(params.hasVecLsFu, NumLsElem())
-    val lqIdx = OptionWrapper(params.hasLoadFu || params.hasVecLsFu, new LqPtr)
-    val sqIdx = OptionWrapper(params.hasLoadFu || params.hasStoreAddrFu || params.hasStdFu || params.hasVecLsFu || params.hasVStdFu, new SqPtr)
+    val lqIdx = OptionWrapper(params.hasLoadFu, new LqPtr)
+    val sqIdx = OptionWrapper(params.hasLoadFu || params.hasStoreAddrFu || params.hasStdFu || params.hasVStdFu, new SqPtr)
     val dataSources = Vec(params.numRegSrc, DataSource())
     val exuSources = OptionWrapper(params.isIQWakeUpSink, Vec(params.numRegSrc, ExuSource(params)))
     val loadDependency = OptionWrapper(params.needLoadDependency, Vec(LoadPipelineWidth, UInt(LoadDependencyWidth.W)))
@@ -1285,7 +1278,6 @@ object Bundles {
       this.fflagsWen     .foreach(_ := source.fflagsWen.get)
       this.vpu           .foreach(_ := source.vpu.get)
       this.frm           .foreach(_ := source.frm.get)
-      this.numLsElem     .foreach(_ := source.numLsElem.get)
       this.rasAction     .foreach(_ := source.rasAction.get)
       this.storeSetHit   .foreach(_ := source.storeSetHit.get)
       this.waitForRobIdx .foreach(_ := source.waitForRobIdx.get)
@@ -1329,7 +1321,6 @@ object Bundles {
       uop.frm            := this.frm.getOrElse(0.U.asTypeOf(Frm()))
       uop.isRVC          := this.isRVC.getOrElse(false.B)
       uop.rasAction      := this.rasAction.getOrElse(0.U)
-      uop.numLsElem      := this.numLsElem.getOrElse(0.U)
       uop
     }
   }
@@ -1403,9 +1394,8 @@ object Bundles {
     val storeSetHit    = Option.when(params.hasLoadExu || params.hasStoreAddrExu)(Bool())     // inst has been allocated an store set
     val loadWaitStrict = Option.when(params.hasLoadExu)(Bool())     // load inst will not be executed until ALL former store addr calcuated
     val ssid           = Option.when(params.hasLoadExu || params.hasStoreAddrExu)(UInt(SSIDWidth.W))
-    val numLsElem      = Option.when(params.hasVecLsFu)(NumLsElem())
-    val lqIdx          = Option.when(params.hasLoadExu || params.hasVecLsFu)(new LqPtr)
-    val sqIdx          = Option.when(params.hasLoadExu || params.hasStoreAddrFu || params.hasStdFu || params.hasVecLsFu || params.hasVStdFu)(new SqPtr)
+    val lqIdx          = Option.when(params.hasLoadExu)(new LqPtr)
+    val sqIdx          = Option.when(params.hasLoadExu || params.hasStoreAddrFu || params.hasStdFu || params.hasVStdFu)(new SqPtr)
     val perfDebugInfo  = Option.when(backendParams.debugEn)(new PerfDebugInfo())
     val debug_seqNum   = Option.when(backendParams.debugEn)(InstSeqNum())
   }
@@ -1452,19 +1442,7 @@ object Bundles {
     val trigger      = if (params.trigger)      Some(TriggerAction())         else None
     // uop info
     val isRVC        = if(params.needIsRVC)      Some(Bool())                  else None
-    // vldu used only
-    val vls = OptionWrapper(params.hasVLoadFu, new Bundle {
-      val vpu = new VPUCtrlSignals
-      val oldVdPsrc = UInt(PhyRegIdxWidth.W)
-      val vdIdx = UInt(3.W)
-      val vdIdxInField = UInt(3.W)
-      val isIndexed = Bool()
-      val isMasked = Bool()
-      val isStrided = Bool()
-      val isWhole = Bool()
-      val isVecLoad = Bool()
-      val isVlm = Bool()
-    })
+
     // LoadUnit only
     // isFromLoadUnit indicates whether this ExuOutput is issued from LoadUnit (e.g., not so for atomics)
     val isFromLoadUnit = if (params.hasLoadFu) Some(Bool()) else None
@@ -1498,7 +1476,6 @@ class ExuOutputVLoad(val params: ExeUnitParams)(implicit val p: Parameters) exte
     val replay       = Option.when(params.replayInst)(Bool())
     val lqIdx        = Option.when(params.hasLoadFu)(new LqPtr())
     val sqIdx        = Option.when(params.hasStoreAddrFu || params.hasStdFu || params.hasVStdFu)(new SqPtr())
-    val vls          = Option.when(params.hasVLoadFu)(new ExuOutputVLoad(params))
   }
   class NewExuOutput(
     val params: ExeUnitParams,
@@ -1782,7 +1759,6 @@ class ExuOutputVLoad(val params: ExeUnitParams)(implicit val p: Parameters) exte
     val lqIdx         = Option.when(params.hasLoadFu)(new LqPtr())
     val sqIdx         = Option.when(params.hasStoreAddrFu || params.hasStdFu)(new SqPtr())
     val trigger       = Option.when(params.trigger)(TriggerAction())
-    val vls           = Option.when(params.hasVLoadFu)(new ExuOutputVLoad(params))
     val data          = UInt(params.destDataBitsMax.W)
     val pdest         = UInt(params.wbPregIdxWidth.W)
     val vecWen        = Option.when(params.writeVecRf)(Bool())
@@ -1905,8 +1881,6 @@ class ExuOutputVLoad(val params: ExeUnitParams)(implicit val p: Parameters) exte
     val debug = new DebugBundle
     val vecDebug = if (isVector) Some(new VecMissalignedDebugBundle) else None
 
-    def isVls = FuType.isVls(uop.fuType)
-
     // TODO: delete this after MemExuOutput is thoroughly removed
     def toExuOutput(param: ExeUnitParams): ExuOutput = {
       val output = Wire(new ExuOutput(param))
@@ -1928,18 +1902,6 @@ class ExuOutputVLoad(val params: ExeUnitParams)(implicit val p: Parameters) exte
       output.lqIdx.foreach(_ := this.uop.lqIdx)
       output.sqIdx.foreach(_ := this.uop.sqIdx)
       output.isRVC.foreach(_ := this.uop.isRVC)
-      output.vls.foreach(x => {
-        x.vdIdx := this.vdIdx.get
-        x.vdIdxInField := this.vdIdxInField.get
-        x.vpu   := this.uop.vpu
-        x.oldVdPsrc := this.uop.psrc(2)
-        x.isIndexed := VlduType.isIndexed(this.uop.fuOpType)
-        x.isMasked := VlduType.isMasked(this.uop.fuOpType)
-        x.isStrided := VlduType.isStrided(this.uop.fuOpType)
-        x.isWhole := VlduType.isWhole(this.uop.fuOpType)
-        x.isVecLoad := VlduType.isVecLd(this.uop.fuOpType)
-        x.isVlm := VlduType.isMasked(this.uop.fuOpType) && VlduType.isVecLd(this.uop.fuOpType)
-      })
       output.isFromLoadUnit.foreach(_ := this.isFromLoadUnit)
       output.trigger.foreach(_ := this.uop.trigger)
       output
diff --git a/src/main/scala/xiangshan/backend/Region.scala b/src/main/scala/xiangshan/backend/Region.scala
index 5f70cf56fbd..7aaaf2d3a6b 100644
--- a/src/main/scala/xiangshan/backend/Region.scala
+++ b/src/main/scala/xiangshan/backend/Region.scala
@@ -179,7 +179,6 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
     imp.io.s2Resp.get.head.finalSuccess := feedBack.valid && feedBack.bits.hit
     imp.io.s2Resp.get.head.fuType := 0.U
     imp.io.s2Resp.get.head.lqIdx.foreach(_ := feedBack.bits.lqIdx)
-    imp.io.s2Resp.get.head.sqIdx.foreach(_ := feedBack.bits.sqIdx)
     imp.io.s2Resp.get.head.isFmac := false.B
   }
   val stDataIQs = issueQueues.filter(iq => iq.param.StdCnt > 0)
@@ -198,7 +197,6 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
     imp.io.s1Resp.get.head.fuType := 0.U
     imp.io.s1Resp.get.head.isFmac := false.B
     imp.io.s1Resp.get.head.lqIdx.foreach(_ := feedBack.bits.lqIdx)
-    imp.io.s1Resp.get.head.sqIdx.foreach(_ := feedBack.bits.sqIdx)
   }
 
   // other wakeup, int vec need WB wakeup
@@ -547,7 +545,6 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
           thisIQ.io.s0Resp.get(j).failed := toMem(i)(j).valid && !toMem(i)(j).ready
           thisIQ.io.s0Resp.get(j).finalSuccess := toMem(i)(j).fire && !(thisIQ.param.isStAddrIQ || thisIQ.param.isStdIQ).B
           thisIQ.io.s0Resp.get(j).fuType := toMem(i)(j).bits.ctrl.fuType
-          thisIQ.io.s0Resp.get(j).sqIdx.foreach(_ := 0.U.asTypeOf(new SqPtr))
           thisIQ.io.s0Resp.get(j).lqIdx.foreach(_ := 0.U.asTypeOf(new LqPtr))
           thisIQ.io.s0Resp.get(j).isFmac := false.B
         }
@@ -556,7 +553,6 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
           thisIQ.io.snResp.get(j).failed := false.B
           thisIQ.io.snResp.get(j).finalSuccess := toMem(i)(j).fire && !(thisIQ.param.isStAddrIQ || thisIQ.param.isStdIQ).B
           thisIQ.io.snResp.get(j).fuType := toMem(i)(j).bits.ctrl.fuType
-          thisIQ.io.snResp.get(j).sqIdx.foreach(_ := 0.U.asTypeOf(new SqPtr))
           thisIQ.io.snResp.get(j).lqIdx.foreach(_ := toMem(i)(j).bits.lqIdx.get)
           thisIQ.io.snResp.get(j).isFmac := false.B
         }
diff --git a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
index 5d64473251e..10922820d3c 100644
--- a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
+++ b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
@@ -169,19 +169,6 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
       exuInput.bits.params.immType,
     )
 
-    val vecImm = Option.when(
-      exuInput.bits.params.hasVecFu
-    )(
-      VecImmExtractor(
-        VLEN,
-        exuInput.bits.params.immType,
-      )(
-        fromDPs(exuIdx).bits.imm.getOrElse(0.U),
-        fromDPs(exuIdx).bits.selImm.getOrElse(0.U),
-        exuInput.bits.vtype.get.vsew
-      )
-    )
-
     val exuParm = exuInput.bits.params
     val immLoadSrc0 = Option.when(exuParm.hasLoadFu)(SignExt(ImmUnion.U.toImm32(fromDPs(exuIdx).bits.imm.get(31, ImmUnion.I.len)), XLEN))
     val isIntScheduler = exuParm.isIntExeUnit
@@ -234,7 +221,7 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
           readZero       -> 0.U,
           readRegOH      -> fromDPs(exuIdx).bits.src(srcIdx),
           readRegCache   -> fromDPsRCData(exuIdx)(srcIdx),
-          readImm        -> (if (exuParm.hasLoadExu && srcIdx == 0) immLoadSrc0.get else if (exuParm.aluNeedPc) immALU else if (vecImm.nonEmpty) vecImm.get else imm)
+          readImm        -> (if (exuParm.hasLoadExu && srcIdx == 0) immLoadSrc0.get else if (exuParm.aluNeedPc) immALU else imm)
         )
       )
       src := originSrc
diff --git a/src/main/scala/xiangshan/backend/datapath/DataPath.scala b/src/main/scala/xiangshan/backend/datapath/DataPath.scala
index fb5c061cb62..f4dc635204e 100644
--- a/src/main/scala/xiangshan/backend/datapath/DataPath.scala
+++ b/src/main/scala/xiangshan/backend/datapath/DataPath.scala
@@ -651,7 +651,6 @@ class DataPath(implicit p: Parameters, params: BackendParams, param: SchdBlockPa
           og0FailedVec2(iqIdx)(iuIdx) := fromIQ(iqIdx)(iuIdx).valid && !fromIQ(iqIdx)(iuIdx).ready
           og0resp.failed              := og0FailedVec2(iqIdx)(iuIdx)
           og0resp.finalSuccess        := false.B
-          og0resp.sqIdx.foreach(_     := 0.U.asTypeOf(new SqPtr))
           og0resp.lqIdx.foreach(_     := 0.U.asTypeOf(new LqPtr))
           og0resp.fuType              := fromIQ(iqIdx)(iuIdx).bits.fuType
           og0resp.isFmac              := false.B
@@ -666,7 +665,6 @@ class DataPath(implicit p: Parameters, params: BackendParams, param: SchdBlockPa
             og1FailedVec2(iqIdx)(iuIdx) := s1_toExuValid(iqIdx)(iuIdx) && !s1_toExuReady(iqIdx)(iuIdx)
           }
           og1resp.failed          := og1FailedVec2(iqIdx)(iuIdx)
-          og1resp.sqIdx.foreach(_ :=  0.U.asTypeOf(new SqPtr))
           og1resp.lqIdx.foreach(_ :=  0.U.asTypeOf(new LqPtr))
           og1resp.finalSuccess    := (
             if (toIU.issueQueueParams match { case x => x.isLdAddrIQ || x.isStAddrIQ || x.isStdIQ || x.isHyAddrIQ || x.inVfSchd})
diff --git a/src/main/scala/xiangshan/backend/datapath/Og2ForVector.scala b/src/main/scala/xiangshan/backend/datapath/Og2ForVector.scala
index d23992cc80a..fc7a18833a3 100644
--- a/src/main/scala/xiangshan/backend/datapath/Og2ForVector.scala
+++ b/src/main/scala/xiangshan/backend/datapath/Og2ForVector.scala
@@ -56,15 +56,9 @@ class Og2ForVector(params: BackendParams)(implicit p: Parameters) extends XSModu
         case (og2Resp, exuId) =>
           val og2Failed = s2_toExuValid(iqId)(exuId) && !toExuReady(iqId)(exuId)
           // VecMem need oldest uop, otherwise s0 will be not ready
-          og2Resp.failed := (if (og2Resp.params.isVecMemIQ) false.B else og2Failed)
-          og2Resp.finalSuccess := (
-            if (og2Resp.params match { case x => x.isVecMemIQ })
-              false.B
-            else
-              s2_toExuValid(iqId)(exuId) && toExuReady(iqId)(exuId)
-          )
+          og2Resp.failed := og2Failed
+          og2Resp.finalSuccess := s2_toExuValid(iqId)(exuId) && toExuReady(iqId)(exuId)
           og2Resp.fuType := s2_toExuData(iqId)(exuId).fuType
-          og2Resp.sqIdx.foreach(_ := 0.U.asTypeOf(new SqPtr))
           og2Resp.lqIdx.foreach(_ := 0.U.asTypeOf(new LqPtr))
           og2Resp.isFmac := false.B
       }
diff --git a/src/main/scala/xiangshan/backend/datapath/VldMergeUnit.scala b/src/main/scala/xiangshan/backend/datapath/VldMergeUnit.scala
deleted file mode 100644
index 3f188105d49..00000000000
--- a/src/main/scala/xiangshan/backend/datapath/VldMergeUnit.scala
+++ /dev/null
@@ -1,55 +0,0 @@
-package xiangshan.backend.datapath
-
-import chisel3._
-import chisel3.util._
-import org.chipsalliance.cde.config.Parameters
-import xiangshan._
-import xiangshan.backend.Bundles._
-import xiangshan.backend.exu.ExeUnitParams
-import xiangshan.backend.fu.vector.VldMgu
-
-class VldMergeUnit(val params: ExeUnitParams)(implicit p: Parameters) extends XSModule {
-  val io = IO(new VldMergeUnitIO(params))
-
-  io.writeback.ready := io.writebackAfterMerge.ready
-
-  val wbReg = Reg(Valid(new NewExuOutput(params)))
-  val mgu = Module(new VldMgu(VLEN))
-  val vdAfterMerge = Wire(UInt(VLEN.W))
-
-  val wbFire = !io.writeback.bits.toRob.bits.robIdx.needFlush(io.flush) && io.writeback.fire
-  wbReg.bits := Mux(io.writeback.fire, io.writeback.bits, wbReg.bits)
-  wbReg.valid := wbFire
-  mgu.io.in.vd := wbReg.bits.toVecRf.map(_.bits).getOrElse(0.U(params.destDataBitsMax.W))
-  // oldVd is contained in data and is already masked with new data
-  mgu.io.in.oldVd := wbReg.bits.toVecRf.map(_.bits).getOrElse(0.U(params.destDataBitsMax.W))
-  mgu.io.in.mask := Mux(wbReg.bits.toRob.bits.vls.get.vpu.vm, Fill(VLEN, 1.U(1.W)), wbReg.bits.toRob.bits.vls.get.vpu.vmask)
-  mgu.io.in.info.valid := wbReg.valid
-  mgu.io.in.info.ta := wbReg.bits.toRob.bits.vls.get.isMasked || wbReg.bits.toRob.bits.vls.get.vpu.vta
-  mgu.io.in.info.ma := wbReg.bits.toRob.bits.vls.get.vpu.vma
-  mgu.io.in.info.vl := wbReg.bits.toRob.bits.vls.get.vpu.vl
-  mgu.io.in.info.vstart := wbReg.bits.toRob.bits.vls.get.vpu.vstart
-  mgu.io.in.info.eew := wbReg.bits.toRob.bits.vls.get.vpu.veew
-  mgu.io.in.info.vsew := wbReg.bits.toRob.bits.vls.get.vpu.vsew
-  mgu.io.in.info.vdIdx := wbReg.bits.toRob.bits.vls.get.vdIdxInField
-  mgu.io.in.info.vlmul := wbReg.bits.toRob.bits.vls.get.vpu.vlmul
-  mgu.io.in.info.narrow := false.B  // never narrow
-  mgu.io.in.info.dstMask := false.B // vlm need not mask
-  mgu.io.in.isIndexedVls := wbReg.bits.toRob.bits.vls.get.isIndexed
-
-  //For the uop whose vl is modified by first-only-fault, the data written back can be used directly
-  vdAfterMerge := Mux(wbReg.bits.toVlRf.map(_.valid).getOrElse(false.B), wbReg.bits.toVecRf.map(_.bits).getOrElse(0.U(params.destDataBitsMax.W)), mgu.io.out.vd)
-
-  io.writebackAfterMerge.valid := wbReg.valid
-  io.writebackAfterMerge.bits := wbReg.bits
-  io.writebackAfterMerge.bits.toVecRf.foreach(_.valid := wbReg.bits.toVecRf.map(_.valid).getOrElse(false.B))
-  io.writebackAfterMerge.bits.toV0Rf.foreach(_.valid := wbReg.bits.toV0Rf.map(_.valid).getOrElse(false.B))
-  io.writebackAfterMerge.bits.toVecRf.foreach(_.bits := vdAfterMerge)
-  io.writebackAfterMerge.bits.toV0Rf.foreach(_.bits  := vdAfterMerge)
-}
-
-class VldMergeUnitIO(param: ExeUnitParams)(implicit p: Parameters) extends XSBundle {
-  val flush = Flipped(ValidIO(new Redirect))
-  val writeback = Flipped(DecoupledIO(new NewExuOutput(param)))
-  val writebackAfterMerge = DecoupledIO(new NewExuOutput(param))
-}
diff --git a/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala b/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala
index ac00f00d713..86321ecc7cf 100644
--- a/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala
+++ b/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala
@@ -124,23 +124,7 @@ class WbDataPath(params: BackendParams, schdParams: SchdBlockParams)(implicit p:
   // split
   val fromExuPre = collection.mutable.Seq() ++ (io.fromIntExu ++ io.fromFpExu ++ io.fromVfExu).flatten
   val wbReplaceVld = fromExuPre
-  if (schdParams.isVecSchd) {
-    val fromExuVld: Seq[DecoupledIO[NewExuOutput]] = fromExuPre.filter(_.bits.params.hasVLoadFu).toSeq
-    val vldMgu: Seq[VldMergeUnit] = fromExuVld.map(x => Module(new VldMergeUnit(x.bits.params)))
-    vldMgu.zip(fromExuVld).foreach { case (mgu, exu) =>
-      mgu.io.flush := io.flush
-      mgu.io.writeback <> exu
-      // Since xs will flush pipe, when vstart is not 0 and execute vector mem inst, the value of vstart in CSR is the
-      // first element of this vector instruction. When exception occurs, the vstart in writeback bundle is the new one,
-      // So this vstart should never be used as the beginning of vector mem operation.
-      mgu.io.writeback.bits.toRob.bits.vls.get.vpu.vstart := io.fromCSR.vstart
-    }
-    val vldIdx: Seq[Int] = vldMgu.map(x => fromExuPre.indexWhere(_.bits.params == x.params))
-    println("vldIdx: " + vldIdx)
-    vldIdx.zip(vldMgu).foreach { case (id, wb) =>
-      wbReplaceVld.update(id, wb.io.writebackAfterMerge)
-    }
-  }
+
   val fromExu = Wire(chiselTypeOf(MixedVecInit(wbReplaceVld.toSeq)))
 
   // io.fromExuPre ------------------------------------------------------------> fromExu
diff --git a/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala b/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
index 529b5cfe641..aa931e165d2 100644
--- a/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
+++ b/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
@@ -358,12 +358,6 @@ object Opcode {
       op(Size.width, 1) === sz(this).U
     }
 
-    def makeLsUop(isHlv: Bool, isHlvx: Bool, size: UInt): UInt = {
-      Cat(isHlv, isHlvx, bitPatToUInt(sign), size.pad(Size.width), 0.U(1.W))
-    }
-
-    def getVecLSMop(fuOpType: UInt): UInt = fuOpType(6, 5)
-
     val idxDC = bb"00" // Don't care
     val idx0 = bb"00"
     val idx1 = bb"01"
diff --git a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
index b2e75147c38..1d3e9b7a287 100644
--- a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
+++ b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
@@ -671,12 +671,9 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
   private val isStoreVec = VecInit(fromRename.map(x => x.valid && FuType.isStore(x.bits.fuType)))
   private val isAMOVec = fromRename.map(x => x.valid && FuType.isAMO(x.bits.fuType))
   private val isStoreAMOVec = fromRename.map(x => x.valid && (FuType.isStore(x.bits.fuType) || FuType.isAMO(x.bits.fuType)))
-  private val isVLoadVec = VecInit(fromRename.map(x => x.valid && FuType.isVLoad(x.bits.fuType)))
-  private val isVStoreVec = VecInit(fromRename.map(x => x.valid && FuType.isVStore(x.bits.fuType)))
 
   private val loadCntVec = VecInit(isLoadVec.indices.map(x => PopCount(isLoadVec.slice(0, x + 1))))
   private val storeAMOCntVec = VecInit(isStoreAMOVec.indices.map(x => PopCount(isStoreAMOVec.slice(0, x + 1))))
-  private val vloadCntVec = VecInit(isVLoadVec.indices.map(x => PopCount(isVLoadVec.slice(0, x + 1))))
 
   for (i <- 0 until RenameWidth) {
     // update lqIdx sqIdx
@@ -686,23 +683,18 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
 
   val loadBlockVec = VecInit(loadCntVec.map(_ > numLoadDeq.U))
   val storeAMOBlockVec = VecInit(storeAMOCntVec.map(_ > numStoreAMODeq.U))
-  val vloadBlockVec = VecInit(vloadCntVec.map(_ > numVLoadDeq.U))
-  val lsStructBlockVec = VecInit((loadBlockVec.zip(storeAMOBlockVec)).zip(vloadBlockVec).map(x => x._1._1 || x._1._2 || x._2))
+  val lsStructBlockVec = VecInit(loadBlockVec.zip(storeAMOBlockVec).map(x => x._1 || x._2))
   if (backendParams.debugEn) {
     dontTouch(loadBlockVec)
     dontTouch(storeAMOBlockVec)
     dontTouch(lsStructBlockVec)
-    dontTouch(vloadBlockVec)
     dontTouch(isLoadVec)
-    dontTouch(isVLoadVec)
     dontTouch(loadCntVec)
   }
 
   private val uop = fromRename.map(_.bits)
   private val fuType = uop.map(_.fuType)
 
-  private val isSegment = fuType.map(fuTypeItem => FuType.isVsegls(fuTypeItem)).zip(fromRename.map(_.valid)).map(x => x._1 && x._2)
-  private val isfofFixVlUop = uop.map { x => x.vpu.isVleff && x.lastUop }
   private val numLsElem = VecInit(uop.map(_.numLsElem))
 
   /*
@@ -716,9 +708,11 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     val lqDeqIdx = io.fromLsqEnqCtrl.lsqHeadPtr.lqIdx
     val sqDeqIdx = io.fromLsqEnqCtrl.lsqHeadPtr.sqIdx
     val allowDispatchPrevious = if (index == 0) true.B else allowDispatch(index - 1)
-    when((isStoreVec(index) || isVStoreVec(index)) && !isSegment(index) && !isfofFixVlUop(index)) {
+
+    // Todo: use Mux1H instead
+    when(isStoreVec(index)) {
       allowDispatch(index) := (sqIdxEnd > sqDeqIdx) && allowDispatchPrevious
-    }.elsewhen((isLoadVec(index) || isVLoadVec(index)) && !isSegment(index) && !isfofFixVlUop(index)) {
+    }.elsewhen(isLoadVec(index)) {
       allowDispatch(index) := (lqIdxEnd > lqDeqIdx) && allowDispatchPrevious
     }.elsewhen(isAMOVec(index)) {
       allowDispatch(index) := allowDispatchPrevious
@@ -731,14 +725,14 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
   for (i <- enqLsqIO.req.indices) {
     when(!io.fromRename(i).fire) {
       enqLsqIO.needAlloc(i) := 0.U
-    }.elsewhen(isStoreVec(i) || isVStoreVec(i)) {
+    }.elsewhen(isStoreVec(i)) {
       enqLsqIO.needAlloc(i) := 2.U // store | vstore
-    }.elsewhen(isLoadVec(i) || isVLoadVec(i)){
+    }.elsewhen(isLoadVec(i)){
       enqLsqIO.needAlloc(i) := 1.U // load | vload
     }.otherwise {
       enqLsqIO.needAlloc(i) := 0.U
     }
-    enqLsqIO.req(i).valid := io.fromRename(i).fire && !isAMOVec(i) && !isSegment(i) && !isfofFixVlUop(i)
+    enqLsqIO.req(i).valid := io.fromRename(i).fire && !isAMOVec(i)
     enqLsqIO.req(i).bits.uop.connectRenameOutUop(io.fromRename(i).bits)
 
     enqLsqIO.req(i).bits.reqEndPtr := io.fromRename(i).bits.lsqIdxEnd
@@ -749,12 +743,9 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
 
   val isFp = VecInit(fromRename.map(req => FuType.isFArith(req.bits.fuType)))
   val isVec    = VecInit(fromRename.map(req => FuType.isVArith (req.bits.fuType)))
-  val isMem    = VecInit(fromRename.map(req => FuType.isMem(req.bits.fuType) ||
-                                                  FuType.isVls (req.bits.fuType)))
+  val isMem    = VecInit(fromRename.map(req => FuType.isMem(req.bits.fuType)))
   val isLs     = VecInit(fromRename.map(req => FuType.isLoadStore(req.bits.fuType)))
-  val isVls    = VecInit(fromRename.map(req => FuType.isVls (req.bits.fuType)))
   val isStore  = VecInit(fromRename.map(req => FuType.isStore(req.bits.fuType)))
-  val isVStore = VecInit(fromRename.map(req => FuType.isVStore(req.bits.fuType)))
   val isAMO    = VecInit(fromRename.map(req => FuType.isAMO(req.bits.fuType)))
   val isBlockBackward  = VecInit(fromRename.map(x => x.valid && x.bits.blockBackward))
   val isWaitForward    = VecInit(fromRename.map(x => x.valid && x.bits.waitForward))
@@ -1074,8 +1065,8 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     FuType.isInt(issueQueueStallFutype)         -> BalanceDispatchPolicyStallInt.id.U   ,
     FuType.isFArith(issueQueueStallFutype)      -> BalanceDispatchPolicyStallFp.id.U    ,
     FuType.isVArith(issueQueueStallFutype)      -> BalanceDispatchPolicyStallVec.id.U   ,
-    FuType.isLoadVload(issueQueueStallFutype)   -> BalanceDispatchPolicyStallLoad.id.U  ,
-    FuType.isStoreVstore(issueQueueStallFutype) -> BalanceDispatchPolicyStallStore.id.U ,
+    FuType.isLoad(issueQueueStallFutype)   -> BalanceDispatchPolicyStallLoad.id.U  ,
+    FuType.isStore(issueQueueStallFutype) -> BalanceDispatchPolicyStallStore.id.U ,
   ))
   val issueQueueStallReason = MuxCase(BackendOtherCoreStall.id.U, Seq(
     robHeadStall                                -> robHeadStallReason          ,
@@ -1087,8 +1078,8 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     FuType.isInt(issueQueueStallFutype)         -> IntIQFullStallOther.id.U    ,
     FuType.isFArith(issueQueueStallFutype)      -> FpIQFullStall.id.U          ,
     FuType.isVArith(issueQueueStallFutype)      -> VecIQFullStall.id.U         ,
-    FuType.isLoadVload(issueQueueStallFutype)   -> LoadIQFullStall.id.U        ,
-    FuType.isStoreVstore(issueQueueStallFutype) -> StoreIQFullStall.id.U       ,
+    FuType.isLoad(issueQueueStallFutype)   -> LoadIQFullStall.id.U        ,
+    FuType.isStore(issueQueueStallFutype) -> StoreIQFullStall.id.U       ,
     issueQueueStall                             -> OtherIQFullStall.id.U       ,
   ))
 
@@ -1096,8 +1087,8 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
   val dispatchlsqStallFutype = PriorityMux(dispatchlsqBubbleVec , fuTypes)
   val dispatchlsqStallReason = MuxCase(NoStall.id.U, Seq(
     robHeadStall                                 -> robHeadStallReason    ,
-    FuType.isLoadVload(dispatchlsqStallFutype)   -> LqStall.id.U          ,
-    FuType.isStoreVstore(dispatchlsqStallFutype) -> SqStall.id.U          ,
+    FuType.isLoad(dispatchlsqStallFutype)   -> LqStall.id.U          ,
+    FuType.isStore(dispatchlsqStallFutype) -> SqStall.id.U          ,
   ))
 
   // block backward will not stall whole pipe in current cycle
@@ -1129,8 +1120,8 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
   val dispatchBandWidthPolicyBubble = PriorityMux(issueQueueStallVec, fromRenameFutypeOvecIQEnqBandwidth)
   val dispatchBandWidthPolicyBubbleFutype = PriorityMux(fromRenameFutypeOvecIQEnqBandwidth, fuTypes)
   val dispatchBandWidthPolicyBubbleReason = MuxCase(BackendOtherCoreStall.id.U, Seq(
-    FuType.isLoadVload(dispatchBandWidthPolicyBubbleFutype)   -> LoadDispatchPolicyStall.id.U  ,
-    FuType.isStoreVstore(dispatchBandWidthPolicyBubbleFutype) -> StoreDispatchPolicyStall.id.U ,
+    FuType.isLoad(dispatchBandWidthPolicyBubbleFutype)   -> LoadDispatchPolicyStall.id.U  ,
+    FuType.isStore(dispatchBandWidthPolicyBubbleFutype) -> StoreDispatchPolicyStall.id.U ,
     dispatchBandWidthPolicyBubble                             -> OtherDispatchPolicyStall.id.U ,
   ))
 
@@ -1154,8 +1145,8 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     FuType.isInt(issueQueueStallFutype)         -> IntIQFullStallOther.id.U    ,
     FuType.isFArith(issueQueueStallFutype)      -> FpIQFullStall.id.U          ,
     FuType.isVArith(issueQueueStallFutype)      -> VecIQFullStall.id.U         ,
-    FuType.isLoadVload(issueQueueStallFutype)   -> LoadIQFullStall.id.U        ,
-    FuType.isStoreVstore(issueQueueStallFutype) -> StoreIQFullStall.id.U       ,
+    FuType.isLoad(issueQueueStallFutype)   -> LoadIQFullStall.id.U        ,
+    FuType.isStore(issueQueueStallFutype) -> StoreIQFullStall.id.U       ,
   ))
 
   /** Dispatch lsq Bubble : lsq cannot enter caculate by dispatch: allowdispatch*/
@@ -1163,8 +1154,8 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
   val dispatchlsqBubbleFutype = PriorityMux(dispatchlsqBubbleVec , fuTypes)
   val dispatchlsqBubbleReason = MuxCase(NoStall.id.U, Seq(
     robHeadStall                                  -> robHeadStallReason    ,
-    FuType.isLoadVload(dispatchlsqBubbleFutype)   -> LqStall.id.U  ,
-    FuType.isStoreVstore(dispatchlsqBubbleFutype) -> SqStall.id.U ,
+    FuType.isLoad(dispatchlsqBubbleFutype)   -> LqStall.id.U  ,
+    FuType.isStore(dispatchlsqBubbleFutype) -> SqStall.id.U ,
   ))
 
   /** Special Instruction bubble: wait forward or block backward */
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
index 5b896a1c850..0ad5d0e7ce8 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
@@ -97,7 +97,7 @@ case class ExeUnitParams(
   val needExceptionGen: Boolean = exceptionOut.nonEmpty || flushPipe || replayInst || trigger
   val needPc: Boolean = fuConfigs.map(_.needPc).reduce(_ || _)
   def aluNeedPc: Boolean = issueBlockParam.aluDeqNeedPickJump
-  def needFtqPtr: Boolean = this.needPc || this.replayInst || this.hasStoreAddrFu || this.hasCSR || this.hasVLoadFu
+  def needFtqPtr: Boolean = this.needPc || this.replayInst || this.hasStoreAddrFu || this.hasCSR
   def needFtqPtrOffset: Boolean = needFtqPtr || this.aluNeedPc
   val needTarget: Boolean = fuConfigs.map(_.needTargetPc).reduce(_ || _)
   val needPdInfo: Boolean = fuConfigs.map(_.needPdInfo).reduce(_ || _)
@@ -319,14 +319,6 @@ case class ExeUnitParams(
 
   def hasLoadFu = fuConfigs.map(_.name == "ldu").reduce(_ || _)
 
-  def hasVLoadFu = fuConfigs.map(_.fuType == FuType.vldu).reduce(_ || _)
-
-  def hasVStoreFu = fuConfigs.map(_.fuType == FuType.vstu).reduce(_ || _)
-
-  def hasVecLsFu = fuConfigs.map(x => FuType.FuTypeOrR(x.fuType, Seq(FuType.vldu, FuType.vstu))).reduce(_ || _)
-
-  def hasVSegFu = fuConfigs.map(x => FuType.FuTypeOrR(x.fuType, Seq(FuType.vsegldu, FuType.vsegstu))).reduce(_ || _)
-
   def hasStoreAddrFu = fuConfigs.map(_.name == "sta").reduce(_ || _)
 
   def hasStdFu = fuConfigs.map(_.name == "std").reduce(_ || _)
@@ -337,7 +329,7 @@ case class ExeUnitParams(
 
   def hasStoreFu = hasStoreAddrFu || hasStdFu || hasVStdFu
 
-  def hasMemAddrFu = hasLoadFu || hasStoreAddrFu || hasVLoadFu || hasHyldaFu || hasHystaFu || hasVLoadFu || hasVStoreFu
+  def hasMemAddrFu = hasLoadFu || hasStoreAddrFu || hasHyldaFu || hasHystaFu
 
   def hasMemFu = hasMemAddrFu || hasStdFu || hasVStdFu
 
@@ -349,8 +341,6 @@ case class ExeUnitParams(
 
   def hasStoreAddrExu = hasStoreAddrFu || hasHystaFu
 
-  def hasVecFu = fuConfigs.map(x => FuConfig.VecArithFuConfigs.contains(x)).reduce(_ || _)
-
   def hasVStdFu = fuConfigs.map(_.name == "vstd").reduce(_ || _)
 
   def CanCompress = !hasBrhFu || (hasBrhFu && hasi2vFu)
diff --git a/src/main/scala/xiangshan/backend/fu/FuConfig.scala b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
index 7417e2db159..2ac2747348a 100644
--- a/src/main/scala/xiangshan/backend/fu/FuConfig.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
@@ -3,15 +3,14 @@ package xiangshan.backend.fu
 import chisel3._
 import org.chipsalliance.cde.config.Parameters
 import xiangshan.ExceptionNO._
-import xiangshan.backend.Bundles.{ExuInput, NewExuInput}
+import xiangshan.backend.Bundles.NewExuInput
 import xiangshan.backend.datapath.DataConfig._
 import xiangshan.backend.decode._
 import xiangshan.backend.fu.FuConfig.VectorV2Config
 import xiangshan.backend.fu.fpu.IntFPToVec
 import xiangshan.backend.fu.wrapper._
-import xiangshan.backend.fu.vector.{DummyVecPipedFuncUnit, DummyVecNonPipedFuncUnit}
 import xiangshan.backend.vector.Exu
-import xiangshan.mem.{Std, VStd}
+import xiangshan.mem.Std
 
 /**
   *
@@ -165,7 +164,18 @@ case class FuConfig (
 
   def needVecCtrl: Boolean = {
     import FuType._
-    Seq(vipu, vialu, vimac, vidiv, vppu, vfalu, vmove, vfma, vfdiv, vfcvt, vldu, vstu, vsha256ms, vsha256c).contains(fuType)
+    Seq(
+      vialu,
+      vimac,
+      vidiv,
+      vfalu,
+      vmove,
+      vfma,
+      vfdiv,
+      vfcvt,
+      vsha256ms,
+      vsha256c
+    ).contains(fuType)
   }
 
   def needUncertainWakeup: Boolean = {
@@ -187,16 +197,21 @@ case class FuConfig (
 
   def isFence: Boolean = fuType == FuType.fence
 
-  def isVecArith: Boolean = fuType == FuType.vialu || fuType == FuType.vimac ||
-                            fuType == FuType.vppu || fuType == FuType.vipu ||
-                            fuType == FuType.vfalu || fuType == FuType.vfma ||
-                            fuType == FuType.vfdiv || fuType == FuType.vfcvt ||
-                            fuType == FuType.vidiv || fuType == FuType.vmove ||
-                            fuType == FuType.vsha256ms || fuType == FuType.vsha256c
+  def isVecArith: Boolean = FuType.FuTypeOrR(
+    fuType,
+    FuType.vialu,
+    FuType.vimac,
+    FuType.vfalu,
+    FuType.vfma,
+    FuType.vfdiv,
+    FuType.vfcvt,
+    FuType.vidiv,
+    FuType.vmove,
+    FuType.vsha256ms,
+    FuType.vsha256c,
+  )
 
-  def isVecMem: Boolean = fuType == FuType.vldu || fuType == FuType.vstu ||
-                          fuType == FuType.vsegldu || fuType == FuType.vsegstu ||
-                          name == "vstd"
+  def isVecMem: Boolean = name == "vstd"
 
   def needOg2: Boolean = isVecArith || isVecMem
 
@@ -625,49 +640,6 @@ object FuConfig {
     immType = Set(Imm_OPIVIS(), Imm_OPIVIU()),
   )
 
-  val VppuCfg = FuConfig (
-    name = "vppu",
-    fuType = FuType.vppu,
-    fuGen = (p: Parameters, cfg: FuConfig) => Module(new VPPU(cfg)(p).suggestName("Vppu")),
-    srcData = Seq(
-      Seq(VecData(), VecData(), VecData()),  // vs1, vs2, vd_old
-    ),
-    piped = true,
-    writeVecRf = true,
-    writeV0Rf = true,
-    latency = CertainLatency(2),
-    vlWakeUp = true,
-    maskWakeUp = true,
-    destDataBits = 128,
-    exceptionOut = Seq(illegalInstr),
-    readV0 = true,
-    readVl = true,
-    readVType = true,
-    immType = Set(Imm_OPIVIS(), Imm_OPIVIU()),
-  )
-
-  val VipuCfg: FuConfig = FuConfig (
-    name = "vipu",
-    fuType = FuType.vipu,
-    fuGen = null,
-    srcData = Seq(
-      Seq(VecData(), VecData(), VecData()),  // vs1, vs2, vd_old
-    ),
-    piped = true,
-    writeIntRf = true,
-    writeVecRf = true,
-    writeV0Rf = true,
-    latency = CertainLatency(2),
-    vlWakeUp = true,
-    maskWakeUp = true,
-    destDataBits = 128,
-    exceptionOut = Seq(illegalInstr),
-    readV0 = true,
-    readVl = true,
-    readVType = true,
-    immType = Set(Imm_OPIVIS(), Imm_OPIVIU()),
-  )
-
   val VmoveCfg = FuConfig (
     name = "vmove",
     fuType = FuType.vmove,
@@ -893,107 +865,12 @@ object FuConfig {
     destDataBits = 128,
   )
 
-  val VlduCfg: FuConfig = FuConfig (
-    name = "vldu",
-    fuType = FuType.vldu,
-    fuGen = null,
-    srcData = Seq(
-      Seq(VecData(), VecData(), VecData()),  //vs1, vs2, vd_old
-    ),
-    piped = false, // Todo: check it
-    writeVecRf = true,
-    writeV0Rf = true,
-    latency = UncertainLatency(),
-    exceptionOut = Seq(loadAddrMisaligned, loadAccessFault, loadPageFault, loadGuestPageFault, breakPoint, hardwareError),
-    flushPipe = false,
-    replayInst = false,
-    trigger = true,
-    hasLoadError = true,
-    vlWakeUp = true,
-    maskWakeUp = true,
-    destDataBits = 128,
-    readV0 = true,
-    readVl = true,
-    readVType = true,
-  )
-
-  val VstuCfg: FuConfig = FuConfig (
-    name = "vstu",
-    fuType = FuType.vstu,
-    fuGen = null,
-    srcData = Seq(
-      Seq(VecData(), VecData(), VecData()),  //vs1, vs2, vd_old
-    ),
-    piped = false,
-    latency = UncertainLatency(),
-    exceptionOut = Seq(storeAddrMisaligned, storeAccessFault, storePageFault, storeGuestPageFault, breakPoint, hardwareError),
-    flushPipe = false,
-    replayInst = false,
-    trigger = true,
-    hasLoadError = true,
-    vlWakeUp = true,
-    maskWakeUp = true,
-    destDataBits = 128,
-    readV0 = true,
-    readVl = true,
-    readVType = true,
-  )
-
-  val VseglduCfg: FuConfig = FuConfig (
-    name = "vsegldu",
-    fuType = FuType.vsegldu,
-    fuGen = null,
-    srcData = Seq(
-      Seq(VecData(), VecData(), VecData()), //vs1, vs2, vd_old
-    ),
-    piped = false, // Todo: check it
-    writeVecRf = true,
-    writeV0Rf = true,
-    latency = UncertainLatency(),
-    exceptionOut = Seq(loadAddrMisaligned, loadAccessFault, loadPageFault, breakPoint, hardwareError),
-    flushPipe = false,
-    replayInst = false,
-    trigger = true,
-    hasLoadError = true,
-    vlWakeUp = true,
-    maskWakeUp = true,
-    destDataBits = 128,
-    readV0 = true,
-    readVl = true,
-    readVType = true,
-  )
-
-  val VsegstuCfg: FuConfig = FuConfig(
-    name = "vsegstu",
-    fuType = FuType.vsegstu,
-    fuGen = null,
-    srcData = Seq(
-      Seq(VecData(), VecData(), VecData()), //vs1, vs2, vd_old
-    ),
-    piped = false,
-    latency = UncertainLatency(),
-    exceptionOut = Seq(storeAddrMisaligned, storeAccessFault, storePageFault, breakPoint, hardwareError),
-    flushPipe = false,
-    replayInst = false,
-    trigger = true,
-    hasLoadError = true,
-    vlWakeUp = true,
-    maskWakeUp = true,
-    destDataBits = 128,
-    readV0 = true,
-    readVl = true,
-    readVType = true,
-  )
-
   def allConfigs = Seq(
     JmpCfg, BrhCfg, I2fCfg, I2vCfg, F2vCfg, CsrCfg, AluCfg, MulCfg, DivCfg, FenceCfg, BkuCfg, VSetCfg,
-    LduCfg, StaCfg, StdCfg, MouCfg, MoudCfg, /*VialuCfg,*/ /*VipuCfg,*/ VlduCfg, VstuCfg, VseglduCfg, VsegstuCfg,
+    LduCfg, StaCfg, StdCfg, MouCfg, MoudCfg,
     FaluCfg, FmacCfg, FcvtCfg, FdivCfg,
-    VfaluCfg, VmoveCfg, VfmaCfg, /*VfcvtCfg,*/ HyldaCfg, HystaCfg
-  )
-
-  def VecArithFuConfigs = Seq(
-    /*VialuCfg,*/ /*VimacCfg,*/ VppuCfg, /*VipuCfg,*/ VfaluCfg, VmoveCfg, VfmaCfg, /*VfcvtCfg,*/ VfdivCfg
+    VialuCfg, VimacCfg,
+    VfaluCfg, VmoveCfg, VfmaCfg, HyldaCfg, HystaCfg
   )
 
   def needUncertainWakeupFuConfigs = Seq(
diff --git a/src/main/scala/xiangshan/backend/fu/FuType.scala b/src/main/scala/xiangshan/backend/fu/FuType.scala
index 22eae1f308b..0ee827ca75f 100644
--- a/src/main/scala/xiangshan/backend/fu/FuType.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuType.scala
@@ -38,24 +38,20 @@ object FuType extends ChiselOHEnum {
   val mou = addType(name = "mou")
 
   // vec
-  val vipu = addType(name = "vipu")
+  val vset = addType(name = "vset")
   val vmpu = addType(name = "vmpu")
   val vialu = addType(name = "vialu")
-  val vppu = addType(name = "vppu")
   val vimac = addType(name = "vimac")
   val vidiv = addType(name = "vidiv")
+
   val vfalu = addType(name = "vfalu")
-  val vmove = addType(name = "vmove")
   val vfma = addType(name = "vfma")
   val vfdiv = addType(name = "vfdiv")
   val vfcvt = addType(name = "vfcvt")
-  val vset = addType(name = "vset")
 
-  // vec ls
-  val vldu = addType(name = "vldu")
-  val vstu = addType(name = "vstu")
-  val vsegldu = addType(name = "vsegldu")
-  val vsegstu = addType(name = "vsegstu")
+  val vmove = addType(name = "vmove")
+  val vredu = addType(name = "vredu")
+  val vperm = addType(name = "vperm")
 
   val vsha256ms = addType(name = "vsha256ms")
   val vsha256c = addType(name = "vsha256c")
@@ -113,17 +109,11 @@ object FuType extends ChiselOHEnum {
   }
   val fpArithAll = Seq(falu, fcvt, fmac, fDivSqrt, f2v, fcmp)
   val scalaMemAll = Seq(ldu, stu, mou)
-  val vecOPI = Seq(vipu, vialu, vppu, vimac, vidiv)
+  val vecOPI = Seq(vialu, vimac, vidiv)
   val vecOPF = Seq(vfalu, vfma, vfdiv, vfcvt)
   val vecVSET = Seq(vset)
   val vecArith = vecOPI ++ vecOPF
-  val vecMem = Seq(vldu, vstu, vsegldu, vsegstu)
-  val vecArithOrMem = vecArith ++ vecMem
-  val vecMove = Seq(vmove)
-  val vecAll = vecVSET ++ vecArithOrMem ++ vecMove
   val fpOP = fpArithAll ++ Seq(i2f, i2v)
-  val scalaNeedFrm = Seq(i2f, fmac, fDivSqrt)
-  val vectorNeedFrm = Seq(vfalu, vfma, vfdiv, vfcvt)
   val blockBackCompress = Seq(brh, jmp)
 
   def X = BitPat.N(num) // Todo: Don't Care
@@ -148,8 +138,6 @@ object FuType extends ChiselOHEnum {
 
   def isVset(fuType: UInt): Bool = FuTypeOrR(fuType, vecVSET)
 
-  def isVall(futype: UInt): Bool = FuTypeOrR(futype, vecAll)
-
   def isJump(fuType: UInt): Bool = FuTypeOrR(fuType, jmp)
 
   def isBJU(fuType: UInt): Bool = FuTypeOrR(fuType, Seq(brh, jmp))
@@ -176,46 +164,16 @@ object FuType extends ChiselOHEnum {
 
   def isVIAlu(fuType: UInt): Bool = FuTypeOrR(fuType, vialu)
 
-  def isVls(fuType: UInt): Bool = FuTypeOrR(fuType, vldu, vstu, vsegldu, vsegstu)
-
-  def isVnonsegls(fuType: UInt): Bool = FuTypeOrR(fuType, vldu, vstu)
-
-  def isVsegls(futype: UInt): Bool = FuTypeOrR(futype, vsegldu, vsegstu)
-
-  def isVLoad(fuType: UInt): Bool = FuTypeOrR(fuType, vldu, vsegldu)
-
-  def isVStore(fuType: UInt): Bool = FuTypeOrR(fuType, vstu, vsegstu)
-
-  def isVSegLoad(fuType: UInt): Bool = FuTypeOrR(fuType, vsegldu)
-
-  def isVSegStore(fuType: UInt): Bool = FuTypeOrR(fuType, vsegstu)
-
-  def isVNonsegLoad(fuType: UInt): Bool = FuTypeOrR(fuType, vldu)
-
-  def isVNonsegStore(fuType: UInt): Bool = FuTypeOrR(fuType, vstu)
-
   def isVecOPF(fuType: UInt): Bool = FuTypeOrR(fuType, vecOPF)
 
   def isVecOPFFma(fuType: UInt): Bool = FuTypeOrR(fuType, vfma)
 
-  def isVArithMem(fuType: UInt): Bool = FuTypeOrR(fuType, vecArithOrMem) // except vset
-
   def isDivSqrt(fuType: UInt): Bool = FuTypeOrR(fuType, div, fDivSqrt)
 
   def storeIsAMO(fuType: UInt): Bool = FuTypeOrR(fuType, mou)
 
-  def isVppu(fuType: UInt): Bool = FuTypeOrR(fuType, vppu)
-
-  def isScalaNeedFrm(fuType: UInt): Bool = FuTypeOrR(fuType, scalaNeedFrm)
-
-  def isVectorNeedFrm(fuType: UInt): Bool = FuTypeOrR(fuType, vectorNeedFrm)
-
   def isBlockBackCompress(fuType: UInt): Bool = FuTypeOrR(fuType, blockBackCompress)
 
-  def isStoreVstore(fuType: UInt): Bool = isStore(fuType) || isVStore(fuType)
-
-  def isLoadVload(fuType: UInt): Bool = isLoad(fuType) || isVLoad(fuType)
-
   val functionNameMap = Map(
     jmp -> "jmp",
     brh -> "brh",
@@ -233,11 +191,7 @@ object FuType extends ChiselOHEnum {
     ldu -> "load",
     stu -> "store",
     mou -> "mou",
-    vipu -> "vipu",
     vialu -> "vialu",
-    vldu -> "vldu",
-    vstu -> "vstu",
-    vppu -> "vppu",
     vimac -> "vimac",
     vidiv -> "vidiv",
     vfalu -> "vfalu",
diff --git a/src/main/scala/xiangshan/backend/fu/util/DebugCSR.scala b/src/main/scala/xiangshan/backend/fu/util/DebugCSR.scala
deleted file mode 100644
index bde199a97f9..00000000000
--- a/src/main/scala/xiangshan/backend/fu/util/DebugCSR.scala
+++ /dev/null
@@ -1,53 +0,0 @@
-package xiangshan.backend.fu.util
-
-import chisel3._
-import org.chipsalliance.cde.config.Parameters
-import CSRConst.ModeM
-
-trait DebugCSR {
-  implicit val p: Parameters
-  class DcsrStruct extends Bundle {
-    val debugver  = Output(UInt(4.W)) // [28:31]
-    val pad1      = Output(UInt(10.W))// [27:18]
-    val ebreakvs  = Output(Bool())    // [17] reserved for Hypervisor debug
-    val ebreakvu  = Output(Bool())    // [16] reserved for Hypervisor debug
-    val ebreakm   = Output(Bool())    // [15]
-    val pad0      = Output(Bool())    // [14] ebreakh has been removed
-    val ebreaks   = Output(Bool())    // [13]
-    val ebreaku   = Output(Bool())    // [12]
-    val stepie    = Output(Bool())    // [11]
-    val stopcount = Output(Bool())    // [10]
-    val stoptime  = Output(Bool())    // [9]
-    val cause     = Output(UInt(3.W)) // [8:6]
-    val v         = Output(Bool())    // [5]
-    val mprven    = Output(Bool())    // [4]
-    val nmip      = Output(Bool())    // [3]
-    val step      = Output(Bool())    // [2]
-    val prv       = Output(UInt(2.W)) // [1:0]
-    require(this.getWidth == 32)
-  }
-
-  object DcsrStruct extends DcsrStruct {
-    def DEBUGVER_NONE   = 0.U
-    def DEBUGVER_SPEC   = 4.U
-    def DEBUGVER_CUSTOM = 15.U
-    def CAUSE_EBREAK        = 1.U
-    def CAUSE_TRIGGER       = 2.U
-    def CAUSE_HALTREQ       = 3.U
-    def CAUSE_STEP          = 4.U
-    def CAUSE_RESETHALTREQ  = 5.U
-    private def debugver_offset   = 28
-    private def stopcount_offset  = 10
-    private def stoptime_offset   = 9
-    private def mprven_offset     = 5
-    private def prv_offset        = 0
-    def init: UInt = (
-      (DEBUGVER_SPEC.litValue << debugver_offset) | /* Debug implementation as it described in 0.13 draft */
-      (0L << stopcount_offset) |                    /* Stop count updating has not been supported */
-      (0L << stoptime_offset) |                     /* Stop time updating has not been supported */
-      (0L << mprven_offset) |                       /* Whether use mstatus.perven as mprven */
-      (ModeM.litValue << prv_offset)
-    ).U
-  }
-}
-
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VIPU.scala b/src/main/scala/xiangshan/backend/fu/vector/VIPU.scala
deleted file mode 100644
index 9bd387e0f20..00000000000
--- a/src/main/scala/xiangshan/backend/fu/vector/VIPU.scala
+++ /dev/null
@@ -1,148 +0,0 @@
-///****************************************************************************************
-// * Copyright (c) 2020-2021 Institute of Computing Technology, Chinese Academy of Sciences
-// * Copyright (c) 2020-2021 Peng Cheng Laboratory
-// *
-// * XiangShan is licensed under Mulan PSL v2.
-// * You can use this software according to the terms and conditions of the Mulan PSL v2.
-// * You may obtain a copy of Mulan PSL v2 at:
-// *          http://license.coscl.org.cn/MulanPSL2
-// *
-// * THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
-// * EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
-// * MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-// *
-// * See the Mulan PSL v2 for more details.
-// ****************************************************************************************
-// */
-//
-//
-//package xiangshan.backend.fu.vector
-//
-//import org.chipsalliance.cde.config.Parameters
-//import chisel3._
-//import chisel3.util._
-//import utils._
-//import utility._
-//import yunsuan.vector.alu.{VAluOpcode, VIAlu}
-//import yunsuan.{VectorElementFormat, VipuType}
-//import xiangshan.{SelImm, SrcType, UopSplitType, XSCoreParamsKey, XSModule,FuType}
-//
-//import scala.collection.Seq
-//
-//class VIAluDecodeResultBundle extends Bundle {
-//  val opcode = UInt(6.W)
-//  val srcType2 = UInt(4.W)
-//  val srcType1 = UInt(4.W)
-//  val vdType = UInt(4.W)
-//}
-//
-//class VIAluDecoder (implicit p: Parameters) extends XSModule {
-//  val io = IO(new Bundle{
-//    val in = Input(new Bundle{
-//      val fuOpType = UInt(8.W)
-//      val sew = UInt(2.W)
-//    })
-//    val out = Output(new VIAluDecodeResultBundle)
-//  })
-//
-//  // u 00 s 01 f 10 mask 1111
-//  val uSew = Cat(0.U(2.W), io.in.sew)
-//  val uSew2 = Cat(0.U(2.W), (io.in.sew+1.U))
-//  val uSewf2 = Cat(0.U(2.W), (io.in.sew-1.U))
-//  val uSewf4 = Cat(0.U(2.W), (io.in.sew-2.U))
-//  val uSewf8 = Cat(0.U(2.W), (io.in.sew-3.U))
-//  val sSew = Cat(1.U(2.W), io.in.sew)
-//  val sSew2 = Cat(1.U(2.W), (io.in.sew+1.U))
-//  val sSewf2 = Cat(1.U(2.W), (io.in.sew - 1.U))
-//  val sSewf4 = Cat(1.U(2.W), (io.in.sew - 2.U))
-//  val sSewf8 = Cat(1.U(2.W), (io.in.sew - 3.U))
-//  val mask = "b1111".U(4.W)
-//
-//  val out = LookupTree(io.in.fuOpType, List(
-//    // --------------------- opcode       srcType2 1 vdType
-//    VipuType.vredsum_vs -> Cat(VAluOpcode.vredsum, uSew, uSew, uSew).asUInt,
-//    VipuType.vredmaxu_vs -> Cat(VAluOpcode.vredmax, uSew, uSew, uSew).asUInt,
-//    VipuType.vredmax_vs -> Cat(VAluOpcode.vredmax, sSew, sSew, sSew).asUInt,
-//    VipuType.vredminu_vs -> Cat(VAluOpcode.vredmin, uSew, uSew, uSew).asUInt,
-//    VipuType.vredmin_vs -> Cat(VAluOpcode.vredmin, sSew, sSew, sSew).asUInt,
-//    VipuType.vredand_vs -> Cat(VAluOpcode.vredand, uSew, uSew, uSew).asUInt,
-//    VipuType.vredor_vs -> Cat(VAluOpcode.vredor, uSew, uSew, uSew).asUInt,
-//    VipuType.vredxor_vs -> Cat(VAluOpcode.vredxor, uSew, uSew, uSew).asUInt,
-//
-//    VipuType.vwredsumu_vs -> Cat(VAluOpcode.vredsum, uSew, uSew, uSew2).asUInt,
-//    VipuType.vwredsum_vs -> Cat(VAluOpcode.vredsum, sSew, sSew, sSew2).asUInt,
-//
-//    VipuType.vcpop_m -> Cat(VAluOpcode.vcpop, mask, mask, uSew).asUInt,
-//    VipuType.vfirst_m -> Cat(VAluOpcode.vfirst, mask, mask, uSew).asUInt,
-//    VipuType.vmsbf_m -> Cat(VAluOpcode.vmsbf, mask, mask, mask).asUInt,
-//    VipuType.vmsif_m -> Cat(VAluOpcode.vmsif, mask, mask, mask).asUInt,
-//    VipuType.vmsof_m -> Cat(VAluOpcode.vmsof, mask, mask, mask).asUInt,
-//
-//    VipuType.viota_m -> Cat(VAluOpcode.viota, uSew, uSew, uSew).asUInt,
-//    VipuType.vid_v -> Cat(VAluOpcode.vid, uSew, uSew, uSew).asUInt
-//
-//  )).asTypeOf(new VIAluDecodeResultBundle)
-//
-//  io.out <> out
-//}
-//
-//class VIAluWrapper(implicit p: Parameters)  extends VPUDataModule{
-//
-//  needReverse := false.B
-//  needClearMask := false.B
-//
-//  // connect VIAlu
-//  val decoder = Module(new VIAluDecoder)
-//  val vialu = Module(new VIAlu)
-//  decoder.io.in.fuOpType := in.uop.ctrl.fuOpType
-//  decoder.io.in.sew := in.uop.ctrl.vconfig.vtype.vsew(1,0)
-//
-//  vialu.io.in.bits.opcode := decoder.io.out.opcode.asTypeOf(vialu.io.in.bits.opcode.cloneType)
-//  vialu.io.in.bits.info.vm := in.uop.ctrl.vm
-//  vialu.io.in.bits.info.ma := in.uop.ctrl.vconfig.vtype.vma
-//  vialu.io.in.bits.info.ta := in.uop.ctrl.vconfig.vtype.vta
-//  vialu.io.in.bits.info.vlmul := in.uop.ctrl.vconfig.vtype.vlmul
-//  vialu.io.in.bits.info.vl := in.uop.ctrl.vconfig.vl
-//
-//  vialu.io.in.bits.info.vstart := vstart // TODO :
-//  vialu.io.in.bits.info.uopIdx := in.uop.ctrl.uopIdx
-//
-//  vialu.io.in.bits.info.vxrm := vxrm
-//  vialu.io.in.bits.srcType(0) := decoder.io.out.srcType2
-//  vialu.io.in.bits.srcType(1) := decoder.io.out.srcType1
-//  vialu.io.in.bits.vdType := decoder.io.out.vdType
-//  val lmul = MuxLookup(in.uop.ctrl.vconfig.vtype.vlmul , 1.U(4.W), Array(
-//    "b001".U -> 2.U,
-//    "b010".U -> 4.U,
-//    "b011".U -> 8.U
-//  ))
-//  val needClearVs1 = (VipuType.vcpop_m === in.uop.ctrl.fuOpType && in.uop.ctrl.uopIdx === 0.U) ||
-//                     (VipuType.viota_m === in.uop.ctrl.fuOpType && in.uop.ctrl.uopIdx(log2Up(MaxUopSize)-1,1) === 0.U) ||
-//                     (VipuType.vid_v   === in.uop.ctrl.fuOpType && in.uop.ctrl.uopIdx(log2Up(MaxUopSize)-1,1) === 0.U)     // dirty code TODO:  inset into IAlu
-//  val needShiftVs1 = (VipuType.vwredsumu_vs === in.uop.ctrl.fuOpType || VipuType.vwredsum_vs === in.uop.ctrl.fuOpType) &&
-//                     in.uop.ctrl.uopIdx < lmul
-//  vialu.io.in.bits.vs1 := Mux1H(Seq(
-//    needClearVs1 -> 0.U,
-//    needShiftVs1 -> SignExt(vs1(127,64), 128),
-//    ((!needClearVs1)&&(!needShiftVs1)) -> vs1
-//  ))
-//  vialu.io.in.bits.vs2 := vs2
-//  vialu.io.in.bits.old_vd := in.src(2)
-//  vialu.io.in.bits.mask := mask
-//
-//  vialu.io.in.valid := io.in.valid
-//
-//  // connect io
-//  io.out.bits.data := vialu.io.out.bits.vd
-//  vxsat := vialu.io.out.bits.vxsat
-//  io.out.valid := vialu.io.out.valid
-//}
-//
-//class VIPU(implicit p: Parameters) extends VPUSubModule(p(XSCoreParamsKey).VLEN) {
-//  XSError(io.in.valid && io.in.bits.uop.ctrl.fuOpType === VipuType.dummy, "VIPU OpType not supported")
-//  override val dataModule = Seq(Module(new VIAluWrapper))
-//  override val select = Seq(
-//    io.in.bits.uop.ctrl.fuType === FuType.vipu
-//  )
-//  connectDataModule
-//}
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VPUSubModule.scala b/src/main/scala/xiangshan/backend/fu/vector/VPUSubModule.scala
deleted file mode 100644
index 30e23fda655..00000000000
--- a/src/main/scala/xiangshan/backend/fu/vector/VPUSubModule.scala
+++ /dev/null
@@ -1,170 +0,0 @@
-///***************************************************************************************
-//* Copyright (c) 2020-2021 Institute of Computing Technology, Chinese Academy of Sciences
-//* Copyright (c) 2020-2021 Peng Cheng Laboratory
-//*
-//* XiangShan is licensed under Mulan PSL v2.
-//* You can use this software according to the terms and conditions of the Mulan PSL v2.
-//* You may obtain a copy of Mulan PSL v2 at:
-//*          http://license.coscl.org.cn/MulanPSL2
-//*
-//* THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
-//* EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
-//* MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-//*
-//* See the Mulan PSL v2 for more details.
-//***************************************************************************************/
-//
-//package xiangshan.backend.fu.vector
-//
-//import org.chipsalliance.cde.config.Parameters
-//import chisel3._
-//import chisel3.util.{Mux1H, _}
-//import xiangshan.backend.fu.FunctionUnit
-//import xiangshan.{SelImm, SrcType}
-//import utility._
-//
-//abstract class VPUDataModule(len: Int = 128)(implicit p: Parameters) extends FunctionUnit(len: Int)
-//{
-//  val rm = IO(Input(UInt(3.W)))
-//  val fflags = IO(Output(UInt(5.W)))
-//  val vstart = IO(Input(UInt(XLEN.W)))
-//  val vxrm = IO(Input(UInt(2.W)))
-//  val vxsat = IO(Output(UInt(1.W)))
-//  val needReverse = Wire(Bool())
-//  val needClearMask = Wire(Bool())
-//  val src1Sew = Wire(UInt(2.W))
-//  val src1NeedSew = Wire(Bool())
-//
-//  // rename signal
-//  val in = io.in.bits
-//  val ctrl = in.uop.ctrl
-//  val vtype = ctrl.vconfig.vtype
-//
-//  // for generate src1 and src2
-//  src1NeedSew := true.B
-//  src1Sew := vtype.vsew(1,0)
-//  private val immExt = VecInit(Seq.fill(VLEN/XLEN)(VecImmExtractor(ctrl.selImm, src1Sew, ctrl.imm))).asUInt
-//  private val imm = Mux(src1NeedSew, immExt, ctrl.imm(4,0))
-//  private val src1Ext = VecExtractor(src1Sew, in.src(0))
-//  private val src1 = Mux(SrcType.isFp(ctrl.srcType(0))&&src1NeedSew, src1Ext, in.src(0))
-//  private val _vs1 = Mux(SrcType.isImm(ctrl.srcType(0)), imm, src1)
-//  private val _vs2 = in.src(1)
-//
-//  // generate src1 and src2
-//  val vs1 = Mux(needReverse, _vs2, _vs1)
-//  val vs2 = Mux(needReverse, _vs1, _vs2)
-//  val mask = Mux(needClearMask, 0.U, in.src(3))
-//
-//  // connect io
-//  io.out.bits.uop := DontCare
-//  io.in.ready := DontCare
-//  fflags := DontCare
-//  vxsat := DontCare
-//
-//}
-//
-//
-//abstract class VPUSubModule(len: Int = 128)(implicit p: Parameters) extends FunctionUnit(len: Int)
-//{
-//  val rm = IO(Input(UInt(3.W)))
-//  val fflags = IO(Output(UInt(5.W)))
-//  val vstart = IO(Input(UInt(XLEN.W)))
-//  val vxrm = IO(Input(UInt(2.W)))
-//  val vxsat = IO(Output(UInt(1.W)))
-//
-//  val dataModule: Seq[VPUDataModule]
-//  val select : Seq[Bool]
-//
-//  def connectDataModule = {
-//  // def some signal
-//    val dataReg = Reg(io.out.bits.data.cloneType)
-//    val dataWire = Wire(dataReg.cloneType)
-//    val s_idle :: s_compute :: s_finish :: Nil = Enum(3)
-//    val state = RegInit(s_idle)
-//
-//    val outValid = dataModule.map(_.io.out.valid).reduce(_||_)
-//    val outFire = dataModule.map(_.io.out.fire()).reduce(_||_)
-//  // reg input signal
-//    val s0_uopReg = Reg(io.in.bits.uop.cloneType)
-//    val s0_selectReg = Reg(VecInit(select).asUInt.cloneType)
-//    val inHs = io.in.fire()
-//    when(inHs && state === s_idle){
-//        s0_uopReg := io.in.bits.uop
-//        s0_selectReg := VecInit(select).asUInt
-//      }
-//    dataReg := Mux(outValid, dataWire, dataReg)
-//
-//  // fsm
-//    switch (state) {
-//      is (s_idle) {
-//        state := Mux(inHs, s_compute, s_idle)
-//      }
-//      is (s_compute) {
-//        state := Mux(outValid, Mux(outFire, s_idle, s_finish),
-//                              s_compute)
-//      }
-//      is (s_finish) {
-//        state := Mux(io.out.fire(), s_idle, s_finish)
-//      }
-//    }
-//
-//  // connect
-//    dataWire := Mux1H(s0_selectReg, dataModule.map(_.io.out.bits.data))
-//    dataModule.zipWithIndex.foreach{ case(l, i) =>
-//      l.io.in.bits <> io.in.bits
-//      l.io.redirectIn := DontCare
-//      l.rm := rm
-//      l.vxrm := vxrm
-//      l.vstart := vstart
-//      l.io.in.valid := io.in.valid && state === s_idle && select(i)
-//      l.io.out.ready := io.out.ready
-//    }
-//    vxsat := Mux1H(s0_selectReg, dataModule.map(_.vxsat))
-//    fflags := Mux1H(s0_selectReg, dataModule.map(_.fflags))
-//
-//    io.out.bits.data :=  Mux(state === s_compute && outFire, dataWire, dataReg)
-//    io.out.bits.uop := s0_uopReg
-//    io.out.valid := state === s_compute && outValid || state === s_finish
-//    io.in.ready := state === s_idle
-//  }
-//}
-//
-//
-//object VecImmExtractor {
-//  def Imm_OPIVIS(imm: UInt): UInt = {
-//    SignExt(imm(4,0), 8)
-//  }
-//  def Imm_OPIVIU(imm: UInt): UInt = {
-//    ZeroExt(imm(4,0), 8)
-//  }
-//
-//  def imm_sew(sew: UInt, imm: UInt): UInt = {
-//    val _imm = SignExt(imm(7,0), 64)
-//    LookupTree(sew(1,0), List(
-//      "b00".U -> VecInit(Seq.fill(8)(_imm(7,0))).asUInt,
-//      "b01".U -> VecInit(Seq.fill(4)(_imm(15,0))).asUInt,
-//      "b10".U -> VecInit(Seq.fill(2)(_imm(31,0))).asUInt,
-//      "b11".U -> _imm(63,0),
-//    ))
-//  }
-//
-//  def apply(immType: UInt, sew: UInt, imm: UInt): UInt = {
-//    val _imm = Mux(immType === SelImm.IMM_OPIVIS, Imm_OPIVIS(imm), Imm_OPIVIU(imm))
-//    imm_sew(sew, _imm(7,0))
-//  }
-//}
-//
-//object VecExtractor{
-//  def xf2v_sew(sew: UInt, xf:UInt): UInt = {
-//    LookupTree(sew(1, 0), List(
-//      "b00".U -> VecInit(Seq.fill(16)(xf(7, 0))).asUInt,
-//      "b01".U -> VecInit(Seq.fill(8)(xf(15, 0))).asUInt,
-//      "b10".U -> VecInit(Seq.fill(4)(xf(31, 0))).asUInt,
-//      "b11".U -> VecInit(Seq.fill(2)(xf(63, 0))).asUInt,
-//    ))
-//  }
-//
-//  def apply(sew: UInt, xf: UInt): UInt = {
-//    xf2v_sew(sew, xf)
-//  }
-//}
\ No newline at end of file
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VPerm.scala b/src/main/scala/xiangshan/backend/fu/vector/VPerm.scala
deleted file mode 100644
index f7a8ef98caf..00000000000
--- a/src/main/scala/xiangshan/backend/fu/vector/VPerm.scala
+++ /dev/null
@@ -1,122 +0,0 @@
-///****************************************************************************************
-// * Copyright (c) 2020-2021 Institute of Computing Technology, Chinese Academy of Sciences
-// * Copyright (c) 2020-2021 Peng Cheng Laboratory
-// *
-// * XiangShan is licensed under Mulan PSL v2.
-// * You can use this software according to the terms and conditions of the Mulan PSL v2.
-// * You may obtain a copy of Mulan PSL v2 at:
-// *          http://license.coscl.org.cn/MulanPSL2
-// *
-// * THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
-// * EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
-// * MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-// *
-// * See the Mulan PSL v2 for more details.
-// ****************************************************************************************
-// */
-//
-//
-//package xiangshan.backend.fu.vector
-//
-//import org.chipsalliance.cde.config.Parameters
-//import chisel3._
-//import chisel3.util.log2Up
-//import utils._
-//import yunsuan.VpermType
-//import xiangshan.{FuType, SrcType, XSCoreParamsKey}
-//import yunsuan.vector.perm.Permutation
-//import yunsuan.vector.{FToSModule, Vfslide1upModule}
-//import chisel3.dontTouch
-//
-//class VPPUWrapper(implicit p: Parameters)  extends VPUDataModule {
-//
-//  needReverse := false.B
-//  needClearMask := false.B
-//
-//  // connect f2s
-//  val f2s = Module(new FToSModule())
-//  val vfslide1up= Module(new Vfslide1upModule())
-//
-//  f2s.io.in.valid := io.in.valid
-//  f2s.io.in.src0 := vs1
-//  f2s.io.in.src1 := io.in.bits.src(2)
-//  f2s.io.in.vstart := 0.U(32.W) // TODO: when vstart >0 , how to solve the problem
-//  f2s.io.in.vl := in.uop.ctrl.vconfig.vl
-//  f2s.io.in.vsew := in.uop.ctrl.vconfig.vtype.vsew
-//  f2s.io.in.vta := in.uop.ctrl.vconfig.vtype.vta
-//  f2s.io.in.vma := in.uop.ctrl.vconfig.vtype.vma
-//  f2s.io.in.vlmul := in.uop.ctrl.vconfig.vtype.vlmul
-//  f2s.io.in.v0 := mask
-//
-//  vfslide1up.io.in.valid := io.in.valid
-//  vfslide1up.io.in.src0 := vs1
-//  vfslide1up.io.in.src1 := vs2
-//  vfslide1up.io.in.vstart := 0.U(32.W) // TODO: when vstart >0 , how to solve the problem
-//  vfslide1up.io.in.vl := in.uop.ctrl.vconfig.vl
-//  vfslide1up.io.in.vsew := in.uop.ctrl.vconfig.vtype.vsew
-//  vfslide1up.io.in.vta := in.uop.ctrl.vconfig.vtype.vta
-//  vfslide1up.io.in.vma := in.uop.ctrl.vconfig.vtype.vma
-//  vfslide1up.io.in.vlmul := in.uop.ctrl.vconfig.vtype.vlmul
-//  vfslide1up.io.in.v0 := mask
-//
-//  io.out.bits.data := RegNext(Mux(in.uop.ctrl.fuOpType === VpermType.vfmv_s_f, f2s.io.out.vd,
-//                      Mux(in.uop.ctrl.fuOpType === VpermType.vfslide1up, vfslide1up.io.out.vd, 0.U)))
-//  vxsat := 0.U
-//  io.out.valid := RegNext(io.in.valid)
-//}
-//
-//class VPermWrapper(implicit p: Parameters)  extends VPUDataModule {
-//
-//  needReverse := false.B
-//  needClearMask := (VpermType.vcompress === in.uop.ctrl.fuOpType) && (in.uop.ctrl.uopIdx(log2Up(MaxUopSize)-1,1) === 0.U)
-//
-//  // connect VPerm
-//  val VPerm = Module(new Permutation)
-//  VPerm.io.in.bits.opcode := VpermType.getOpcode(in.uop.ctrl.fuOpType).asTypeOf(VPerm.io.in.bits.opcode.cloneType)
-//  VPerm.io.in.bits.info.vm := in.uop.ctrl.vm
-//  VPerm.io.in.bits.info.ma := in.uop.ctrl.vconfig.vtype.vma
-//  VPerm.io.in.bits.info.ta := in.uop.ctrl.vconfig.vtype.vta
-//  VPerm.io.in.bits.info.vlmul := in.uop.ctrl.vconfig.vtype.vlmul
-//  VPerm.io.in.bits.info.vl := in.uop.ctrl.vconfig.vl
-//
-//  VPerm.io.in.bits.info.vstart := vstart
-//  VPerm.io.in.bits.info.uopIdx := in.uop.ctrl.uopIdx
-//
-//  VPerm.io.in.bits.info.vxrm := vxrm
-//  val srcVdType = Wire(new Bundle{
-//    val srcType2 = UInt(4.W)
-//    val srcType1 = UInt(4.W)
-//    val vdType = UInt(4.W)
-//  })
-//  srcVdType := VpermType.getSrcVdType(in.uop.ctrl.fuOpType, in.uop.ctrl.vconfig.vtype.vsew(1,0)).asTypeOf(srcVdType.cloneType)
-//  VPerm.io.in.bits.srcType(0) := srcVdType.srcType2
-//  src1Sew := srcVdType.srcType1(1,0)
-//  src1NeedSew := !VpermType.notNeedSew(in.uop.ctrl.fuOpType)
-//  VPerm.io.in.bits.srcType(1) := srcVdType.srcType1
-//  VPerm.io.in.bits.vdType := srcVdType.vdType
-//  // dirty code for VSLIDEUP_VX/VSLIDEDOWN_VX
-//  VPerm.io.in.bits.vs1 := vs1
-//  VPerm.io.in.bits.vs2 := vs2
-//  VPerm.io.in.bits.old_vd := in.src(2)
-//  VPerm.io.in.bits.mask := mask
-//  VPerm.io.in.valid := io.in.valid
-//
-//  // connect io
-//  io.out.bits.data := VPerm.io.out.vd
-//  vxsat := VPerm.io.out.vxsat
-//  io.out.valid := RegNext(io.in.valid)
-//}
-//
-//class VPerm(implicit p: Parameters) extends VPUSubModule(p(XSCoreParamsKey).VLEN) {
-//  XSError(io.in.valid && io.in.bits.uop.ctrl.fuOpType === VpermType.dummy, "VpermType OpType not supported")
-//  override val dataModule = Seq(
-//    Module(new VPPUWrapper),
-//    Module(new VPermWrapper)
-//  )
-//  val select0 = io.in.bits.uop.ctrl.fuOpType === VpermType.vfmv_s_f
-//  override val select = Seq(
-//    io.in.bits.uop.ctrl.fuType === FuType.vppu && select0,
-//    io.in.bits.uop.ctrl.fuType === FuType.vppu && !select0
-//  )
-//  connectDataModule
-//}
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VecSrcTypeModule.scala b/src/main/scala/xiangshan/backend/fu/vector/VecSrcTypeModule.scala
deleted file mode 100644
index 1aacebbccfd..00000000000
--- a/src/main/scala/xiangshan/backend/fu/vector/VecSrcTypeModule.scala
+++ /dev/null
@@ -1,32 +0,0 @@
-package xiangshan.backend.fu.vector
-
-import chisel3._
-import xiangshan.backend.fu.vector.Bundles.VSew
-import yunsuan.OpType
-import yunsuan.encoding.{VdType, Vs1IntType, Vs2IntType}
-
-class VecSrcTypeModuleIO extends Bundle {
-  val in = Input(new Bundle {
-    val fuOpType  : UInt = OpType()
-    val vsew      : UInt = VSew()
-    val isReverse : Bool = Bool() // vrsub, vrdiv
-    val isExt     : Bool = Bool()
-    val isDstMask : Bool = Bool() // vvm, vvvm, mmm
-    val isMove    : Bool = Bool() // vmv.s.x, vmv.v.v, vmv.v.x, vmv.v.i
-  })
-  val out = Output(new Bundle {
-    val vs1Type : UInt = Vs1IntType()
-    val vs2Type : UInt = Vs2IntType()
-    val vdType  : UInt = VdType()
-    val illegal : Bool = Bool()
-  })
-}
-
-abstract class VecSrcTypeModule extends Module {
-  val io = IO(new VecSrcTypeModuleIO)
-
-  protected val fuOpType = io.in.fuOpType
-  protected val vsew = io.in.vsew
-  protected val isExt = io.in.isExt
-  protected val isDstMask = io.in.isDstMask
-}
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VIAluFix.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala
similarity index 100%
rename from src/main/scala/xiangshan/backend/fu/wrapper/VIAluFix.scala
rename to src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VIPU.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VIPU.scala
deleted file mode 100644
index 730ce378497..00000000000
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VIPU.scala
+++ /dev/null
@@ -1,28 +0,0 @@
-/****************************************************************************************
- * Copyright (c) 2024 Beijing Institute of Open Source Chip (BOSC)
- * Copyright (c) 2020-2024 Institute of Computing Technology, Chinese Academy of Sciences
- * Copyright (c) 2020-2021 Peng Cheng Laboratory
- *
- * XiangShan is licensed under Mulan PSL v2.
- * You can use this software according to the terms and conditions of the Mulan PSL v2.
- * You may obtain a copy of Mulan PSL v2 at:
- *       http://license.coscl.org.cn/MulanPSL2
- *
- * THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
- * EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
- * MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
- *
- * See the Mulan PSL v2 for more details.
- ****************************************************************************************
- */
-
-package xiangshan.backend.fu.wrapper
-
-import org.chipsalliance.cde.config.Parameters
-import chisel3._
-import xiangshan.backend.fu.FuConfig
-
-class VIPU(cfg: FuConfig)(implicit p: Parameters) extends chisel3.RawModule {
-  // Stub: VIPU requires VecFixLatFunc/VecFuConfig infrastructure not yet ported
-  val io = IO(new Bundle {})
-}
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VPPU.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VPPU.scala
deleted file mode 100644
index 029271a8926..00000000000
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VPPU.scala
+++ /dev/null
@@ -1,85 +0,0 @@
-package xiangshan.backend.fu.wrapper
-
-import org.chipsalliance.cde.config.Parameters
-import chisel3._
-import chisel3.util._
-import utility.XSError
-import xiangshan.backend.fu.FuConfig
-import xiangshan.backend.fu.vector.Bundles.VSew
-import xiangshan.backend.fu.vector.utils.VecDataSplitModule
-import xiangshan.backend.fu.vector.{Mgu, Utils, VecPipedFuncUnit, VecSrcTypeModule}
-import xiangshan.SrcType
-import yunsuan.encoding.{VdType, Vs1IntType, Vs2IntType}
-import yunsuan.{OpType, VpermType}
-import yunsuan.vector.perm.Permutation
-
-class VPermSrcTypeModule extends VecSrcTypeModule {
-  private val srcVdType = Wire(new Bundle{
-    val srcType2 = UInt(4.W)
-    val srcType1 = UInt(4.W)
-    val vdType = UInt(4.W)
-  })
-  srcVdType := VpermType.getSrcVdType(fuOpType, vsew).asTypeOf(srcVdType.cloneType)
-
-  io.out.illegal := false.B
-  io.out.vs2Type := srcVdType.srcType2
-  io.out.vs1Type := srcVdType.srcType1
-  io.out.vdType  := srcVdType.vdType
-}
-
-class VPPU(cfg: FuConfig)(implicit p: Parameters) extends VecPipedFuncUnit(cfg) {
-  XSError(io.in.valid && io.in.bits.ctrl.fuOpType === VpermType.dummy, "VpermType OpType not supported")
-
-  // params alias
-  private val dataWidth = cfg.destDataBits
-  private val dataWidthOfDataModule = 64
-  private val numVecModule = dataWidth / dataWidthOfDataModule
-  // Todo: check if vuopIdx comparison is right
-  private val vppuNeedClearMask = (VpermType.vcompress === io.in.bits.ctrl.fuOpType) && (vuopIdx === 0.U)
-  private val mask = Mux(vppuNeedClearMask, 0.U, srcMask)
-  private val isVmvnr = VpermType.isVmvnr(io.in.bits.ctrl.fuOpType)
-  private val emul = VpermType.getEmulVmvnr(io.in.bits.ctrl.fuOpType)
-  // io alias
-  private val opcode = VpermType.getOpcode(fuOpType)
-  
-  // modules
-  private val typeMod = Module(new VPermSrcTypeModule)
-  private val vperms = Module(new Permutation)
-
-  /**
-    * [[typeMod]]'s in connection
-    */
-  typeMod.io.in.fuOpType := fuOpType
-  typeMod.io.in.vsew := vsew
-  typeMod.io.in.isReverse := isReverse
-  typeMod.io.in.isExt := isExt
-  typeMod.io.in.isDstMask := vecCtrl.isDstMask
-  typeMod.io.in.isMove := isMove
-
-  /**
-    * [[vperms]]'s in connection
-    */
-  vperms.io match {
-    case subIO =>
-      subIO.in.valid            := io.in.valid
-      subIO.in.bits.opcode.op   := opcode
-      subIO.in.bits.info.vm     := vm
-      subIO.in.bits.info.ma     := vma
-      subIO.in.bits.info.ta     := vta
-      subIO.in.bits.info.vlmul  := Mux(isVmvnr, emul, vlmul)
-      subIO.in.bits.info.vl     := vl
-      subIO.in.bits.info.vstart := vstart
-      subIO.in.bits.info.uopIdx := vuopIdx
-      subIO.in.bits.info.vxrm   := vxrm
-      subIO.in.bits.srcType(0)  := typeMod.io.out.vs2Type
-      subIO.in.bits.srcType(1)  := typeMod.io.out.vs1Type
-      subIO.in.bits.vdType      := typeMod.io.out.vdType
-      subIO.in.bits.vs1         := vs1
-      subIO.in.bits.vs2         := vs2
-      subIO.in.bits.old_vd      := oldVd
-      subIO.in.bits.mask        := mask
-  }
-
-  io.out.bits.res.data := vperms.io.out.vd
-  io.out.bits.res.vxsat.foreach(_ := vperms.io.out.vxsat)
-}
diff --git a/src/main/scala/xiangshan/backend/issue/EnqEntry.scala b/src/main/scala/xiangshan/backend/issue/EnqEntry.scala
index a1961a56e94..35d32dcce5e 100644
--- a/src/main/scala/xiangshan/backend/issue/EnqEntry.scala
+++ b/src/main/scala/xiangshan/backend/issue/EnqEntry.scala
@@ -152,22 +152,12 @@ class EnqEntry(isComp: Boolean)(implicit p: Parameters, params: IssueBlockParams
   CommonOutConnect(io.commonOut, common, hasWakeupIQ, validReg, entryUpdate, entryReg, currentStatus, io.commonIn, true, isComp)
 }
 
-class EnqEntryVecMem(isComp: Boolean)(implicit p: Parameters, params: IssueBlockParams) extends EnqEntry(isComp)
-  with HasCircularQueuePtrHelper {
-
-  require(params.isVecMemIQ, "EnqEntryVecMem can only be instance of VecMem IQ")
-
-  EntryVecMemConnect(io.commonIn, entryReg, entryUpdate)
-}
-
 object EnqEntry {
   def apply(isComp: Boolean)(implicit p: Parameters, iqParams: IssueBlockParams): EnqEntry = {
     iqParams.schdType match {
       case IntScheduler() => new EnqEntry(isComp)
       case FpScheduler()  => new EnqEntry(isComp)
-      case VecScheduler() =>
-        if (iqParams.isVecMemIQ) new EnqEntryVecMem(isComp)
-        else new EnqEntry(isComp)
+      case VecScheduler() => new EnqEntry(isComp)
       case _ => null
     }
   }
diff --git a/src/main/scala/xiangshan/backend/issue/Entries.scala b/src/main/scala/xiangshan/backend/issue/Entries.scala
index a7eecbe6484..abdcc0d1bc3 100644
--- a/src/main/scala/xiangshan/backend/issue/Entries.scala
+++ b/src/main/scala/xiangshan/backend/issue/Entries.scala
@@ -64,7 +64,6 @@ class Entries(implicit p: Parameters, params: IssueBlockParams) extends XSModule
   val fuTypeVec           = Wire(Vec(params.numEntries, FuType()))
   val isFirstIssueVec     = Wire(Vec(params.numEntries, Bool()))
   val issueTimerVec       = Wire(Vec(params.numEntries, UInt(params.issueTimerWidth.W)))
-  val sqIdxVec            = OptionWrapper(params.needFeedBackSqIdx, Wire(Vec(params.numEntries, new SqPtr())))
   val lqIdxVec            = OptionWrapper(params.needFeedBackLqIdx, Wire(Vec(params.numEntries, new LqPtr())))
   val validVecRegNext     = Wire(Vec(params.numEntries, Bool()))
   val issuedVecRegNext    = Wire(Vec(params.numEntries, Bool()))
@@ -418,7 +417,6 @@ class Entries(implicit p: Parameters, params: IssueBlockParams) extends XSModule
   io.simpEntryEnqSelVec.foreach(_   := finalSimpTransSelVec.get.zip(enqEntryTransVec).map(x => x._1 & Fill(SimpEntryNum, x._2.valid)))
   io.compEntryEnqSelVec.foreach(_   := finalCompTransSelVec.get.zip(compEnqVec.get).map(x => x._1 & Fill(CompEntryNum, x._2.valid)))
   io.othersEntryEnqSelVec.foreach(_ := finalOthersTransSelVec.get.zip(enqEntryTransVec).map(x => x._1 & Fill(OthersEntryNum, x._2.valid)))
-  io.robIdx.foreach(_               := robIdxVec)
   io.validRegNext                   := validVecRegNext.asUInt
   io.issuedRegNext                  := issuedVecRegNext.asUInt
   io.debugRobIdxVec.foreach(_       := robIdxVec)
@@ -439,7 +437,6 @@ class Entries(implicit p: Parameters, params: IssueBlockParams) extends XSModule
     in.deqSel                   := deqSelVec(entryIdx)
     in.deqPortIdxWrite          := deqPortIdxWriteVec(entryIdx)
     in.issueResp                := issueRespVec(entryIdx)
-    in.vecMemIn.foreach(_       := io.vecMemIn.get)
     validVec(entryIdx)          := out.valid
     issuedVec(entryIdx)         := out.issued
     canIssueVec(entryIdx)       := out.canIssue
@@ -455,7 +452,6 @@ class Entries(implicit p: Parameters, params: IssueBlockParams) extends XSModule
     cancelBypassVec(entryIdx)   := out.cancelBypass
     exuSourceVec.foreach(_(entryIdx) := out.exuSources.get)
     lqIdxVec.foreach(_(entryIdx) := out.entry.bits.payload.og1Payload.lqIdx.get)
-    sqIdxVec.foreach(_(entryIdx) := out.entry.bits.payload.og1Payload.sqIdx.get)
     entryInValidVec(entryIdx)       := out.entryInValid
     entryOutDeqValidVec(entryIdx)   := out.entryOutDeqValid
     entryOutTransValidVec(entryIdx) := out.entryOutTransValid
@@ -594,13 +590,6 @@ class EntriesIO(implicit p: Parameters, params: IssueBlockParams) extends XSBund
   val cancelDeqVec        = Vec(params.numDeq, Output(Bool()))
   val aluDeqSelectJump    = Option.when(params.aluDeqNeedPickJump)(Output(Bool()))
 
-  // vec mem only
-  val vecMemIn = OptionWrapper(params.isVecMemIQ, new Bundle {
-    val sqDeqPtr          = Input(new SqPtr)
-    val lqDeqPtr          = Input(new LqPtr)
-  })
-  val robIdx = OptionWrapper(params.isVecMemIQ, Output(Vec(params.numEntries, new RobPtr)))
-
   // trans
   val simpEntryDeqSelVec = OptionWrapper(params.hasCompAndSimp, Vec(params.numEnq, Input(UInt(params.numSimp.W))))
   val simpEntryEnqSelVec = OptionWrapper(params.hasCompAndSimp, Vec(params.numEnq, Output(UInt(params.numSimp.W))))
diff --git a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
index 240027f0743..b4242dfbcfe 100644
--- a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
+++ b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
@@ -84,7 +84,6 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     // TODO: change fuType
     val fuType                = FuType()
     val isFmac                = Bool()
-    val sqIdx                 = Option.when(params.needFeedBackSqIdx)(new SqPtr())
     val lqIdx                 = Option.when(params.needFeedBackLqIdx)(new LqPtr())
   }
 
@@ -154,11 +153,6 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val issueResp             = Flipped(new IssueQueueRespBundle)
     //trans sel
     val transSel              = Input(Bool())
-    // vector mem only
-    val vecMemIn = Option.when(params.isVecMemIQ)(new Bundle {
-      val sqDeqPtr            = Input(new SqPtr)
-      val lqDeqPtr            = Input(new LqPtr)
-    })
   }
 
   class CommonOutBundle(implicit p: Parameters, params: IssueBlockParams) extends XSBundle {
@@ -169,7 +163,6 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val srcReady              = Output(Bool())
     val fuType                = Output(FuType())
     val robIdx                = Output(new RobPtr)
-    val uopIdx                = Option.when(params.isVecMemIQ)(Output(UopIdx()))
     // for enq.ready
     val validRegNext          = Output(Bool())
     val issuedRegNext         = Output(Bool())
@@ -216,10 +209,7 @@ object EntryBundles extends HasCircularQueuePtrHelper {
   def CommonWireConnect(common: CommonWireBundle, hasIQWakeup: Option[CommonIQWakeupBundle], validReg: Bool, og1Payload: EntryOg1Payload, status: Status, commonIn: CommonInBundle, isEnq: Boolean)(implicit p: Parameters, params: IssueBlockParams) = {
     val hasIQWakeupGet        = hasIQWakeup.getOrElse(0.U.asTypeOf(new CommonIQWakeupBundle))
     common.flushed            := status.robIdx.needFlush(commonIn.flush)
-    val finalSuccess           = (if (params.needFeedBackSqIdx)
-                                    status.issueTimer === (params.issueTimerMaxValue - 1).U && commonIn.issueResp.finalSuccess ||
-                                    status.issueTimer === params.issueTimerMaxValue.U && og1Payload.sqIdx.get === commonIn.issueResp.sqIdx.get && commonIn.issueResp.finalSuccess
-                                  else if (params.isLdAddrIQ)
+    val finalSuccess           = (if (params.isLdAddrIQ)
                                     status.issueTimer === params.issueTimerMaxValue.U && og1Payload.lqIdx.get === commonIn.issueResp.lqIdx.get && commonIn.issueResp.finalSuccess
                                   else
                                     commonIn.issueResp.finalSuccess)
@@ -349,17 +339,11 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val hasIQWakeupGet                                 = hasIQWakeup.getOrElse(0.U.asTypeOf(new CommonIQWakeupBundle))
     val cancelBypassVec                                = Wire(Vec(params.numRegSrc, Bool()))
     val srcCancelByLoad                                = common.srcLoadCancelVec.asUInt.orR
-    val sqIdxHit                                       = (if (params.needFeedBackSqIdx)
-                                                            status.issueTimer =/= params.issueTimerMaxValue.U ||
-                                                            status.issueTimer === params.issueTimerMaxValue.U && entryReg.payload.og1Payload.sqIdx.get === commonIn.issueResp.sqIdx.get
-                                                          else true.B)
-    val respIssueFail                                  = commonIn.issueResp.failed && sqIdxHit
+    val respIssueFail                                  = commonIn.issueResp.failed
     val ldIssueCancel                                  = status.issued && srcCancelByLoad
     val og0IssueCancel                                 = status.issued && respIssueFail && status.issueTimer === 0.U
     val og1IssueCancel                                 = status.issued && respIssueFail && status.issueTimer === 1.U
-    val stIssueCancel                                  = if (params.needFeedBackSqIdx)
-      status.issued && respIssueFail && status.issueTimer === params.issueTimerMaxValue.U
-    else false.B
+    val stIssueCancel                                  = false.B
     entryUpdate.status.robIdx                         := status.robIdx
     entryUpdate.status.fuType                         := IQFuType.readFuType(status.fuType, params.getFuCfgs.map(_.fuType))
     entryUpdate.status.srcStatus.zip(status.srcStatus).zipWithIndex.foreach { case ((srcStatusNext, srcStatus), srcIdx) =>
@@ -588,22 +572,10 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     commonOut.debugCancelSource.zip(entryReg.payload.debugLastIssueCancelSource).foreach { case (sourceOut, cancelSource) =>
       sourceOut                                      := cancelSource
     }
-    // vecMem
-    if (params.isVecMemIQ) {
-      commonOut.uopIdx.get                            := entryReg.payload.og1Payload.uopIdx.get
-    }
     commonOut.validRegNext                            := common.validRegNext
     commonOut.issuedRegNext                           := Mux(commonIn.enq.valid && common.enqReady, commonIn.enq.bits.status.issued, entryUpdate.status.issued)
   }
 
-  def EntryVecMemConnect(commonIn: CommonInBundle, entryReg: EntryBundle, entryUpdate: EntryBundle)(implicit p: Parameters, params: IssueBlockParams) = {
-    val fromLsq                                        = commonIn.vecMemIn.get
-    val isFirstLoad                                    = entryReg.payload.og1Payload.lqIdx.get === fromLsq.lqDeqPtr
-    val isVleff                                        = entryReg.payload.og1Payload.vpu.get.isVleff
-    // update blocked
-    entryUpdate.status.blocked                        := !isFirstLoad && isVleff
-  }
-
   object IQFuType {
     def num = FuType.num
 
diff --git a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
index 55ad54b586c..4cc79f1451c 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
@@ -49,9 +49,9 @@ case class IssueBlockParams(
 
   def inVfSchd: Boolean = schdType == VecScheduler()
 
-  def isMemAddrIQ: Boolean = LduCnt > 0 || StaCnt > 0 || VlduCnt > 0 || VstuCnt > 0 || HyuCnt > 0
+  def isMemAddrIQ: Boolean = LduCnt > 0 || StaCnt > 0 || HyuCnt > 0
 
-  def isMemBlockIQ: Boolean = LduCnt > 0 || StaCnt > 0 || StdCnt > 0 || VlduCnt > 0 || VstuCnt > 0 || HyuCnt > 0 || VStdCnt > 0
+  def isMemBlockIQ: Boolean = LduCnt > 0 || StaCnt > 0 || StdCnt > 0 || HyuCnt > 0 || VStdCnt > 0
 
   def isLdAddrIQ: Boolean = LduCnt > 0
 
@@ -63,19 +63,11 @@ case class IssueBlockParams(
 
   def isHyAddrIQ: Boolean = HyuCnt > 0
 
-  def isVecLduIQ: Boolean = (VlduCnt + VseglduCnt) > 0
-
-  def isVecStuIQ: Boolean = (VstuCnt + VsegstuCnt) > 0
-
   def isVecStdIQ: Boolean = VStdCnt > 0
 
-  def isVecMemIQ: Boolean = isVecLduIQ || isVecStuIQ
-
-  def needLqIdx: Boolean = isLdAddrIQ || isVecMemIQ
+  def needLqIdx: Boolean = isLdAddrIQ
 
-  def needSqIdx: Boolean = isStAddrIQ || isStdIQ || isVecMemIQ || isLdAddrIQ || isVecStdIQ
-
-  def needFeedBackSqIdx: Boolean = isVecStuIQ
+  def needSqIdx: Boolean = isStAddrIQ || isStdIQ || isLdAddrIQ || isVecStdIQ
 
   // There is no snresp for load, so there is no need to provide feedback on lqidx
   def needFeedBackLqIdx: Boolean = isLdAddrIQ
@@ -216,16 +208,6 @@ case class IssueBlockParams(
 
   def LdExuCnt = LduCnt + HyuCnt
 
-  def VipuCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.vipu)).sum
-
-  def VlduCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.vldu)).sum
-
-  def VstuCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.vstu)).sum
-
-  def VseglduCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.vsegldu)).sum
-
-  def VsegstuCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.vsegstu)).sum
-
   def numRedirect: Int = exuBlockParams.count(_.hasRedirect)
 
   def numWriteRegCache: Int = exuBlockParams.map(x => if (x.needWriteRegCache) 1 else 0).sum
@@ -250,7 +232,7 @@ case class IssueBlockParams(
 
   def needOg2Resp: Boolean = exuBlockParams.map(_.needOg2).reduce(_ || _)
 
-  def needS0Resp = this.isStAddrIQ || this.isStdIQ  || this.isVecStuIQ
+  def needS0Resp = this.isStAddrIQ || this.isStdIQ
 
   def needFakeS1Resp = this.isStAddrIQ
 
@@ -258,7 +240,7 @@ case class IssueBlockParams(
 
   def needS2Resp = this.isStAddrIQ
 
-  def needSnResp = this.isVecStuIQ || this.isLdAddrIQ
+  def needSnResp = this.isLdAddrIQ
 
   // TODO needOg0Resp needOg1Resp
   def issueTimerMaxValue: Int = 1 + Seq(needOg2Resp, needS0Resp, (needFakeS1Resp || needS1Resp), needS2Resp, needSnResp).count(_ == true)
diff --git a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
index 90a0bd1934a..5a2cc88fc36 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
@@ -403,19 +403,7 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
     entriesIO.og1Cancel                                         := io.og1Cancel
     entriesIO.ldCancel                                          := io.ldCancel
     entriesIO.simpEntryDeqSelVec.foreach(_                      := VecInit(simpEntryOldestSel.get.takeRight(params.numEnq).map(_.bits)))
-    if (params.isVecMemIQ){
-      entries.io.enq.zipWithIndex.map{ case(enqData, i) =>
-        val enqPayload = enqData.bits.payload.og1Payload
-        enqPayload.sqIdx.get := s0_enqBits(i).sqIdx.get
-        enqPayload.lqIdx.get := s0_enqBits(i).lqIdx.get
-
-        val isFirstLoad = s0_enqBits(i).lqIdx.get <= io.memIO.get.lqDeqPtr.get
-        val isVleff = s0_enqBits(i).vpu.get.isVleff
-        enqData.bits.status.blocked := !isFirstLoad && isVleff
-      }
-    }
-    entries.io.vecMemIn.foreach(_.sqDeqPtr := io.memIO.get.sqDeqPtr.get)
-    entries.io.vecMemIn.foreach(_.lqDeqPtr := io.memIO.get.lqDeqPtr.get)
+
     //output
     fuTypeVec                                                   := entriesIO.fuType
     deqEntryVec                                                 := entriesIO.deqEntry
@@ -623,7 +611,6 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
     deqResp.bits.failed := false.B
     deqResp.bits.finalSuccess := false.B
     deqResp.bits.fuType := deqBeforeDly(i).bits.fuType
-    deqResp.bits.sqIdx.foreach(_ := 0.U.asTypeOf(new SqPtr))
     deqResp.bits.lqIdx.foreach(_ := 0.U.asTypeOf(new LqPtr))
     deqResp.bits.isFmac := false.B
   }
@@ -1208,7 +1195,4 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
 class IssueQueueMemBundle(implicit p: Parameters, params: IssueBlockParams) extends Bundle {
   // load wakeup
   val loadWakeUp = Input(Vec(params.LdExuCnt, ValidIO(new MemWakeUpBundle)))
-  // vector
-  val sqDeqPtr = Option.when(params.isVecMemIQ)(Input(new SqPtr))
-  val lqDeqPtr = Option.when(params.isVecMemIQ)(Input(new LqPtr))
 }
diff --git a/src/main/scala/xiangshan/backend/issue/OthersEntry.scala b/src/main/scala/xiangshan/backend/issue/OthersEntry.scala
index d767b65a919..c18be68d6c7 100644
--- a/src/main/scala/xiangshan/backend/issue/OthersEntry.scala
+++ b/src/main/scala/xiangshan/backend/issue/OthersEntry.scala
@@ -59,21 +59,12 @@ class OthersEntry(isComp: Boolean)(implicit p: Parameters, params: IssueBlockPar
   hasWakeupIQ.foreach(x => dontTouch(x.srcWakeupByIQIsUncertain))
 }
 
-class OthersEntryVecMem(isComp: Boolean)(implicit p: Parameters, params: IssueBlockParams) extends OthersEntry(isComp)
-  with HasCircularQueuePtrHelper {
-
-  require(params.isVecMemIQ, "OthersEntryVecMem can only be instance of VecMem IQ")
-  EntryVecMemConnect(io.commonIn, entryReg, entryUpdate)
-}
-
 object OthersEntry {
   def apply(isComp: Boolean)(implicit p: Parameters, iqParams: IssueBlockParams): OthersEntry = {
     iqParams.schdType match {
       case IntScheduler() => new OthersEntry(isComp)
       case FpScheduler()  => new OthersEntry(isComp)
-      case VecScheduler() =>
-        if (iqParams.isVecMemIQ) new OthersEntryVecMem(isComp)
-        else new OthersEntry(isComp)
+      case VecScheduler() => new OthersEntry(isComp)
       case _ => null
     }
   }
diff --git a/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala b/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala
index 1ec5fbb2dda..71a7348629d 100644
--- a/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala
+++ b/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala
@@ -70,12 +70,6 @@ case class SchdBlockParams(
 
   def LdExuCnt: Int = issueBlockParams.map(_.LdExuCnt).sum
 
-  def VipuCnt: Int = issueBlockParams.map(_.VipuCnt).sum
-
-  def VlduCnt: Int = issueBlockParams.map(_.VlduCnt).sum
-
-  def VstuCnt: Int = issueBlockParams.map(_.VstuCnt).sum
-
   def numExu: Int = issueBlockParams.map(_.exuBlockParams.count(!_.fakeUnit)).sum
 
   def hasCSR = CsrCnt > 0
diff --git a/src/main/scala/xiangshan/backend/rename/Rename.scala b/src/main/scala/xiangshan/backend/rename/Rename.scala
index 843a3c4f3fc..d8f6dd908d8 100644
--- a/src/main/scala/xiangshan/backend/rename/Rename.scala
+++ b/src/main/scala/xiangshan/backend/rename/Rename.scala
@@ -360,51 +360,16 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     }
   }
   private val fuType       = uops.map(_.fuType)
-  private val fuOpType     = uops.map(_.fuOpType)
-  private val vtype        = uops.map(_.vpu.vtype)
-  private val sew          = vtype.map(_.vsew)
-  private val lmul         = vtype.map(_.vlmul)
-  private val eew          = uops.map(_.vpu.veew)
-  private val mop          = fuOpType.map(fuOpTypeItem => LSUOpType.getVecLSMop(fuOpTypeItem))
-  private val isVlsType    = fuType.map(fuTypeItem => isVls(fuTypeItem))
-  private val isSegment    = fuType.map(fuTypeItem => isVsegls(fuTypeItem))
-  private val isUnitStride = fuOpType.map(fuOpTypeItem => LSUOpType.isAllUS(fuOpTypeItem))
-  private val nf           = fuOpType.zip(uops.map(_.vpu.nf)).map { case (fuOpTypeItem, nfItem) => Mux(LSUOpType.isWhole(fuOpTypeItem), 0.U, nfItem) }
-  private val mulBits      = 3 // dirty code
-  private val emul         = fuOpType.zipWithIndex.map { case (fuOpTypeItem, index) =>
-    Mux(
-      LSUOpType.isWhole(fuOpTypeItem),
-      GenUSWholeEmul(nf(index)),
-      Mux(
-        LSUOpType.isMasked(fuOpTypeItem),
-        0.U(mulBits.W),
-        EewLog2(eew(index)) - sew(index) + lmul(index)
-      )
-    )
-  }
-  private val isVecUnitType = isVlsType.zip(isUnitStride).map { case (isVlsTypeItme, isUnitStrideItem) =>
-    isVlsTypeItme && isUnitStrideItem
-  }
-  private val isfofFixVlUop   = uops.map{x => x.vpu.isVleff && x.lastUop}
-  private val instType = isSegment.zip(mop).map { case (isSegementItem, mopItem) => Cat(isSegementItem, mopItem) }
+
   private val isAMOVec      = fuType.map(fuTypeItem => FuType.isAMO(fuTypeItem))
-  // There is no way to calculate the 'flow' for 'unit-stride' exactly:
-  //  Whether 'unit-stride' needs to be split can only be known after obtaining the address.
-  // For scalar instructions, this is not handled here, and different assignments are done later according to the situation.
-  private val numLsElem = instType.zipWithIndex.map { case (instTypeItem, index) =>
-    Mux(
-      isVecUnitType(index),
-      VecMemUnitStrideMaxFlowNum.U,
-      GenRealFlowNum(instTypeItem, emul(index), lmul(index), eew(index), sew(index))
-    )
-  }
+
   uops.zipWithIndex.map { case(u, i) =>
-    u.numLsElem := Mux(isVlsType(i) && !isfofFixVlUop(i), numLsElem(i), 1.U)
+    u.numLsElem := 1.U
   }
 
   // speculatively assign the sqIdx/lqIdx
   io.toLsqEnqCtrl.req.zipWithIndex.map{ case (port, i) =>
-    port.valid := io.out(i).valid && io.out.head.ready && !isAMOVec(i) && !isSegment(i) && !isfofFixVlUop(i) //TODO: !isAMOVec(i) && !isSegment(i) && !isfofFixVlUop(i) will be remove in the future.
+    port.valid := io.out(i).valid && io.out.head.ready && !isAMOVec(i)
     port.bits.num := uops(i).numLsElem // here will be change to io.in.bits in the future, this port need `numLsElem`
     port.bits.fuType := uops(i).fuType
   }
diff --git a/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala b/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala
index 34cb3081c88..4a995a88641 100644
--- a/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala
+++ b/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala
@@ -103,9 +103,8 @@ class ExceptionGen(params: BackendParams)(implicit p: Parameters) extends XSModu
   val load_wb = wbAllExcept.zip(wbExuParams).filter(_._2.fuConfigs.filter(_.fuType == FuType.ldu).nonEmpty).map(_._1)
   val store_wb = wbAllExcept.zip(wbExuParams).filter(_._2.fuConfigs.filter(t => t.isSta || t.fuType == FuType.mou).nonEmpty).map(_._1)
   val varith_wb = wbAllExcept.zip(wbExuParams).filter(_._2.fuConfigs.filter(_.isVecArith).nonEmpty).map(_._1)
-  val vls_wb = wbAllExcept.zip(wbExuParams).filter(_._2.fuConfigs.exists(x => FuType.FuTypeOrR(x.fuType, FuType.vecMem))).map(_._1)
 
-  val writebacks = Seq(csr_wb, load_wb, store_wb, varith_wb, vls_wb).filter(_.nonEmpty)
+  val writebacks = Seq(csr_wb, load_wb, store_wb, varith_wb).filter(_.nonEmpty)
   val in_wb_valids = writebacks.map(_.map(w => w.valid && w.bits.has_exception && !lastCycleFlush))
   val wb_valid = in_wb_valids.zip(writebacks).map { case (valid, wb) =>
     valid.zip(wb.map(_.bits)).map { case (v, bits) => v && !(bits.robIdx.needFlush(io.redirect) || io.flush) }.reduce(_ || _)
diff --git a/src/main/scala/xiangshan/backend/rob/Rob.scala b/src/main/scala/xiangshan/backend/rob/Rob.scala
index 61f8e21cd69..8e4e13b5080 100644
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -147,7 +147,6 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   })
 
   val exuWBs: Seq[ValidIO[WriteBackRobBundle]] = io.exuWriteback
-  val vldWBs: Seq[ValidIO[WriteBackRobBundle]] = io.exuWriteback.filter(_.bits.params.hasVLoadFu).toSeq
   val fflagsWBs = io.exuWriteback.filter(x => x.bits.fflags.nonEmpty).toSeq
   val exceptionWBs = io.writeback.filter(x => x.bits.params.needExceptionGen).toSeq
   val redirectWBs = io.writeback.filter(x => x.bits.redirect.nonEmpty).toSeq
@@ -1255,18 +1254,18 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     exc_wb.bits.crossPageIPFFix := false.B
     val trigger = wb.bits.trigger.getOrElse(TriggerAction.None).asTypeOf(exc_wb.bits.trigger)
     exc_wb.bits.trigger := trigger
-    exc_wb.bits.vstartEn := (if (wb.bits.vls.nonEmpty) wb.bits.exceptionVec.orR || TriggerAction.isDmode(trigger) else 0.U)
-    exc_wb.bits.vstart := (if (wb.bits.vls.nonEmpty) wb.bits.vls.get.vpu.vstart else 0.U)
-    exc_wb.bits.vuopIdx := (if (wb.bits.vls.nonEmpty) wb.bits.vls.get.vpu.vuopIdx else 0.U)
-    exc_wb.bits.isVecLoad := wb.bits.vls.map(_.isVecLoad).getOrElse(false.B)
-    exc_wb.bits.isVlm := wb.bits.vls.map(_.isVlm).getOrElse(false.B)
-    exc_wb.bits.isStrided := wb.bits.vls.map(_.isStrided).getOrElse(false.B) // strided need two mode tmp vreg
-    exc_wb.bits.isIndexed := wb.bits.vls.map(_.isIndexed).getOrElse(false.B) // indexed and nf=0 need non-sequential uopidx -> vdidx
-    exc_wb.bits.isWhole := wb.bits.vls.map(_.isWhole).getOrElse(false.B) // indexed and nf=0 need non-sequential uopidx -> vdidx
-    exc_wb.bits.nf := wb.bits.vls.map(_.vpu.nf).getOrElse(0.U)
-    exc_wb.bits.vsew := wb.bits.vls.map(_.vpu.vsew).getOrElse(0.U)
-    exc_wb.bits.veew := wb.bits.vls.map(_.vpu.veew).getOrElse(0.U)
-    exc_wb.bits.vlmul := wb.bits.vls.map(_.vpu.vlmul).getOrElse(0.U)
+    exc_wb.bits.vstartEn := false.B // Todo[Vector]: support vector ls exception
+    exc_wb.bits.vstart := 0.U // Todo[Vector]: support vector ls exception
+    exc_wb.bits.vuopIdx :=  0.U // Todo[Vector]: support vector ls exception
+    exc_wb.bits.isVecLoad := false.B // Todo[Vector]: support vector ls exception
+    exc_wb.bits.isVlm := false.B // Todo[Vector]: support vector ls exception
+    exc_wb.bits.isStrided := false.B // Todo[Vector]: remove it
+    exc_wb.bits.isIndexed := false.B // Todo[Vector]: remove it
+    exc_wb.bits.isWhole := false.B // Todo[Vector]: remove it
+    exc_wb.bits.nf := 0.U // Todo[Vector]: support vector ls exception
+    exc_wb.bits.vsew := 0.U // Todo[Vector]: support vector ls exception
+    exc_wb.bits.veew := 0.U // Todo[Vector]: support vector ls exception
+    exc_wb.bits.vlmul := 0.U // Todo[Vector]: support vector ls exception
   }
 
   fflagsDataRead := (0 until CommitWidth).map(i => robEntries(deqPtrVec(i).value).fflags)
@@ -1540,15 +1539,6 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
 
   val debug_VecOtherPdest = RegInit(VecInit.fill(RobSize)(VecInit.fill(8)(0.U(PhyRegIdxWidth.W))))
 
-  vldWBs.map{ vldWb =>
-    val vldWbPdest  = vldWb.bits.pdest
-    val vldWbRobIdx = vldWb.bits.robIdx.value
-    val vldWbvdIdx  = vldWb.bits.vls.get.vdIdx
-    when (vldWb.fire && robEntries(vldWbRobIdx).valid && (vldWb.bits.vecWen.get || vldWb.bits.v0Wen.get)) {
-      debug_VecOtherPdest(vldWbRobIdx)(vldWbvdIdx) := vldWbPdest
-    }
-  }
-
   // topdown
   val notIssue = !debug_lsIssue(deqPtr.value)
   val tlbReplay = io.debugTopDown.fromCore.fromMem.robHeadTlbReplay
@@ -1664,8 +1654,8 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
         (robHeadTime < idealWaitTime)
       val robHeadExecStallReason =  MuxCase(OtherNotReadyStall.id.U, Seq(
         FuType.isAMO(robHeadFutype)          -> AtomicStall.id.U          ,
-        FuType.isStoreVstore(robHeadFutype)  -> StoreStall.id.U           ,
-        FuType.isLoadVload(robHeadFutype)    -> ldReason                  ,
+        FuType.isStore(robHeadFutype)  -> StoreStall.id.U           ,
+        FuType.isLoad(robHeadFutype)    -> ldReason                  ,
         FuType.isDivSqrt(robHeadFutype)      -> DivStall.id.U             ,
         FuType.isInt(robHeadFutype)          -> IntNotReadyStall.id.U     ,
         FuType.isFArith(robHeadFutype)       -> FPNotReadyStall.id.U      ,
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
index ade7a257d46..4a01e95d1ce 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
@@ -7,11 +7,9 @@ import xiangshan.backend.decode.opcode.Opcode
 import xiangshan.backend.decode.opcode.Opcode.{Opcode, Opcodes}
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.vector.Decoder.DecodePatterns.InstSewLmulNfPattern
-import xiangshan.backend.vector.Decoder.InstPattern.VecMemInstPattern
 import xiangshan.backend.vector.Decoder.RVVDecodeUtil.DecodePatternComb
 import xiangshan.backend.vector.Decoder.util.DecodeField
 import xiangshan.backend.vector.util.ChiselTypeExt.BitPatToExt
-import xiangshan.backend.vector.util.Decode
 
 import scala.language.implicitConversions
 
@@ -81,8 +79,8 @@ object FuTypeField {
       case _: Opcode.VMoveOpcodes.type => FuType.vmove
       case _: Opcode.VMAluOpcodes.type => FuType.vmpu
       case _: Opcode.VIMacOpcodes.type => FuType.vimac
-      case _: Opcode.VIRedOpcodes.type => FuType.vipu
-      case _: Opcode.VIPermOpcodes.type => FuType.vppu
+      case _: Opcode.VIRedOpcodes.type => FuType.vredu
+      case _: Opcode.VIPermOpcodes.type => FuType.vperm
       case _: Opcode.VIDivOpcodes.type => FuType.vidiv
       case _: Opcode.VFRedOpcodes.type => FuType.vfalu
       case _: Opcode.VSha256msOpcodes.type => FuType.vsha256ms
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index 61287e534c2..72c8225cbd2 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -5,25 +5,22 @@ import chisel3.experimental.BundleLiterals._
 import chisel3.util._
 import freechips.rocketchip.util._
 import org.chipsalliance.cde.config.Parameters
-import xiangshan._
 import xiangshan.backend.Bundles
 import xiangshan.backend.Bundles.UopIdx
 import xiangshan.backend.datapath.DataConfig._
-import xiangshan.backend.datapath.RdConfig.IntRD
 import xiangshan.backend.datapath.WbConfig.WbConfig
 import xiangshan.backend.decode.opcode.{Latency, Opcode}
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.fpu.Bundles.{Fflags, Frm}
-import xiangshan.backend.vector.Decoder.DecodeFields.VecDecodeChannel.{Frm => VecFrm}
 import xiangshan.backend.fu.vector.Bundles.{VType, Vxrm, _}
 import xiangshan.backend.regfile.PregParams
 import xiangshan.backend.rob.RobPtr
+import xiangshan.backend.vector.Decoder.DecodeFields.VecDecodeChannel.{Frm => VecFrm}
 import xiangshan.backend.vector.VecIssueQueue.{BypassDelay, BypassSource}
 import xiangshan.backend.vector.VecRegionModule.DebugBundle
 import xiangshan.backend.vector.fu._
-import xiangshan.{ExceptSparseVec, Redirect, TriggerAction, XSBundle}
-import xiangshan.mem.StoreQueueDataWrite
-import xiangshan.mem.SqPtr
+import xiangshan.mem.{SqPtr, StoreQueueDataWrite}
+import xiangshan._
 import yunsuan.vector.Common.{SewOH, VSew, _}
 import yunsuan.vector.v2.MergeUnit
 
@@ -264,7 +261,6 @@ object Exu {
       exuInput.storeSetHit.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.loadWaitStrict.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.ssid.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.numLsElem.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.lqIdx.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.sqIdx.foreach(x => x := this.ctrl.sqIdx.get)
       exuInput.dataSources.foreach(x => x := 0.U.asTypeOf(x))
@@ -482,71 +478,6 @@ object Exu {
     val trigger       = Option.when(param.needTrigger)(TriggerAction())
     val debug         = Option.when(backendParams.debugEn)(new DebugBundle)
 
-    def toOldExuOutput(implicit p: Parameters): xiangshan.backend.Bundles.ExuOutput = {
-      val exuOutput = Wire(new Bundles.ExuOutput(param.getExeUnitParams()))
-
-      exuOutput.data.foreach(_ := 0.U)
-      exuOutput.pdest := 0.U
-      exuOutput.pdestV0.foreach(_ := 0.U)
-      exuOutput.pdestVl.foreach(_ := 0.U)
-      exuOutput.robIdx := this.robIdx
-      exuOutput.intWen.foreach(_ := false.B)
-      exuOutput.fpWen.foreach(_ := false.B)
-      exuOutput.vecWen.foreach(_ := false.B)
-      exuOutput.v0Wen.foreach(_ := false.B)
-      exuOutput.vlWen.foreach(_ := false.B)
-      exuOutput.redirect.foreach(_ := this.redirect.get)
-      exuOutput.fflagsWen.foreach(_ := this.fflags.get.orR)
-      exuOutput.fflags.foreach(_ := this.fflags.get)
-      exuOutput.vxsat.foreach(_ := this.vxsat.get)
-      exuOutput.exceptionVec := this.exceptionVec
-      exuOutput.flushPipe.foreach(_ := this.flushPipe.get)
-      exuOutput.replay.foreach(_ := this.replay.get)
-      exuOutput.lqIdx.foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.sqIdx.foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.trigger.foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.isRVC.foreach(_ := false.B)
-      exuOutput.vls.foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.isFromLoadUnit.foreach(_ := false.B)
-      exuOutput.debug := this.debug.map(_.debug).getOrElse(0.U.asTypeOf(exuOutput.debug))
-      exuOutput.perfDebugInfo.foreach(_ := this.debug.get.perfDebugInfo)
-      exuOutput.debug_seqNum.foreach(_ := this.debug.get.seqNum)
-
-      exuOutput
-    }
-
-    def toNewExuOutput(valid: Bool)(implicit p: Parameters): xiangshan.backend.Bundles.NewExuOutput = {
-      val exuOutput = Wire(new Bundles.NewExuOutput(param.getExeUnitParams()))
-
-      exuOutput.toRob.valid := valid
-      exuOutput.toRob.bits.robIdx := this.robIdx
-      exuOutput.toRob.bits.fflags      .foreach(_ := this.fflags.get)
-      exuOutput.toRob.bits.fflagsWen   .foreach(_ := this.fflags.get.orR)
-      exuOutput.toRob.bits.vxsat       .foreach(_ := this.vxsat.get)
-      exuOutput.toRob.bits.exceptionVec := this.exceptionVec
-      exuOutput.toRob.bits.flushPipe   .foreach(_ := this.flushPipe.get)
-      exuOutput.toRob.bits.trigger     .foreach(_ := this.trigger.get)
-      exuOutput.toRob.bits.vxsat       .foreach(_ := this.vxsat.get)
-      exuOutput.toRob.bits.lqIdx       .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.toRob.bits.sqIdx       .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.toRob.bits.vls         .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.pdest                                  := 0.U
-      exuOutput.pdestV0                .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.pdestVl                .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.toIntRf                .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.toFpRf                 .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.toVecRf                .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.toV0Rf                 .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.toVlRf                 .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.redirect               .foreach(_ := this.redirect.get)
-      exuOutput.isFromLoadUnit         .foreach(x => x := 0.U.asTypeOf(x))
-      exuOutput.debug                             := this.debug.map(_.debug).getOrElse(0.U.asTypeOf(exuOutput.debug))
-      exuOutput.perfDebugInfo          .foreach(_ := this.debug.get.perfDebugInfo)
-      exuOutput.debug_seqNum           .foreach(_ := this.debug.get.seqNum)
-
-      exuOutput
-    }
-
     def toWriteBackRobBundle(implicit p: Parameters): xiangshan.backend.Bundles.WriteBackRobBundle = {
       val toRob = Wire(new Bundles.WriteBackRobBundle(param.getExeUnitParams(), backendParams))
 
@@ -561,7 +492,6 @@ object Exu {
       toRob.lqIdx         .foreach(x => x := 0.U.asTypeOf(x))
       toRob.sqIdx         .foreach(x => x := 0.U.asTypeOf(x))
       toRob.trigger       .foreach(x => x := 0.U.asTypeOf(x))
-      toRob.vls           .foreach(x => x := 0.U.asTypeOf(x))
       toRob.data          := 0.U
       toRob.pdest         := 0.U
       toRob.vecWen        .foreach(_ := false.B)
diff --git a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
index 50aec6345fc..7b8654a16cc 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
@@ -178,18 +178,19 @@ case class VecFuConfig (
 
   def isVStd: Boolean = name == "vstd"
 
-  def isVecArith: Boolean = fuType == FuType.vialu || fuType == FuType.vimac ||
-                            fuType == FuType.vppu || fuType == FuType.vipu ||
-                            fuType == FuType.vfalu || fuType == FuType.vfma ||
-                            fuType == FuType.vfdiv || fuType == FuType.vfcvt ||
-                            fuType == FuType.vidiv || fuType == FuType.vmove
-
-  def isVecMem: Boolean = fuType == FuType.vldu || fuType == FuType.vstu ||
-                          fuType == FuType.vsegldu || fuType == FuType.vsegstu ||
-                          name == "vstd"
-
-
-  def needOg2: Boolean = isVecArith || isVecMem
+  def isVecArith: Boolean = FuType.FuTypeOrR(
+    fuType,
+    FuType.vialu,
+    FuType.vimac,
+    FuType.vfalu,
+    FuType.vfma,
+    FuType.vfdiv,
+    FuType.vfcvt,
+    FuType.vidiv,
+    FuType.vmove,
+    FuType.vsha256ms,
+    FuType.vsha256c,
+  )
 
   def isSta: Boolean = name.contains("sta")
 
@@ -279,8 +280,6 @@ object VecFuConfig {
   val VialuCfg = VecFuConfig.fromFuConfig(FuConfig.VialuCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VIAluWrapper(cfg)(p).suggestName("Vialu")))
   val VimacCfg = VecFuConfig.fromFuConfig(FuConfig.VimacCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VIMacU(cfg)(p).suggestName("Vimac")))
   val VidivCfg = VecFuConfig.fromFuConfig(FuConfig.VidivCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VIDiv(cfg)(p).suggestName("Vidiv")))
-  val VppuCfg = VecFuConfig.fromFuConfig(FuConfig.VppuCfg)
-  val VipuCfg = VecFuConfig.fromFuConfig(FuConfig.VipuCfg)
   val VmoveCfg = VecFuConfig.fromFuConfig(FuConfig.VmoveCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VMove(cfg)(p).suggestName("Vmove")))
   val VfaluCfg = VecFuConfig.fromFuConfig(FuConfig.VfaluCfg)
   val VfmaCfg = VecFuConfig.fromFuConfig(FuConfig.VfmaCfg)
@@ -293,10 +292,6 @@ object VecFuConfig {
   val FdivCfg = VecFuConfig.fromFuConfig(FuConfig.FdivCfg)
   val FcvtCfg = VecFuConfig.fromFuConfig(FuConfig.FcvtCfg)
   val VStdCfg = VecFuConfig.fromFuConfig(FuConfig.VStdCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VStdWrapper(cfg)(p).suggestName("Vstd")))
-  val VlduCfg = VecFuConfig.fromFuConfig(FuConfig.VlduCfg)
-  val VstuCfg = VecFuConfig.fromFuConfig(FuConfig.VstuCfg)
-  val VseglduCfg = VecFuConfig.fromFuConfig(FuConfig.VseglduCfg)
-  val VsegstuCfg = VecFuConfig.fromFuConfig(FuConfig.VsegstuCfg)
 
   def allConfigs = Seq(
     JmpCfg,
@@ -326,8 +321,6 @@ object VecFuConfig {
     VialuCfg,
     VimacCfg,
     VidivCfg,
-    VppuCfg,
-    VipuCfg,
     VmoveCfg,
     VfaluCfg,
     VfmaCfg,
@@ -340,10 +333,6 @@ object VecFuConfig {
     FdivCfg,
     FcvtCfg,
     VStdCfg,
-    VlduCfg,
-    VstuCfg,
-    VseglduCfg,
-    VsegstuCfg,
   )
 
   trait VecVectorV2Config { self: VecFuConfig =>
diff --git a/src/main/scala/xiangshan/mem/MemBlock.scala b/src/main/scala/xiangshan/mem/MemBlock.scala
index f602d7c240c..68762322f36 100644
--- a/src/main/scala/xiangshan/mem/MemBlock.scala
+++ b/src/main/scala/xiangshan/mem/MemBlock.scala
@@ -61,23 +61,17 @@ trait HasMemBlockParameters extends HasXSParameter {
   val hyaParams = intMemExeUnitParams.filter(_.hasHyldaFu)
   val mouParam = intMemExeUnitParams.filter(_.hasMouFu).head
   val moudParam = intMemExeUnitParams.filter(_.hasMoudFu).head
-  val vlduParams = vecMemExeUnitParams.filter(_.hasVLoadFu)
-  val vstuParams = vecMemExeUnitParams.filter(_.hasVStoreFu)
-
 
   val LduCnt  = backendParams.LduCnt
   val StaCnt  = backendParams.StaCnt
   val StdCnt  = backendParams.StdCnt
   val HyuCnt  = backendParams.HyuCnt
-  val VlduCnt = backendParams.VlduCnt
-  val VstuCnt = backendParams.VstuCnt
 
   val LdExuCnt  = LduCnt + HyuCnt
   val StAddrCnt = StaCnt + HyuCnt
   val StDataCnt = StdCnt
   val MemExuCnt = LduCnt + HyuCnt + StaCnt + StdCnt
   val MemAddrExtCnt = LdExuCnt + StaCnt
-  val MemVExuCnt = VlduCnt + VstuCnt
 
   val AtomicWBPort   = 0
   val MisalignWBPort = 1
@@ -468,7 +462,6 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   val issueLda = intIssue.filter(_.bits.params.hasLoadFu)
   val issueSta = intIssue.filter(_.bits.params.hasStoreAddrFu)
   val issueStd = intIssue.filter(_.bits.params.hasStdFu)
-  val issueVldu = intIssue.filter(_.bits.params.hasVLoadFu)
   val vstdStoreData: Seq[ValidIO[StoreQueueDataWrite]] = io.ooo_to_mem.vstdStoreData.flatten
 
   val intWriteback: Seq[MemWriteBack] = io.mem_to_ooo.intWriteback.flatten
@@ -1170,8 +1163,6 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     }
   }
 
-  issueVldu.foreach(_.ready := false.B)
-
   // Sbuffer
   sbuffer.io.csrCtrl    <> csrCtrl
   sbuffer.io.dcache     <> dcache.io.lsu.store
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
index db4a17c8151..dd83fbd9b19 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
@@ -188,7 +188,7 @@ class LsqWrapper(implicit p: Parameters) extends XSModule
     storeQueue.io.enq.req(i).bits.reqStartPtr := io.enq.req(i).bits.reqStartPtr
     storeQueue.io.enq.req(i).valid          := io.enq.needAlloc(i)(1) && io.enq.req(i).valid
     connectSamePort(storeQueue.io.enq.req(i).bits.uop, io.enq.req(i).bits.uop)
-    storeQueue.io.enq.req(i).bits.uop.isVec := FuType.isVStore(io.enq.req(i).bits.uop.fuType)
+    storeQueue.io.enq.req(i).bits.uop.isVec := LSUOpType.isVecMemOp(io.enq.req(i).bits.uop.fuOpType)
     // only enable difftest, it will be used.
     if(env.EnableDifftest){
       storeQueue.io.enq.req(i).bits.debugUop.get := io.enq.req(i).bits.uop
@@ -408,8 +408,8 @@ class LsqEnqCtrl(implicit p: Parameters) extends XSModule
 
   // rename pre-calculate sqPtr/lqPtr
   val numLsElem = io.fromRename.req.map(_.bits.num)
-  val needEnqLoadQueue = VecInit(io.fromRename.req.map(x => x.valid && (FuType.isLoad(x.bits.fuType) || FuType.isVNonsegLoad(x.bits.fuType))))
-  val needEnqStoreQueue = VecInit(io.fromRename.req.map(x => x.valid && (FuType.isStore(x.bits.fuType) || FuType.isVNonsegStore(x.bits.fuType))))
+  val needEnqLoadQueue = VecInit(io.fromRename.req.map(x => x.valid && FuType.isLoad(x.bits.fuType)))
+  val needEnqStoreQueue = VecInit(io.fromRename.req.map(x => x.valid && FuType.isStore(x.bits.fuType)))
   val loadQueueElem = needEnqLoadQueue.zip(numLsElem).map(x => Mux(x._1, x._2, 0.U))
   val storeQueueElem = needEnqStoreQueue.zip(numLsElem).map(x => Mux(x._1, x._2, 0.U))
   val loadFlowPopCount = 0.U +: loadQueueElem.zipWithIndex.map{ case (l, i) =>
diff --git a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
index 29a5fda537b..2d91d4d5163 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
@@ -1692,12 +1692,9 @@ class PhysicalStoreQueue(implicit p: Parameters) extends PhysicalStoreQueueBase
     /*============================================== vector ctrl =====================================================*/
     /*================================================================================================================*/
 
-    val vecIncativCommit = commitPtrExt.map(ptr => !ctrlEntries(i).addrValid && !ctrlEntries(i).dataValid && ptr.isBefore(virtualStoreQueueRetiredPtr) && ptr.value === i.U).reduce(_ || _)
-    when(vecIncativCommit) { //TODO: will be fixed in the future
-      ctrlEntries(i).vecInactive := true.B
-    }.elsewhen(deqCancel || needCancel(i)) {
-      ctrlEntries(i).vecInactive := false.B
-    }
+    // Todo[vector]: support vector non-continuous store
+    // Set it always false because continuous store should not set it.
+    ctrlEntries(i).vecInactive := false.B
 
     XSError(ctrlEntries(i).vecInactive && staSetValid, s"inactive vector element allocate! index: ${i}\n")
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala
index b16ad7b6192..ecc8a48ca27 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala
@@ -184,7 +184,7 @@ class VirtualLoadQueue(implicit p: Parameters) extends XSModule
     when (entryCanEnq) {
       allocated(i) := true.B
       robIdx(i) := selectBits.robIdx
-      isvec(i) :=  FuType.isVLoad(selectBits.fuType)
+      isvec(i) := LSUOpType.isVecMemOp(selectBits.fuOpType)
       committed(i) := false.B
 
       debug_mmio(i) := false.B
diff --git a/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
index abb192b9d79..240bdb2b3f8 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
@@ -38,8 +38,6 @@ class VirtualStoreQueueDataEntry (implicit p: Parameters) extends MemBlockBundle
 
 class VirtualStoreQueueCtrlEntry (implicit p: Parameters) extends MemBlockBundle {
   val allocated = Bool()
-  val isVec = Bool()
-  val vecMbCommit = Bool()
 }
 
 class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[PhysicalQueuePtrType]] (
@@ -177,10 +175,8 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
 
     when(enqSet) {
       ctrlEntries(i).allocated := true.B
-      ctrlEntries(i).isVec := enqBits.uop.isVec
     }.elsewhen(deqCancel || needCancel(i)) {
       ctrlEntries(i).allocated := false.B
-      ctrlEntries(i).isVec := false.B
     }
 
     when(enqSet) {
@@ -291,8 +287,6 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   val deqAllocatedVec = VecInit(deqPtrVec.map(ptr => ctrlEntries(ptr.value).allocated))
   val deqReqNumVec = VecInit(deqPtrVec.map(ptr => dataEntries(ptr.value).reqNum.asUInt))
   val retireBaseVec = VecInit((0 until CommitWidth).map(i => isBefore(deqRobIdxVec(i), robHeadPtr) && deqAllocatedVec(i)))
-  val deqMbCommitVec = VecInit(deqPtrVec.map(ptr => ctrlEntries(ptr.value).vecMbCommit))
-  val mbCommitVec = VecInit((0 until CommitWidth).map(i => (deqRobIdxVec(i) === robHeadPtr) && deqMbCommitVec(i) && deqAllocatedVec(i)))
   val retireCount = PopCount(retireVec)
   val preCommitRelease = WireInit(VecInit(Seq.fill(EnsbufferWidth)(false.B)))
   val retireCarryVec = Wire(Vec(CommitWidth, Bool()))
@@ -300,9 +294,9 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   for (i <- 0 until CommitWidth) {
     val releaseHit = if (i < EnsbufferWidth) preCommitRelease(i) else false.B
     if (i == 0) {
-      retireCarryVec(i) := (retireBaseVec(i) || mbCommitVec(i)) || releaseHit
+      retireCarryVec(i) := retireBaseVec(i) || releaseHit
     } else {
-      retireCarryVec(i) := ((retireBaseVec(i) || mbCommitVec(i)) && retireCarryVec(i - 1)) || releaseHit
+      retireCarryVec(i) := (retireBaseVec(i) && retireCarryVec(i - 1)) || releaseHit
     }
     retireVec(i) := retireCarryVec(i)
   }
@@ -319,8 +313,7 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
 
   // precommit store, it will be write to sbuffer before rob retire.
   val preCommitEntry = ctrlEntries(preCommitPtr.value)
-  val preCommitMoveValid = dataEntries(preCommitPtr.value).robIdx === robHeadPtr &&
-    preCommitEntry.allocated && (!preCommitEntry.isVec || preCommitEntry.vecMbCommit)
+  val preCommitMoveValid = dataEntries(preCommitPtr.value).robIdx === robHeadPtr && preCommitEntry.allocated
 
   val preCommitPtrNext = WireInit(preCommitPtr)
   when(redirectReg.valid) { // redirect next cycle update preCommitPtr
diff --git a/src/main/scala/xiangshan/mem/prefetch/PrefetcherWrapper.scala b/src/main/scala/xiangshan/mem/prefetch/PrefetcherWrapper.scala
index a8a9c73983c..82052ea3231 100644
--- a/src/main/scala/xiangshan/mem/prefetch/PrefetcherWrapper.scala
+++ b/src/main/scala/xiangshan/mem/prefetch/PrefetcherWrapper.scala
@@ -104,9 +104,6 @@ class PrefetcherWrapper(implicit p: Parameters) extends PrefetchModule {
     // TODO: l2_pf degree control internally
   })
 
-  def isLoadAccess(uop: DynInst): Bool = FuType.isLoad(uop.fuType) || FuType.isVLoad(uop.fuType)
-  def isStoreAccess(uop: DynInst): Bool = FuType.isStore(uop.fuType)
-
   val hartId = p(XSCoreParamsKey).HartId
   val l1D_pf_enable = RegNextN(io.pfCtrlFromCSR.l1D_pf_enable, 2, Some(true.B))
   val pf_train_on_hit = RegNextN(io.pfCtrlFromCSR.l1D_pf_train_on_hit, 2, Some(true.B))
```
