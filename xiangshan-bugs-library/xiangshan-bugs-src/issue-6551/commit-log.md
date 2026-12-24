# Commit Log
- Issue: #6551
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6551
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6551
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6551
- Changed files: 1
- Additions: 4
- Deletions: 3

## Files
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala
index ec66ae862e9..ebf20edd0c9 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala
@@ -305,14 +305,15 @@ trait MachineLevel { self: NewCSR =>
     regOut.SGEIP := Cat(hgeip.asUInt & hgeie.asUInt).orR
 
     // bit 13 LCOFIP
-    when (fromSip.LCOFIP.valid || fromVSip.LCOFIP.valid || wen) {
+    val lcofiReqHold = lcofiReq || RegNext(lcofiReq, false.B)
+    when(lcofiReqHold) {
+      reg.LCOFIP := lcofiReqHold
+    }.elsewhen (fromSip.LCOFIP.valid || fromVSip.LCOFIP.valid || wen) {
       reg.LCOFIP := Mux1H(Seq(
         fromSip.LCOFIP.valid  -> fromSip.LCOFIP.bits,
         fromVSip.LCOFIP.valid -> fromVSip.LCOFIP.bits,
         wen -> wdata.LCOFIP,
       ))
-    }.elsewhen(lcofiReq) {
-      reg.LCOFIP := lcofiReq
     }.otherwise {
       reg.LCOFIP := reg.LCOFIP
     }
```
