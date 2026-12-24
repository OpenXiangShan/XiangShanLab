# Commit Log
- Issue: #6432
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6432
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6432
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6432
- Changed files: 2
- Additions: 2
- Deletions: 2

## Files
- `src/main/scala/xiangshan/mem/vector/VecBundle.scala`
- `src/main/scala/xiangshan/mem/vector/VecCommon.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/vector/VecBundle.scala b/src/main/scala/xiangshan/mem/vector/VecBundle.scala
index 360597cf70a..226d3f25dfb 100644
--- a/src/main/scala/xiangshan/mem/vector/VecBundle.scala
+++ b/src/main/scala/xiangshan/mem/vector/VecBundle.scala
@@ -218,7 +218,7 @@ class FeedbackToLsqIO(implicit p: Parameters) extends VLSUBundle{
   val lqIdx = new LqPtr
   val vaddr = UInt(XLEN.W)
   val vaNeedExt = Bool()
-  val gpaddr = UInt(GPAddrBits.W)
+  val gpaddr = UInt(XLEN.W)
   val isForVSnonLeafPTE = Bool()
   val feedback = Vec(VecFeedbacks.allFeedbacks, Bool())
     // for exception
diff --git a/src/main/scala/xiangshan/mem/vector/VecCommon.scala b/src/main/scala/xiangshan/mem/vector/VecCommon.scala
index b6fd9ade176..d8dd97ccee9 100644
--- a/src/main/scala/xiangshan/mem/vector/VecCommon.scala
+++ b/src/main/scala/xiangshan/mem/vector/VecCommon.scala
@@ -301,7 +301,7 @@ class VecMemExuOutput(isVector: Boolean = false)(implicit p: Parameters) extends
   val mask        = UInt(VLENB.W)
   val vaddr       = UInt(XLEN.W)
   val vaNeedExt   = Bool()
-  val gpaddr      = UInt(GPAddrBits.W)
+  val gpaddr      = UInt(XLEN.W)
   val isForVSnonLeafPTE = Bool()
   val vecTriggerMask = UInt((VLEN/8).W)
   val splitIndx = UInt(flowIdxBits.W)
```
