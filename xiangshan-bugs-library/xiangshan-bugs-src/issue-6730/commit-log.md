# Commit Log
- Issue: #6730
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6730
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6730
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6730
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/Parameters.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index 04cea501f50..06e9ed54bcd 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -112,7 +112,7 @@ case class XSCoreParameters
   StoreQueueSnapshotInterval: Int = 1, // must a power of 2
   SQUnalignQueueSize: Int = 2,
   VlsQueueSize: Int = 8,
-  RobSize: Int = 144,
+  RobSize: Int = 160,
   RabSize: Int = 352,
   VTypeBufferSize: Int = 64, // used to reorder vtype
   IssueQueueSize: Int = 20,
```
