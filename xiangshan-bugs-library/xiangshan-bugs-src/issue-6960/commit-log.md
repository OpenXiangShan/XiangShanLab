# Commit Log
- Issue: #6960
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6960
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6960
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6960
- Changed files: 1
- Additions: 3
- Deletions: 1

## Files
- `src/main/scala/xiangshan/frontend/bpu/utage/BypassShadowBuffer.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/utage/BypassShadowBuffer.scala b/src/main/scala/xiangshan/frontend/bpu/utage/BypassShadowBuffer.scala
index 2b23c83ce59..ecfc6930e4a 100644
--- a/src/main/scala/xiangshan/frontend/bpu/utage/BypassShadowBuffer.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/utage/BypassShadowBuffer.scala
@@ -255,7 +255,9 @@ class BypassShadowBuffer(
   }
 
   when(t1_hasWrite && t1_hasHit) {
-    statusEntries(t1_cleanId).dirty := false.B
+    when(t1_cleanId =/= enqPtr.value) {
+      statusEntries(t1_cleanId).dirty := false.B
+    }
   }
 
   private val forceWrite = RegInit(false.B)
```
