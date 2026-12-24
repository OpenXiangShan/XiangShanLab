# Commit Log
- Issue: #6762
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6762
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6762
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6762
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
index a589368dfcd..343b2915474 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
@@ -973,7 +973,7 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
         }
       }
       is(CboState.writeZero) {
-        when(io.writeToSbuffer.req.head.fire) {
+        when(dataQueue.io.fromDeqModule.head.fire) {
           cboStateNext := CboState.flushSb
         }
       }
```
