# Commit Log
- Issue: #6337
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6337
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6337
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6337
- Changed files: 2
- Additions: 6
- Deletions: 5

## Files
- `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala`
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala
index f12e58e25bf..ae20e3a1a67 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala
@@ -224,11 +224,11 @@ class StoreMisalignBuffer(implicit p: Parameters) extends XSModule
   val sameUop = io.sqControl.toStoreMisalignBuffer.uop.robIdx === req.uop.robIdx &&
     io.sqControl.toStoreMisalignBuffer.uop.uopIdx === req.uop.uopIdx
 
-  io.sqControl.toStoreQueue.crossPageWithHit := sameSqPtr && isCrossPage
-  io.sqControl.toStoreQueue.crossPageCanDeq := !isCrossPage || bufferState === s_block
+  io.sqControl.toStoreQueue.crossPageWithHit := sameSqPtr && isCrossPage && req_valid
+  io.sqControl.toStoreQueue.crossPageCanDeq := bufferState === s_block
   io.sqControl.toStoreQueue.paddr := Cat(splitStoreResp(1).paddr(splitStoreResp(1).paddr.getWidth - 1, 3), 0.U(3.W))
 
-  io.sqControl.toStoreQueue.withSamePtr := sameUop && req.isvec && robMatch && isCrossPage
+  io.sqControl.toStoreQueue.withSamePtr := sameUop && req.isvec && robMatch && isCrossPage && bufferState === s_block
 
   //state transition
   switch(bufferState) {
diff --git a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
index 95f68a48102..f547b7f70b1 100644
--- a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
@@ -183,8 +183,8 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   )) + s0_addr_low
   val s0_rs_cross16Bytes = s0_addr_Up_low(4) =/= s0_addr_low(4)
   val s0_misalignWith16Byte = !s0_rs_cross16Bytes && !s0_addr_aligned && !s0_use_flow_prf
-  val s0_misalignNeedReplay = s0_rs_cross16Bytes && !(s0_uop.sqIdx === io.sqCommitPtr ||
-    s0_uop.robIdx === io.sqCommitRobIdx && s0_uop.uopIdx === io.sqCommitUopIdx) || !s0_vecIsFirstActiveElement && s0_use_flow_vec
+  val s0_misalignNeedReplay = s0_rs_cross16Bytes && (!(s0_uop.sqIdx === io.sqCommitPtr ||
+    s0_uop.robIdx === io.sqCommitRobIdx && s0_uop.uopIdx === io.sqCommitUopIdx) || !s0_vecIsFirstActiveElement && s0_use_flow_vec)
   s0_is128bit := Mux(s0_use_flow_ma, io.misalign_stin.bits.is128bit, is128Bit(s0_vecstin.alignedType) || s0_misalignWith16Byte)
 
   s0_fullva := Mux(
@@ -416,6 +416,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   io.lsq.bits.miss := s1_tlb_miss
   io.lsq.bits.isvec := s1_out.isvec || s1_frm_mab_vec
   io.lsq.bits.updateAddrValid := (!s1_in.isMisalign || s1_in.misalignWith16Byte) && (!s1_frm_mabuf || s1_in.isFinalSplit) || s1_exception
+  io.lsq.bits.isMisalign := s1_out.isMisalign && !s1_misalignNeedReplay
   // kill dcache write intent request when tlb miss or exception
   io.dcache.s1_kill  := (s1_tlb_miss || s1_exception || s1_out.mmio || s1_out.nc || s1_in.uop.robIdx.needFlush(io.redirect))
   io.dcache.s1_paddr := s1_paddr
```
