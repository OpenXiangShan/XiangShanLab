# Commit Log
- Issue: #6873
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6873
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6873
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6873
- Changed files: 1
- Additions: 6
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
index 18ceaf85d79..9684223a673 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
@@ -490,7 +490,12 @@ class LoadQueueUncache(implicit p: Parameters) extends XSModule
   AddPipelineReg(mmioOut, io.mmioOut(UncacheWBPort), false.B)
   io.mmioRawData(UncacheWBPort) := RegEnable(mmioRawData, mmioOut.fire)
 
-  (0 until LoadPipelineWidth).foreach { i => AddPipelineReg(ncOut(i), io.ncOut(i), false.B) }
+  (0 until LoadPipelineWidth).foreach { i =>
+    val ncOutFlush = Mux(ncOut(i).fire,
+      ncOut(i).bits.uop.robIdx.needFlush(io.redirect),
+      io.ncOut(i).bits.uop.robIdx.needFlush(io.redirect))
+    AddPipelineReg(ncOut(i), io.ncOut(i), ncOutFlush)
+  }
 
   // uncache exception
   io.exception.valid := Cat(entries.map(_.io.exception.valid)).orR
```
