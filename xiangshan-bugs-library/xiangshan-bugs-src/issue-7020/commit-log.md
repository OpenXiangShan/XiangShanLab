# Commit Log
- Issue: #7020
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7020
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7020
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7020
- Changed files: 1
- Additions: 3
- Deletions: 0

## Files
- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala b/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
index 6edbaf2cec4..2c8730299a0 100644
--- a/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
+++ b/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
@@ -302,6 +302,9 @@ abstract class BaseVMergeBuffer(isVStore: Boolean=false)(implicit p: Parameters)
         entry.vaNeedExt    := selPort(0).vaNeedExt
         entry.gpaddr       := gpaddr
         entry.isForVSnonLeafPTE := selPort(0).isForVSnonLeafPTE
+        when(entry.fof) {
+          entry.vl         := entry.originVl
+        }
       }.otherwise{
         entry.vl           := Mux(entry.vl < vstart, entry.vl, vstart)
       }
```
