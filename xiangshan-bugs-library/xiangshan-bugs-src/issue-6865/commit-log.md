# Commit Log
- Issue: #6865
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6865
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6865
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6865
- Changed files: 1
- Additions: 19
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index e1e4f46034f..46ac7f41b00 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -980,6 +980,7 @@ class NewCSR(implicit val p: Parameters) extends Module
   )
 
   val triggerFrontendChange = Wire(Bool())
+  val triggerBpGateChange = Wire(Bool())
 
   val vstartChange = vstart.w.wen && (
     vstart.w.wdata === 0.U && vstart.regOut.vstart.asUInt =/= 0.U ||
@@ -994,7 +995,7 @@ class NewCSR(implicit val p: Parameters) extends Module
     fcsr.w.wen && (!frmIsReserved && fcsrWdataReserved || frmIsReserved && !fcsrWdataReserved)
 
   val flushPipe = resetSatp ||
-    triggerFrontendChange || floatStatusOnOff || vectorStatusOnOff ||
+    triggerFrontendChange || triggerBpGateChange || floatStatusOnOff || vectorStatusOnOff ||
     vstartChange || frmChange
 
   /**
@@ -1244,6 +1245,23 @@ class NewCSR(implicit val p: Parameters) extends Module
   }}
 
   triggerFrontendChange := debugMod.io.out.triggerFrontendChange
+  // The frontend applies triggerCanRaiseBpExp when instructions are fetched.
+  // Refetch when CSR writes change the MIE/SIE gate of the current mode while fetch triggers are enabled.
+  // Compare the effective write values: MDT/SDT can clear MIE/SIE even if their wdata bits do not change.
+  val mstatusWriteMIE = mstatus.w.wdataFields.MIE && !mstatus.w.wdataFields.MDT
+  // Match MstatusModule's alias write: with DTE=0, the stored SDT is retained and still clears SIE.
+  val sstatusWriteSDT = Mux(menvcfg.regOut.DTE.asBool, mstatus.wAliasSstatus.wdataFields.SDT.asBool, mstatus.regOut.SDT.asBool)
+  val sstatusWriteSIE = mstatus.wAliasSstatus.wdataFields.SIE && !sstatusWriteSDT
+  val vsstatusWriteSDT = menvcfg.regOut.DTE && henvcfg.regOut.DTE && vsstatus.w.wdataFields.SDT
+  val vsstatusWriteSIE = vsstatus.w.wdataFields.SIE && !vsstatusWriteSDT
+  // Only the current mode's delegated breakpoint gate is affected by its interrupt enable.
+  triggerBpGateChange := debugMod.io.out.frontendTrigger.tEnableVec.asUInt.orR && (
+    privState.isModeM && mstatus.w.wen && mstatusWriteMIE =/= mstatus.regOut.MIE.asBool ||
+    privState.isModeHS && medeleg.regOut.EX_BP &&
+      mstatus.wAliasSstatus.wen && sstatusWriteSIE =/= mstatus.regOut.SIE.asBool ||
+    privState.isModeVS && medeleg.regOut.EX_BP && hedeleg.regOut.EX_BP &&
+      vsstatus.w.wen && vsstatusWriteSIE =/= vsstatus.regOut.SIE.asBool
+  )
 
   io.status.frontendTrigger := debugMod.io.out.frontendTrigger
   io.status.memTrigger      := debugMod.io.out.memTrigger
```
