# Commit Log
- Issue: #6932
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6932
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6932
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6932
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
index 7377a95f5b2..10bdc6a6c81 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
@@ -1059,7 +1059,7 @@ for(i <- 0 until reqNum) {
   io.main_pipe_req.bits.occupy_way := req.occupy_way
   io.main_pipe_req.bits.miss_fail_cause_evict_btot := evict_BtoT_way
 
-  io.probe.block := req_valid && w_grantlast &&
+  io.probe.block := req_valid && w_grantfirst &&
     get_block_addr(req.addr) === get_block_addr(io.probe.req.bits.addr) &&
     req.vaddrAlias === get_alias(io.probe.req.bits.vaddr)
```
