# Commit Log
- Issue: #3925
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/3925
- Issue state: closed
- Tested RTL commit: -
- Related PR: #3925
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/3925
- Changed files: 2
- Additions: 6
- Deletions: 0

## Files
- `src/main/scala/top/Configs.scala`
- `src/main/scala/xiangshan/Parameters.scala`

## Diff
```diff
diff --git a/src/main/scala/top/Configs.scala b/src/main/scala/top/Configs.scala
index 4fd63c70f19..94759053979 100644
--- a/src/main/scala/top/Configs.scala
+++ b/src/main/scala/top/Configs.scala
@@ -128,6 +128,8 @@ class MinimalConfig(n: Int = 1) extends Config(
           nProbeEntries = 4,
           nReleaseEntries = 8,
           nMaxPrefetchEntry = 2,
+          enableTagEcc = true,
+          enableDataEcc = true,
         )),
         // ============ BPU ===============
         EnableLoop = false,
@@ -265,6 +267,8 @@ class WithNKBL1D(n: Int, ways: Int = 8) extends Config((site, here, up) => {
         nProbeEntries = 8,
         nReleaseEntries = 18,
         nMaxPrefetchEntry = 6,
+        enableTagEcc = true,
+        enableDataEcc = true
       ))
     ))
 })
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index f5d7f53f617..9ffa5f14c9d 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -345,6 +345,8 @@ case class XSCoreParameters
     nProbeEntries = 8,
     nReleaseEntries = 18,
     nMaxPrefetchEntry = 6,
+    enableTagEcc = true,
+    enableDataEcc = true
   )),
   L2CacheParamsOpt: Option[L2Param] = Some(L2Param(
     name = "l2",
```
