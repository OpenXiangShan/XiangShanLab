# Commit Log
- Issue: #6531
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6531
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6531
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6531
- Changed files: 21
- Additions: 116
- Deletions: 941

## Files
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/Region.scala`
- `src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala`
- `src/main/scala/xiangshan/backend/dispatch/Dispatch.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnit.scala`
- `src/main/scala/xiangshan/backend/fu/FuConfig.scala`
- `src/main/scala/xiangshan/backend/fu/FuncUnit.scala`
- `src/main/scala/xiangshan/backend/fu/vector/Bundles.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VFALU.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VFDivSqrt.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VFMA.scala`
- `src/main/scala/xiangshan/backend/issue/EntryBundles.scala`
- `src/main/scala/xiangshan/backend/issue/IssueQueue.scala`
- `src/main/scala/xiangshan/backend/rob/RobBundles.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`
- `src/main/scala/xiangshan/backend/vector/fu/VecFunc.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 131bf687683..1e6b1e3eb31 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -172,7 +172,6 @@ object Bundles {
     val canRobCompress = Bool()
     val selImm = SelImm()
     val imm = UInt(32.W)
-    val vpu = new VPUCtrlSignals
     val frm = Frm()
     val vm = Bool()
     val vtype = VType()
@@ -256,7 +255,6 @@ object Bundles {
     val flushPipe = Bool() // This inst will flush all the pipe when commit, like exception but can commit
     val selImm = SelImm()
     val imm = UInt(32.W)
-    val vpu = new VPUCtrlSignals
     val frm = Frm()
     val vm = Bool()
     val vlsInstr = Bool()
@@ -386,7 +384,6 @@ object Bundles {
     val vlWen = Bool()
     val selImm = SelImm()
     val imm = UInt(32.W)
-    val vpu = new VPUCtrlSignals
     val fflagsWen = Bool()
     val uopIdx = UopIdx()
     val lastUop = Bool()
@@ -453,11 +450,10 @@ object Bundles {
     val vlWen    = Option.when(params.needVlWen )(Bool())
     val selImm   = Option.when(params.needImm)(SelImm())
     val imm      = Option.when(params.needImm)(UInt(32.W))
-    val vpu      = Option.when(params.inVfSchd)(new VPUCtrlSignals)
     val frm      = Option.when(params.needSrcFrm)(Frm())
     val vm       = Option.when(params.readV0Rf)(Bool())
     val oldVType = Option.when(params.writeVType)(VType())
-    val vtype    = Option.when(params.readVlRf)(VType())
+    val vtype    = Option.when(params.readVlRf || params.inVfSchd)(VType())
     val fflagsWen  = Option.when(params.writeFflags)(Bool())
     val uopIdx   = Option.when(params.inVfSchd || params.isMemAddrIQ)(UopIdx())
     val lastUop  = Option.when(params.inVfSchd || params.isMemAddrIQ)(Bool())
@@ -502,10 +498,10 @@ object Bundles {
     val fuOpType = Opcode()
     val selImm   = Option.when(params.needImm)(SelImm())
     val imm      = Option.when(params.needImm)(UInt((params.deqImmTypesMaxLen).W))
-    val vpu      = Option.when(params.inVfSchd)(new VPUCtrlSignals)
+    val vm       = Option.when(params.inVfSchd)(Bool())
     val frm      = Option.when(params.needSrcFrm)(Frm())
     val oldVType = Option.when(params.writeVType)(VType())
-    val vtype    = Option.when(params.readVlRf)(VType())
+    val vtype    = Option.when(params.readVlRf || params.inVfSchd)(VType())
     val fflagsWen = Option.when(params.writeFflags)(Bool())
     val uopIdx   = Option.when(params.inVfSchd)(UopIdx())
     val lastUop  = Option.when(params.inVfSchd)(Bool())
@@ -533,7 +529,8 @@ object Bundles {
     val selImm   = Option.when(params.needImm)(SelImm())
     val imm      = Option.when(params.needImm)(UInt((params.deqImmTypesMaxLen).W))
     val frm      = Option.when(params.needSrcFrm)(Frm())
-    val vpu      = Option.when(params.issueBlockParam.inVfSchd)(new VPUCtrlSignals)
+    val vm       = Option.when(params.issueBlockParam.inVfSchd)(Bool())
+    val vtype    = Option.when(params.readVlRf)(VType())
     val fflagsWen = Option.when(params.writeFflags)(Bool())
     val uopIdx   = Option.when(params.issueBlockParam.inVfSchd)(UopIdx())
     val lastUop  = Option.when(params.issueBlockParam.inVfSchd)(Bool())
@@ -628,7 +625,6 @@ object Bundles {
     val fusionNum       = UInt(2.W)
     val selImm          = SelImm()
     val imm             = UInt(32.W)
-    val vpu             = new VPUCtrlSignals
     val frm             = Frm()
     val oldVType        = VType()
     val vtype           = VType()
@@ -879,78 +875,6 @@ object Bundles {
     val og1Cancel = Bool()
   }
 
-  class VPUCtrlSignals(implicit p: Parameters) extends XSBundle {
-    // vtype
-    val vill      = Bool()
-    val vma       = Bool()    // 1: agnostic, 0: undisturbed
-    val vta       = Bool()    // 1: agnostic, 0: undisturbed
-    val vsew      = VSew()
-    val vlmul     = VLmul()   // 1/8~8      --> -3~3
-
-    val vm        = Bool()    // 0: need v0.t
-    val vstart    = Vl()
-
-    // float rounding mode
-    val frm       = Frm()
-    // scalar float instr and vector float reduction
-    val fpu       = Fpu()
-    // vector fix int rounding mode
-    val vxrm      = Vxrm()
-    // vector uop index, exclude other non-vector uop
-    val vuopIdx   = UopIdx()
-    val lastUop   = Bool()
-    // maybe used if data dependancy
-    val vmask     = UInt(V0Data().dataWidth.W)
-    val vl        = Vl()
-
-    // vector load/store
-    val nf        = Nf()
-    val veew      = VEew()
-
-    val isReverse = Bool() // vrsub, vrdiv
-    val isExt     = Bool()
-    val isNarrow  = Bool()
-    val isDstMask = Bool() // vvm, vvvm, mmm
-    val isOpMask  = Bool() // vmand, vmnand
-    val isMove    = Bool() // vmv.s.x, vmv.v.v, vmv.v.x, vmv.v.i
-
-    val isDependOldVd = Bool() // some instruction's computation depends on oldvd
-    val isWritePartVd = Bool() // some instruction's computation writes part of vd, such as vredsum
-
-    val isVleff = Bool() // vleff
-
-    val maskVecGen = UInt((V0Data().dataWidth / 8).W)
-    val sew8  = Bool()
-    val sew16 = Bool()
-    val sew32 = Bool()
-    val sew64 = Bool()
-
-    def vtype: VType = {
-      val res = Wire(VType())
-      res.illegal := this.vill
-      res.vma     := this.vma
-      res.vta     := this.vta
-      res.vsew    := this.vsew
-      res.vlmul   := this.vlmul
-      res
-    }
-
-    def vconfig: VConfig = {
-      val res = Wire(VConfig())
-      res.vtype := this.vtype
-      res.vl    := this.vl
-      res
-    }
-
-    def connectVType(source: VType): Unit = {
-      this.vill  := source.illegal
-      this.vma   := source.vma
-      this.vta   := source.vta
-      this.vsew  := source.vsew
-      this.vlmul := source.vlmul
-    }
-  }
-
   // [IssueQueue]--> DataPath
   class Og0InUop(
                                   val iqParams: IssueBlockParams,
@@ -1020,7 +944,9 @@ object Bundles {
     val selImm         = Option.when(exuParams.needImm)(SelImm())
     val imm            = Option.when(exuParams.needImm)(UInt(exuParams.deqImmTypesMaxLen.W))
     val frm            = Option.when(exuParams.needSrcFrm)(Frm())
-    val vpu      = Option.when(iqParams.inVfSchd)(new VPUCtrlSignals)
+    val vm       = Option.when(iqParams.inVfSchd)(Bool())
+    val uopIdx   = Option.when(iqParams.inVfSchd)(UopIdx())
+    val lastUop  = Option.when(iqParams.inVfSchd)(Bool())
     val oldVType = Option.when(exuParams.writeVType)(VType())
     val vtype    = Option.when(exuParams.readVlRf)(VType())
     val fflagsWen = Option.when(exuParams.writeFflags)(Bool())
@@ -1084,7 +1010,8 @@ object Bundles {
       this.fuOpType := 0.U
       this.selImm.foreach(_ := 0.U)
       this.imm.foreach(_ := 0.U)
-      this.vpu.foreach(_ := 0.U.asTypeOf(new VPUCtrlSignals))
+      this.uopIdx.foreach(_ := 0.U)
+      this.lastUop.foreach(_ := false.B)
       this.oldVType.foreach(_ := 0.U.asTypeOf(VType()))
       this.vtype.foreach(_ := 0.U.asTypeOf(VType()))
       this.fflagsWen.foreach(_ := false.B)
@@ -1113,7 +1040,10 @@ object Bundles {
       this.imm.foreach(_ := source.imm.get)
 
       this.frm.foreach(_ := source.frm.get)
-      this.vpu.foreach(_ := source.vpu.get)
+      this.vm.foreach(_ := source.vm.get)
+      this.uopIdx.foreach(_ := source.uopIdx.get)
+      this.lastUop.foreach(_ := source.lastUop.get)
+      this.vtype.foreach(_ := source.vtype.get)
       this.fflagsWen.foreach(_ := source.fflagsWen.get)
 
       this.rasAction.foreach(_ := source.rasAction.get)
@@ -1227,11 +1157,13 @@ object Bundles {
     val vecWen        = if (params.needVecWen)    Some(Bool())                        else None
     val v0Wen         = if (params.needV0Wen)     Some(Bool())                        else None
     val vlWen         = if (params.needVlWen)     Some(Bool())                        else None
-    val vpu           = if (params.needVPUCtrl)   Some(new VPUCtrlSignals)            else None
+    val vm            = if (params.needVPUCtrl)   Some(Bool())                        else None
+    val uopIdx        = if (params.needVPUCtrl)   Some(UopIdx())                      else None
+    val lastUop       = if (params.needVPUCtrl)   Some(Bool())                        else None
     val frm           = if (params.needSrcFrm)    Some(Frm())                         else None
     val fflagsWen     = if (params.writeFflags)   Some(Bool())                       else None
     val oldVType      = Option.when(params.writeVType)(VType())
-    val vtype         = Option.when(params.readVlRf)(VType())
+    val vtype         = Option.when(params.readVlRf || params.needVPUCtrl)(VType())
     val flushPipe     = if (params.flushPipe)     Some(Bool())                        else None
     val rasAction     = if (params.hasRasAction)  Some(BranchAttribute.RasAction())   else None
     val pc            = if (params.needPc || params.aluNeedPc)        Some(UInt(VAddrData().dataWidth.W)) else None
@@ -1277,7 +1209,10 @@ object Bundles {
       this.imm                      := source.imm.getOrElse(0.U) // sta need this, other use immInfo assign in bypassNetwork
       this.selImm                   := source.selImm.getOrElse(0.U) // sta need this, other use immInfo assign in bypassNetwork
       this.fflagsWen     .foreach(_ := source.fflagsWen.get)
-      this.vpu           .foreach(_ := source.vpu.get)
+      this.vm            .foreach(_ := source.vm.get)
+      this.uopIdx        .foreach(_ := source.uopIdx.get)
+      this.lastUop       .foreach(_ := source.lastUop.get)
+      this.vtype         .foreach(_ := source.vtype.get)
       this.frm           .foreach(_ := source.frm.get)
       this.rasAction     .foreach(_ := source.rasAction.get)
       this.storeSetHit   .foreach(_ := source.storeSetHit.get)
@@ -1318,7 +1253,7 @@ object Bundles {
       uop.ftqOffset      := this.ftqOffset.getOrElse(0.U)
       uop.perfDebugInfo  := this.perfDebugInfo.getOrElse(0.U.asTypeOf(new PerfDebugInfo))
       uop.debug_seqNum   := this.debug_seqNum.getOrElse(0.U.asTypeOf(InstSeqNum()))
-      uop.vpu            := this.vpu.getOrElse(0.U.asTypeOf(new VPUCtrlSignals))
+      uop.vtype          := this.vtype.getOrElse(0.U.asTypeOf(VType()))
       uop.frm            := this.frm.getOrElse(0.U.asTypeOf(Frm()))
       uop.isRVC          := this.isRVC.getOrElse(false.B)
       uop.rasAction      := this.rasAction.getOrElse(0.U)
@@ -1342,10 +1277,12 @@ object Bundles {
     val v0Wen          = Option.when(params.needV0Wen)(Bool())
     val vlWen          = Option.when(params.needVlWen)(Bool())
     val fflagsWen      = Option.when(params.writeFflags)(Bool())
-    val vpu            = Option.when(params.needVPUCtrl)(new VPUCtrlSignals)
+    val vm             = Option.when(params.needVPUCtrl)(Bool())
+    val uopIdx         = Option.when(params.needVPUCtrl)(UopIdx())
+    val lastUop        = Option.when(params.needVPUCtrl)(Bool())
     val frm            = Option.when(params.needSrcFrm)(Frm())
     val oldVType       = Option.when(params.writeVType)(VType())
-    val vtype          = Option.when(params.readVlRf)(VType())
+    val vtype          = Option.when(params.readVlRf || params.needVPUCtrl)(VType())
     val flushPipe      = Option.when(params.flushPipe)(Bool())
     val rasAction      = Option.when(params.hasRasAction)(BranchAttribute.RasAction())
     val isRVC          = Option.when(params.needIsRVC || params.aluNeedPc)(Bool())
@@ -1452,18 +1389,6 @@ object Bundles {
     val debug_seqNum = OptionWrapper(backendParams.debugEn, InstSeqNum())
   }
 
-class ExuOutputVLoad(val params: ExeUnitParams)(implicit val p: Parameters) extends Bundle with HasXSParameter {
-    val vpu          = new VPUCtrlSignals
-    val oldVdPsrc    = UInt(PhyRegIdxWidth.W)
-    val vdIdx        = UInt(3.W)
-    val vdIdxInField = UInt(3.W)
-    val isIndexed    = Bool()
-    val isMasked     = Bool()
-    val isStrided    = Bool()
-    val isWhole      = Bool()
-    val isVecLoad    = Bool()
-    val isVlm        = Bool()
-  }
   class ExuOutputToRob(val params: ExeUnitParams)(implicit p: Parameters) extends Bundle {
     val robIdx       = new RobPtr
     val fflags       = Option.when(params.writeFflags)(UInt(5.W))
diff --git a/src/main/scala/xiangshan/backend/Region.scala b/src/main/scala/xiangshan/backend/Region.scala
index 7aaaf2d3a6b..0e45e67349e 100644
--- a/src/main/scala/xiangshan/backend/Region.scala
+++ b/src/main/scala/xiangshan/backend/Region.scala
@@ -323,7 +323,7 @@ class Region(val params: SchdBlockParams)(implicit p: Parameters) extends XSModu
     vstdEnq.bits.srcType(0) := staEnq.bits.srcType(vstdSrcIdx)
     vstdEnq.bits.psrc(0) := staEnq.bits.psrc(vstdSrcIdx)
 
-    vstdEnq.bits.vpu.get := 0.U.asTypeOf(vstdEnq.bits.vpu.get)
+    vstdEnq.bits.vtype.foreach(_ := staEnq.bits.vtype.get)
     vstdEnq.bits.pdest := 0.U
     vstdEnq.bits.useRegCache := 0.U.asTypeOf(vstdEnq.bits.useRegCache)
     vstdEnq.bits.regCacheIdx := 0.U.asTypeOf(vstdEnq.bits.regCacheIdx)
diff --git a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
index 10922820d3c..6542f67e2d4 100644
--- a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
+++ b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
@@ -157,6 +157,8 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
       x.predTaken := source.bits.predTaken.get
     }
     sink.bits.frm.foreach(_ := source.bits.frm.get)
+    sink.bits.uopIdx.foreach(_ := source.bits.uopIdx.get)
+    sink.bits.lastUop.foreach(_ := source.bits.lastUop.get)
     sink.valid := source.valid
     source.ready := sink.ready
   }
diff --git a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
index 1d3e9b7a287..8d1b61b6648 100644
--- a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
+++ b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
@@ -382,16 +382,14 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     // 2 is type of vec
     var k = 2
     val readidx = i * idxRegTypeAll(k).size + idxRegTypeAll(k).indexOf(j)
-    val isDependOldVd = fromRename(i).bits.vpu.isDependOldVd
-    val isWritePartVd = fromRename(i).bits.vpu.isWritePartVd
-    val vta = fromRename(i).bits.vpu.vta
-    val vma = fromRename(i).bits.vpu.vma
-    val vm = fromRename(i).bits.vpu.vm
+    val vta = fromRename(i).bits.vtype.vta
+    val vma = fromRename(i).bits.vtype.vma
+    val vm = fromRename(i).bits.vm
     val vlIsVlmax = vlBusyTable.io_vl_read.vlReadInfo(i).is_vlmax
     val vlIsNonZero = vlBusyTable.io_vl_read.vlReadInfo(i).is_nonzero
-    val ignoreTail = vlIsVlmax && (vm =/= 0.U || vma) && !isWritePartVd
+    val ignoreTail = vlIsVlmax && (vm =/= 0.U || vma)
     val ignoreWhole = (vm =/= 0.U || vma) && vta
-    ignoreOldVdVec(i) := vlBusyTable.io.read(i).resp && vlIsNonZero && !isDependOldVd && (ignoreTail || ignoreWhole) && !FuType.isStore(fromRename(i).bits.fuType)
+    ignoreOldVdVec(i) := vlBusyTable.io.read(i).resp && vlIsNonZero && (ignoreTail || ignoreWhole) && !FuType.isStore(fromRename(i).bits.fuType)
     allSrcState(i)(j)(k) := Mux1H(Seq(
       SrcType.isVp(fromRename(i).bits.srcType(j)) -> (vpBusyTable.out.readResp(readidx) || ignoreOldVdVec(i)),
       SrcType.isImm(fromRename(i).bits.srcType(j)) -> SrcState.rdy,
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
index fed9d8e22c3..29f341994b5 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
@@ -194,10 +194,10 @@ class ExeUnitImp(implicit p: Parameters, val exuParams: ExeUnitParams) extends X
       sink.bits.ctrl.ftqOffset   .foreach(x => x := source.bits.ctrl.ftqOffset.get)
       sink.bits.ctrl.predictInfo .foreach(x => x := source.bits.ctrl.predictInfo.get)
       sink.bits.ctrl.fflagsWen   .foreach(x => x := source.bits.ctrl.fflagsWen.get)
-      sink.bits.ctrl.vpu         .foreach(x => x := source.bits.ctrl.vpu.get)
-      sink.bits.ctrl.vpu         .foreach(x => x.fpu.isFpToVecInst := 0.U)
-      sink.bits.ctrl.vpu         .foreach(x => x.fpu.isFP32Instr   := 0.U)
-      sink.bits.ctrl.vpu         .foreach(x => x.fpu.isFP64Instr   := 0.U)
+      sink.bits.ctrl.vm          .foreach(x => x := source.bits.ctrl.vm.get)
+      sink.bits.ctrl.uopIdx      .foreach(x => x := source.bits.ctrl.uopIdx.get)
+      sink.bits.ctrl.lastUop     .foreach(x => x := source.bits.ctrl.lastUop.get)
+      sink.bits.ctrl.vtype       .foreach(x => x := source.bits.ctrl.vtype.get)
       sink.bits.ctrl.frm         .foreach(x => x := source.bits.ctrl.frm.get)
       sink.bits.ctrl.oldVType    .foreach(x => x := source.bits.ctrl.oldVType.get)
       sink.bits.perfDebugInfo    .foreach(_ := source.bits.perfDebugInfo.get)
@@ -229,11 +229,10 @@ class ExeUnitImp(implicit p: Parameters, val exuParams: ExeUnitParams) extends X
       sink.ftqOffset.foreach(  x => x := source.ctrl.ftqOffset.get)
       sink.predictInfo.foreach(x => x := source.ctrl.predictInfo.get)
       sink.fflagsWen.foreach(x => x := source.ctrl.fflagsWen.get)
-      sink.vpu.foreach(x => x := source.ctrl.vpu.get)
-      sink.vpu.foreach(x => x.fpu.isFpToVecInst := 0.U)
-      sink.vpu.foreach(x => x.fpu.isFP32Instr := 0.U)
-      sink.vpu.foreach(x => x.fpu.isFP64Instr := 0.U)
-      sink.vpu.foreach(x => x.maskVecGen := 0.U)
+      sink.vm.foreach(x => x := source.ctrl.vm.get)
+      sink.uopIdx.foreach(x => x := source.ctrl.uopIdx.get)
+      sink.lastUop.foreach(x => x := source.ctrl.lastUop.get)
+      sink.vtype.foreach(x => x := source.ctrl.vtype.get)
       sink.oldVType.foreach(x => x := source.ctrl.oldVType.get)
       sink.frm.foreach(_ := source.ctrl.frm.get)
       val sinkData = fu.io.in.bits.dataPipe.get(i)
diff --git a/src/main/scala/xiangshan/backend/fu/FuConfig.scala b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
index 2ac2747348a..47d455dee50 100644
--- a/src/main/scala/xiangshan/backend/fu/FuConfig.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
@@ -664,7 +664,7 @@ object FuConfig {
   val VfaluCfg = FuConfig (
     name = "vfalu",
     fuType = FuType.vfalu,
-    fuGen = (p: Parameters, cfg: FuConfig) => Module(new VFAlu(cfg)(p).suggestName("Vfalu")),
+    fuGen = null,
     srcData = Seq(
       Seq(VecData(), VecData(), VecData()), // vs1, vs2, vd_old
     ),
@@ -687,7 +687,7 @@ object FuConfig {
   val VfmaCfg = FuConfig (
     name = "vfma",
     fuType = FuType.vfma,
-    fuGen = (p: Parameters, cfg: FuConfig) => Module(new VFMA(cfg)(p).suggestName("Vfma")),
+    fuGen = null,
     srcData = Seq(
       Seq(VecData(), VecData(), VecData()), // vs1, vs2, vd_old
     ),
diff --git a/src/main/scala/xiangshan/backend/fu/FuncUnit.scala b/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
index 9f439b93a2d..31732e1e692 100644
--- a/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
@@ -6,7 +6,7 @@ import chisel3.util._
 import utility._
 import utils.OptionWrapper
 import xiangshan._
-import xiangshan.backend.Bundles.VPUCtrlSignals
+import xiangshan.backend.Bundles.UopIdx
 import xiangshan.backend.rob.RobPtr
 import xiangshan.frontend.ftq.FtqPtr
 import xiangshan.backend.datapath.DataConfig._
@@ -68,7 +68,10 @@ class FuncUnitCtrlInput(cfg: FuConfig)(implicit p: Parameters) extends XSBundle
   })
   val frm         = Option.when(cfg.needInstFrm)(Frm())
   val fflagsWen   = OptionWrapper(cfg.writeFflags, Bool())
-  val vpu         = OptionWrapper(cfg.needVecCtrl, new VPUCtrlSignals)
+  val vm          = OptionWrapper(cfg.needVecCtrl, Bool())
+  val uopIdx      = OptionWrapper(cfg.needVecCtrl, UopIdx())
+  val lastUop     = OptionWrapper(cfg.needVecCtrl, Bool())
+  val vtype       = OptionWrapper(cfg.needVecCtrl, VType())
   val oldVType    = Option.when(cfg.writeVType)(VType())
 }
 
@@ -88,7 +91,10 @@ class FuncUnitCtrlOutput(cfg: FuConfig)(implicit p: Parameters) extends XSBundle
   val replay        = OptionWrapper(cfg.replayInst, Bool())
   val isRVC         = OptionWrapper(cfg.hasIsRVC, Bool())
   val fflagsWen     = OptionWrapper(cfg.writeFflags, Bool())
-  val vpu           = OptionWrapper(cfg.needVecCtrl, new VPUCtrlSignals)
+  val vm            = OptionWrapper(cfg.needVecCtrl, Bool())
+  val uopIdx        = OptionWrapper(cfg.needVecCtrl, UopIdx())
+  val lastUop       = OptionWrapper(cfg.needVecCtrl, Bool())
+  val vtype         = OptionWrapper(cfg.needVecCtrl, VType())
 }
 
 class FuncUnitDataInput(cfg: FuConfig)(implicit p: Parameters) extends XSBundle {
@@ -165,7 +171,10 @@ abstract class FuncUnit(val cfg: FuConfig)(implicit p: Parameters) extends XSMod
     // io.out.bits.ctrl.flushPipe should be connected in fu
     io.out.bits.ctrl.isRVC.foreach(_ := RegEnable(io.in.bits.ctrl.isRVC.get, io.in.fire))
     io.out.bits.ctrl.fflagsWen.foreach(_ := RegEnable(io.in.bits.ctrl.fflagsWen.get, io.in.fire))
-    io.out.bits.ctrl.vpu      .foreach(_ := RegEnable(io.in.bits.ctrl.vpu.get, io.in.fire))
+    io.out.bits.ctrl.vm       .foreach(_ := RegEnable(io.in.bits.ctrl.vm.get, io.in.fire))
+    io.out.bits.ctrl.uopIdx   .foreach(_ := RegEnable(io.in.bits.ctrl.uopIdx.get, io.in.fire))
+    io.out.bits.ctrl.lastUop  .foreach(_ := RegEnable(io.in.bits.ctrl.lastUop.get, io.in.fire))
+    io.out.bits.ctrl.vtype    .foreach(_ := RegEnable(io.in.bits.ctrl.vtype.get, io.in.fire))
     io.out.bits.perfDebugInfo.foreach(_ := RegEnable(io.in.bits.perfDebugInfo.get, io.in.fire))
     io.out.bits.debug_seqNum.foreach(_ := RegEnable(io.in.bits.debug_seqNum.get, io.in.fire))
   }
@@ -182,7 +191,10 @@ abstract class FuncUnit(val cfg: FuConfig)(implicit p: Parameters) extends XSMod
     // io.out.bits.ctrl.flushPipe should be connected in fu
     io.out.bits.ctrl.isRVC.foreach(_ := DataHoldBypass(io.in.bits.ctrl.isRVC.get, io.in.fire))
     io.out.bits.ctrl.fflagsWen.foreach(_ := DataHoldBypass(io.in.bits.ctrl.fflagsWen.get, io.in.fire))
-    io.out.bits.ctrl.vpu.foreach(_ := DataHoldBypass(io.in.bits.ctrl.vpu.get, io.in.fire))
+    io.out.bits.ctrl.vm.foreach(_ := DataHoldBypass(io.in.bits.ctrl.vm.get, io.in.fire))
+    io.out.bits.ctrl.uopIdx.foreach(_ := DataHoldBypass(io.in.bits.ctrl.uopIdx.get, io.in.fire))
+    io.out.bits.ctrl.lastUop.foreach(_ := DataHoldBypass(io.in.bits.ctrl.lastUop.get, io.in.fire))
+    io.out.bits.ctrl.vtype.foreach(_ := DataHoldBypass(io.in.bits.ctrl.vtype.get, io.in.fire))
     io.out.bits.perfDebugInfo.foreach(_ := DataHoldBypass(io.in.bits.perfDebugInfo.get, io.in.fire))
     io.out.bits.debug_seqNum.foreach(_ := DataHoldBypass(io.in.bits.debug_seqNum.get, io.in.fire))
   }
@@ -199,7 +211,10 @@ abstract class FuncUnit(val cfg: FuConfig)(implicit p: Parameters) extends XSMod
     // io.out.bits.ctrl.flushPipe should be connected in fu
     io.out.bits.ctrl.isRVC.foreach(_ := io.in.bits.ctrl.isRVC.get)
     io.out.bits.ctrl.fflagsWen.foreach(_ := io.in.bits.ctrl.fflagsWen.get)
-    io.out.bits.ctrl.vpu.foreach(_ := io.in.bits.ctrl.vpu.get)
+    io.out.bits.ctrl.vm.foreach(_ := io.in.bits.ctrl.vm.get)
+    io.out.bits.ctrl.uopIdx.foreach(_ := io.in.bits.ctrl.uopIdx.get)
+    io.out.bits.ctrl.lastUop.foreach(_ := io.in.bits.ctrl.lastUop.get)
+    io.out.bits.ctrl.vtype.foreach(_ := io.in.bits.ctrl.vtype.get)
     io.out.bits.perfDebugInfo.foreach(_ := io.in.bits.perfDebugInfo.get)
     io.out.bits.debug_seqNum.foreach(_ := io.in.bits.debug_seqNum.get)
   }
@@ -294,20 +309,12 @@ trait HasPipelineReg { this: FuncUnit =>
   io.out.bits.ctrl.v0Wen.foreach(_ := ctrlVec.last.v0Wen.get)
   io.out.bits.ctrl.vlWen.foreach(_ := ctrlVec.last.vlWen.get)
   io.out.bits.ctrl.fflagsWen.foreach(_ := ctrlVec.last.fflagsWen.get)
-  io.out.bits.ctrl.vpu.foreach(_ := ctrlVec.last.vpu.get)
+  io.out.bits.ctrl.vm.foreach(_ := ctrlVec.last.vm.get)
+  io.out.bits.ctrl.uopIdx.foreach(_ := ctrlVec.last.uopIdx.get)
+  io.out.bits.ctrl.lastUop.foreach(_ := ctrlVec.last.lastUop.get)
   io.out.bits.perfDebugInfo.foreach(_ := fixPerfVec.last.get)
   io.out.bits.debug_seqNum.foreach(_ := fixSeqNumVec.last.get)
 
-  // vstart illegal
-  if (cfg.exceptionOut.nonEmpty) {
-    val outVstart = ctrlVec.last.vpu.get.vstart
-    val vstartIllegal = outVstart =/= 0.U
-    io.out.bits.ctrl.exceptionVec.zeroInit()
-    require(cfg.exceptionOut.contains(ExceptionNO.illegalInstr),
-      "HasPipelineReg trait with non-empty excptionOut must have illegal instruction exception output")
-    io.out.bits.ctrl.exceptionVec(ExceptionNO.illegalInstr) := vstartIllegal
-  }
-
   def regEnable(i: Int): Bool = validVec(i - 1) && rdyVec(i - 1)
 
   def PipelineReg[TT <: Data](i: Int)(next: TT) = {
diff --git a/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala b/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala
index eb684a3f138..32b28c70be7 100644
--- a/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala
@@ -226,19 +226,6 @@ object Bundles {
     def width(implicit p: Parameters) = log2Up(p(XSCoreParamsKey).maxElemPerVreg) + 1
   }
 
-  class Fpu extends Bundle{
-    val isFpToVecInst = Bool()
-    val isFP32Instr   = Bool()
-    val isFP64Instr   = Bool()
-    val isReduction   = Bool()
-    val isFoldTo1_2   = Bool()
-    val isFoldTo1_4   = Bool()
-    val isFoldTo1_8   = Bool()
-  }
-  object Fpu {
-    def apply() = new Fpu
-  }
-
   object Vlmax extends NamedUInt(3) {
     def apply(vsew: UInt, vlmul: UInt, elen: Int): ValidIO[UInt] = {
       val vsewMinusVlmul = (vsew -& vlmul).asSInt
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala b/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala
index a4409ab11b1..cf8d7888334 100644
--- a/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala
@@ -21,14 +21,14 @@ class VecNonPipedFuncUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUni
   protected val outCtrl     = DataHoldBypass(io.in.bits.ctrl, io.in.fire)
   protected val outData     = DataHoldBypass(io.in.bits.data, io.in.fire)
 
-  protected val outVecCtrl  = outCtrl.vpu.get
-  protected val outVm       = outVecCtrl.vm
+  protected val outVType    = outCtrl.vtype.get
+  protected val outVm       = outCtrl.vm.get
+  protected val outUopIdx   = outCtrl.uopIdx.get
 
   // vadc.vv, vsbc.vv need this
   protected val outNeedClearMask: Bool = VIAluOpcodes.isPredicateAlwaysTrue(outCtrl.fuOpType)
 
   protected val outVl       = outData.vl.get
-  protected val outVstart   = outVecCtrl.vstart
   protected val outOldVd    = outData.src(2)
   // There is no difference between control-dependency or data-dependency for function unit,
   // but spliting these in ctrl or data bundles is easy to coding.
@@ -41,15 +41,5 @@ class VecNonPipedFuncUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUni
     )
   }
 
-  // vstart illegal
-  if (cfg.exceptionOut.nonEmpty) {
-    val outVstart = outCtrl.vpu.get.vstart
-    val vstartIllegal = outVstart =/= 0.U
-    io.out.bits.ctrl.exceptionVec.zeroInit()
-    require(cfg.exceptionOut.contains(ExceptionNO.illegalInstr),
-      "VecNonPipedFuncUnit with non-empty excptionOut must have illegal instruction exception output")
-    io.out.bits.ctrl.exceptionVec(ExceptionNO.illegalInstr) := vstartIllegal
-  }
-
   connectNonPipedCtrlSingal
 }
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala b/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala
index fa148d8c344..7bb82a4b223 100644
--- a/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala
@@ -11,36 +11,21 @@ import yunsuan.vector.Common._
 trait VecFuncUnitAlias { this: FuncUnit =>
   protected val inCtrl  = io.in.bits.ctrl
   protected val inData  = io.in.bits.data
-  protected val vecCtrl = inCtrl.vpu.get
+  protected val vtype   = inCtrl.vtype.get
 
-  protected val vill    = vecCtrl.vill
-  protected val vma     = vecCtrl.vma
-  protected val vta     = vecCtrl.vta
-  protected val vsew    = vecCtrl.vsew
-  protected val vlmul   = vecCtrl.vlmul
-  protected val vm      = vecCtrl.vm
-  protected val vstart  = vecCtrl.vstart
+  protected val vma     = vtype.vma
+  protected val vta     = vtype.vta
+  protected val vsew    = vtype.vsew
+  protected val vlmul   = vtype.vlmul
+  protected val vm      = inCtrl.vm.get
 
   protected val frm     = io.frm.getOrElse(0.U.asTypeOf(Frm()))
   protected val vxrm    = io.vxrm.getOrElse(0.U(2.W))
   protected val rm      = frm
-  protected val vuopIdx = vecCtrl.vuopIdx
+  protected val vuopIdx = inCtrl.uopIdx.get
   protected val nf      = 0.U  // No need to handle nf in vector arith unit
 
   protected val fuOpType  = inCtrl.fuOpType
-  protected val isNarrow  = vecCtrl.isNarrow
-  protected val isExt     = vecCtrl.isExt
-  protected val isDstMask = vecCtrl.isDstMask
-  protected val isMove    = vecCtrl.isMove
-  // swap vs1 and vs2, used by vrsub, etc
-  protected val isReverse = vecCtrl.isReverse
-
-  protected val sew8  = vecCtrl.sew8
-  protected val sew16 = vecCtrl.sew16
-  protected val sew32 = vecCtrl.sew32
-  protected val sew64 = vecCtrl.sew64
-  protected val maskVecGen = vecCtrl.maskVecGen
-
   protected val allMaskTrue = VecInit(Seq.fill(VLEN)(true.B)).asUInt
   protected val allMaskFalse = VecInit(Seq.fill(VLEN)(false.B)).asUInt
 
@@ -70,16 +55,16 @@ class VecPipedFuncUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(c
   protected val outCtrl     = ctrlVec(cfg.latency.orginLatencyVal.get)
   protected val outData     = dataVec(cfg.latency.orginLatencyVal.get)
 
-  protected val outVecCtrl  = outCtrl.vpu.get
-  protected val outVm       = outVecCtrl.vm
+  protected val outVType    = outCtrl.vtype.get
+  protected val outVm       = outCtrl.vm.get
+  protected val outUopIdx   = outCtrl.uopIdx.get
 
   // vadc.vv, vsbc.vv need this
   protected val outNeedClearMask: Bool = if(cfg == VialuCfg) VIAluOpcodes.isPredicateAlwaysTrue(outCtrl.fuOpType) else false.B
   protected val outVl       = outData.vl.get
-  protected val outVstart   = outVecCtrl.vstart
   protected val outOldVd    = outData.src(2)
-  protected val outVlmul    = outCtrl.vpu.get.vlmul
-  protected val outLastUop  = outCtrl.vpu.get.lastUop
+  protected val outVlmul    = outVType.vlmul
+  protected val outLastUop  = outCtrl.lastUop.get
   // There is no difference between control-dependency or data-dependency for function unit,
   // but spliting these in ctrl or data bundles is easy to coding.
   protected val outSrcMask: UInt = {
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VFALU.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VFALU.scala
deleted file mode 100644
index 8a4a298e930..00000000000
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VFALU.scala
+++ /dev/null
@@ -1,510 +0,0 @@
-package xiangshan.backend.fu.wrapper
-
-import org.chipsalliance.cde.config.Parameters
-import chisel3._
-import chisel3.util._
-import xiangshan.backend.fu.FuConfig
-import xiangshan.backend.fu.vector.Bundles.{VLmul, VSew}
-import xiangshan.backend.fu.vector.utils.VecDataSplitModule
-import xiangshan.backend.fu.vector.{Mgu, Mgtu, VecInfo, VecPipedFuncUnit}
-import xiangshan.ExceptionNO
-import yunsuan.encoding.Opcode.Opcodes.{VFMiscOpcode, VFMacOpcode, VFRedOpcode}
-import yunsuan.vector.{LZD, VectorFloatAdder}
-
-class VFAlu(cfg: FuConfig)(implicit p: Parameters) extends VecPipedFuncUnit(cfg) {
-  // params alias
-  private val dataWidth = cfg.destDataBits
-  private val dataWidthOfDataModule = 64
-  private val numVecModule = dataWidth / dataWidthOfDataModule
-
-  private def isVectorMisc(op: UInt): Bool = VFMiscOpcode.isVfCompare(op) || VFMiscOpcode.isFclass(op)
-
-  // io alias
-  private implicit val opcode: UInt = fuOpType
-  private val resWiden = VFMacOpcode.isResWiden(opcode)
-  private val opbWiden = VFMacOpcode.isOpbWiden(opcode)
-  private val inIsVfRedOrdered = VFRedOpcode.isVfRedOrdered(opcode)
-  private val inIsVfWRedOrdered = VFRedOpcode.isVfWRedOrdered(opcode)
-
-  // modules
-  private val vfalus = Seq.fill(numVecModule)(Module(new VectorFloatAdder))
-  private val vs2Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
-  private val vs1Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
-  private val oldVdSplit  = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
-  private val mgu = Module(new Mgu(dataWidth))
-  private val mgtu = Module(new Mgtu(dataWidth))
-
-  /**
-    * In connection of [[vs2Split]], [[vs1Split]] and [[oldVdSplit]]
-    */
-  vs2Split.io.inVecData := vs2
-  vs1Split.io.inVecData := vs1
-  oldVdSplit.io.inVecData := oldVd
-
-  /**
-    * [[vfalus]]'s in connection
-    */
-  // Vec(vs2(31,0), vs2(63,32), vs2(95,64), vs2(127,96)) ==>
-  // Vec(
-  //   Cat(vs2(95,64),  vs2(31,0)),
-  //   Cat(vs2(127,96), vs2(63,32)),
-  // )
-  private val resultData = Wire(Vec(numVecModule,UInt(dataWidthOfDataModule.W)))
-  private val fflagsData = Wire(Vec(numVecModule,UInt(20.W)))
-  private val srcMaskRShiftForReduction = Wire(UInt((8 * numVecModule).W))
-  // for reduction
-  val isFirstGroupUop = vuopIdx === 0.U ||
-    (vuopIdx === 1.U && (vlmul === VLmul.m4 || vlmul === VLmul.m8)) ||
-    ((vuopIdx === 2.U || vuopIdx === 3.U) && vlmul === VLmul.m8)
-  val maskRshiftWidthForReduction = Wire(UInt(6.W))
-  maskRshiftWidthForReduction := Mux(inIsVfRedOrdered,
-    vuopIdx,
-    Mux1H(Seq(
-      (vsew === VSew.e16) -> (vuopIdx(1, 0) << 4),
-      (vsew === VSew.e32) -> (vuopIdx(1, 0) << 3),
-      (vsew === VSew.e64) -> (vuopIdx(1, 0) << 2),
-    ))
-  )
-  val vlMaskForReduction = (~(Fill(VLEN, 1.U) << vl)).asUInt
-  srcMaskRShiftForReduction := ((srcMask & vlMaskForReduction) >> maskRshiftWidthForReduction)(8 * numVecModule - 1, 0)
-  val existMask = (srcMask & vlMaskForReduction).orR
-  val existMaskReg = RegEnable(existMask, io.in.fire)
-
-
-  def genMaskForReduction(inmask: UInt, sew: UInt, i: Int): UInt = {
-    val f64MaskNum = dataWidth / 64 * 2
-    val f32MaskNum = dataWidth / 32 * 2
-    val f16MaskNum = dataWidth / 16 * 2
-    val f64Mask = inmask(f64MaskNum - 1, 0)
-    val f32Mask = inmask(f32MaskNum - 1, 0)
-    val f16Mask = inmask(f16MaskNum - 1, 0)
-    // vs2 reordered, so mask use high bits
-    val f64FirstFoldMaskUnorder = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> Cat(0.U(3.W), f64Mask(0), 0.U(3.W), f64Mask(1)),
-      )
-    )
-    val f64FirstFoldMaskOrder = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> Cat(0.U(3.W), f64Mask(1), 0.U(3.W), f64Mask(0))
-      )
-    )
-    val f32FirstFoldMaskUnorder = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> Cat(0.U(2.W), f32Mask(1), f32Mask(0), 0.U(2.W), f32Mask(3), f32Mask(2)),
-        vecCtrl.fpu.isFoldTo1_4 -> Cat(0.U(3.W), f32Mask(0), 0.U(3.W), f32Mask(1)),
-      )
-    )
-    val f32FirstFoldMaskOrder = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> Cat(0.U(2.W), f32Mask(3), f32Mask(2), 0.U(2.W), f32Mask(1), f32Mask(0)),
-        vecCtrl.fpu.isFoldTo1_4 -> Cat(0.U(3.W), f32Mask(1), 0.U(3.W), f32Mask(0)),
-      )
-    )
-    val f16FirstFoldMaskUnorder = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> Cat(f16Mask(3,0), f16Mask(7,4)),
-        vecCtrl.fpu.isFoldTo1_4 -> Cat(0.U(2.W), f16Mask(1), f16Mask(0), 0.U(2.W), f16Mask(3), f16Mask(2)),
-        vecCtrl.fpu.isFoldTo1_8 -> Cat(0.U(3.W), f16Mask(0), 0.U(3.W), f16Mask(1)),
-      )
-    )
-    val f16FirstFoldMaskOrder = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> Cat(f16Mask(7,4), f16Mask(3,0)),
-        vecCtrl.fpu.isFoldTo1_4 -> Cat(0.U(2.W), f16Mask(3), f16Mask(2), 0.U(2.W), f16Mask(1), f16Mask(0)),
-        vecCtrl.fpu.isFoldTo1_8 -> Cat(0.U(3.W), f16Mask(1), 0.U(3.W), f16Mask(0)),
-      )
-    )
-    val f64FoldMask = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> "b00010001".U,
-      )
-    )
-    val f32FoldMask = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> "b00110011".U,
-        vecCtrl.fpu.isFoldTo1_4 -> "b00010001".U,
-      )
-    )
-    val f16FoldMask = Mux1H(
-      Seq(
-        vecCtrl.fpu.isFoldTo1_2 -> "b11111111".U,
-        vecCtrl.fpu.isFoldTo1_4 -> "b00110011".U,
-        vecCtrl.fpu.isFoldTo1_8 -> "b00010001".U,
-      )
-    )
-    // low 4 bits for vs2(fp_a), high 4 bits for vs1(fp_b),
-    val isFold = vecCtrl.fpu.isFoldTo1_2 || vecCtrl.fpu.isFoldTo1_4 || vecCtrl.fpu.isFoldTo1_8
-    val f64FirstNotFoldMask = Cat(0.U(3.W), f64Mask(i + 2), 0.U(3.W), f64Mask(i))
-    val f32FirstNotFoldMask = Cat(0.U(2.W), f32Mask(i * 2 + 5, i * 2 + 4), 0.U(2.W), Cat(f32Mask(i * 2 + 1, i * 2)))
-    val f16FirstNotFoldMask = Cat(f16Mask(i * 4 + 11, i * 4 + 8), f16Mask(i * 4 + 3, i * 4))
-    val f64MaskI = Mux(inIsVfRedOrdered,
-      Mux(isFold, f64FirstFoldMaskOrder, f64FirstNotFoldMask),
-      Mux(isFirstGroupUop,
-        Mux(isFold, f64FirstFoldMaskUnorder, f64FirstNotFoldMask),
-        Mux(isFold, f64FoldMask, Fill(8, 1.U))))
-    val f32MaskI = Mux(inIsVfRedOrdered,
-      Mux(isFold, f32FirstFoldMaskOrder, f32FirstNotFoldMask),
-      Mux(isFirstGroupUop,
-        Mux(isFold, f32FirstFoldMaskUnorder, f32FirstNotFoldMask),
-        Mux(isFold, f32FoldMask, Fill(8, 1.U))))
-    val f16MaskI = Mux(inIsVfRedOrdered,
-      Mux(isFold, f16FirstFoldMaskOrder, f16FirstNotFoldMask),
-      Mux(isFirstGroupUop,
-        Mux(isFold, f16FirstFoldMaskUnorder, f16FirstNotFoldMask),
-        Mux(isFold, f16FoldMask, Fill(8, 1.U))))
-    val outMask = Mux1H(
-      Seq(
-        (sew === 3.U) -> f64MaskI,
-        (sew === 2.U) -> f32MaskI,
-        (sew === 1.U) -> f16MaskI,
-      )
-    )
-    Mux(inIsVfRedOrdered, outMask(0), outMask)
-  }
-  def genMaskForMerge(inmask:UInt, sew:UInt, i:Int): UInt = {
-    val f64MaskNum = dataWidth / 64
-    val f32MaskNum = dataWidth / 32
-    val f16MaskNum = dataWidth / 16
-    val f64Mask = inmask(f64MaskNum-1,0)
-    val f32Mask = inmask(f32MaskNum-1,0)
-    val f16Mask = inmask(f16MaskNum-1,0)
-    val f64MaskI = Cat(0.U(3.W),f64Mask(i))
-    val f32MaskI = Cat(0.U(2.W),f32Mask(2*i+1,2*i))
-    val f16MaskI = f16Mask(4*i+3,4*i)
-    val outMask = Mux1H(
-      Seq(
-        (sew === 3.U) -> f64MaskI,
-        (sew === 2.U) -> f32MaskI,
-        (sew === 1.U) -> f16MaskI,
-      )
-    )
-    outMask
-  }
-  def genMaskForRedFFlag(sew:UInt): UInt = {
-    val default = "b11111111".U
-    val f64FoldMask = Mux(outVecCtrl.fpu.isFoldTo1_2, "b00000001".U, default)
-    val f32Fold = outVecCtrl.fpu.isFoldTo1_2 || outVecCtrl.fpu.isFoldTo1_4
-    val f32FoldMask = Mux1H(
-      Seq(
-        outVecCtrl.fpu.isFoldTo1_2 -> "b00000011".U,
-        outVecCtrl.fpu.isFoldTo1_4 -> "b00000001".U,
-      )
-    )
-    val f16Fold = outVecCtrl.fpu.isFoldTo1_2 || outVecCtrl.fpu.isFoldTo1_4 || outVecCtrl.fpu.isFoldTo1_8
-    val f16FoldMask = Mux1H(
-      Seq(
-        outVecCtrl.fpu.isFoldTo1_2 -> "b00001111".U,
-        outVecCtrl.fpu.isFoldTo1_4 -> "b00000011".U,
-        outVecCtrl.fpu.isFoldTo1_8 -> "b00000001".U,
-      )
-    )
-    Mux1H(
-      Seq(
-        (sew === 3.U) -> f64FoldMask,
-        (sew === 2.U) -> Mux(f32Fold, f32FoldMask, default),
-        (sew === 1.U) -> Mux(f16Fold, f16FoldMask, default),
-      )
-    )
-  }
-  val srcMaskRShift = Wire(UInt((4 * numVecModule).W))
-  val maskRshiftWidth = Wire(UInt(6.W))
-  maskRshiftWidth := Mux1H(
-    Seq(
-      (vsew === VSew.e16) -> (vuopIdx(2,0) << 3),
-      (vsew === VSew.e32) -> (vuopIdx(2,0) << 2),
-      (vsew === VSew.e64) -> (vuopIdx(2,0) << 1),
-    )
-  )
-  srcMaskRShift := (srcMask >> maskRshiftWidth)(4 * numVecModule - 1, 0)
-  val fp_aIsFpCanonicalNAN = Wire(Vec(numVecModule,Bool()))
-  val fp_bIsFpCanonicalNAN = Wire(Vec(numVecModule,Bool()))
-  val inIsFold = Wire(UInt(3.W))
-  inIsFold := Cat(vecCtrl.fpu.isFoldTo1_8, vecCtrl.fpu.isFoldTo1_4, vecCtrl.fpu.isFoldTo1_2)
-  vfalus.zipWithIndex.foreach {
-    case (mod, i) =>
-      mod.io.fire             := io.in.valid
-      mod.io.fp_a             := vs2Split.io.outVec64b(i)
-      mod.io.fp_b             := vs1Split.io.outVec64b(i)
-      mod.io.widen_a          := Cat(vs2Split.io.outVec32b(i+numVecModule), vs2Split.io.outVec32b(i))
-      mod.io.widen_b          := Cat(vs1Split.io.outVec32b(i+numVecModule), vs1Split.io.outVec32b(i))
-      mod.io.frs1             := 0.U     // already vf -> vv
-      mod.io.is_frs1          := false.B // already vf -> vv
-      mod.io.mask             := genMaskForMerge(inmask = srcMaskRShift, sew = vsew, i = i)
-      mod.io.maskForReduction := genMaskForReduction(inmask = srcMaskRShiftForReduction, sew = vsew, i = i)
-      mod.io.uop_idx          := vuopIdx(0)
-      mod.io.is_vec           := true.B // Todo
-      mod.io.round_mode       := rm
-      mod.io.fp_format        := Mux(resWiden, vsew + 1.U, vsew)
-      mod.io.opb_widening     := opbWiden
-      mod.io.res_widening     := resWiden
-      mod.io.op_code          := opcode
-      mod.io.is_vfwredosum    := inIsVfWRedOrdered
-      mod.io.is_fold          := inIsFold
-      mod.io.vs2_fold         := vs2      // for better timing
-      resultData(i)           := mod.io.fp_result
-      fflagsData(i)           := mod.io.fflags
-      fp_aIsFpCanonicalNAN(i) := vecCtrl.fpu.isFpToVecInst & (
-          ((vsew === VSew.e32) & (!vs2Split.io.outVec64b(i).head(32).andR)) |
-          ((vsew === VSew.e16) & (!vs2Split.io.outVec64b(i).head(48).andR))
-        )
-      fp_bIsFpCanonicalNAN(i) := vecCtrl.fpu.isFpToVecInst & (
-          ((vsew === VSew.e32) & (!vs1Split.io.outVec64b(i).head(32).andR)) |
-          ((vsew === VSew.e16) & (!vs1Split.io.outVec64b(i).head(48).andR))
-        )
-      mod.io.fp_aIsFpCanonicalNAN := fp_aIsFpCanonicalNAN(i)
-      mod.io.fp_bIsFpCanonicalNAN := fp_bIsFpCanonicalNAN(i)
-  }
-  val outVuopidx = outVecCtrl.vuopIdx(2, 0) // for vfadd max vuopidx=7
-  val numOfUopVFRED = Wire(UInt(4.W))
-  val numofUopVFREDReg = RegEnable(numOfUopVFRED, io.in.fire)
-  val vs1Reg = RegEnable(vs1, io.in.fire)
-  val outFuOpType = outCtrl.fuOpType
-  val outIsDstMask = VFMiscOpcode.isDstMask(outFuOpType)
-  val outIsVfRedUnordered = VFRedOpcode.isVfRedUnordered(outFuOpType)
-  val outIsVfRedUnComp = VFRedOpcode.isVfRedUnComp(outFuOpType)
-  val outIsVfRedUnSum = VFRedOpcode.isVfredusum(outFuOpType)
-  val outIsVfRedOrdered = VFRedOpcode.isVfRedOrdered(outFuOpType)
-  val outIsVfWRedOrdered = VFRedOpcode.isVfWRedOrdered(outFuOpType)
-  val outIsVfredosumNoWiden = VFRedOpcode.isVfredosumNoWiden(outFuOpType)
-
-  val isLastUopRed = outIsVfRedUnordered && outLastUop
-  val resultDataUInt = Mux(isLastUopRed && !existMaskReg, vs1Reg, resultData.asUInt)
-  val cmpResultWidth = dataWidth / 16
-  val cmpResult = Wire(Vec(cmpResultWidth, Bool()))
-  for (i <- 0 until cmpResultWidth) {
-    if(i == 0) {
-      cmpResult(i) := resultDataUInt(0)
-    }
-    else if(i < dataWidth / 64) {
-      cmpResult(i) := Mux1H(
-        Seq(
-          (outVecCtrl.vsew === 1.U) -> resultDataUInt(i*16),
-          (outVecCtrl.vsew === 2.U) -> resultDataUInt(i*32),
-          (outVecCtrl.vsew === 3.U) -> resultDataUInt(i*64)
-        )
-      )
-    }
-    else if(i < dataWidth / 32) {
-      cmpResult(i) := Mux1H(
-        Seq(
-          (outVecCtrl.vsew === 1.U) -> resultDataUInt(i * 16),
-          (outVecCtrl.vsew === 2.U) -> resultDataUInt(i * 32),
-          (outVecCtrl.vsew === 3.U) -> false.B
-        )
-      )
-    }
-    else if(i <  dataWidth / 16) {
-      cmpResult(i) := Mux(outVecCtrl.vsew === 1.U, resultDataUInt(i*16), false.B)
-    }
-  }
-  val outCtrl_s0 = ctrlVec.head
-  val outVecCtrl_s0 = ctrlVec.head.vpu.get
-  val outIsVectorMisc_s0 = isVectorMisc(outCtrl_s0.fuOpType)
-  val outIsVectorMisc = isVectorMisc(outFuOpType)
-  val outIsVfRedOrdered_s0 = VFRedOpcode.isVfRedOrdered(outCtrl_s0.fuOpType)
-  val outIsReduction = VFRedOpcode.isVfReduction(outFuOpType)
-  val outIsReduction_s0 = VFRedOpcode.isVfReduction(outCtrl_s0.fuOpType)
-  val outResWiden_s0 = VFMacOpcode.isResWiden(outCtrl_s0.fuOpType) && !outIsVectorMisc_s0
-  val outResWiden = VFMacOpcode.isResWiden(outFuOpType)
-  val outResWidenFix = outResWiden && !outIsVectorMisc
-  val outEew_s0 = Mux(outResWiden_s0, outVecCtrl_s0.vsew + 1.U, outVecCtrl_s0.vsew)
-  val outEew = Mux(outResWidenFix, outVecCtrl.vsew + 1.U, outVecCtrl.vsew)
-  val vlMax_s0 = ((VLEN/8).U >> outEew_s0).asUInt
-  val vlMax = ((VLEN/8).U >> outEew).asUInt
-  val outVlmulFix = Mux(outResWidenFix, outVecCtrl.vlmul + 1.U, outVecCtrl.vlmul)
-  val lmulAbs = Mux(outVlmulFix(2), (~outVlmulFix(1,0)).asUInt + 1.U, outVlmulFix(1,0))
-  //  vfmv_f_s need vl=1, reduction last uop need vl=1, other uop need vl=vlmax
-  numOfUopVFRED := {
-    // addTime include add frs1
-    val addTime = MuxLookup(outVecCtrl_s0.vlmul, 1.U(4.W))(Seq(
-      VLmul.m2 -> 2.U,
-      VLmul.m4 -> 4.U,
-      VLmul.m8 -> 8.U,
-    ))
-    val foldLastVlmul = MuxLookup(outVecCtrl_s0.vsew, "b000".U)(Seq(
-      VSew.e16 -> VLmul.mf8,
-      VSew.e32 -> VLmul.mf4,
-      VSew.e64 -> VLmul.mf2,
-    ))
-    // lmul < 1, foldTime = vlmul - foldFastVlmul
-    // lmul >= 1, foldTime = 0.U - foldFastVlmul
-    val foldTime = Mux(outVecCtrl_s0.vlmul(2), outVecCtrl_s0.vlmul, 0.U) - foldLastVlmul
-    addTime + foldTime
-  }
-  val reductionVl = Mux((outVecCtrl_s0.vuopIdx ===  numOfUopVFRED - 1.U) || outIsVfRedOrdered_s0, 1.U, vlMax_s0)
-  val outVl_s0       = dataVec.head.vl.get
-  val outVlFix_s0 = Mux(outIsReduction_s0, reductionVl, outVl_s0)
-  val outVlFix = RegEnable(outVlFix_s0,io.in.fire)
-
-  val vlMaxAllUop = Wire(outVl.cloneType)
-  vlMaxAllUop := Mux(outVecCtrl.vlmul(2), vlMax >> lmulAbs, vlMax << lmulAbs).asUInt
-  val vlMaxThisUop = Mux(outVecCtrl.vlmul(2), vlMax >> lmulAbs, vlMax).asUInt
-  val vlSetThisUop = Mux(outVlFix > outVuopidx*vlMaxThisUop, outVlFix - outVuopidx*vlMaxThisUop, 0.U)
-  val vlThisUop = Wire(UInt(4.W))
-  vlThisUop := Mux(vlSetThisUop < vlMaxThisUop, vlSetThisUop, vlMaxThisUop)
-  val vlMaskRShift = Wire(UInt((4 * numVecModule).W))
-  vlMaskRShift := Fill(4 * numVecModule, 1.U(1.W)) >> ((4 * numVecModule).U - vlThisUop)
-
-  val outVuopidxForRed = outVecCtrl.vuopIdx(2, 0) // lmul=8 sew=16, (4+2+1)(vector)+(1+1+1)(fold)+(1)(scala) max vuopIdx=10
-  val outIsFisrtGroup = outVuopidxForRed === 0.U ||
-    (outVuopidxForRed === 1.U && (outVlmul === VLmul.m4 || outVlmul === VLmul.m8)) ||
-    ((outVuopidxForRed === 2.U || outVuopidxForRed === 3.U) && outVlmul === VLmul.m8)
-  val firstNeedFFlags = outIsFisrtGroup  && outIsVfRedUnComp
-  val lastNeedFFlags = outVecCtrl.lastUop && outIsVfRedUnComp
-  private val needNoMask = outIsReduction
-  val maskToMgu = Mux(needNoMask, allMaskTrue, outSrcMask)
-  val allFFlagsEn = Wire(Vec(4*numVecModule,Bool()))
-  val outSrcMaskRShift = Wire(UInt((4*numVecModule).W))
-  outSrcMaskRShift := (maskToMgu >> (outVecCtrl.vuopIdx(2,0) * vlMax))(4*numVecModule-1,0)
-  val f16FFlagsEn = outSrcMaskRShift
-  val f32FFlagsEn = Wire(Vec(numVecModule,UInt(4.W)))
-  val f64FFlagsEn = Wire(Vec(numVecModule, UInt(4.W)))
-  val f16VlMaskEn = vlMaskRShift
-  val f32VlMaskEn = Wire(Vec(numVecModule, UInt(4.W)))
-  val f64VlMaskEn = Wire(Vec(numVecModule, UInt(4.W)))
-  for (i <- 0 until numVecModule){
-    f32FFlagsEn(i) := Cat(Fill(2, 0.U), outSrcMaskRShift(2*i+1,2*i))
-    f64FFlagsEn(i) := Cat(Fill(3, 0.U), outSrcMaskRShift(i))
-    f32VlMaskEn(i) := Cat(Fill(2, 0.U), vlMaskRShift(2 * i + 1, 2 * i))
-    f64VlMaskEn(i) := Cat(Fill(3, 0.U), vlMaskRShift(i))
-  }
-  val fflagsEn= Mux1H(
-    Seq(
-      (outEew === 1.U) -> f16FFlagsEn.asUInt,
-      (outEew === 2.U) -> f32FFlagsEn.asUInt,
-      (outEew === 3.U) -> f64FFlagsEn.asUInt
-    )
-  )
-  val vlMaskEn = Mux1H(
-    Seq(
-      (outEew === 1.U) -> f16VlMaskEn.asUInt,
-      (outEew === 2.U) -> f32VlMaskEn.asUInt,
-      (outEew === 3.U) -> f64VlMaskEn.asUInt
-    )
-  )
-  val fflagsRedMask = genMaskForRedFFlag(outVecCtrl.vsew)
-
-  if (backendParams.debugEn){
-    dontTouch(allFFlagsEn)
-    dontTouch(fflagsRedMask)
-  }
-  // use srcMask(XLEN-1, 0) because float format hasn't fp8
-  val allVmZero = RegEnable(LZD(Reverse(srcMask(XLEN-1, 0))) >= outVl_s0, io.in.fire)
-  allFFlagsEn := Mux(outIsReduction,
-    Cat(
-      Fill(4*numVecModule - 1, firstNeedFFlags || outIsVfRedUnSum && !outVecCtrl.lastUop) & fflagsRedMask(4*numVecModule - 1, 1),
-      !allVmZero && (lastNeedFFlags || firstNeedFFlags || outIsVfRedOrdered || outIsVfRedUnSum)
-    ),
-    fflagsEn & vlMaskEn
-  ).asTypeOf(allFFlagsEn)
-
-  val allFFlags = fflagsData.asTypeOf(Vec( 4*numVecModule,UInt(5.W)))
-  val outFFlags = allFFlagsEn.zip(allFFlags).map{
-    case(en,fflags) => Mux(en, fflags, 0.U(5.W))
-  }.reduce(_ | _)
-
-
-  val cmpResultOldVd = Wire(UInt(cmpResultWidth.W))
-  val cmpResultOldVdRshiftWidth = Wire(UInt(6.W))
-  cmpResultOldVdRshiftWidth := Mux1H(
-    Seq(
-      (outVecCtrl.vsew === VSew.e16) -> (outVecCtrl.vuopIdx(2, 0) << 3),
-      (outVecCtrl.vsew === VSew.e32) -> (outVecCtrl.vuopIdx(2, 0) << 2),
-      (outVecCtrl.vsew === VSew.e64) -> (outVecCtrl.vuopIdx(2, 0) << 1),
-    )
-  )
-  cmpResultOldVd := (outOldVd >> cmpResultOldVdRshiftWidth)(4*numVecModule-1,0)
-  val cmpResultForMgu = Wire(Vec(cmpResultWidth, Bool()))
-  private val maxVdIdx = 8
-  private val elementsInOneUop = Mux1H(
-    Seq(
-      (outEew === 1.U) -> (cmpResultWidth).U(4.W),
-      (outEew === 2.U) -> (cmpResultWidth / 2).U(4.W),
-      (outEew === 3.U) -> (cmpResultWidth / 4).U(4.W),
-    )
-  )
-  private val vdIdx = outVecCtrl.vuopIdx(2, 0)
-  private val elementsComputed = Mux1H(Seq.tabulate(maxVdIdx)(i => (vdIdx === i.U) -> (elementsInOneUop * i.U)))
-  for (i <- 0 until cmpResultWidth) {
-    val cmpResultWithVmask = Mux(outSrcMaskRShift(i), cmpResult(i), Mux(outVecCtrl.vma, true.B, cmpResultOldVd(i)))
-    cmpResultForMgu(i) := Mux(elementsComputed +& i.U >= outVl, true.B, cmpResultWithVmask)
-  }
-  val outIsFold = outVecCtrl.fpu.isFoldTo1_2 || outVecCtrl.fpu.isFoldTo1_4 || outVecCtrl.fpu.isFoldTo1_8
-  val outOldVdForREDO = Mux1H(Seq(
-    (outVecCtrl.vsew === VSew.e16) -> (outOldVd >> 16),
-    (outVecCtrl.vsew === VSew.e32) -> (outOldVd >> 32),
-    (outVecCtrl.vsew === VSew.e64) -> (outOldVd >> 64),
-  ))
-  val outOldVdForWREDO = Mux(
-    !outIsFold,
-    Mux(outVecCtrl.vsew === VSew.e16, Cat(outOldVd(VLEN-1-16,16), 0.U(32.W)), Cat(outOldVd(VLEN-1-32,32), 0.U(64.W))),
-    Mux(outVecCtrl.vsew === VSew.e16,
-      // Divide vuopIdx by 8 and the remainder is 1
-      Mux(outVecCtrl.vuopIdx(2,0) === 1.U, outOldVd, outOldVd >> 16),
-      // Divide vuopIdx by 4 and the remainder is 1
-      Mux(outVecCtrl.vuopIdx(1,0) === 1.U, outOldVd, outOldVd >> 32)
-    ),
-  )
-  val outOldVdForRED = Mux(outIsVfredosumNoWiden, outOldVdForREDO, outOldVdForWREDO)
-  val numOfUopVFREDOSUM = {
-    val uvlMax = MuxLookup(outVecCtrl.vsew, 0.U)(Seq(
-      VSew.e16 -> 8.U,
-      VSew.e32 -> 4.U,
-      VSew.e64 -> 2.U,
-    ))
-    val vlMax = Mux(outVecCtrl.vlmul(2), uvlMax >> (-outVecCtrl.vlmul)(1, 0), uvlMax << outVecCtrl.vlmul(1, 0)).asUInt
-    vlMax
-  }
-  val isLastUopForREDO = outVecCtrl.lastUop
-  val isOutOldVdForREDO = (outIsVfredosumNoWiden && outIsFold) || outIsVfWRedOrdered && !isLastUopForREDO
-  val taIsFalseForVFREDO = outIsVfRedOrdered && (outVecCtrl.vuopIdx =/= numOfUopVFREDOSUM - 1.U)
-  val notModifyVd = outVl === 0.U
-  mgu.io.in.vd := Mux(outIsDstMask, Cat(0.U((dataWidth / 16 * 15).W), cmpResultForMgu.asUInt), resultDataUInt)
-  mgu.io.in.oldVd := Mux(isOutOldVdForREDO, outOldVdForRED, outOldVd)
-  mgu.io.in.mask := maskToMgu
-  mgu.io.in.info.ta := Mux(taIsFalseForVFREDO, false.B, outVecCtrl.vta)
-  mgu.io.in.info.ma := outVecCtrl.vma
-  mgu.io.in.info.vl := outVlFix
-  mgu.io.in.info.vlmul := outVecCtrl.vlmul
-  mgu.io.in.info.valid := Mux(notModifyVd, false.B, io.in.valid)
-  mgu.io.in.info.vstart := outVecCtrl.vstart
-  mgu.io.in.info.eew :=  RegEnable(outEew_s0,io.in.fire)
-  mgu.io.in.info.vsew := outVecCtrl.vsew
-  mgu.io.in.info.vdIdx := RegEnable(
-    Mux(outIsReduction_s0, 0.U, outVecCtrl_s0.vuopIdx),
-    io.in.fire
-  )
-  mgu.io.in.info.narrow := outVecCtrl.isNarrow
-  mgu.io.in.info.dstMask := outIsDstMask
-  mgu.io.in.isIndexedVls := false.B
-  mgtu.io.in.vd := Mux(outIsDstMask, mgu.io.out.vd, resultDataUInt)
-  mgtu.io.in.vl := outVl
-  // when dest is mask, the result need to be masked by mgtu
-  io.out.bits.res.data := Mux(notModifyVd, outOldVd, Mux(outIsDstMask, mgtu.io.out.vd, mgu.io.out.vd))
-  io.out.bits.res.fflags.get := Mux(notModifyVd, 0.U(5.W), outFFlags)
-  io.out.bits.ctrl.exceptionVec(ExceptionNO.illegalInstr) := mgu.io.out.illegal
-}
-
-class VFMgu(vlen:Int)(implicit p: Parameters) extends Module{
-  val io = IO(new VFMguIO(vlen))
-
-  val vd = io.in.vd
-  val oldvd = io.in.oldVd
-  val mask = io.in.mask
-  val vsew = io.in.info.eew
-  val num16bits = vlen / 16
-
-}
-
-class VFMguIO(vlen: Int)(implicit p: Parameters) extends Bundle {
-  val in = new Bundle {
-    val vd = Input(UInt(vlen.W))
-    val oldVd = Input(UInt(vlen.W))
-    val mask = Input(UInt(vlen.W))
-    val info = Input(new VecInfo)
-  }
-  val out = new Bundle {
-    val vd = Output(UInt(vlen.W))
-  }
-}
\ No newline at end of file
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VFDivSqrt.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VFDivSqrt.scala
index 253fcafde37..f2d6399f946 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VFDivSqrt.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VFDivSqrt.scala
@@ -69,39 +69,33 @@ class VFDivSqrt(cfg: FuConfig)(implicit p: Parameters) extends VecNonPipedFuncUn
       mod.io.is_vec_i       := true.B // Todo
       resultData(i) := mod.io.fpdiv_res_o
       fflagsData(i) := mod.io.fflags_o
-      fp_aIsFpCanonicalNAN(i) := vecCtrl.fpu.isFpToVecInst & (
-        ((vsew === VSew.e32) & (!vs2Split.io.outVec64b(i).head(32).andR)) |
-          ((vsew === VSew.e16) & (!vs2Split.io.outVec64b(i).head(48).andR))
-        )
-      fp_bIsFpCanonicalNAN(i) := vecCtrl.fpu.isFpToVecInst & (
-        ((vsew === VSew.e32) & (!vs1Split.io.outVec64b(i).head(32).andR)) |
-          ((vsew === VSew.e16) & (!vs1Split.io.outVec64b(i).head(48).andR))
-        )
+      fp_aIsFpCanonicalNAN(i) := false.B
+      fp_bIsFpCanonicalNAN(i) := false.B
       mod.io.fp_aIsFpCanonicalNAN := fp_aIsFpCanonicalNAN(i)
       mod.io.fp_bIsFpCanonicalNAN := fp_bIsFpCanonicalNAN(i)
   }
 
   io.in.ready  := vfdivs.map(_.io.start_ready_o).reduce(_&_)
   io.out.valid := vfdivs.map(_.io.finish_valid_o).reduce(_&_)
-  val outEew = outVecCtrl.vsew
-  val outVuopidx = outVecCtrl.vuopIdx(2, 0)
+  val outEew = outVType.vsew
+  val outVuopidx = outUopIdx(2, 0)
   val vlMax = ((VLEN / 8).U >> outEew).asUInt
-  val lmulAbs = Mux(outVecCtrl.vlmul(2), (~outVecCtrl.vlmul(1, 0)).asUInt + 1.U, outVecCtrl.vlmul(1, 0))
-  val outVlFix = Mux(outVecCtrl.fpu.isFpToVecInst, 1.U, outVl)
+  val lmulAbs = Mux(outVType.vlmul(2), (~outVType.vlmul(1, 0)).asUInt + 1.U, outVType.vlmul(1, 0))
+  val outVlFix = outVl
   val vlMaxAllUop = Wire(outVl.cloneType)
-  vlMaxAllUop := Mux(outVecCtrl.vlmul(2), vlMax >> lmulAbs, vlMax << lmulAbs).asUInt
-  val vlMaxThisUop = Mux(outVecCtrl.vlmul(2), vlMax >> lmulAbs, vlMax).asUInt
+  vlMaxAllUop := Mux(outVType.vlmul(2), vlMax >> lmulAbs, vlMax << lmulAbs).asUInt
+  val vlMaxThisUop = Mux(outVType.vlmul(2), vlMax >> lmulAbs, vlMax).asUInt
   val vlSetThisUop = Mux(outVlFix > outVuopidx * vlMaxThisUop, outVlFix - outVuopidx * vlMaxThisUop, 0.U)
   val vlThisUop = Wire(UInt(4.W))
   vlThisUop := Mux(vlSetThisUop < vlMaxThisUop, vlSetThisUop, vlMaxThisUop)
   val vlMaskRShift = Wire(UInt((4 * numVecModule).W))
   vlMaskRShift := Fill(4 * numVecModule, 1.U(1.W)) >> ((4 * numVecModule).U - vlThisUop)
 
-  private val needNoMask = outVecCtrl.fpu.isFpToVecInst
+  private val needNoMask = false.B
   val maskToMgu = Mux(needNoMask, allMaskTrue, outSrcMask)
   val allFFlagsEn = Wire(Vec(4 * numVecModule, Bool()))
   val outSrcMaskRShift = Wire(UInt((4 * numVecModule).W))
-  outSrcMaskRShift := (maskToMgu >> (outVecCtrl.vuopIdx(2, 0) * vlMax))(4 * numVecModule - 1, 0)
+  outSrcMaskRShift := (maskToMgu >> (outUopIdx(2, 0) * vlMax))(4 * numVecModule - 1, 0)
   val f16FFlagsEn = outSrcMaskRShift
   val f32FFlagsEn = Wire(Vec(numVecModule, UInt(4.W)))
   val f64FFlagsEn = Wire(Vec(numVecModule, UInt(4.W)))
@@ -140,17 +134,17 @@ class VFDivSqrt(cfg: FuConfig)(implicit p: Parameters) extends VecNonPipedFuncUn
   mgu.io.in.vd := resultDataUInt
   mgu.io.in.oldVd := outOldVd
   mgu.io.in.mask := maskToMgu
-  mgu.io.in.info.ta := outVecCtrl.vta
-  mgu.io.in.info.ma := outVecCtrl.vma
-  mgu.io.in.info.vl := Mux(outVecCtrl.fpu.isFpToVecInst, 1.U, outVl)
-  mgu.io.in.info.vlmul := outVecCtrl.vlmul
+  mgu.io.in.info.ta := outVType.vta
+  mgu.io.in.info.ma := outVType.vma
+  mgu.io.in.info.vl := outVl
+  mgu.io.in.info.vlmul := outVType.vlmul
   mgu.io.in.info.valid := io.out.valid
-  mgu.io.in.info.vstart := Mux(outVecCtrl.fpu.isFpToVecInst, 0.U, outVecCtrl.vstart)
-  mgu.io.in.info.eew := outVecCtrl.vsew
-  mgu.io.in.info.vsew := outVecCtrl.vsew
-  mgu.io.in.info.vdIdx := outVecCtrl.vuopIdx
-  mgu.io.in.info.narrow := outVecCtrl.isNarrow
-  mgu.io.in.info.dstMask := outVecCtrl.isDstMask
+  mgu.io.in.info.vstart := 0.U // vstart is always 0 for vector non-memory instructions
+  mgu.io.in.info.eew := outVType.vsew
+  mgu.io.in.info.vsew := outVType.vsew
+  mgu.io.in.info.vdIdx := outUopIdx
+  mgu.io.in.info.narrow := false.B
+  mgu.io.in.info.dstMask := false.B
   mgu.io.in.isIndexedVls := false.B
   io.out.bits.res.data := mgu.io.out.vd
   io.out.bits.ctrl.exceptionVec(ExceptionNO.illegalInstr) := mgu.io.out.illegal
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VFMA.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VFMA.scala
deleted file mode 100644
index d2ab7a63e0a..00000000000
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VFMA.scala
+++ /dev/null
@@ -1,164 +0,0 @@
-package xiangshan.backend.fu.wrapper
-
-import org.chipsalliance.cde.config.Parameters
-import chisel3._
-import chisel3.util._
-import utility.XSError
-import xiangshan.backend.fu.FuConfig
-import xiangshan.backend.fu.vector.Bundles.VSew
-import xiangshan.backend.fu.vector.utils.VecDataSplitModule
-import xiangshan.backend.fu.vector.{Mgu, VecPipedFuncUnit}
-import xiangshan.ExceptionNO
-import yunsuan.VfmaType
-import yunsuan.vector.VectorFloatFMA
-
-class VFMA(cfg: FuConfig)(implicit p: Parameters) extends VecPipedFuncUnit(cfg) {
-
-  // params alias
-  private val dataWidth = cfg.destDataBits
-  private val dataWidthOfDataModule = 64
-  private val numVecModule = dataWidth / dataWidthOfDataModule
-
-  // io alias
-  private val opcode  = fuOpType(3,0)
-  private val resWiden  = fuOpType(4)
-
-  // modules
-  private val vfmas = Seq.fill(numVecModule)(Module(new VectorFloatFMA))
-  private val vs2Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
-  private val vs1Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
-  private val oldVdSplit  = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
-  private val mgu = Module(new Mgu(dataWidth))
-
-  /**
-    * In connection of [[vs2Split]], [[vs1Split]] and [[oldVdSplit]]
-    */
-  vs2Split.io.inVecData := vs2
-  vs1Split.io.inVecData := vs1
-  oldVdSplit.io.inVecData := oldVd
-
-  /**
-    * [[vfmas]]'s in connection
-    */
-  // Vec(vs2(31,0), vs2(63,32), vs2(95,64), vs2(127,96)) ==>
-  // Vec(
-  //   Cat(vs2(95,64),  vs2(31,0)),
-  //   Cat(vs2(127,96), vs2(63,32)),
-  // )
-  private val vs2GroupedVec: Vec[UInt] = VecInit(vs2Split.io.outVec32b.zipWithIndex.groupBy(_._2 % 2).map(x => x._1 -> x._2.map(_._1)).values.map(x => Cat(x.reverse)).toSeq)
-  private val vs1GroupedVec: Vec[UInt] = VecInit(vs1Split.io.outVec32b.zipWithIndex.groupBy(_._2 % 2).map(x => x._1 -> x._2.map(_._1)).values.map(x => Cat(x.reverse)).toSeq)
-  private val resultData = Wire(Vec(numVecModule, UInt(dataWidthOfDataModule.W)))
-  private val fflagsData = Wire(Vec(numVecModule, UInt(20.W)))
-  val fp_aIsFpCanonicalNAN = Wire(Vec(numVecModule, Bool()))
-  val fp_bIsFpCanonicalNAN = Wire(Vec(numVecModule, Bool()))
-  val fp_cIsFpCanonicalNAN = Wire(Vec(numVecModule, Bool()))
-  vfmas.zipWithIndex.foreach {
-    case (mod, i) =>
-      mod.io.fire         := io.in.valid
-      mod.io.fp_a         := vs2Split.io.outVec64b(i)
-      mod.io.fp_b         := vs1Split.io.outVec64b(i)
-      mod.io.fp_c         := oldVdSplit.io.outVec64b(i)
-      mod.io.widen_a      := Cat(vs2Split.io.outVec32b(i+numVecModule), vs2Split.io.outVec32b(i))
-      mod.io.widen_b      := Cat(vs1Split.io.outVec32b(i+numVecModule), vs1Split.io.outVec32b(i))
-      mod.io.frs1         := 0.U     // already vf -> vv
-      mod.io.is_frs1      := false.B // already vf -> vv
-      mod.io.uop_idx      := vuopIdx(0)
-      mod.io.is_vec       := true.B // Todo
-      mod.io.round_mode   := rm
-      mod.io.fp_format    := Mux(resWiden, vsew + 1.U, vsew)
-      mod.io.res_widening := resWiden
-      mod.io.op_code      := opcode
-      resultData(i) := mod.io.fp_result
-      fflagsData(i) := mod.io.fflags
-      fp_aIsFpCanonicalNAN(i) := vecCtrl.fpu.isFpToVecInst & (
-        ((vsew === VSew.e32) & (!vs2Split.io.outVec64b(i).head(32).andR)) |
-          ((vsew === VSew.e16) & (!vs2Split.io.outVec64b(i).head(48).andR))
-        )
-      fp_bIsFpCanonicalNAN(i) := vecCtrl.fpu.isFpToVecInst & (
-        ((vsew === VSew.e32) & (!vs1Split.io.outVec64b(i).head(32).andR)) |
-          ((vsew === VSew.e16) & (!vs1Split.io.outVec64b(i).head(48).andR))
-        )
-      fp_cIsFpCanonicalNAN(i) := !(opcode === VfmaType.vfmul) & vecCtrl.fpu.isFpToVecInst & (
-        ((vsew === VSew.e32) & (!oldVdSplit.io.outVec64b(i).head(32).andR)) |
-          ((vsew === VSew.e16) & (!oldVdSplit.io.outVec64b(i).head(48).andR))
-        )
-      mod.io.fp_aIsFpCanonicalNAN := fp_aIsFpCanonicalNAN(i)
-      mod.io.fp_bIsFpCanonicalNAN := fp_bIsFpCanonicalNAN(i)
-      mod.io.fp_cIsFpCanonicalNAN := fp_cIsFpCanonicalNAN(i)
-  }
-
-  val outFuOpType = outCtrl.fuOpType
-  val outWiden = outCtrl.fuOpType(4)
-  val outEew = Mux(outWiden, outVecCtrl.vsew + 1.U, outVecCtrl.vsew)
-  val outVuopidx = outVecCtrl.vuopIdx(2, 0)
-  val vlMax = ((VLEN / 8).U >> outEew).asUInt
-  val outVlmulFix = Mux(outWiden, outVecCtrl.vlmul + 1.U, outVecCtrl.vlmul)
-  val lmulAbs = Mux(outVlmulFix(2), (~outVlmulFix(1, 0)).asUInt + 1.U, outVlmulFix(1, 0))
-  val outVlFix = Mux(outVecCtrl.fpu.isFpToVecInst, 1.U, outVl)
-  val vlMaxAllUop = Wire(outVl.cloneType)
-  vlMaxAllUop := Mux(outVecCtrl.vlmul(2), vlMax >> lmulAbs, vlMax << lmulAbs).asUInt
-  val vlMaxThisUop = Mux(outVecCtrl.vlmul(2), vlMax >> lmulAbs, vlMax).asUInt
-  val vlSetThisUop = Mux(outVlFix > outVuopidx * vlMaxThisUop, outVlFix - outVuopidx * vlMaxThisUop, 0.U)
-  val vlThisUop = Wire(UInt(4.W))
-  vlThisUop := Mux(vlSetThisUop < vlMaxThisUop, vlSetThisUop, vlMaxThisUop)
-  val vlMaskRShift = Wire(UInt((4 * numVecModule).W))
-  vlMaskRShift := Fill(4 * numVecModule, 1.U(1.W)) >> ((4 * numVecModule).U - vlThisUop)
-
-  private val needNoMask = outVecCtrl.fpu.isFpToVecInst
-  val maskToMgu = Mux(needNoMask, allMaskTrue, outSrcMask)
-  val allFFlagsEn = Wire(Vec(4 * numVecModule, Bool()))
-  val outSrcMaskRShift = Wire(UInt((4 * numVecModule).W))
-  outSrcMaskRShift := (maskToMgu >> (outVecCtrl.vuopIdx(2, 0) * vlMax))(4 * numVecModule - 1, 0)
-  val f16FFlagsEn = outSrcMaskRShift
-  val f32FFlagsEn = Wire(Vec(numVecModule, UInt(4.W)))
-  val f64FFlagsEn = Wire(Vec(numVecModule, UInt(4.W)))
-  val f16VlMaskEn = vlMaskRShift
-  val f32VlMaskEn = Wire(Vec(numVecModule, UInt(4.W)))
-  val f64VlMaskEn = Wire(Vec(numVecModule, UInt(4.W)))
-  for (i <- 0 until numVecModule) {
-    f32FFlagsEn(i) := Cat(Fill(2, 0.U), outSrcMaskRShift(2 * i + 1, 2 * i))
-    f64FFlagsEn(i) := Cat(Fill(3, 0.U), outSrcMaskRShift(i))
-    f32VlMaskEn(i) := Cat(Fill(2, 0.U), vlMaskRShift(2 * i + 1, 2 * i))
-    f64VlMaskEn(i) := Cat(Fill(3, 0.U), vlMaskRShift(i))
-  }
-  val fflagsEn = Mux1H(
-    Seq(
-      (outEew === 1.U) -> f16FFlagsEn.asUInt,
-      (outEew === 2.U) -> f32FFlagsEn.asUInt,
-      (outEew === 3.U) -> f64FFlagsEn.asUInt
-    )
-  )
-  val vlMaskEn = Mux1H(
-    Seq(
-      (outEew === 1.U) -> f16VlMaskEn.asUInt,
-      (outEew === 2.U) -> f32VlMaskEn.asUInt,
-      (outEew === 3.U) -> f64VlMaskEn.asUInt
-    )
-  )
-  allFFlagsEn := (fflagsEn & vlMaskEn).asTypeOf(allFFlagsEn)
-
-  val allFFlags = fflagsData.asTypeOf(Vec(4 * numVecModule, UInt(5.W)))
-  val outFFlags = allFFlagsEn.zip(allFFlags).map {
-    case (en, fflags) => Mux(en, fflags, 0.U(5.W))
-  }.reduce(_ | _)
-  io.out.bits.res.fflags.get := outFFlags
-
-  val resultDataUInt = resultData.asUInt
-  mgu.io.in.vd := resultDataUInt
-  mgu.io.in.oldVd := outOldVd
-  mgu.io.in.mask := maskToMgu
-  mgu.io.in.info.ta := outVecCtrl.vta
-  mgu.io.in.info.ma := outVecCtrl.vma
-  mgu.io.in.info.vl := Mux(outVecCtrl.fpu.isFpToVecInst, 1.U, outVl)
-  mgu.io.in.info.vlmul := outVecCtrl.vlmul
-  mgu.io.in.info.valid := io.out.valid
-  mgu.io.in.info.vstart := Mux(outVecCtrl.fpu.isFpToVecInst, 0.U, outVecCtrl.vstart)
-  mgu.io.in.info.eew := outEew
-  mgu.io.in.info.vsew := outVecCtrl.vsew
-  mgu.io.in.info.vdIdx := outVecCtrl.vuopIdx
-  mgu.io.in.info.narrow := outVecCtrl.isNarrow
-  mgu.io.in.info.dstMask := outVecCtrl.isDstMask
-  mgu.io.in.isIndexedVls := false.B
-  io.out.bits.res.data := mgu.io.out.vd
-  io.out.bits.ctrl.exceptionVec(ExceptionNO.illegalInstr) := mgu.io.out.illegal
-}
diff --git a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
index b4242dfbcfe..c33e314fb9e 100644
--- a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
+++ b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
@@ -10,7 +10,7 @@ import xiangshan.backend.Bundles._
 import xiangshan.backend.datapath.DataConfig.{V0Data, VlData}
 import xiangshan.backend.datapath.DataSource
 import xiangshan.backend.fu.FuType
-import xiangshan.backend.fu.vector.Bundles.NumLsElem
+import xiangshan.backend.fu.vector.Bundles.{NumLsElem, VType}
 import xiangshan.backend.rob.RobPtr
 import xiangshan.mem.{LqPtr, SqPtr}
 
@@ -359,17 +359,15 @@ object EntryBundles extends HasCircularQueuePtrHelper {
       val ignoreOldVd = Wire(Bool())
       val vlWakeUpByIntWb = common.vlWakeupByIntWb
       val vlWakeUpByVfWb = common.vlWakeupByVfWb
-      val vpu = entryReg.payload.og1Payload.vpu.getOrElse(0.U.asTypeOf(new VPUCtrlSignals))
-      val isDependOldVd = vpu.isDependOldVd
-      val isWritePartVd = vpu.isWritePartVd
-      val vta = vpu.vta
-      val vma = vpu.vma
-      val vm = vpu.vm
+      val vtype = entryReg.payload.og1Payload.vtype.getOrElse(0.U.asTypeOf(VType()))
+      val vta = vtype.vta
+      val vma = vtype.vma
+      val vm = entryReg.payload.og1Payload.vm.getOrElse(false.B)
       val vlFromIntIsZero = commonIn.vlFromIntIsZero
       val vlFromIntIsVlmax = commonIn.vlFromIntIsVlmax
       val vlIsVlmax = (vlFromIntIsVlmax && vlWakeUpByIntWb)
       val vlIsNonZero = (!vlFromIntIsZero && vlWakeUpByIntWb)
-      val ignoreTail = vlIsVlmax && (vm =/= 0.U || vma) && !isWritePartVd
+      val ignoreTail = vlIsVlmax && (vm =/= 0.U || vma)
       val ignoreWhole = (vm =/= 0.U || vma) && vta
       val srcIsVec = SrcType.isVp(srcStatus.srcType)
       if (params.numVfSrc > 0 && srcIdx == 2) {
@@ -379,7 +377,7 @@ object EntryBundles extends HasCircularQueuePtrHelper {
           * 2. when vl = 0, we cannot set the srctype to imm because the vd keep the old value
           * 3. when vl = vlmax, we can set srctype to imm when vta is not set
           */
-        ignoreOldVd := srcIsVec && vlIsNonZero && !isDependOldVd && (ignoreTail || ignoreWhole)
+        ignoreOldVd := srcIsVec && vlIsNonZero && (ignoreTail || ignoreWhole)
       } else {
         ignoreOldVd := false.B
       }
diff --git a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
index 5a2cc88fc36..f764b777d7a 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
@@ -348,8 +348,8 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
       enq.bits.payload.og1Payload.imm.foreach(_                 := s0_enqBits(enqIdx).imm.get)
       connectSamePort(enq.bits.payload.og1Payload, s0_enqBits(enqIdx))
       // dirty code, for uopidx and lastUop's assign
-      enq.bits.payload.og1Payload.vpu.foreach(_.vuopIdx         := s0_enqBits(enqIdx).uopIdx.get)
-      enq.bits.payload.og1Payload.vpu.foreach(_.lastUop         := s0_enqBits(enqIdx).lastUop.get)
+      enq.bits.payload.og1Payload.uopIdx.foreach(_              := s0_enqBits(enqIdx).uopIdx.get)
+      enq.bits.payload.og1Payload.lastUop.foreach(_             := s0_enqBits(enqIdx).lastUop.get)
       enq.bits.payload.debugLastIssueCancelSource.foreach(_     := IQCancelSource.none)
     }
     entriesIO.og0Resp                                           := io.og0Resp
diff --git a/src/main/scala/xiangshan/backend/rob/RobBundles.scala b/src/main/scala/xiangshan/backend/rob/RobBundles.scala
index 3b7dc80b8b5..e58e8ab8be6 100644
--- a/src/main/scala/xiangshan/backend/rob/RobBundles.scala
+++ b/src/main/scala/xiangshan/backend/rob/RobBundles.scala
@@ -159,7 +159,7 @@ object RobBundles extends HasCircularQueuePtrHelper {
     robEntry.ftqOffset := robEnq.ftqOffset
     robEntry.isRVC := robEnq.isRVC
     // robEntry.needVTB will be asserted by the first uop, so set it false here
-    robEntry.needVTB := robEnq.isVset || robEnq.vpu.isVleff
+    robEntry.needVTB := robEnq.isVset
     robEntry.isHls := robEnq.isHls
     robEntry.rfWen := robEnq.rfWen
     robEntry.fpWen := robEnq.dirtyFs
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
index 54f8f360633..f756a2035d0 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
@@ -164,36 +164,6 @@ class DecodeStageImp(
         bits.canRobCompress := uopInfo.canRobCompress
         bits.selImm := Mux(uopInfo.selImm.valid, DecodeSelImm.toSelImm(uopInfo.selImm.bits), DecodeSelImm.NO)
         bits.imm := uopInfo.imm
-        bits.vpu.vill     := mopInfo.vtype.illegal     // Todo: remove it
-        bits.vpu.vma      := mopInfo.vtype.vma         // Todo: remove it
-        bits.vpu.vta      := mopInfo.vtype.vta         // Todo: remove it
-        bits.vpu.vsew     := mopInfo.vtype.vsew        // Todo: remove it
-        bits.vpu.vlmul    := mopInfo.vtype.vlmul       // Todo: remove it
-        bits.vpu.vm := uopInfo.vm
-        bits.vpu.vstart := 0.U // Todo: remove it
-        bits.vpu.frm := 0.U // Todo: remove it
-        bits.vpu.fpu := 0.U.asTypeOf(bits.vpu.fpu) // Todo: remove it
-        bits.vpu.vxrm := 0.U // Todo: remove it
-        bits.vpu.vuopIdx := 0.U // Todo: remove it
-        bits.vpu.lastUop := false.B // Todo: remove it
-        bits.vpu.vmask := 0.U // Todo: remove it
-        bits.vpu.vl := 0.U // Todo: remove it
-        bits.vpu.nf := 0.U // Todo: remove it
-        bits.vpu.veew := 0.U // Todo: remove it
-        bits.vpu.isReverse := 0.U // Todo: remove it
-        bits.vpu.isExt := 0.U // Todo: remove it
-        bits.vpu.isNarrow := 0.U // Todo: remove it
-        bits.vpu.isDstMask := 0.U // Todo: remove it
-        bits.vpu.isOpMask := 0.U // Todo: remove it
-        bits.vpu.isMove := 0.U // Todo: remove it
-        bits.vpu.isDependOldVd := 0.U // Todo: remove it
-        bits.vpu.isWritePartVd := 0.U // Todo: remove it
-        bits.vpu.isVleff := false.B // Todo: remove it
-        bits.vpu.maskVecGen := 0.U // Todo: remove it
-        bits.vpu.sew8 := false.B // Todo: remove it
-        bits.vpu.sew16 := false.B // Todo: remove it
-        bits.vpu.sew32 := false.B // Todo: remove it
-        bits.vpu.sew64 := false.B // Todo: remove it
         bits.frm := uopInfo.frm
         bits.vm := uopInfo.vm
         bits.vtype := mopInfo.vtype
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index 57e97bf3709..9e3e844a146 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -280,7 +280,6 @@ object Exu {
       exuInput.vecWen.foreach(_ := this.ctrl.vpWen.get)
       exuInput.v0Wen.foreach(_ := this.ctrl.v0Wen.get)
       exuInput.vlWen.foreach(_ := this.ctrl.vlWen.get)
-      exuInput.vpu.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.oldVType.foreach(_ := this.ctrl.oldVType.get)
       exuInput.vtype.foreach(_ := this.ctrl.vtype.get)
       exuInput.flushPipe.foreach(_ := this.ctrl.flushPipe.get)
diff --git a/src/main/scala/xiangshan/backend/vector/fu/VecFunc.scala b/src/main/scala/xiangshan/backend/vector/fu/VecFunc.scala
index bfb3ce37e6a..f2da4bf657c 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/VecFunc.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/VecFunc.scala
@@ -4,7 +4,6 @@ import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util.{MuxCase, MuxLookup, Valid}
 import xiangshan._
-import xiangshan.backend.Bundles.VPUCtrlSignals
 import xiangshan.backend.datapath.DataConfig.V0Data
 import xiangshan.backend.decode.opcode.Opcode.VIAluOpcodes
 import xiangshan.backend.vector.VecIssueQueue.{BypassDelay, WakeUpBundle}
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index b2f4a1b70c3..303d110eb76 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -1150,11 +1150,7 @@ class LoadUnitS2(param: ExeUnitParams)(
   connectSamePort(stageInfo, in)
   stageInfo.uop.flushPipe := false.B
   stageInfo.uop.exceptionVec extendFrom exceptionVec
-  stageInfo.uop.vpu.vstart := Mux(
-    LoadEntrance.isReplay(entrance) || LoadEntrance.isFastReplay(entrance),
-    uop.vpu.vstart,
-    in.vecVaddrOffset.get >> uop.vpu.veew
-  )
+  // Todo[Vector]: support vector exception
   stageInfo.pmp.get := pmp
   stageInfo.nc.get := isNC
   stageInfo.mmio.get := isMMIO
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index 54c7108bbfa..f6221ca8f2d 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -756,7 +756,7 @@ class StoreUnitS3(param: ExeUnitParams)(
   wbData.uop.exceptionVec := Mux(headHasException, headExceptionVec, in.uop.exceptionVec)
   wbData.uop.trigger := Mux(headHasException, head.uop.trigger, in.uop.trigger)
   wbData.tlbException.get := Mux(headHasException, head.tlbException.get, in.tlbException.get)
-  wbData.uop.vpu.vstart := Mux(headHasException, head.uop.vpu.vstart, in.uop.vpu.vstart)
+  // Todo[Vector]: support vector exception
   wbData.isForVSnonLeafPTE.get := Mux(
     headHasException,
     head.isForVSnonLeafPTE.get,
```
