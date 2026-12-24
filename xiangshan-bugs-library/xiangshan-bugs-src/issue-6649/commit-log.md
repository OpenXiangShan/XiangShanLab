# Commit Log
- Issue: #6649
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6649
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6649
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6649
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/float/FltIssueQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala b/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
index 8dbebcbc2eb..99b2947e0ca 100644
--- a/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala
@@ -438,7 +438,7 @@ class FltIssueQueue(
     sink = out.toWbFuBusyTable.fpWbFuBusyTableIn,
     wbPortIds = param.fpWbPortIds,
     deqWbPortIds = param.exuParams.map(_.getFpWriteCfg.map(_.port)),
-    deqWen = out.deq.map(x => x.bits.fpWen || x.bits.gpWen), // TODO, merge FuBusyTable
+    deqWen = out.deq.map(x => x.valid), // TODO, merge FuBusyTable
     deq = out.deq,
   )
   connectWbFuBusyTableIn(
```
