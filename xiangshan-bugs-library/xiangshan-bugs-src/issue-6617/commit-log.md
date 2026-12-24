# Commit Log
- Issue: #6617
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6617
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6617
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6617
- Changed files: 1
- Additions: 3
- Deletions: 1

## Files
- `src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala b/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala
index 79df8295686..47200c67715 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala
@@ -370,8 +370,10 @@ class CommonHR(implicit p: Parameters) extends CommonHRModule with Helpers with
     }
   }
 
+  private val redirectRecoverCommonHR = WireInit(r1_commonHR)
+  redirectRecoverCommonHR.valid := true.B
   when(r1_valid) {
-    histQueue(recoverPtr.value) := r1_commonHR
+    histQueue(recoverPtr.value) := redirectRecoverCommonHR
   }
 
   io.s3DedupHitMask := s3_hitMask
```
