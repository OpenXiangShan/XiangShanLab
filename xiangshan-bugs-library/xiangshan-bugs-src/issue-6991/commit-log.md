# Commit Log
- Issue: #6991
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6991
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6991
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6991
- Changed files: 1
- Additions: 3
- Deletions: 6

## Files
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 720a0693916..31339f1cb0c 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -866,8 +866,8 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     }
     is(s_resp) {
       when(io.uncache.resp.fire && !io.uncache.resp.bits.nc) {
+        noPending := true.B
         when (!mmioIsCboZero) {
-          noPending := true.B
           mmioState := s_wb
         }.otherwise {
           cboZeroOffset := cboZeroOffset + 1.U
@@ -1017,6 +1017,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     io.uncache.req.valid := false.B
 
     when (io.cmoOpReq.fire) {
+      pending(deqPtr) := false.B
       noPending := false.B
       mmioState := s_resp
     }
@@ -1493,11 +1494,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   // misprediction recovery / exception redirect
   // invalidate sq term using robIdx
   for (i <- 0 until StoreQueueSize) {
-    needCancel(i) := allocated(i) && !committed(i) && Mux(
-        vecExceptionFlag.valid,
-        isAfter(uop(i).robIdx, io.brqRedirect.bits.robIdx) && io.brqRedirect.valid,
-        uop(i).robIdx.needFlush(io.brqRedirect)
-      )
+    needCancel(i) := allocated(i) && !committed(i) && uop(i).robIdx.needFlush(io.brqRedirect)
     when (needCancel(i)) {
       allocated(i) := false.B
       completed(i) := false.B
```
