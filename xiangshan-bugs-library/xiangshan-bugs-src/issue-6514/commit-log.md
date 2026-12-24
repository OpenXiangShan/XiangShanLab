# Commit Log
- Issue: #6514
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6514
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6514
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6514
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala b/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
index 8db7fe62304..2b19a7e9a03 100644
--- a/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
+++ b/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
@@ -285,7 +285,7 @@ abstract class BaseVMergeBuffer(isVStore: Boolean=false)(implicit p: Parameters)
     val firstUnmask            = genVFirstUnmask(selPort(0).mask).asUInt
     val addrOffset             = Mux(entryIsUS, firstUnmask, 0.U)
     val vaddr                  = selVaddr + addrOffset
-    val gpaddr                 = selPort(0).gpaddr + addrOffset
+    val gpaddr                 = Mux(selPort(0).isForVSnonLeafPTE, selPort(0).gpaddr, selPort(0).gpaddr + addrOffset)
     val vstart                 = Mux(entryIsUS, selPort(0).vstart, selElemInfield)
 
     // select oldest port to raise exception
```
