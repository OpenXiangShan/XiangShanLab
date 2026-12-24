# Commit Log
- Issue: #6301
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6301
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6301
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6301
- Changed files: 1
- Additions: 10
- Deletions: 9

## Files
- `src/main/scala/xiangshan/frontend/ifu/Ifu.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
index c04d8738a21..6676a1daf9a 100644
--- a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
@@ -185,7 +185,6 @@ class Ifu(implicit p: Parameters) extends IfuModule
   s1_fire  := s1_valid && s2_ready
   s1_ready := s1_fire || !s1_valid
 
-  private val s1_hasException      = RegEnable(s0_hasException, s0_fire)
   private val s1_fetchBlock        = RegEnable(s0_fetchBlock, s0_fire)
   private val s1_totalEndPos       = RegEnable(s0_totalEndPos, s0_fire)
   private val s1_instrEndMask      = RegEnable(s0_instrEndMask, s0_fire)
@@ -209,13 +208,6 @@ class Ifu(implicit p: Parameters) extends IfuModule
   )
 
   dontTouch(s1_fetchBlock)
-  private val s1_instrCount = Mux(
-    s1_invalidTaken(0),
-    PopCount(s1_firstRawInstrEndMask),
-    s1_specInstrCount
-  )
-  private val s1_instrValid =
-    Mux(s1_instrCount === FetchBlockInstNum.U, ~0.U(FetchBlockInstNum.W), UIntToMask(s1_instrCount, FetchBlockInstNum))
   private val s1_prevIBufEnqPtr     = RegInit(0.U.asTypeOf(new IBufPtr))
   private val s1_prevEndIsHalfRvi   = RegEnable(s0_prevEndIsHalfRvi, s0_fire)
   private val s1_prevEndHalfRviData = RegInit(0.U(16.W))
@@ -235,6 +227,15 @@ class Ifu(implicit p: Parameters) extends IfuModule
     )
   }
 
+  private val s1_firstInstrCount = PopCount(s1_firstRawInstrEndMask)
+  private val s1_instrCount = Mux(
+    s1_icacheMeta(0).exception.hasException,
+    1.U((log2Ceil(FetchBlockInstNum) + 1).W),
+    Mux(s1_invalidTaken(0), s1_firstInstrCount, s1_specInstrCount)
+  )
+  private val s1_instrValid =
+    Mux(s1_instrCount === FetchBlockInstNum.U, ~0.U(FetchBlockInstNum.W), UIntToMask(s1_instrCount, FetchBlockInstNum))
+
   private val s1_predTakenMask = VecInit((0 until FetchPorts).map { i =>
     Mux(
       s1_fetchBlock(i).valid && s1_fetchBlock(i).takenCfiOffset.valid,
@@ -320,7 +321,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
   }.elsewhen(uncacheRedirect.valid) {
     s1_prevIBufEnqPtr := uncacheRedirect.prevIBufEnqPtr + uncacheRedirect.instrCount
   }.elsewhen(s1_fire && !s1_icacheMeta(0).isUncache) {
-    s1_prevIBufEnqPtr := s1_prevIBufEnqPtr + s1_specInstrCount
+    s1_prevIBufEnqPtr := s1_prevIBufEnqPtr + s1_instrCount
   }
 
   // reqIsUncache is used to limit the number of fetch requests and enable special pre-decode configurations.
```
