# Commit Log
- Issue: #6793
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6793
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6793
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6793
- Changed files: 4
- Additions: 14
- Deletions: 7

## Files
- `ready-to-run`
- `src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala`

## Diff
```diff
diff --git a/ready-to-run b/ready-to-run
index cb8dd71834b..ae60370b9c8 160000
--- a/ready-to-run
+++ b/ready-to-run
@@ -1 +1 @@
-Subproject commit cb8dd71834ba83cf5705ba8daa8a1d05dd64877a
+Subproject commit ae60370b9c8df697517521b16495690d9fec35ba
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala
index 6603ccff745..d433fed04b2 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala
@@ -506,7 +506,9 @@ class InterruptFilter extends Module {
     }
   }.reverse)
 
-  val vsMapHostIRVec = OHToUInt(vsMapHostIRVecTmp)
+  val viIsHvictlInjectWire = WireInit(false.B)
+
+  val vsMapHostIRVec = Mux(viIsHvictlInjectWire, vsIRVecTmp, OHToUInt(vsMapHostIRVecTmp))
 
   dontTouch(vsMapHostIRVec)
 
@@ -540,9 +542,10 @@ class InterruptFilter extends Module {
                          C1C5EnableReg && ((!C2C5IsZero && (iprioC1 > iprioC2C5 || (iprioC1 === iprioC2C5) && !hvictlReg.DPR.asBool)) ||
                                            (C2C5IsZero && !hvictlReg.DPR.asBool)) ||
                          C3C5EnableReg && (!C2C5IsZero || !hvictlReg.DPR.asBool)
+  viIsHvictlInjectWire := irToVS && vsIRModeCond && SelectCandidate5 && io.in.mnstatusNMIE
   // delay at least 6 cycles to maintain the atomic of sret/mret
   // 65bit indict current interrupt is NMI
-  val intrVecReg = RegInit(0.U(8.W))
+  val intrVecReg = RegInit(0.U(12.W))
   val debugIntrReg = RegInit(false.B)
   val nmiReg = RegInit(false.B)
   val viIsHvictlInjectReg = RegInit(false.B)
@@ -551,7 +554,7 @@ class InterruptFilter extends Module {
   intrVecReg := intrVec
   debugIntrReg := enableDebugIntr
   nmiReg := io.in.nmi
-  viIsHvictlInjectReg := vsIRModeCond && SelectCandidate5 && io.in.mnstatusNMIE
+  viIsHvictlInjectReg := viIsHvictlInjectWire
   irToHSReg := irToHS
   irToVSReg := irToVS
   val delayedIntrVec = DelayN(intrVecReg, 5)
@@ -625,7 +628,7 @@ class InterruptFilterIO extends Bundle {
   val out = Output(new Bundle {
     val debug = Bool()
     val nmi = Bool()
-    val interruptVec = ValidIO(UInt(8.W))
+    val interruptVec = ValidIO(UInt(12.W))
     val mtopi  = new TopIBundle
     val stopi  = new TopIBundle
     val vstopi = new TopIBundle
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index e1e4f46034f..1f2e734ba68 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -425,6 +425,7 @@ class NewCSR(implicit val p: Parameters) extends Module
   trapHandleMod.io.in.trapInfo.bits.isInterrupt := trapIsInterrupt
   trapHandleMod.io.in.trapInfo.bits.irToHS := irToHS
   trapHandleMod.io.in.trapInfo.bits.irToVS := irToVS
+  trapHandleMod.io.in.trapInfo.bits.virtualIRIsHvictlInject := virtualInterruptIsHvictlInject
   trapHandleMod.io.in.privState := privState
   trapHandleMod.io.in.mstatus  := mstatus.regOut
   trapHandleMod.io.in.sstatus   := mstatus.sstatus
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala
index 87b7c1201b5..57c32ce5d4d 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala
@@ -35,6 +35,7 @@ class TrapHandleModule extends Module {
 
   private val irToHS = io.in.trapInfo.bits.irToHS
   private val irToVS = io.in.trapInfo.bits.irToVS
+  private val virtualIRIsHvictlInject = io.in.trapInfo.bits.virtualIRIsHvictlInject
 
   private val highestPrioEXVec = Wire(Vec(64, Bool()))
   highestPrioEXVec.zipWithIndex.foreach { case (excp, i) =>
@@ -99,7 +100,8 @@ class TrapHandleModule extends Module {
     interruptNO - 1.U, // map VSSIP, VSTIP, VSEIP to SSIP, STIP, SEIP
     interruptNO,
   )
-  private val pcFromXtvec = Cat(xtvec.addr.asUInt + Mux(xtvec.mode === XtvecMode.Vectored && hasIR, adjustinterruptNO(5, 0), 0.U), 0.U(2.W))
+  private val interruptNOFinal = Mux(hasIR && virtualIRIsHvictlInject, interruptNO, adjustinterruptNO)
+  private val pcFromXtvec = Cat(xtvec.addr.asUInt + Mux(xtvec.mode === XtvecMode.Vectored && hasIR, interruptNOFinal, 0.U), 0.U(2.W))
 
   io.out.entryPrivState := MuxCase(default = PrivState.ModeM, mapping = Seq(
     traptoVS -> PrivState.ModeVS,
@@ -118,12 +120,13 @@ class TrapHandleIO extends Bundle {
   val in = Input(new Bundle {
     val trapInfo = ValidIO(new Bundle {
       val trapVec = UInt(64.W)
-      val intrVec = UInt(8.W)
+      val intrVec = UInt(12.W)
       val isInterrupt = Bool()
       val singleStep = Bool()
       // trap to x mode
       val irToHS = Bool()
       val irToVS = Bool()
+      val virtualIRIsHvictlInject = Bool()
     })
     val privState = new PrivState
     val mstatus = new MstatusBundle
```
