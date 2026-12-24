# Commit Log
- Issue: #6764
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6764
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6764
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6764
- Changed files: 1
- Additions: 4
- Deletions: 2

## Files
- `src/main/scala/xiangshan/frontend/bpu/sc/ScTable.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/sc/ScTable.scala b/src/main/scala/xiangshan/frontend/bpu/sc/ScTable.scala
index 4b47c29206f..1fe82c28cff 100644
--- a/src/main/scala/xiangshan/frontend/bpu/sc/ScTable.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/sc/ScTable.scala
@@ -18,6 +18,7 @@ package xiangshan.frontend.bpu.sc
 import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
+import utility.DataHoldBypass
 import utility.XSPerfAccumulate
 import utility.sram.SRAMTemplate
 import xiangshan.frontend.PrunedAddr
@@ -57,7 +58,6 @@ class ScTable(
       way = numWays,
       singlePort = true,
       shouldReset = true,
-      holdRead = true,
       withClockGate = true,
       hasMbist = hasMbist,
       hasSramCtl = hasSramCtl,
@@ -88,7 +88,9 @@ class ScTable(
   io.sramResetDone := sram.map(_.io.resetDone).reduce(_ && _)
 
   private val predictReadBankMaskNext = RegEnable(io.predictReadReq.bits.bankMask, io.predictReadReq.valid)
-  io.predictReadResp := Mux1H(predictReadBankMaskNext, sram.map(_.io.r.resp.data))
+  private val predictReadData         = Mux1H(predictReadBankMaskNext, sram.map(_.io.r.resp.data))
+  // Preserve the prediction response across s1 stalls while training reads share the SRAM banks.
+  io.predictReadResp := DataHoldBypass(predictReadData, RegNext(io.predictReadReq.valid, init = false.B))
 
   private val trainReadBankMaskNext = RegEnable(io.trainReadReq.bits.bankMask, io.trainReadReq.valid)
   io.trainReadResp := Mux1H(trainReadBankMaskNext, sram.map(_.io.r.resp.data))
```
