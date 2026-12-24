# Commit Log
- Issue: #7034
- Issue URL: https://github.com/OpenXiangShan/XiangShan/issues/7034
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6907
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6907
- Changed files: 1
- Additions: 7
- Deletions: 1

## Files
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
index c60fffcf2d0..94dbd8fea04 100644
--- a/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
+++ b/src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala
@@ -369,6 +369,7 @@ class CMOUnit(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModule {
   val denied = RegInit(false.B)
   val corrupt = RegInit(false.B)
   val no_pending = RegInit(true.B)
+  val req_channel = RegInit(0.U(memChannelBits.W))
 
   state := state_next
 
@@ -412,7 +413,12 @@ class CMOUnit(edge: TLEdgeOut)(implicit p: Parameters) extends DCacheModule {
       0.U(memChannelBits.W)
     }
   }
-  io.channel_sel := Mux(RegNext(io.req.fire), selectChannel(req.address), 0.U)
+
+  when (io.req.fire) {
+    req_channel := selectChannel(io.req.bits.address)
+  }
+
+  io.channel_sel := Mux(state === s_sreq, req_channel, 0.U)
 
   io.req.ready := state === s_idle
```
