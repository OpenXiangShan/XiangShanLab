# Commit Log
- Issue: #6379
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6379
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6379
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6379
- Changed files: 1
- Additions: 2
- Deletions: 2

## Files
- `src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala
index 086e32da4b4..4e3bb663b39 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/WritebackQueue.scala
@@ -402,10 +402,10 @@ class WritebackQueue(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModu
   if (numMemChannels > 1) {
     val demuxedEntryReleases = entries.map(e => demuxByChannel(e.io.mem_release, selectChannel(e.io.block_addr.bits), numMemChannels))
     for (ch <- 0 until numMemChannels) {
-      TLArbiter.robin(edge, io.mem_release(ch), demuxedEntryReleases.map(_(ch)):_*)
+      TLArbiter.lowest(edge, io.mem_release(ch), demuxedEntryReleases.map(_(ch)):_*)
     }
   } else {
-    TLArbiter.robin(edge, io.mem_release(0), entries.map(_.io.mem_release):_*)
+    TLArbiter.lowest(edge, io.mem_release(0), entries.map(_.io.mem_release):_*)
   }
 
   // sanity check
```
