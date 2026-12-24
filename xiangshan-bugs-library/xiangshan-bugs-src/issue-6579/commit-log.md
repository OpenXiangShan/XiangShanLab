# Commit Log
- Issue: #6579
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6579
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6579
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6579
- Changed files: 1
- Additions: 2
- Deletions: 2

## Files
- `src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala b/src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala
index 0a7832f6c7b..183cdb717a1 100644
--- a/src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala
+++ b/src/main/scala/xiangshan/mem/sbuffer/Sbuffer.scala
@@ -804,8 +804,8 @@ class Sbuffer(implicit p: Parameters)
     val inflight_tag_matches = widthMap(w => tag_matches(w) && inflightMask(w))
     val line_offset_mask = UIntToOH(getVWordOffset(forward.paddr))
 
-    val valid_tag_match_reg = valid_tag_matches.map(RegEnable(_, forward.valid))
-    val inflight_tag_match_reg = inflight_tag_matches.map(RegEnable(_, forward.valid))
+    val valid_tag_match_reg = valid_tag_matches.map(RegEnable(_, false.B, forward.valid))
+    val inflight_tag_match_reg = inflight_tag_matches.map(RegEnable(_, false.B, forward.valid))
     val forward_mask_candidate_reg = RegEnable(
       VecInit(mask.map(entry => entry(getVWordOffset(forward.paddr)))),
       forward.valid
```
