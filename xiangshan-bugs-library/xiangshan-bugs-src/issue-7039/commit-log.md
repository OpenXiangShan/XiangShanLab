# Commit Log
- Issue: #7039
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7039
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7039
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7039
- Changed files: 3
- Additions: 22
- Deletions: 4

## Files
- `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala`
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala`
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
index eb3ec408979..3bf34ae2621 100644
--- a/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
+++ b/src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala
@@ -1703,6 +1703,7 @@ class DCacheImp(outer: DCache) extends LazyModuleImp(outer) with HasDCacheParame
   missQueue.io.evict_set := mainPipe.io.evict_set
   missQueue.io.btot_ways_for_set <> mainPipe.io.btot_ways_for_set
   missQueue.io.replace <> mainPipe.io.replace
+  missQueue.io.store_block <> mainPipe.io.store_block
   val probeArb = Wire(Decoupled(new TLBundleB(edge.bundle)))
   TLArbiter.lowest(edge, probeArb, buses.map(_.b):_*)
   missQueue.io.probe.req.valid := probeArb.valid
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala
index f2a4c02d1f6..ec2f06b26e5 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala
@@ -211,6 +211,7 @@ class MainPipe(implicit p: Parameters) extends DCacheModule with HasPerfEvents w
 
     // writeback addr to be replaced
     val replace = new MissQueueBlockIO
+    val store_block = new MissQueueBlockIO
 
     // sms prefetch
     val sms_agt_evict_req = DecoupledIO(new AGTEvictReq)
@@ -533,8 +534,11 @@ class MainPipe(implicit p: Parameters) extends DCacheModule with HasPerfEvents w
     "BtoT grow permission, but all ways are BtoT\n"
   )
 
-  // For a store req, it either hits and goes to s3, or miss and enter miss queue immediately
+  // Store misses enter MissQueue immediately; conflicting hits replay before reaching s3.
   val s2_replace_block = io.replace.block && io.replace.req.valid
+  // A younger store must not bypass an outstanding miss to the same physical line.
+  // Replay the hit so probes and refills can still make progress through MainPipe.
+  val s2_store_hit_block = io.store_block.req.valid && io.store_block.block
   val s2_req_miss_without_data = Mux(s2_valid, s2_req.miss && !io.refill_info.valid, false.B)
   val s2_can_go_to_mq_no_data = (s2_req_miss_without_data && RegEnable(s2_req_miss_without_data && !io.mainpipe_info.s2_replay_to_mq, false.B, s2_valid)) // miss_req in s2 but refill data is invalid, can block 1 cycle
   val s2_can_go_to_mq_evict_fail = s2_replace_block // refill eviction conflicts with in-flight MSHR (BtoT); replay to MQ for another evict way
@@ -544,11 +548,11 @@ class MainPipe(implicit p: Parameters) extends DCacheModule with HasPerfEvents w
     Mux(
       s2_req.miss,
       io.refill_info.valid && !s2_replace_block,
-      (s2_req.isStore || s2_req.isAMO || s2_req.isPrefetch) && s2_hit
+      (s2_req.isStore || s2_req.isAMO || s2_req.isPrefetch) && s2_hit && !s2_store_hit_block
     )
   ) && s3_ready
   assert(RegNext(!(s2_valid && s2_can_go_to_s3 && s2_can_go_to_mq && s2_can_go_to_mq_replay)))
-  val s2_can_go = s2_can_go_to_s3 || s2_can_go_to_mq || s2_can_go_to_mq_replay
+  val s2_can_go = s2_can_go_to_s3 || s2_can_go_to_mq || s2_can_go_to_mq_replay || s2_store_hit_block
   val s2_fire = s2_valid && s2_can_go
   val s2_fire_to_s3 = s2_valid && s2_can_go_to_s3
   when (s1_fire) {
@@ -941,7 +945,8 @@ class MainPipe(implicit p: Parameters) extends DCacheModule with HasPerfEvents w
     */
   val s2_isStore = RegEnable(s1_isStore, s1_fire)
   val s2_isAMO = RegEnable(s1_isAMO, s1_fire)
-  io.store_replay_resp.valid := s2_valid && (s2_can_go_to_mq && replay && s2_req.isStore || s2_grow_perm_fail && s2_isStore)
+  io.store_replay_resp.valid := s2_valid &&
+    (s2_can_go_to_mq && replay && s2_req.isStore || s2_grow_perm_fail && s2_isStore) || s2_store_hit_block
   io.store_replay_resp.bits.data := DontCare
   io.store_replay_resp.bits.miss := true.B // s2_can_go_to_mq && replay
   io.store_replay_resp.bits.replay := true.B // s2_grow_perm_fail
@@ -1069,6 +1074,10 @@ class MainPipe(implicit p: Parameters) extends DCacheModule with HasPerfEvents w
   io.replace.req.bits.addr := get_block_addr(Cat(s2_tag, get_untag(s2_req.vaddr)))
   io.replace.req.bits.vaddr := s2_req.vaddr
 
+  io.store_block.req.valid := s2_valid && s2_req.isStore && s2_hit && !s2_req.miss && !s2_req.probe && !s2_req.replace
+  io.store_block.req.bits.addr := get_block_addr(s2_req.addr)
+  io.store_block.req.bits.vaddr := s2_req.vaddr
+
   io.evict_set := addr_to_dcache_set(s2_req.vaddr) // only use set index
 
   assert(!RegNext(io.tag_write.valid && !io.tag_write_intend))
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
index 7377a95f5b2..e97f072f8a1 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
@@ -1227,6 +1227,7 @@ class MissQueue(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
 
     // block replace when release an addr valid in mshr
     val replace = Flipped(new MissQueueBlockIO)
+    val store_block = Flipped(new MissQueueBlockIO)
 
     // block all way for set to BtoT
     val evict_set = Input(UInt())
@@ -2054,6 +2055,13 @@ class MissQueue(edge: TLEdgeOut, reqNum: Int)(implicit p: Parameters) extends DC
     } ++ active_pipe_regs.map(_.block_and_alias_match(io.replace.req.bits))
   ).orR
 
+  // Match physical lines across all aliases, including the MissEntry allocation handoff.
+  val store_block_addr = get_block(io.store_block.req.bits.addr)
+  io.store_block.block := io.store_block.req.valid && Cat(
+    entries.map(e => e.io.req_addr.valid && get_block(e.io.req_addr.bits) === store_block_addr) ++
+    active_pipe_regs.map(preg => preg.reg_valid() && !preg.cancel && get_block(preg.req.addr) === store_block_addr)
+  ).orR
+
   val btot_evict_set_hit = entries.map(e => e.io.req_isBtoT && e.io.req_vaddr.valid && addr_to_dcache_set(e.io.req_vaddr.bits) === io.evict_set) ++
     active_pipe_regs.map(_.evict_set_match(io.evict_set))
   val btot_occupy_ways = entries.map(e => e.io.occupy_way) ++ active_pipe_regs.map(_.req.occupy_way)
```
