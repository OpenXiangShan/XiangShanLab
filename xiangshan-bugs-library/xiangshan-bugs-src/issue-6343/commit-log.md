# Commit Log
- Issue: #6343
- Issue URL: https://github.com/OpenXiangShan/XiangShan/issues/6343
- Issue state: closed
- Tested RTL commit: -
- Related PR: #5888
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/5888
- Changed files: 1
- Additions: 5
- Deletions: 5

## Files
- `src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
index 4c2104361dc..08d10c5fa2a 100644
--- a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
@@ -387,11 +387,11 @@ class AtomicsUnit(implicit p: Parameters) extends XSModule
       ))
     )
 
-    when (dcache_resp_tl_error.asUInt.orR && io.csrCtrl.cache_error_enable) {
-      exceptionVec(loadAccessFault)  := isLr && dcache_resp_tl_error.tl_denied
-      exceptionVec(storeAccessFault) := !isLr && dcache_resp_tl_error.tl_denied
-      exceptionVec(hardwareError)    := dcache_resp_tl_error.tl_corrupt && !dcache_resp_tl_error.tl_denied
-    }
+    val canTriggerCacheError = dcache_resp_tl_error.asUInt.orR && io.csrCtrl.cache_error_enable
+
+    exceptionVec(loadAccessFault)  := canTriggerCacheError && isLr && dcache_resp_tl_error.tl_denied
+    exceptionVec(storeAccessFault) := canTriggerCacheError && !isLr && dcache_resp_tl_error.tl_denied
+    exceptionVec(hardwareError)    := canTriggerCacheError && dcache_resp_tl_error.tl_corrupt && !dcache_resp_tl_error.tl_denied
 
     resp_data := resp_data_wire
     state := s_finish
```
