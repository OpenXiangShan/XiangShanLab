# Commit Log
- Issue: #6507
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6507
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6507
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6507
- Changed files: 2
- Additions: 14
- Deletions: 7

## Files
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 9a7c36949c8..12f653432ea 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -319,13 +319,16 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   val sqReadCnt = WireInit(0.U(log2Ceil(EnsbufferWidth + 1).W))
   val readyReadGoVec = Wire(Vec(EnsbufferWidth, Bool()))
   for (i <- 0 until EnsbufferWidth) {
+    // A split store uses both enqueue ports but retires only the SQ entry selected by sqPtr.
+    val dataBufferReadGo = dataBuffer.io.enq.map(enq =>
+      enq.fire && enq.bits.sqNeedDeq && (enq.bits.sqPtr === rdataPtrExt(i))
+    ).reduce(_ || _)
+    val ncReadGo = allocated(rdataPtrExt(i).value) && completed(rdataPtrExt(i).value) && nc(rdataPtrExt(i).value)
     if (i == 0) {
-      readyReadGoVec(i) := dataBuffer.io.enq(i).fire && dataBuffer.io.enq(i).bits.sqNeedDeq ||
-        allocated(rdataPtrExt(i).value) && completed(rdataPtrExt(i).value) && nc(rdataPtrExt(i).value) ||
+      readyReadGoVec(i) := dataBufferReadGo || ncReadGo ||
         io.mmioStout.fire || io.vecmmioStout.fire
     } else {
-      readyReadGoVec(i) := dataBuffer.io.enq(i).fire && dataBuffer.io.enq(i).bits.sqNeedDeq ||
-        allocated(rdataPtrExt(i).value) && completed(rdataPtrExt(i).value) && nc(rdataPtrExt(i).value) && readyReadGoVec(i - 1)
+      readyReadGoVec(i) := (dataBufferReadGo || ncReadGo) && readyReadGoVec(i - 1)
     }
   }
   sqReadCnt := PopCount(readyReadGoVec)  
diff --git a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
index 89e59b9d604..8a1872d2e97 100644
--- a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
@@ -530,7 +530,11 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   s2_misalign_stout.bits.need_rep := RegEnable(s1_tlb_miss, s1_fire)
   io.misalign_stout := s2_misalign_stout
 
-  val s2_misalign_cango = !s2_mis_align || s2_in.isvec && (s2_misalignNeedReplay || s2_exception) || !s2_in.isvec && !s2_misalignNeedReplay && s2_exception
+  val s2_misalign_cango = Mux(
+    s2_in.isvec,
+    !s2_mis_align || s2_misalignNeedReplay || s2_exception,
+    !s2_misalignNeedReplay && (!s2_mis_align || s2_exception)
+  )
 
   // mmio and exception
   io.lsq_replenish := s2_out
@@ -539,8 +543,8 @@ class StoreUnit(implicit p: Parameters) extends XSModule
 
   // prefetch related
   io.lsq_replenish.miss := io.dcache.resp.fire && io.dcache.resp.bits.miss // miss info
-  io.lsq_replenish.updateAddrValid := !s2_mis_align && (!s2_frm_mabuf || s2_out.isFinalSplit) ||
-    !s2_in.isvec && s2_exception && !s2_misalignNeedReplay || s2_in.isvec && s2_exception
+  val s2_updateAddrValid = !s2_mis_align && (!s2_frm_mabuf || s2_out.isFinalSplit) || s2_exception
+  io.lsq_replenish.updateAddrValid := s2_updateAddrValid && (s2_in.isvec || !s2_misalignNeedReplay)
   io.lsq_replenish.isvec := s2_out.isvec || s2_frm_mab_vec
 
   io.lsq_replenish.hasException := (ExceptionNO.selectByFu(s2_out.uop.exceptionVec, StaCfg).asUInt.orR ||
```
