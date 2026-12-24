# Commit Log
- Issue: #6471
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6471
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6471
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6471
- Changed files: 5
- Additions: 119
- Deletions: 92

## Files
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/fu/vector/VIMacU.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VIMacU.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`
- `src/main/scala/xiangshan/backend/vector/LatDecoder.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index ae5ee9943a0..136e094434d 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -486,7 +486,7 @@ case class XSCoreParameters
       IssueBlockParams(Seq(
         ExeUnitParams(
           "VFEX0",
-          Seq(VialuCfg, VmoveCfg),
+          Seq(VialuCfg, VimacCfg, VmoveCfg),
           Seq(VfWB(port = 3, 0), IntWB(port = 4, 1), FpWB(port = 6, 0)),
           Seq(Seq(VfRD(0, 0)), Seq(VfRD(1, 0)), Seq(VfRD(2, 0))),
           vlRD = VlRD(0, 0),
diff --git a/src/main/scala/xiangshan/backend/fu/vector/VIMacU.scala b/src/main/scala/xiangshan/backend/fu/vector/VIMacU.scala
deleted file mode 100644
index 8b8634e192f..00000000000
--- a/src/main/scala/xiangshan/backend/fu/vector/VIMacU.scala
+++ /dev/null
@@ -1,75 +0,0 @@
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
-//import yunsuan.vector.mac.VIMac
-//import yunsuan.VimacType
-//import xiangshan.{XSCoreParamsKey, FuType}
-//
-//
-//
-//class VIMacWrapper(implicit p: Parameters)  extends VPUDataModule {
-//
-//  needReverse := false.B
-//  needClearMask := false.B
-//
-//  // connect VIMac
-//  val vImac = Module(new VIMac)
-//  vImac.io.in.valid := io.in.valid
-//  vImac.io.in.bits.opcode := VimacType.getOpcode(in.uop.ctrl.fuOpType).asTypeOf(vImac.io.in.bits.opcode)
-//  vImac.io.in.bits.info.vm := in.uop.ctrl.vm
-//  vImac.io.in.bits.info.ma := in.uop.ctrl.vconfig.vtype.vma
-//  vImac.io.in.bits.info.ta := in.uop.ctrl.vconfig.vtype.vta
-//  vImac.io.in.bits.info.vlmul := in.uop.ctrl.vconfig.vtype.vlmul
-//  vImac.io.in.bits.info.vl := in.uop.ctrl.vconfig.vl
-//  vImac.io.in.bits.info.vstart := vstart // TODO :
-//  vImac.io.in.bits.info.uopIdx := in.uop.ctrl.uopIdx
-//  vImac.io.in.bits.info.vxrm := vxrm
-//
-//  val srcVdType = Wire(new Bundle{
-//    val srcType2 = UInt(4.W)
-//    val srcType1 = UInt(4.W)
-//    val vdType = UInt(4.W)
-//  })
-//  srcVdType := VimacType.getSrcVdType(in.uop.ctrl.fuOpType, in.uop.ctrl.vconfig.vtype.vsew(1,0)).asTypeOf(srcVdType.cloneType)
-//  vImac.io.in.bits.srcType(0) := srcVdType.srcType2
-//  vImac.io.in.bits.srcType(1) := srcVdType.srcType1
-//  vImac.io.in.bits.vdType := srcVdType.vdType
-//  vImac.io.in.bits.vs1 := vs1
-//  vImac.io.in.bits.vs2 := vs2
-//  vImac.io.in.bits.old_vd := in.src(2)
-//  vImac.io.in.bits.mask := mask
-//
-//  // connect io
-//  io.out.bits.data := vImac.io.out.bits.vd
-//  vxsat := vImac.io.out.bits.vxsat
-//  io.out.valid := vImac.io.out.valid
-//}
-//
-//class VIMacU(implicit p: Parameters) extends VPUSubModule(p(XSCoreParamsKey).VLEN) {
-//  XSError(io.in.valid && io.in.bits.uop.ctrl.fuOpType === VimacType.dummy, "Vimac OpType not supported")
-//  override val dataModule = Seq(Module(new VIMacWrapper))
-//  override val select = Seq(
-//    io.in.bits.uop.ctrl.fuType === FuType.vimac
-//  )
-//  connectDataModule
-//}
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VIMacU.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VIMacU.scala
index 1febecf6b85..0bf6992e7eb 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VIMacU.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VIMacU.scala
@@ -1,22 +1,123 @@
 package xiangshan.backend.fu.wrapper
 
-import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util._
-import utility.XSError
-import xiangshan.backend.fu.FuConfig
-import xiangshan.backend.fu.vector.Bundles.VSew
-import xiangshan.backend.fu.vector.utils.VecDataSplitModule
-import xiangshan.backend.fu.vector.{Mgu, Utils, VecPipedFuncUnit, VecSrcTypeModule}
-import xiangshan.ExceptionNO
-import yunsuan.VialuFixType
-import yunsuan.encoding.{VdType, Vs1IntType, Vs2IntType}
-import yunsuan.vector.mac.VIMac64b
+import org.chipsalliance.cde.config.Parameters
 import xiangshan.backend.decode.opcode.Opcode.VIMacOpcodes
-import xiangshan.backend.vector.fu.VecFixLatFunc
-import xiangshan.backend.vector.fu.VecFuConfig
+import xiangshan.backend.vector.fu.Func._
+import xiangshan.backend.vector.fu.{VecFixLatFunc, VecFuConfig}
+import yunsuan.vector.Common._
+import yunsuan.vector.mac.VIMac64b
 
 class VIMacU(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFunc(cfg) {
-  // Stub: VIMacU requires VecFixLatFunc/VecFuConfig infrastructure not yet ported
-  out.ex := 0.U.asTypeOf(out.ex)
-}
\ No newline at end of file
+  import VIMacOpcodes._
+
+  // params alias
+  private val dataWidth = cfg.destDataBits
+  private val dataWidthOfDataModule = 64
+  private val numVecModule = dataWidth / dataWidthOfDataModule
+
+  // io alias
+  private implicit val opcode: UInt = fuOpType
+  private val ex0NextOpcode = ex0Next.bits.ctrl.opcode
+  private val exchangeVs2Vd = overWriteMultiplicand
+
+  private val sel8     = VIMacOpcodes.isSourceE8(opcode)
+  private val sel16    = VIMacOpcodes.isSourceE16(opcode)
+  private val sel32    = VIMacOpcodes.isSourceE32(opcode)
+  private val sel64    = VIMacOpcodes.isSourceE64(opcode)
+  private val vs1Sign  = VIMacOpcodes.vs1Sign(opcode)
+  private val vs2Sign  = VIMacOpcodes.vs2Sign(opcode)
+  private val vdSign   = VIMacOpcodes.vdSign(opcode)
+  private val isSub    = VIMacOpcodes.isSub(opcode)
+  private val highHalf = VIMacOpcodes.ishighHalf(opcode)
+  private val isMacc   = VIMacOpcodes.isVmaccType(opcode)
+  private val isFixP   = VIMacOpcodes.isFixP(opcode)
+  private val ex0NextWiden = VIMacOpcodes.isWiden(ex0NextOpcode)
+  private val widen = makePipeReg(ex0NextWiden, pipeRegValids)
+
+  // modules
+  private val vimacs = Seq.fill(numVecModule)(Module(new VIMac64b))
+
+  /**
+    * [[vimacs]]'s in connection
+    */
+
+  private val vs2Vec = WireInit(ex0vs2.splitToVecN(numVecModule))
+  private val vs1Vec = WireInit(ex0vs1.splitToVecN(numVecModule))
+  private val oldVdVec = WireInit(ex0oldVd.splitToVecN(numVecModule))
+  private val vs2NarrowVec = WireInit(ex0vs2.splitToVecN(numVecModule * 2))
+  private val vs1NarrowVec = WireInit(ex0vs1.splitToVecN(numVecModule * 2))
+
+  // Vec(vs2(31,0), vs2(63,32), vs2(95,64), vs2(127,96)) ==>
+  // Vec(
+  //   Cat(vs2(95,64),  vs2(31,0)),
+  //   Cat(vs2(127,96), vs2(63,32)),
+  // )
+  private val vs2GroupedVec: Vec[UInt] = VecInit(vs2NarrowVec.grouped(2).toSeq.transpose.map(x => Cat(x.reverse)))
+  private val vs1GroupedVec: Vec[UInt] = VecInit(vs1NarrowVec.grouped(2).toSeq.transpose.map(x => Cat(x.reverse)))
+
+  private val vs2VecUsed: Vec[UInt] = Mux(widen.ex0, vs2GroupedVec, vs2Vec)
+  private val vs1VecUsed: Vec[UInt] = Mux(widen.ex0, vs1GroupedVec, vs1Vec)
+  private val oldVdVecUsed: Vec[UInt] = WireInit(oldVdVec)
+
+  vimacs.zipWithIndex.foreach {
+    case (mod, i) =>
+      mod.in.info.uopIdx            := ex0uopIdx
+      mod.in.info.vxrm.bits         := vxrm
+      mod.in.ex0.valid              := ex(0).valid
+      mod.in.ex0.bits.ctrl.sewIs8   := sel8
+      mod.in.ex0.bits.ctrl.sewIs16  := sel16
+      mod.in.ex0.bits.ctrl.sewIs32  := sel32
+      mod.in.ex0.bits.ctrl.sewIs64  := sel64
+      mod.in.ex0.bits.ctrl.vs1Sign  := vs1Sign
+      mod.in.ex0.bits.ctrl.vs2Sign  := vs2Sign
+      mod.in.ex0.bits.ctrl.vdSign   := vdSign
+      mod.in.ex0.bits.ctrl.isSub    := isSub
+      mod.in.ex0.bits.ctrl.highHalf := highHalf
+      mod.in.ex0.bits.ctrl.isMacc   := isMacc
+      mod.in.ex0.bits.ctrl.widen    := widen.ex0
+      mod.in.ex0.bits.ctrl.isFixP   := isFixP
+      mod.in.ex0.bits.data.vs1      := vs1VecUsed(i)
+      mod.in.ex0.bits.data.vs2      := Mux(!exchangeVs2Vd, vs2VecUsed(i), oldVdVecUsed(i))
+      mod.in.ex0.bits.data.oldVd    := Mux(!exchangeVs2Vd, oldVdVecUsed(i), vs2VecUsed(i))
+
+      mod.in.ex1Valid := ex(1).valid
+  }
+
+  out.ex(0).bits.data.vec.foreach {
+    case vecData =>
+      vecData.normal  := 0.U
+      vecData.narrow  := 0.U
+      vecData.maskE8  := 0.U
+      vecData.maskE16 := 0.U
+      vecData.maskE32 := 0.U
+      vecData.maskE64 := 0.U
+      vecData.vxsatE8.foreach(_ := 0.U.asTypeOf(vecData.vxsatE8.get))
+      vecData.narrowVxsatE8.foreach(_ := 0.U.asTypeOf(vecData.narrowVxsatE8.get))
+  }
+
+  out.ex(1).bits.data.vec.foreach {
+    case vecData =>
+      vecData.normal  := 0.U
+      vecData.narrow  := 0.U
+      vecData.maskE8  := 0.U
+      vecData.maskE16 := 0.U
+      vecData.maskE32 := 0.U
+      vecData.maskE64 := 0.U
+      vecData.vxsatE8.foreach(_ := 0.U.asTypeOf(vecData.vxsatE8.get))
+      vecData.narrowVxsatE8.foreach(_ := 0.U.asTypeOf(vecData.narrowVxsatE8.get))
+  }
+
+  out.ex(2).bits.data.vec.foreach {
+    case vecData =>
+      vecData.normal  := Cat(vimacs.map(_.out.ex2.vd).reverse)
+      vecData.narrow  := Cat(vimacs.map(_.out.ex2.narrowVd).reverse)
+      vecData.maskE8  := Cat(vimacs.map(_.out.ex2.mask.e8).reverse)
+      vecData.maskE16 := Cat(vimacs.map(_.out.ex2.mask.e16).reverse)
+      vecData.maskE32 := Cat(vimacs.map(_.out.ex2.mask.e32).reverse)
+      vecData.maskE64 := Cat(vimacs.map(_.out.ex2.mask.e64).reverse)
+      vecData.vxsatE8.get := vimacs.flatMap(_.out.ex2.vxsat.asBools)
+      vecData.narrowVxsatE8.get := vimacs.flatMap(_.out.ex2.narrowVxsat.asBools)
+  }
+}
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index cb6d7cd76be..cf10019031c 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -52,13 +52,13 @@ class Exu(val param: ExuParam)(implicit val p: Parameters) extends Module with H
   inEx.valid := in.uop.valid
   inEx.bits :<#= in.uop.bits
   inEx.bits.fuSel := VecInit(param.fuConfigs.map(_.fuSel2(in.uop.bits)))
+  inEx.bits.data.src := bypass.out.src
 
   ex zip (inEx +: ex) foreach {
     case (sink: ValidIO[Exu.ExStage], source: ValidIO[Exu.ExStage]) =>
       sink.valid := source.valid && !source.bits.ctrl.robIdx.needFlush(in.flush)
       when(source.valid) {
         sink.bits := source.bits
-        sink.bits.data.src := bypass.out.src
       }
   }
 
diff --git a/src/main/scala/xiangshan/backend/vector/LatDecoder.scala b/src/main/scala/xiangshan/backend/vector/LatDecoder.scala
index da6719edcaa..867491b060e 100644
--- a/src/main/scala/xiangshan/backend/vector/LatDecoder.scala
+++ b/src/main/scala/xiangshan/backend/vector/LatDecoder.scala
@@ -33,6 +33,7 @@ class LatDecoder(opcodesSeq: Seq[Opcodes]) extends Module {
 object LatDecoder {
   val opcodes = Seq(
     VIAluOpcodes,
+    VIMacOpcodes,
     VMoveOpcodes,
     StuOpcodes,
   )
```
