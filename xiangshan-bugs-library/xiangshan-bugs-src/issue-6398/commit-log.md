# Commit Log
- Issue: #6398
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6398
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6398
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6398
- Changed files: 3
- Additions: 5
- Deletions: 1

## Files
- `src/main/scala/xiangshan/frontend/ifu/Bundles.scala`
- `src/main/scala/xiangshan/frontend/ifu/Ifu.scala`
- `src/main/scala/xiangshan/frontend/ifu/PredChecker.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/ifu/Bundles.scala b/src/main/scala/xiangshan/frontend/ifu/Bundles.scala
index a51b6d54c4b..8a0006daf01 100644
--- a/src/main/scala/xiangshan/frontend/ifu/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Bundles.scala
@@ -149,6 +149,7 @@ class PredCheckRedirect(implicit p: Parameters) extends IfuBundle {
   val misIdx:       Valid[UInt]     = Valid(UInt(log2Ceil(IBufferEnqueueWidth).W))
   val taken:        Bool            = Bool()
   val invalidTaken: Bool            = Bool()
+  val notCfiTaken:  Bool            = Bool()
   val isRVC:        Bool            = Bool()
   val selectBlock:  Bool            = Bool()
   val attribute:    BranchAttribute = new BranchAttribute
diff --git a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
index 4b444910f86..af7a901cf82 100644
--- a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
@@ -667,7 +667,8 @@ class Ifu(implicit p: Parameters) extends IfuModule
     val ftqIdx    = VecInit(wbAlignFetchBlock.map(_.ftqIdx))
     val startAddr = VecInit(wbAlignFetchBlock.map(_.startVAddr.toUInt(VAddrBits - 1, 0)))
     val attribute = checkerRedirect.bits.attribute
-    val canTrain  = attribute.isDirect || attribute.isReturn
+    val canTrain = attribute.isDirect || attribute.isReturn ||
+      checkerRedirect.bits.invalidTaken || checkerRedirect.bits.notCfiTaken
     b.valid          := wbValid && checkerRedirect.valid
     b.bits.canTrain  := canTrain
     b.bits.ftqIdx    := Mux(checkerRedirect.bits.selectBlock, ftqIdx(1), ftqIdx(0))
diff --git a/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala b/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala
index 0f3f7dbb69a..63075b515c4 100644
--- a/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala
@@ -153,6 +153,7 @@ class PredChecker(implicit p: Parameters) extends IfuModule {
   private val finalIsRVCNext       = RegEnable(finalIsRVC, io.req.valid)
   private val finalAttributeNext   = RegEnable(finalAttribute, io.req.valid)
   private val invalidTakenNext     = RegEnable(finalInvalidTaken, io.req.valid)
+  private val notCfiTakenNext      = RegEnable(finalNotCfiTaken, io.req.valid)
   private val finalSelectBlockNext = RegEnable(finalSelectBlock, io.req.valid)
   private val jumpTargetsNext      = RegEnable(jumpTargets, io.req.valid)
   private val seqTargetsNext       = RegEnable(seqTargets, io.req.valid)
@@ -176,6 +177,7 @@ class PredChecker(implicit p: Parameters) extends IfuModule {
   io.resp.stage2Out.checkerRedirect.bits.attribute    := Mux(invalidTakenNext, BranchAttribute.None, finalAttributeNext)
   io.resp.stage2Out.checkerRedirect.bits.selectBlock  := finalSelectBlockNext
   io.resp.stage2Out.checkerRedirect.bits.invalidTaken := invalidTakenNext
+  io.resp.stage2Out.checkerRedirect.bits.notCfiTaken  := notCfiTakenNext
   io.resp.stage2Out.checkerRedirect.bits.mispredPc    := finalPcNext.unGuard
   // FIXME: Not a reliable block-end marker; special cases may have only half a branch predicted.(invalidTaken)
   io.resp.stage2Out.checkerRedirect.bits.endOffset := endOffsetNext
```
