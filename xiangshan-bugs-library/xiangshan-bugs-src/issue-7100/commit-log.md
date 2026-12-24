# Commit Log
- Issue: #7100
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7100
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7100
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7100
- Changed files: 6
- Additions: 33
- Deletions: 20

## Files
- `difftest`
- `ready-to-run`
- `src/main/scala/xiangshan/backend/fu/NewCSR/CSRCustom.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala`

## Diff
```diff
diff --git a/difftest b/difftest
index bcd505b3a01..e84e4f900ad 160000
--- a/difftest
+++ b/difftest
@@ -1 +1 @@
-Subproject commit bcd505b3a01f93b0f0f62c2c6842304819d02bd4
+Subproject commit e84e4f900ad280f76fc49c38bd98a350de168621
diff --git a/ready-to-run b/ready-to-run
index 4cf99835694..86874aec87c 160000
--- a/ready-to-run
+++ b/ready-to-run
@@ -1 +1 @@
-Subproject commit 4cf9983569432035d41956c65e6a58724b5954be
+Subproject commit 86874aec87c2528a17bb45de431bed7d4e9ab9ce
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSRCustom.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSRCustom.scala
index 93f25c5afb4..c79381f6d84 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSRCustom.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSRCustom.scala
@@ -107,6 +107,7 @@ class SlvpredctlBundle extends CSRBundle {
 }
 
 class SmblockctlBundle extends CSRBundle {
+  val PF_REFRESH_ENABLE                = RW(  32).withReset(true.B).withDescription("L1 TLB page-fault entry refresh enable.")
   val SBUFFER_TIMEOUT                  = SbufferTimeout(31, 10).withReset(SbufferTimeout.initValue).withDescription("Store-buffer flush timeout.")
   val HD_MISALIGN_LD_ENABLE            = RW(   9).withReset(true.B).withDescription("Enable hardware handling of misaligned loads.")
   val HD_MISALIGN_ST_ENABLE            = RW(   8).withReset(true.B).withDescription("Enable hardware handling of misaligned stores.")
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala
index 7eb714b0142..c9f850f83c5 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala
@@ -472,23 +472,36 @@ class InterruptFilter extends Module {
     0.U
   )
 
+  val vsIRModeCond = privState.isModeVS && vsstatusSIE || privState < PrivState.ModeVS
+  val vstopiNotZero = io.out.vstopi.IID.asUInt.orR || io.out.vstopi.IPRIO.asUInt.orR
+
   val vsIRVecTmp = Mux(
-    privState.isModeVS && vsstatusSIE || privState < PrivState.ModeVS,
+    vsIRModeCond,
     io.out.vstopi.IID.asUInt,
     0.U
   )
+  val vsIRValidTmp = vsIRModeCond && vstopiNotZero
 
   val mIRVecReg  = RegNext(mIRVecTmp,  0.U.asTypeOf(mIRVecTmp))
   val hsIRVecReg = RegNext(hsIRVecTmp, 0.U.asTypeOf(hsIRVecTmp))
   val vsIRVecReg = RegNext(vsIRVecTmp, 0.U.asTypeOf(vsIRVecTmp))
+  val vsIRValidReg = RegNext(vsIRValidTmp, false.B)
 
   val mIRNotZero  = mIRVecReg.orR
   val hsIRNotZero = hsIRVecReg.orR
-  val vsIRNotZero = vsIRVecReg.orR
+  val vsIRNotZero = vsIRValidReg
 
   val irToHS = !mIRNotZero && hsIRNotZero
   val irToVS = !mIRNotZero && !hsIRNotZero && vsIRNotZero
 
+  // virtual interrupt with hvictl injection
+  val SelectCandidate5 = onlyC5EnableReg ||
+                         C1C5EnableReg && ((!C2C5IsZero && (iprioC1 > iprioC2C5 || (iprioC1 === iprioC2C5) && !hvictlReg.DPR.asBool)) ||
+                                           (C2C5IsZero && !hvictlReg.DPR.asBool)) ||
+                         C3C5EnableReg && (!C2C5IsZero || !hvictlReg.DPR.asBool)
+  val viIsHvictlInjectReg = RegNext(vsIRModeCond && SelectCandidate5 && vstopiNotZero && io.in.mnstatusNMIE, false.B)
+  val vsIsHvictlInject = irToVS && viIsHvictlInjectReg
+
   val mIRVec  = mIRVecReg
   val hsIRVec = Mux(irToHS, hsIRVecReg, 0.U)
   val vsIRVec = Mux(irToVS, UIntToOH(vsIRVecReg, 64), 0.U)
@@ -509,7 +522,7 @@ class InterruptFilter extends Module {
     }
   }.reverse)
 
-  val vsMapHostIRVec = OHToUInt(vsMapHostIRVecTmp)
+  val vsMapHostIRVec = Mux(vsIsHvictlInject, vsIRVecReg, OHToUInt(vsMapHostIRVecTmp))
 
   dontTouch(vsMapHostIRVec)
 
@@ -540,19 +553,14 @@ class InterruptFilter extends Module {
   val normalIntrVecReg = mIRVec | hsIRVec | vsMapHostIRVec
   val intrVecReg = Mux(disableAllIntrReg, 0.U, Mux(nmiReg, nmiVecReg, normalIntrVecReg))
 
-  // virtual interrupt with hvictl injection
-  val vsIRModeCond = privState.isModeVS && vsstatusSIE || privState < PrivState.ModeVS
-  val SelectCandidate5 = onlyC5EnableReg ||
-                         C1C5EnableReg && ((!C2C5IsZero && (iprioC1 > iprioC2C5 || (iprioC1 === iprioC2C5) && !hvictlReg.DPR.asBool)) ||
-                                           (C2C5IsZero && !hvictlReg.DPR.asBool)) ||
-                         C3C5EnableReg && (!C2C5IsZero || !hvictlReg.DPR.asBool)
-  val viIsHvictlInjectReg = RegNext(vsIRModeCond && SelectCandidate5 && io.in.mnstatusNMIE, false.B)
+  val normalIntrValid = mIRNotZero || irToHS || irToVS
+  val intrValid = !disableAllIntrReg && Mux(nmiReg, nmiVecReg.orR, normalIntrValid)
 
-  io.out.interruptVec.valid := intrVecReg.orR || debugIntrReg
+  io.out.interruptVec.valid := intrValid || debugIntrReg
   io.out.interruptVec.bits := intrVecReg
   io.out.debug := debugIntrReg
   io.out.nmi := nmiReg
-  io.out.virtualInterruptIsHvictlInject := viIsHvictlInjectReg & !nmiReg
+  io.out.virtualInterruptIsHvictlInject := vsIsHvictlInject && !disableAllIntrReg && !nmiReg && !debugIntrReg
   io.out.irToHS := irToHS & !nmiReg
   io.out.irToVS := irToVS & !nmiReg
 
@@ -612,7 +620,7 @@ class InterruptFilterIO extends Bundle {
   val out = Output(new Bundle {
     val debug = Bool()
     val nmi = Bool()
-    val interruptVec = ValidIO(UInt(8.W))
+    val interruptVec = ValidIO(UInt(12.W))
     val mtopi  = new TopIBundle
     val stopi  = new TopIBundle
     val vstopi = new TopIBundle
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index f233a346e84..b1e7cae9201 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -428,7 +428,7 @@ class NewCSR(implicit val p: Parameters) extends Module
   val intrVec = RegEnable(intrMod.io.out.interruptVec.bits, 0.U, intrMod.io.out.interruptVec.valid)
   val debug = RegEnable(intrMod.io.out.debug, false.B, intrMod.io.out.interruptVec.valid)
   val nmi = trapIsInterrupt && intrMod.io.out.nmi
-  val virtualInterruptIsHvictlInject = intrMod.io.out.virtualInterruptIsHvictlInject
+  val virtualInterruptIsHvictlInject = RegEnable(intrMod.io.out.virtualInterruptIsHvictlInject, false.B, intrMod.io.out.interruptVec.valid)
   val irToHS = RegEnable(intrMod.io.out.irToHS, false.B, intrMod.io.out.interruptVec.valid)
   val irToVS = RegEnable(intrMod.io.out.irToVS, false.B, intrMod.io.out.interruptVec.valid)
 
@@ -440,6 +440,7 @@ class NewCSR(implicit val p: Parameters) extends Module
   trapHandleMod.io.in.trapInfo.bits.isInterrupt := trapIsInterrupt
   trapHandleMod.io.in.trapInfo.bits.irToHS := irToHS
   trapHandleMod.io.in.trapInfo.bits.irToVS := irToVS
+  trapHandleMod.io.in.trapInfo.bits.virtualIRIsHvictlInject := virtualInterruptIsHvictlInject
   trapHandleMod.io.in.privState := privState
   trapHandleMod.io.in.mstatus  := mstatus.regOut
   trapHandleMod.io.in.sstatus   := mstatus.sstatus
@@ -1191,7 +1192,8 @@ class NewCSR(implicit val p: Parameters) extends Module
   io.status.wfiEvent := debugIntr || nmip.asUInt.orR ||
                         (mtopi.regOut.IID.asUInt =/= 0.U) ||
                         (stopi.regOut.IID.asUInt =/= 0.U) ||
-                        (vstopi.regOut.IID.asUInt =/= 0.U)
+                        (vstopi.regOut.IID.asUInt =/= 0.U) ||
+                        (vstopi.regOut.IPRIO.asUInt =/= 0.U)
   io.status.debugMode := debugMode
   io.status.singleStepFlag := !debugMode && dcsr.regOut.STEP
   io.status.satp.valid  := satp.w.wen
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala
index e1fc2e8d625..7dfd79e4533 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala
@@ -35,6 +35,7 @@ class TrapHandleModule extends Module {
 
   private val irToHS = io.in.trapInfo.bits.irToHS
   private val irToVS = io.in.trapInfo.bits.irToVS
+  private val virtualIRIsHvictlInject = io.in.trapInfo.bits.virtualIRIsHvictlInject
 
   private val highestPrioEXVec = Wire(Vec(64, Bool()))
   highestPrioEXVec.zipWithIndex.foreach { case (excp, i) =>
@@ -95,11 +96,11 @@ class TrapHandleModule extends Module {
     trapToHS -> io.in.stvec
   ))
   private val adjustinterruptNO = Mux(
-    InterruptNO.getVS.map(_.U === interruptNO).reduce(_ || _) && vsHasIR,
+    InterruptNO.getVS.map(_.U === interruptNO).reduce(_ || _) && vsHasIR && !virtualIRIsHvictlInject,
     interruptNO - 1.U, // map VSSIP, VSTIP, VSEIP to SSIP, STIP, SEIP
     interruptNO,
   )
-  private val pcFromXtvec = Cat(xtvec.addr.asUInt + Mux(xtvec.mode === XtvecMode.Vectored && hasIR, adjustinterruptNO(5, 0), 0.U), 0.U(2.W))
+  private val pcFromXtvec = Cat(xtvec.addr.asUInt + Mux(xtvec.mode === XtvecMode.Vectored && hasIR, adjustinterruptNO, 0.U), 0.U(2.W))
 
   io.out.entryPrivState := MuxCase(default = PrivState.ModeM, mapping = Seq(
     traptoVS -> PrivState.ModeVS,
@@ -118,11 +119,12 @@ class TrapHandleIO extends Bundle {
   val in = Input(new Bundle {
     val trapInfo = ValidIO(new Bundle {
       val trapVec = UInt(64.W)
-      val intrVec = UInt(8.W)
+      val intrVec = UInt(12.W)
       val isInterrupt = Bool()
       // trap to x mode
       val irToHS = Bool()
       val irToVS = Bool()
+      val virtualIRIsHvictlInject = Bool()
     })
     val privState = new PrivState
     val mstatus = new MstatusBundle
```
