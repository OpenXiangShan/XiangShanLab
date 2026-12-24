# Commit Log
- Issue: #6478
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6478
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6478
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6478
- Changed files: 13
- Additions: 22
- Deletions: 191

## Files
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnit.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala`
- `src/main/scala/xiangshan/backend/fu/FuConfig.scala`
- `src/main/scala/xiangshan/backend/fu/FuType.scala`
- `src/main/scala/xiangshan/backend/fu/FuncUnit.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VIAluFix.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`
- `src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 20013e03c35..7e6e0d33f23 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -966,15 +966,6 @@ object Bundles {
     }
   }
 
-  class VIAluCtrlSignals(implicit p: Parameters) extends XSBundle {
-    val widenVs2 = Bool()
-    val widen = Bool()
-    val isVf2 = Bool()
-    val isVf4 = Bool()
-    val isVf8 = Bool()
-    val isAddCarry = Bool()
-  }
-
   // [IssueQueue]--> DataPath
   class Og0InUop(
                                   val iqParams: IssueBlockParams,
@@ -1259,7 +1250,6 @@ object Bundles {
     val fflagsWen     = if (params.writeFflags)   Some(Bool())                       else None
     val oldVType      = Option.when(params.writeVType)(VType())
     val vtype         = Option.when(params.readVlRf)(VType())
-    val vialuCtrl     = if (params.needVIaluCtrl) Some(new VIAluCtrlSignals)          else None
     val flushPipe     = if (params.flushPipe)     Some(Bool())                        else None
     val rasAction     = if (params.hasRasAction)  Some(BranchAttribute.RasAction())   else None
     val pc            = if (params.needPc || params.aluNeedPc)        Some(UInt(VAddrData().dataWidth.W)) else None
@@ -1377,7 +1367,6 @@ object Bundles {
     val frm            = Option.when(params.needSrcFrm)(Frm())
     val oldVType       = Option.when(params.writeVType)(VType())
     val vtype          = Option.when(params.readVlRf)(VType())
-    val vialuCtrl      = Option.when(params.needVIaluCtrl)(new VIAluCtrlSignals)
     val flushPipe      = Option.when(params.flushPipe)(Bool())
     val rasAction      = Option.when(params.hasRasAction)(BranchAttribute.RasAction())
     val isRVC          = Option.when(params.needIsRVC || params.aluNeedPc)(Bool())
diff --git a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
index 1bc039b8625..5d64473251e 100644
--- a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
+++ b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
@@ -1,22 +1,19 @@
 package xiangshan.backend.datapath
 
-import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util._
+import org.chipsalliance.cde.config.Parameters
 import utility.{GatedValidRegNext, SignExt, ZeroExt}
-import utils.SeqUtils._
 import xiangshan._
 import xiangshan.backend.BackendParams
-import xiangshan.backend.Bundles.{ExuBypassBundle, ExuInput, ExuVec, ImmInfo}
-import xiangshan.backend.issue._
+import xiangshan.backend.Bundles._
 import xiangshan.backend.datapath.DataConfig.RegDataMaxWidth
 import xiangshan.backend.decode.ImmUnion
-import xiangshan.backend.regcache._
-import xiangshan.backend.Bundles._
 import xiangshan.backend.decode.opcode.Opcode.VIAluOpcodes
-import xiangshan.backend.fu.{FuConfig, FuType}
+import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.vector.Utils.{SplitMask, VecDataToMaskDataVec}
-import yunsuan.VialuFixType
+import xiangshan.backend.issue._
+import xiangshan.backend.regcache._
 import xiangshan.backend.vector.datapath.VecImmExtractor
 
 class BypassNetworkIO()(implicit p: Parameters, params: BackendParams) extends XSBundle {
@@ -73,7 +70,7 @@ class BypassNetworkIO()(implicit p: Parameters, params: BackendParams) extends X
     }
   }
 
-  val toDataPath: Vec[RCWritePort] = Vec(params.getIntExuRCWriteSize + params.getMemExuRCWriteSize, 
+  val toDataPath: Vec[RCWritePort] = Vec(params.getIntExuRCWriteSize + params.getMemExuRCWriteSize,
     Flipped(new RCWritePort(params.intSchdParams.get.rfDataWidth, RegCacheIdxWidth, params.intSchdParams.get.pregIdxWidth, params.debugEn)))
 }
 
@@ -130,7 +127,7 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
   private val fromDPsHasBypass2Sink   = fromDPs.filter(x => x.bits.exuParams.isIQWakeUpSink && x.bits.exuParams.readVfRf && (x.bits.exuParams.isVfExeUnit || x.bits.exuParams.isMemExeUnit)).map(_.bits.exuParams.exuIdx)
 
   private val bypass2ValidVec3 = MixedVecInit(
-    fromDPsHasBypass2Sink.map(forwardOrBypassValidVec3(_)).map(exu => VecInit(exu.map(exuOH => 
+    fromDPsHasBypass2Sink.map(forwardOrBypassValidVec3(_)).map(exu => VecInit(exu.map(exuOH =>
       VecInit(fromDPsHasBypass2Source.map(exuOH(_))).asUInt
     )))
   )
@@ -192,7 +189,6 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
     val fuOpType = exuInput.bits.fuOpType
     val fuType = exuInput.bits.fuType
     val isAlu = FuType.isAlu(fuType)
-    val isViAlu = FuType.isVIAluF(fuType)
 
     exuInput.bits.src.zipWithIndex.foreach { case (src, srcIdx) =>
       val dataSource = exuInput.bits.dataSources(srcIdx)
@@ -261,64 +257,6 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
     exuInput.bits.copySrc.foreach(_.map(copysrc =>
       copysrc.zip(exuInput.bits.src).foreach{ case(copy, src) => copy := src}
     ))
-
-    if (exuParm.needVPUCtrl) {
-      val allMaskTrue = VecInit(Seq.fill(VLEN)(true.B)).asUInt
-      val allMaskFalse = VecInit(Seq.fill(VLEN)(false.B)).asUInt
-      val srcMask = Wire(UInt(VLEN.W))
-      val vpu = exuInput.bits.vpu.get
-      val vsew = vpu.vsew
-      val vuopIdx = vpu.vuopIdx
-      srcMask := vpu.vmask
-      if (exuParm.hasMaskWakeUp) {
-        val maskWakeUpFus = exuParm.fuConfigs.distinct.filter(_.maskWakeUp).map(x => x.fuType.U)
-        val maskWakeUpFu = maskWakeUpFus.map(_ === fuType).reduce(_ || _)
-        when (maskWakeUpFu) {
-          val maskIn = exuInput.bits.v0.get
-          val vm = vpu.vm
-          srcMask := MuxCase(maskIn, Seq(
-            vm -> allMaskTrue,
-          ))
-        }
-      }
-      val maskDataVec = VecDataToMaskDataVec(srcMask, vsew)
-      val maskVec = Wire(UInt((VLEN / 8).W))
-      maskVec := SplitMask(maskDataVec(vuopIdx), vsew).asUInt
-
-      val sew8  = !vsew(1) & !vsew(0)
-      val sew16 = !vsew(1) &  vsew(0)
-      val sew32 =  vsew(1) & !vsew(0)
-      val sew64 =  vsew(1) &  vsew(0)
-
-      vpu.maskVecGen := maskVec
-      vpu.sew8  := sew8
-      vpu.sew16 := sew16
-      vpu.sew32 := sew32
-      vpu.sew64 := sew64
-    }
-
-    if (exuParm.hasVIAluFu) {
-      when (isViAlu) {
-        val isExt = exuInput.bits.vpu.get.isExt
-        val vialuCtrl = exuInput.bits.vialuCtrl.get
-        val widenVs2 = VIAluOpcodes.isWidenVs2(fuOpType)
-        val widen = VIAluOpcodes.isWiden(fuOpType)
-        val isVf2 = VIAluOpcodes.isExt2(fuOpType)
-        val isVf4 = VIAluOpcodes.isExt4(fuOpType)
-        val isVf8 = VIAluOpcodes.isExt8(fuOpType)
-        val isAddCarry = VIAluOpcodes.isAddCarry(fuOpType)
-
-        vialuCtrl.widenVs2 := widenVs2
-        vialuCtrl.widen := widen
-        vialuCtrl.isVf2 := isVf2
-        vialuCtrl.isVf4 := isVf4
-        vialuCtrl.isVf8 := isVf8
-        vialuCtrl.isAddCarry := isAddCarry
-      }.otherwise {
-        val vialuCtrl = exuInput.bits.vialuCtrl.get
-        vialuCtrl := 0.U.asTypeOf(vialuCtrl)
-      }
-    }
   }
 
   // to reg cache
@@ -341,7 +279,7 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
 
   println(s"[BypassNetwork] WriteRegCacheExuNum: ${forwardIntWenVec.size}")
 
-  io.toDataPath.zipWithIndex.foreach{ case (x, i) => 
+  io.toDataPath.zipWithIndex.foreach{ case (x, i) =>
     x.wen := bypassIntWenVec(i)
     x.addr := DontCare
     x.data := bypassRCDataVec(i)
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
index 6181d4a90e2..fed9d8e22c3 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
@@ -195,7 +195,6 @@ class ExeUnitImp(implicit p: Parameters, val exuParams: ExeUnitParams) extends X
       sink.bits.ctrl.predictInfo .foreach(x => x := source.bits.ctrl.predictInfo.get)
       sink.bits.ctrl.fflagsWen   .foreach(x => x := source.bits.ctrl.fflagsWen.get)
       sink.bits.ctrl.vpu         .foreach(x => x := source.bits.ctrl.vpu.get)
-      sink.bits.ctrl.vialuCtrl   .foreach(x => x := source.bits.ctrl.vialuCtrl.get)
       sink.bits.ctrl.vpu         .foreach(x => x.fpu.isFpToVecInst := 0.U)
       sink.bits.ctrl.vpu         .foreach(x => x.fpu.isFP32Instr   := 0.U)
       sink.bits.ctrl.vpu         .foreach(x => x.fpu.isFP64Instr   := 0.U)
@@ -235,7 +234,6 @@ class ExeUnitImp(implicit p: Parameters, val exuParams: ExeUnitParams) extends X
       sink.vpu.foreach(x => x.fpu.isFP32Instr := 0.U)
       sink.vpu.foreach(x => x.fpu.isFP64Instr := 0.U)
       sink.vpu.foreach(x => x.maskVecGen := 0.U)
-      sink.vialuCtrl.foreach(x => x := 0.U.asTypeOf(new VIAluCtrlSignals))
       sink.oldVType.foreach(x => x := source.ctrl.oldVType.get)
       sink.frm.foreach(_ := source.ctrl.frm.get)
       val sinkData = fu.io.in.bits.dataPipe.get(i)
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
index 2b534538a53..5b896a1c850 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
@@ -104,7 +104,6 @@ case class ExeUnitParams(
   val needSrcFrm: Boolean = fuConfigs.map(_.needSrcFrm).reduce(_ || _)
   val needSrcVxrm: Boolean = fuConfigs.map(_.needSrcVxrm).reduce(_ || _)
   val needVPUCtrl: Boolean = fuConfigs.map(_.needVecCtrl).reduce(_ || _)
-  val needVIaluCtrl: Boolean = fuConfigs.map(_.needVIaluCtrl).reduce(_ || _)
   val writeVConfig: Boolean = fuConfigs.map(_.writeVlRf).reduce(_ || _)
   val writeVType: Boolean = fuConfigs.map(_.writeVType).reduce(_ || _)
   val needCriticalErrors: Boolean = fuConfigs.map(_.needCriticalErrors).reduce(_ || _)
@@ -354,8 +353,6 @@ case class ExeUnitParams(
 
   def hasVStdFu = fuConfigs.map(_.name == "vstd").reduce(_ || _)
 
-  def hasVIAluFu = fuConfigs.map(_.fuType == FuType.vialuF).reduce(_ || _)
-
   def CanCompress = !hasBrhFu || (hasBrhFu && hasi2vFu)
 
   def hasMaskWakeUp = fuConfigs.map(_.maskWakeUp).reduce(_ || _)
diff --git a/src/main/scala/xiangshan/backend/fu/FuConfig.scala b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
index 07e77e67883..7417e2db159 100644
--- a/src/main/scala/xiangshan/backend/fu/FuConfig.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
@@ -165,11 +165,9 @@ case class FuConfig (
 
   def needVecCtrl: Boolean = {
     import FuType._
-    Seq(vipu, vialuF, vimac, vidiv, vppu, vfalu, vmove, vfma, vfdiv, vfcvt, vldu, vstu, vsha256ms, vsha256c).contains(fuType)
+    Seq(vipu, vialu, vimac, vidiv, vppu, vfalu, vmove, vfma, vfdiv, vfcvt, vldu, vstu, vsha256ms, vsha256c).contains(fuType)
   }
 
-  def needVIaluCtrl: Boolean = Seq(FuType.vialuF).contains(fuType)
-
   def needUncertainWakeup: Boolean = {
     FuConfig.needUncertainWakeupFuConfigs.contains(this)
   }
@@ -189,7 +187,7 @@ case class FuConfig (
 
   def isFence: Boolean = fuType == FuType.fence
 
-  def isVecArith: Boolean = fuType == FuType.vialuF || fuType == FuType.vimac ||
+  def isVecArith: Boolean = fuType == FuType.vialu || fuType == FuType.vimac ||
                             fuType == FuType.vppu || fuType == FuType.vipu ||
                             fuType == FuType.vfalu || fuType == FuType.vfma ||
                             fuType == FuType.vfdiv || fuType == FuType.vfcvt ||
@@ -561,8 +559,8 @@ object FuConfig {
   )
 
   val VialuCfg = FuConfig (
-    name = "vialuFix",
-    fuType = FuType.vialuF,
+    name = "vialu",
+    fuType = FuType.vialu,
     fuGen = null,
     srcData = Seq(
       Seq(VecData(), VecData(), VecData()),  // vs1, vs2, vd_old
diff --git a/src/main/scala/xiangshan/backend/fu/FuType.scala b/src/main/scala/xiangshan/backend/fu/FuType.scala
index dd99b173a3d..22eae1f308b 100644
--- a/src/main/scala/xiangshan/backend/fu/FuType.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuType.scala
@@ -40,7 +40,7 @@ object FuType extends ChiselOHEnum {
   // vec
   val vipu = addType(name = "vipu")
   val vmpu = addType(name = "vmpu")
-  val vialuF = addType(name = "vialuF")
+  val vialu = addType(name = "vialu")
   val vppu = addType(name = "vppu")
   val vimac = addType(name = "vimac")
   val vidiv = addType(name = "vidiv")
@@ -113,7 +113,7 @@ object FuType extends ChiselOHEnum {
   }
   val fpArithAll = Seq(falu, fcvt, fmac, fDivSqrt, f2v, fcmp)
   val scalaMemAll = Seq(ldu, stu, mou)
-  val vecOPI = Seq(vipu, vialuF, vppu, vimac, vidiv)
+  val vecOPI = Seq(vipu, vialu, vppu, vimac, vidiv)
   val vecOPF = Seq(vfalu, vfma, vfdiv, vfcvt)
   val vecVSET = Seq(vset)
   val vecArith = vecOPI ++ vecOPF
@@ -174,7 +174,7 @@ object FuType extends ChiselOHEnum {
 
   def isVArith(fuType: UInt): Bool = FuTypeOrR(fuType, vecArith)
 
-  def isVIAluF(fuType: UInt): Bool = FuTypeOrR(fuType, vialuF)
+  def isVIAlu(fuType: UInt): Bool = FuTypeOrR(fuType, vialu)
 
   def isVls(fuType: UInt): Bool = FuTypeOrR(fuType, vldu, vstu, vsegldu, vsegstu)
 
@@ -234,7 +234,7 @@ object FuType extends ChiselOHEnum {
     stu -> "store",
     mou -> "mou",
     vipu -> "vipu",
-    vialuF -> "vialuF",
+    vialu -> "vialu",
     vldu -> "vldu",
     vstu -> "vstu",
     vppu -> "vppu",
diff --git a/src/main/scala/xiangshan/backend/fu/FuncUnit.scala b/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
index 364f505db5c..9f439b93a2d 100644
--- a/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
@@ -6,7 +6,7 @@ import chisel3.util._
 import utility._
 import utils.OptionWrapper
 import xiangshan._
-import xiangshan.backend.Bundles.{VIAluCtrlSignals, VPUCtrlSignals}
+import xiangshan.backend.Bundles.VPUCtrlSignals
 import xiangshan.backend.rob.RobPtr
 import xiangshan.frontend.ftq.FtqPtr
 import xiangshan.backend.datapath.DataConfig._
@@ -70,7 +70,6 @@ class FuncUnitCtrlInput(cfg: FuConfig)(implicit p: Parameters) extends XSBundle
   val fflagsWen   = OptionWrapper(cfg.writeFflags, Bool())
   val vpu         = OptionWrapper(cfg.needVecCtrl, new VPUCtrlSignals)
   val oldVType    = Option.when(cfg.writeVType)(VType())
-  val vialuCtrl   = OptionWrapper(cfg.needVIaluCtrl, new VIAluCtrlSignals)
 }
 
 class FuncUnitCtrlOutput(cfg: FuConfig)(implicit p: Parameters) extends XSBundle {
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VIAluFix.scala b/src/main/scala/xiangshan/backend/fu/vector/VIAluFix.scala
deleted file mode 100644
index 83b4429232a..00000000000
--- a/src/main/scala/xiangshan/backend/fu/vector/VIAluFix.scala
+++ /dev/null
@@ -1,80 +0,0 @@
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
-//import utils._
-//import yunsuan.vector.alu.VIntFixpAlu
-//import yunsuan.VialuFixType
-//import xiangshan.{XSCoreParamsKey, FuType}
-//import yunsuan.vector.{SewOH, MaskExtract}
-//
-//
-//
-//class VIAluFixWrapper(implicit p: Parameters)  extends VPUDataModule {
-//
-//  needReverse := VialuFixType.needReverse(ctrl.fuOpType)
-//  needClearMask := VialuFixType.needClearMask(ctrl.fuOpType)
-//
-//  // connect VIAlu
-//  val vIntFixpAlu = Module(new VIntFixpAlu)
-//  vIntFixpAlu.io.in.opcode := VialuFixType.getOpcode(in.uop.ctrl.fuOpType).asTypeOf(vIntFixpAlu.io.in.opcode)
-//  vIntFixpAlu.io.in.info.vm := in.uop.ctrl.vm
-//  vIntFixpAlu.io.in.info.ma := in.uop.ctrl.vconfig.vtype.vma
-//  vIntFixpAlu.io.in.info.ta := in.uop.ctrl.vconfig.vtype.vta
-//  vIntFixpAlu.io.in.info.vlmul := in.uop.ctrl.vconfig.vtype.vlmul
-//  vIntFixpAlu.io.in.info.vl := in.uop.ctrl.vconfig.vl
-//
-//  vIntFixpAlu.io.in.info.vstart := vstart // TODO :
-//  vIntFixpAlu.io.in.info.uopIdx := in.uop.ctrl.uopIdx
-//
-//  vIntFixpAlu.io.in.info.vxrm := vxrm
-//  val srcVdType = Wire(new Bundle{
-//    val srcType2 = UInt(4.W)
-//    val srcType1 = UInt(4.W)
-//    val vdType   = UInt(4.W)
-//  })
-//  srcVdType := VialuFixType.getSrcVdType(in.uop.ctrl.fuOpType, in.uop.ctrl.vconfig.vtype.vsew(1,0)).asTypeOf(srcVdType.cloneType)
-//  vIntFixpAlu.io.in.srcType(0) := srcVdType.srcType2
-//  vIntFixpAlu.io.in.srcType(1) := srcVdType.srcType1
-//  vIntFixpAlu.io.in.vdType := srcVdType.vdType
-//  vIntFixpAlu.io.in.vs1 := vs1
-//  vIntFixpAlu.io.in.vs2 := vs2
-//  vIntFixpAlu.io.in.old_vd := in.src(2)
-//
-//  val eewVs1 = SewOH(srcVdType.srcType1(1, 0))
-//  val eewVd = SewOH(srcVdType.vdType(1, 0))
-//  val uopIdx = in.uop.ctrl.uopIdx
-//  val narrow = srcVdType.srcType2(1, 0) === 3.U && srcVdType.vdType(1, 0) === 2.U ||
-//    srcVdType.srcType2(1, 0) === 2.U && srcVdType.vdType(1, 0) === 1.U ||
-//    srcVdType.srcType2(1, 0) === 1.U && srcVdType.vdType(1, 0) === 0.U
-//  val eewVm = Mux(srcVdType.vdType === 15.U, eewVs1, eewVd)
-//  val maskIdx = Mux(narrow, uopIdx >> 1, uopIdx)
-//  vIntFixpAlu.io.in.mask16b := MaskExtract(mask, maskIdx, eewVm)
-//  vIntFixpAlu.io.ctrl.narrow := narrow
-//  vIntFixpAlu.io.ctrl.vstart_gte_vl := vstart >= in.uop.ctrl.vconfig.vl
-//
-//  // connect io
-//  io.out.bits.data := vIntFixpAlu.io.out.vd
-//  vxsat := vIntFixpAlu.io.out.vxsat
-//  io.out.valid := RegNext(io.in.valid)
-//}
-//
-//
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala b/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala
index bd4f37b8df9..a4409ab11b1 100644
--- a/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/vector/VecNonPipedFuncUnit.scala
@@ -1,15 +1,12 @@
 package xiangshan.backend.fu.vector
 
-import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util._
+import org.chipsalliance.cde.config.Parameters
 import utility.DataHoldBypass
-import xiangshan.backend.fu.vector.Bundles.VConfig
-import xiangshan.backend.fu.vector.utils.ScalaDupToVector
-import xiangshan.backend.fu.{FuConfig, FuncUnit}
 import xiangshan.ExceptionNO
 import xiangshan.backend.decode.opcode.Opcode.VIAluOpcodes
-import yunsuan.VialuFixType
+import xiangshan.backend.fu.{FuConfig, FuncUnit}
 
 class VecNonPipedFuncUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg)
   with VecFuncUnitAlias
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala b/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala
index a7c6ec0d51c..fa148d8c344 100644
--- a/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/vector/VecPipedFuncUnit.scala
@@ -1,15 +1,11 @@
 package xiangshan.backend.fu.vector
 
-import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util._
-import xiangshan._
+import org.chipsalliance.cde.config.Parameters
 import xiangshan.backend.decode.opcode.Opcode.VIAluOpcodes
 import xiangshan.backend.fu.FuConfig.VialuCfg
-import xiangshan.backend.fu.vector.Bundles.VConfig
-import xiangshan.backend.fu.vector.utils.ScalaDupToVector
 import xiangshan.backend.fu.{FuConfig, FuncUnit, HasPipelineReg}
-import yunsuan.VialuFixType
 import yunsuan.vector.Common._
 
 trait VecFuncUnitAlias { this: FuncUnit =>
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
index faab80c065d..ade7a257d46 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
@@ -77,7 +77,7 @@ object FuTypeField {
       case _: Opcode.VFCvtOpcodes.type => FuType.vfcvt
       case _: Opcode.VFMiscOpcodes.type => FuType.vfalu
       case _: Opcode.VSetOpcodes.type => FuType.vset
-      case _: Opcode.VIAluOpcodes.type => FuType.vialuF
+      case _: Opcode.VIAluOpcodes.type => FuType.vialu
       case _: Opcode.VMoveOpcodes.type => FuType.vmove
       case _: Opcode.VMAluOpcodes.type => FuType.vmpu
       case _: Opcode.VIMacOpcodes.type => FuType.vimac
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index cf10019031c..61287e534c2 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -252,7 +252,6 @@ object Exu {
       exuInput.vpu.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.oldVType.foreach(_ := this.ctrl.oldVType.get)
       exuInput.vtype.foreach(_ := this.ctrl.vtype.get)
-      exuInput.vialuCtrl.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.flushPipe.foreach(_ := this.ctrl.flushPipe.get)
       exuInput.rasAction.foreach(x => x := 0.U.asTypeOf(x))
       exuInput.pc.foreach(x => x := 0.U.asTypeOf(x))
diff --git a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
index c1f00c3719d..83b486e2fd5 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
@@ -178,7 +178,7 @@ case class VecFuConfig (
 
   def isVStd: Boolean = name == "vstd"
 
-  def isVecArith: Boolean = fuType == FuType.vialuF || fuType == FuType.vimac ||
+  def isVecArith: Boolean = fuType == FuType.vialu || fuType == FuType.vimac ||
                             fuType == FuType.vppu || fuType == FuType.vipu ||
                             fuType == FuType.vfalu || fuType == FuType.vfma ||
                             fuType == FuType.vfdiv || fuType == FuType.vfcvt ||
```
