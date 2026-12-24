# Commit Log
- Issue: #6342
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6342
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6342
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6342
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala b/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
index a3b1747a6ac..90bc6433496 100644
--- a/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
+++ b/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
@@ -300,7 +300,7 @@ class MLPReqFilterBundle(implicit p: Parameters) extends XSBundle with HasL1Pref
 
   def may_be_replace(valid: Bool): Bool = {
     // either invalid or has sent out all reqs out
-    !valid || RegNext(PopCount(sent_vec) === BIT_VEC_WITDH.U)
+    !valid || RegNext(valid) && RegNext(PopCount(sent_vec) === BIT_VEC_WITDH.U)
   }
 
   def get_pf_addr(): UInt = {
```
