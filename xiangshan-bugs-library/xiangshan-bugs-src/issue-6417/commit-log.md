# Commit Log
- Issue: #6417
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6417
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6417
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6417
- Changed files: 1
- Additions: 2
- Deletions: 2

## Files
- `src/main/scala/xiangshan/frontend/bpu/Bpu.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
index 7bbe0aa658b..5dce873edff 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
@@ -415,8 +415,8 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
 
   s3_override := {
     val takenDiff       = s3_taken =/= s3_s1Prediction.taken
-    val cfiPositionDiff = Mux1H(s3_firstTakenBranchOH, s3_mbtbCfiPositionDiffVec)
-    val attributeDiff   = Mux1H(s3_firstTakenBranchOH, s3_mbtbAttributeDiffVec)
+    val cfiPositionDiff = s3_taken && Mux1H(s3_firstTakenBranchOH, s3_mbtbCfiPositionDiffVec)
+    val attributeDiff   = s3_taken && Mux1H(s3_firstTakenBranchOH, s3_mbtbAttributeDiffVec)
     val targetDiff =
       MuxCase(
         false.B, // fall-through
```
