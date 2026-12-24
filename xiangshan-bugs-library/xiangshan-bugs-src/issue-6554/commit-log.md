# Commit Log
- Issue: #6554
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6554
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6554
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6554
- Changed files: 1
- Additions: 10
- Deletions: 3

## Files
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 9a7c36949c8..5a2cfce4ca0 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -870,13 +870,12 @@ class StoreQueue(implicit p: Parameters) extends XSModule
           mmioState := Mux(cboZeroOffset.andR, s_wb, s_req)
         }
 
-        when (io.uncache.resp.bits.denied || io.cmoOpResp.bits.denied) {
+        when (io.uncache.resp.bits.denied) {
           uncacheUop.exceptionVec(storeAccessFault) := true.B
           mmioState := s_wb
         }
 
-        when (io.uncache.resp.bits.corrupt && !io.uncache.resp.bits.denied ||
-              io.cmoOpResp.bits.corrupt && !io.cmoOpResp.bits.denied) {
+        when (io.uncache.resp.bits.corrupt && !io.uncache.resp.bits.denied) {
           uncacheUop.exceptionVec(hardwareError) := true.B
           mmioState := s_wb
         }
@@ -1022,6 +1021,14 @@ class StoreQueue(implicit p: Parameters) extends XSModule
       when (io.cmoOpResp.fire) {
         noPending := true.B
         mmioState := s_wb
+
+        when (io.cmoOpResp.bits.denied) {
+          uncacheUop.exceptionVec(storeAccessFault) := true.B
+        }
+
+        when (io.cmoOpResp.bits.corrupt && !io.cmoOpResp.bits.denied) {
+          uncacheUop.exceptionVec(hardwareError) := true.B
+        }
       }
     }
   }
```
