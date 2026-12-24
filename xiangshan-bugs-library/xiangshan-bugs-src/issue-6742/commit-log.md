# Commit Log
- Issue: #6742
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6742
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6742
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6742
- Changed files: 1
- Additions: 2
- Deletions: 0

## Files
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index b03f6ade425..9a7970dcd41 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -472,6 +472,8 @@ class StoreUnitS1(param: ExeUnitParams)(
   stageInfo.isForVSnonLeafPTE.get := isForVSnonLeafPTE
   stageInfo.paddr.get := paddr
   stageInfo.gpaddr.get := gpaddr
+  // pointer-masked address from the TLB, reported in tval on a store fault
+  stageInfo.fullva := fullva
   stageInfo.needRSReplay.get := needRSReplay
   stageInfo.hasException.get := hasException || isDebugMode || isBreakPoint
   stageInfo.uop.trigger := triggerAction
```
