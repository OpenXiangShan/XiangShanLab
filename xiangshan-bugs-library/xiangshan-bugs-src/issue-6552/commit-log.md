# Commit Log
- Issue: #6552
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6552
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6552
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6552
- Changed files: 7
- Additions: 105
- Deletions: 10

## Files
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VFDivWrapper.scala`
- `src/main/scala/xiangshan/backend/vector/ExuParam.scala`
- `src/main/scala/xiangshan/backend/vector/IssuePipe.scala`
- `src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala`
- `src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala`
- `src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index fbce6642079..79e801dc3fa 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -497,7 +497,7 @@ case class XSCoreParameters
       IssueBlockParams(Seq(
         ExeUnitParams(
           "VFEX1",
-          Seq(VialuCfg, VfmaCfg, VidivCfg),
+          Seq(VialuCfg, VfmaCfg, VfdivCfg, VidivCfg),
           Seq(VfWB(port = 4, 0)),
           Seq(Seq(VfRD(3, 0)), Seq(VfRD(4, 0)), Seq(VfRD(5, 0))),
           vlRD = VlRD(1, 0),
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VFDivWrapper.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VFDivWrapper.scala
new file mode 100644
index 00000000000..a4bac5cb445
--- /dev/null
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VFDivWrapper.scala
@@ -0,0 +1,95 @@
+package xiangshan.backend.fu.wrapper
+
+import chisel3._
+import chisel3.util._
+import org.chipsalliance.cde.config.Parameters
+import xiangshan.backend.decode.opcode.Opcode.VFDivOpcodes
+import xiangshan.backend.fu.vector.utils.VecDataSplitModule
+import xiangshan.backend.vector.fu.Func._
+import xiangshan.backend.vector.fu.{VecFuConfig, VecNonFixedLatFunc}
+import xiangshan.backend.vector.WbFuBusyTable
+import yunsuan.vector.Common.Fflags
+import yunsuan.vector.VectorFloatDivider
+
+class VFDivWrapper(cfg: VecFuConfig)(implicit p: Parameters) extends VecNonFixedLatFunc(cfg) {
+  private val dataWidth = cfg.destDataBits
+  private val dataWidthOfDataModule = 64
+  private val numVecModule = dataWidth / dataWidthOfDataModule
+
+  private val vs2Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
+  private val vs1Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
+  private val vfdivs = Seq.fill(numVecModule)(Module(new VectorFloatDivider))
+
+  private val ex0NextOpcode = ex0Next.bits.ctrl.opcode
+  private val ex0NextSew = ex0NextOpcode(2, 1)
+  private val sew = makePipeReg(ex0NextSew, pipeRegValids)
+  private val isSqrt = makePipeReg(VFDivOpcodes.isFSqrt(ex0NextOpcode), pipeRegValids)
+  private val ex0frm = in.frm.get
+
+  vs2Split.io.inVecData := ex0vs2
+  vs1Split.io.inVecData := ex0vs1
+
+  private val divReady = vfdivs.map(_.io.start_ready_o).reduce(_ && _)
+  private val divInFire = ex(0).valid && divReady
+  private val divFlush = nonFixedLatOutCtrl.robIdx.needFlush(in.flush)
+  private val divResultValid = vfdivs.map(_.io.finish_valid_o).reduce(_ && _)
+  private val divFflags = vfdivs.flatMap(_.io.fflags_o.asTypeOf(Vec(4, Fflags())).toSeq)
+  private val divFflagsE8 = Wire(Vec(dataWidth / 8, Fflags()))
+
+  for (i <- 0 until numVecModule; byte <- 0 until dataWidthOfDataModule / 8) {
+    val fflagsIdx = i * 4 + (byte / 2)
+    divFflagsE8(i * (dataWidthOfDataModule / 8) + byte) := MuxCase(
+      0.U.asTypeOf(Fflags()),
+      Seq(
+        (sew.ex0 === 1.U) -> divFflags(fflagsIdx),
+        (sew.ex0 === 2.U) -> divFflags(i * 4 + (byte / 4)),
+        (sew.ex0 === 3.U) -> divFflags(i * 4),
+      )
+    )
+  }
+
+  latchNonFixedLatOutCtrl(divInFire)
+
+  vfdivs.zipWithIndex.foreach {
+    case (mod, i) =>
+      mod.io.start_valid_i := ex(0).valid
+      mod.io.finish_ready_i := true.B
+      mod.io.flush_i := divFlush
+      mod.io.fp_format_i := sew.ex0
+      mod.io.opa_i := vs2Split.io.outVec64b(i)
+      mod.io.opb_i := vs1Split.io.outVec64b(i)
+      mod.io.frs2_i := 0.U
+      mod.io.frs1_i := 0.U
+      mod.io.is_frs2_i := false.B
+      mod.io.is_frs1_i := false.B
+      mod.io.is_sqrt_i := isSqrt.ex0
+      mod.io.rm_i := ex0frm
+      mod.io.is_vec_i := true.B
+      mod.io.fp_aIsFpCanonicalNAN := false.B
+      mod.io.fp_bIsFpCanonicalNAN := false.B
+  }
+
+  out.ex(0).valid := divResultValid
+  out.ex(0).bits.data.vec.foreach {
+    case vecData =>
+      vecData.normal := Cat(vfdivs.map(_.io.fpdiv_res_o).reverse)
+      vecData.narrow := 0.U.asTypeOf(vecData.narrow)
+      vecData.maskE8 := 0.U.asTypeOf(vecData.maskE8)
+      vecData.maskE16 := 0.U.asTypeOf(vecData.maskE16)
+      vecData.maskE32 := 0.U.asTypeOf(vecData.maskE32)
+      vecData.maskE64 := 0.U.asTypeOf(vecData.maskE64)
+      vecData.fflagsE8.get := divFflagsE8
+      vecData.narrowFflagsE8.get := 0.U.asTypeOf(vecData.narrowFflagsE8.get)
+  }
+
+  // The divider has no latency output. Reserve the non-fixed-latency WB
+  // entry conservatively when the request is accepted; the result wakeup
+  // below releases dependent vector operations at the actual completion.
+  outFuLat.valid := divInFire
+  outFuLat.bits := ((1 << WbFuBusyTable.NonFixedLatencyWidth) - 1).U
+
+  private val resultLatency = Wire(Valid(UInt(WbFuBusyTable.NonFixedLatencyWidth.W)))
+  resultLatency.valid := divResultValid
+  resultLatency.bits := 0.U
+  connectNonFixedLatWakeUp(resultLatency, divFlush, divResultValid)
+}
diff --git a/src/main/scala/xiangshan/backend/vector/ExuParam.scala b/src/main/scala/xiangshan/backend/vector/ExuParam.scala
index 44178acfabb..b254a79640a 100644
--- a/src/main/scala/xiangshan/backend/vector/ExuParam.scala
+++ b/src/main/scala/xiangshan/backend/vector/ExuParam.scala
@@ -305,7 +305,7 @@ class ExuParam(
   @BeanProperty
   var exeUnitParams: ExeUnitParams = _
 
-  def nonFixedLatFuConfigs: Seq[VecFuConfig] = fuConfigs.filter(_.fuType == FuType.vidiv)
+  def nonFixedLatFuConfigs: Seq[VecFuConfig] = fuConfigs.filter(cfg => Seq(FuType.vidiv, FuType.vfdiv).contains(cfg.fuType))
 
   def numNonFixedLatFu: Int = nonFixedLatFuConfigs.size
 
diff --git a/src/main/scala/xiangshan/backend/vector/IssuePipe.scala b/src/main/scala/xiangshan/backend/vector/IssuePipe.scala
index 0c39fcdf088..43c1f74b193 100644
--- a/src/main/scala/xiangshan/backend/vector/IssuePipe.scala
+++ b/src/main/scala/xiangshan/backend/vector/IssuePipe.scala
@@ -257,12 +257,12 @@ class IssuePipe(
 
   out.ex0 := ex0
 
-  private val is0FixedLatVpWen = is0.bits.vpWen && !FuType.FuTypeOrR(is0.bits.fuType, FuType.vidiv)
-  private val is1FixedLatVpWen = is1.bits.vpWen && !FuType.FuTypeOrR(is1.bits.fuType, FuType.vidiv)
+  private val is0FixedLatVpWen = is0.bits.vpWen && !FuType.FuTypeOrR(is0.bits.fuType, FuType.vidiv, FuType.vfdiv)
+  private val is1FixedLatVpWen = is1.bits.vpWen && !FuType.FuTypeOrR(is1.bits.fuType, FuType.vidiv, FuType.vfdiv)
   private val is2FixedLatVpWen =
-    is2.bits.ctrl.vpWen.getOrElse(false.B) && !FuType.FuTypeOrR(is2.bits.ctrl.fuType, FuType.vidiv)
+    is2.bits.ctrl.vpWen.getOrElse(false.B) && !FuType.FuTypeOrR(is2.bits.ctrl.fuType, FuType.vidiv, FuType.vfdiv)
   private val ex0FixedLatVpWen =
-    ex0.bits.ctrl.vpWen.getOrElse(false.B) && !FuType.FuTypeOrR(ex0.bits.ctrl.fuType, FuType.vidiv)
+    ex0.bits.ctrl.vpWen.getOrElse(false.B) && !FuType.FuTypeOrR(ex0.bits.ctrl.fuType, FuType.vidiv, FuType.vfdiv)
 
   private val is0WakeupValid: Bool = is0.valid && is0FixedLatVpWen && 0.U === is0.bits.latency
   private val is1WakeupValid: Bool = is1.valid && is1FixedLatVpWen && 1.U === is1.bits.latency
diff --git a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
index d9cc42aa93d..6294588c8d6 100644
--- a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
@@ -809,7 +809,7 @@ object VecIssueQueue {
     sink.foreach { in =>
       in.fromIssueQueue.zip(wbPortIds).foreach { case (portIn, portId) =>
         val matches = matchedDeqOps(portId).map { case (deqPort, deqIdx) =>
-          val isNonFixedLatFu = FuType.FuTypeOrR(deqPort.bits.fuType, FuType.vidiv)
+          val isNonFixedLatFu = FuType.FuTypeOrR(deqPort.bits.fuType, FuType.vidiv, FuType.vfdiv)
           val valid = deqPort.valid && deqWen(deqIdx) && !isNonFixedLatFu
           val slot = WbFuBusyTable.writebackSlot(deqPort.bits.latency, busyTableInsertLatencyOffset)
           WbIssueMatch(valid, slot)
@@ -834,7 +834,7 @@ object VecIssueQueue {
 
       in.fromIssueQueueNonFixedLatFu.zip(wbPortIds).foreach { case (portIn, portId) =>
         val matches = matchedDeqOps(portId).map { case (deqPort, deqIdx) =>
-          val isNonFixedLatFu = FuType.FuTypeOrR(deqPort.bits.fuType, FuType.vidiv)
+          val isNonFixedLatFu = FuType.FuTypeOrR(deqPort.bits.fuType, FuType.vidiv, FuType.vfdiv)
           deqPort.valid && deqWen(deqIdx) && isNonFixedLatFu
         }
 
diff --git a/src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala b/src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala
index f148e7a422d..29e2d2279d6 100644
--- a/src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala
+++ b/src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala
@@ -244,7 +244,7 @@ object WbFuBusyTable {
     writebackSlot: UInt,
     fuType: UInt,
   ): Bool = {
-    val isNonFixedLatFu = FuType.FuTypeOrR(fuType, FuType.vidiv)
+    val isNonFixedLatFu = FuType.FuTypeOrR(fuType, FuType.vidiv, FuType.vfdiv)
     targetPortId match {
       case Some(portId) =>
         val wbPortIdx = wbPortIds.indexOf(portId)
diff --git a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
index 20ad5979ec3..60479cb8df1 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
@@ -297,7 +297,7 @@ object VecFuConfig {
   val VmoveCfg = VecFuConfig.fromFuConfig(FuConfig.VmoveCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VMove(cfg)(p).suggestName("Vmove")))
   val VfaluCfg = VecFuConfig.fromFuConfig(FuConfig.VfaluCfg)
   val VfmaCfg  = VecFuConfig.fromFuConfig(FuConfig.VfmaCfg,  (p: Parameters, cfg: VecFuConfig) => Module(new VFMacWrapper(cfg)(p).suggestName("Vfma")))
-  val VfdivCfg = VecFuConfig.fromFuConfig(FuConfig.VfdivCfg)
+  val VfdivCfg = VecFuConfig.fromFuConfig(FuConfig.VfdivCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VFDivWrapper(cfg)(p).suggestName("Vfdiv")))
   val VfcvtCfg = VecFuConfig.fromFuConfig(FuConfig.VfcvtCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VCVTWrapper(cfg)(p).suggestName("Vfcvt")))
   val VSha256msCfg = VecFuConfig.fromFuConfig(FuConfig.VSha256msCfg)
   val VSha256cCfg = VecFuConfig.fromFuConfig(FuConfig.VSha256cCfg)
```
