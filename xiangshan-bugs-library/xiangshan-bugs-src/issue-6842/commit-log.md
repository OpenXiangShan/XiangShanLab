# Commit Log
- Issue: #6842
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6842
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6842
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6842
- Changed files: 1
- Additions: 2
- Deletions: 1

## Files
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
index c60fffcf2d0..7377a95f5b2 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
@@ -1450,7 +1450,8 @@ class MissQueue(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
       val signals_j = computeMatchSignals(active_pipe_regs(j).req, io.queryMQ(i).req.bits)
 
       // merge from pipe_reg
-      when (active_pipe_regs(j).merge_req(signals_j) && !active_pipe_regs(j).cancel) {
+      when (active_pipe_regs(j).merge_req(signals_j) && !active_pipe_regs(j).cancel &&
+            !(io.queryMQ(i).req.bits.isFromStore && acquire_owned_by_fabric(j))) {
         can_merge_from_pipe(i) := true.B
         can_merge_from_pipe_mshr(i) := active_pipe_regs(j).mshr_id
       }
```
