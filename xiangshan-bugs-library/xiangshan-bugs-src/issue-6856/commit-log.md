# Commit Log
- Issue: #6856
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6856
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6856
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6856
- Changed files: 1
- Additions: 7
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala
index ab0e0a37783..b857200a3ab 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala
@@ -35,7 +35,13 @@ object CSROoORead {
     CSRs.hip,
     CSRs.hvip,
     CSRs.mvip,
-  )
+    CSRs.minstret,
+    CSRs.instret,
+    CSRs.mcycle,
+    CSRs.cycle,
+  ) ++
+    (CSRs.mhpmcounter3 to CSRs.mhpmcounter31) ++
+    (CSRs.hpmcounter3 to CSRs.hpmcounter31)
   val blockBackwardInOrderCsrReadList = List(
     CSRs.mireg,
     CSRs.sireg,
```
