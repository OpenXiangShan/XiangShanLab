# Commit Log
- Issue: #6485
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6485
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6485
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6485
- Changed files: 1
- Additions: 4
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
index 89e59b9d604..7d3b9faa662 100644
--- a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
@@ -535,7 +535,10 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   // mmio and exception
   io.lsq_replenish := s2_out
   io.lsq_replenish.af := s2_out.af && s2_valid && !s2_kill
-  io.lsq_replenish.mmio := (s2_mmio || s2_isCbo_noZero) && !s2_exception // reuse `mmiostall` logic in sq
+  // NC/MMIO cbo.zero: no STA stout and not nc FSM; mark pending for mmioIsCboZero.
+  val s2_uncacheCboZero =
+    LSUOpType.isCboZero(s2_in.uop.fuOpType) && (s2_in.nc || s2_mmio)
+  io.lsq_replenish.mmio := (s2_mmio || s2_isCbo_noZero || s2_uncacheCboZero) && !s2_exception // reuse `mmiostall` logic in sq
 
   // prefetch related
   io.lsq_replenish.miss := io.dcache.resp.fire && io.dcache.resp.bits.miss // miss info
```
