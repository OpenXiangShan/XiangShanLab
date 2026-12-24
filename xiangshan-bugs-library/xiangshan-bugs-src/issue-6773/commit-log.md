# Commit Log
- Issue: #6773
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6773
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6773
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6773
- Changed files: 2
- Additions: 10
- Deletions: 2

## Files
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAR.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAR.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAR.scala
index 8d8fe343282..d3c6bd84b7b 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAR.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAR.scala
@@ -133,7 +133,8 @@ class LoadQueueRAR(implicit p: Parameters) extends XSModule
   val release1Cycle = io.release
   // val release2Cycle = RegNext(io.release)
   // val release2Cycle_dup_lsu = RegNext(io.release)
-  val release2Cycle = RegEnable(io.release, io.release.valid)
+  val release2Cycle = Wire(io.release.cloneType)
+  release2Cycle.bits := RegEnable(io.release.bits, io.release.valid)
   release2Cycle.valid := RegNext(io.release.valid)
   //val release2Cycle_dup_lsu = RegEnable(io.release, io.release.valid)
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
index 9113cd69988..9da15df95fb 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
@@ -72,6 +72,7 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   val uncacheData = Reg(io.uncache.resp.bits.data.cloneType)
   val nderr = RegInit(false.B)
   val derr = RegInit(false.B)
+  val respAccept = RegInit(false.B)
 
   val writeback = Mux(req.nc, io.ncOut.fire, io.mmioOut.fire)
   val slaveAck = req_valid && io.uncache.idResp.valid && io.uncache.idResp.bits.mid === entryIndex.U
@@ -190,12 +191,18 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   io.uncache.resp.ready := true.B
 
   /* uncache resp */
-  when (io.uncache.resp.fire) {
+  when (io.uncache.resp.fire && !respAccept) {
     uncacheData := io.uncache.resp.bits.data
     nderr := io.uncache.resp.bits.nderr
     derr := io.uncache.resp.bits.error
   }
 
+  when(needFlush || writeback) {
+    respAccept := false.B
+  }.elsewhen(io.uncache.resp.fire && !needFlushReg && !needFlush) {
+    respAccept := true.B
+  }
+
   /* uncache writeback */
   io.mmioOut.valid := false.B
   io.mmioOut.bits := DontCare
```
