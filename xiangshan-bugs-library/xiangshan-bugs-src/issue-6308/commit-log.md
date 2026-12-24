# Commit Log
- Issue: #6308
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6308
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6308
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6308
- Changed files: 1
- Additions: 2
- Deletions: 2

## Files
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
index 26a1ba5d73c..15e51186dad 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
@@ -920,7 +920,7 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
   // Each queryMQ request gets independent judgment
   for (i <- 0 until reqNum) {
     val _signals = computeMatchSignals(req, io.queryME(i).req.bits)
-    io.secondary_ready(i) := should_merge(_signals, io.queryME(i).req.bits) && !io.miss_req_pipe_reg.cancel
+    io.secondary_ready(i) := should_merge(_signals, io.queryME(i).req.bits) && !io.miss_req_pipe_reg.cancel && req_valid
     io.secondary_reject(i) := should_reject(_signals, io.queryME(i).req.bits)
   }
 
@@ -937,7 +937,7 @@ class MissEntry(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
                                     (!io.queryME(i).req.bits.isFromPrefetch || io.memSetPattenDetected)
     }
     val _signals = computeMatchSignals(req, io.queryME(i).req.bits)
-    io.queryME(i).secondary_ready  := should_merge(_signals, io.queryME(i).req.bits)
+    io.queryME(i).secondary_ready  := should_merge(_signals, io.queryME(i).req.bits) && req_valid
     io.queryME(i).secondary_reject := should_reject(_signals, io.queryME(i).req.bits)
     io.queryME(i).block_match := _signals.block_match && req_valid
   }
```
