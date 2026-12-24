# Commit Log
- Issue: #7055
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7055
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7055
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7055
- Changed files: 3
- Additions: 4
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/Bundles.scala`
- `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala`
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/Bundles.scala b/src/main/scala/xiangshan/mem/Bundles.scala
index aed1783f1b3..8985d949626 100644
--- a/src/main/scala/xiangshan/mem/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/Bundles.scala
@@ -289,6 +289,7 @@ object Bundles {
     val toStoreMisalignBuffer = Input(new XSBundle {
       val sqPtr = new SqPtr
       val doDeq = Bool()
+      val cmtPtr = new SqPtr
 
       val uop = new DynInst()
     })
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala
index ae20e3a1a67..2d9640f1feb 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala
@@ -638,7 +638,8 @@ class StoreMisalignBuffer(implicit p: Parameters) extends XSModule
     }
   }
 
-  val flush = req_valid && req.uop.robIdx.needFlush(io.redirect)
+  val reqCommitted = isBefore(req.uop.sqIdx, io.sqControl.toStoreMisalignBuffer.cmtPtr)
+  val flush = req_valid && !reqCommitted && req.uop.robIdx.needFlush(io.redirect)
 
   when (flush || s2_needRevoke) {
     bufferState := s_idle
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 31339f1cb0c..41cbfbe69d3 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -1208,6 +1208,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   io.maControl.toStoreMisalignBuffer.sqPtr := rdataPtrExt(0)
   io.maControl.toStoreMisalignBuffer.doDeq := isCross4KPage && isCross4KPageCanDeq && dataBuffer.io.enq(0).fire
   io.maControl.toStoreMisalignBuffer.uop := uop(rdataPtrExt(0).value)
+  io.maControl.toStoreMisalignBuffer.cmtPtr := cmtPtrExt(0)
   for (i <- 0 until EnsbufferWidth) {
     val ptr = rdataPtrExt(i).value
     val mmioStall = if(i == 0) mmio(rdataPtrExt(0).value) else (mmio(rdataPtrExt(i).value) || mmio(rdataPtrExt(i-1).value))
```
