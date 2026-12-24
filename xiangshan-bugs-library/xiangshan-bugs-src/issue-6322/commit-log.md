# Commit Log
- Issue: #6322
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6322
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6322
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6322
- Changed files: 1
- Additions: 2
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index ae6bb6e0cb0..6173721ac2d 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -420,7 +420,8 @@ class StoreUnitS1(param: ExeUnitParams)(
     * A illegalIssue means the request is out of range and must be replayed by RS.
     */
   val canFeedBack = isScalar && !isUnalignHead // unalign head should not feed back.
-  val feedBackValid = (fire || illegalIssue) && canFeedBack
+  val illegalScalarIssue = isScalar && illegalIssue
+  val feedBackValid = fire && canFeedBack || illegalScalarIssue // if is illegalIssue, always feedback miss
   val unalignTailHit = tlbHit && io.unalignHeadTlbHit && (!cross4KPage || io.toUnalignQueue.ready)
   val feedBackHit = Mux(isUnalignTail, unalignTailHit, tlbHit) && legalIssue
   val needRSReplay = feedBackValid && !feedBackHit
```
