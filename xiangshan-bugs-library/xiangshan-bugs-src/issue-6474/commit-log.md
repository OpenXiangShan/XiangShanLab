# Commit Log
- Issue: #6474
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6474
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6474
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6474
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
index c0d4b107ec0..221bcd8a3ad 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
@@ -1284,7 +1284,7 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       else v && (deqPtrVectorInactiveValid(i - 1) || deqPtrMoveFromSbuffer(i - 1).asBool)
     })
 
-    private val uncacheMove = VecInit(deqCtrlEntries.map(x => x.handleFinish && x.committed)).asUInt
+    private val uncacheMove = VecInit(deqCtrlEntries.map(x => x.handleFinish && x.committed && !x.vecInactive)).asUInt
 
     // The credit vector needs one more cycle because storeQueue forwarding observes the entry for one additional cycle.
     val deqCount = Cat(deqPtrMoveFromSbuffer.asUInt, deqPtrVectorInactiveMove, uncacheMove) // timing is ok ?
```
