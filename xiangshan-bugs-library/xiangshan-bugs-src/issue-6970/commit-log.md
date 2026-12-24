# Commit Log
- Issue: #6970
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6970
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6970
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6970
- Changed files: 1
- Additions: 2
- Deletions: 0

## Files
- `src/main/scala/xiangshan/mem/MemBlock.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/MemBlock.scala b/src/main/scala/xiangshan/mem/MemBlock.scala
index 01bbcd99b44..66d89cf3dab 100644
--- a/src/main/scala/xiangshan/mem/MemBlock.scala
+++ b/src/main/scala/xiangshan/mem/MemBlock.scala
@@ -954,6 +954,8 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
         RegNext(vsegmentDtlbReqValid)     -> RegEnable(vSegmentUnit.io.dtlb.req.bits, vsegmentDtlbReqValid),
         loadUnits(i).io.tlb.req.valid     -> loadUnits(i).io.tlb.req.bits
       ))
+      dtlb_reqs.take(LduCnt)(i).req_kill := Mux(vSegmentFlag,
+        vSegmentUnit.io.dtlb.req_kill, loadUnits(i).io.tlb.req_kill)
     }
     // pmp
     loadUnits(i).io.pmp <> pmp_check(i).resp
```
