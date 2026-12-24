# Commit Log
- Issue: #7056
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7056
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7056
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7056
- Changed files: 2
- Additions: 5
- Deletions: 2

## Files
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/package.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index 56e30cf4392..7198c157aa3 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -401,11 +401,13 @@ class LoadUnitS0(param: ExeUnitParams)(
   io.prefetchReq.ready := Mux(prefetchIsHiConf, prefetchHiConf.ready, prefetchLoConf.ready)
   io.ldin.ready := scalarIssue.ready
 
+  val isWritePrefetch = sink.bits.accessType.isWritePrefetch()
+
   io.tlbReq.valid := tlbReqValid
   io.tlbReq.bits.vaddr := tlbVAddr
   io.tlbReq.bits.fullva := tlbFullva
   io.tlbReq.bits.checkfullva := tlbCheckFullva
-  io.tlbReq.bits.cmd := TlbCmd.read
+  io.tlbReq.bits.cmd := Mux(isWritePrefetch, TlbCmd.write, TlbCmd.read)
   io.tlbReq.bits.hyperinst := tlbHlv
   io.tlbReq.bits.hlvx := tlbHlvx
   io.tlbReq.bits.size := DontCare
@@ -423,7 +425,7 @@ class LoadUnitS0(param: ExeUnitParams)(
   io.tlbReq.bits.debug.isFirstIssue := firstIssue
 
   io.dcacheReq.valid := dcacheReqValid && !noDCacheAccess
-  io.dcacheReq.bits.cmd := Mux(isPrefetch, MemoryOpConstants.M_PFR, MemoryOpConstants.M_XRD)
+  io.dcacheReq.bits.cmd := Mux(isPrefetch, Mux(isWritePrefetch, MemoryOpConstants.M_PFW, MemoryOpConstants.M_PFR), MemoryOpConstants.M_XRD)
   io.dcacheReq.bits.vaddr := dcacheVAddr
   io.dcacheReq.bits.vaddr_dup := dcacheVAddr
   io.dcacheReq.bits.data := DontCare
diff --git a/src/main/scala/xiangshan/mem/pipeline/package.scala b/src/main/scala/xiangshan/mem/pipeline/package.scala
index d5807c79ffa..04d6aa6fd8b 100644
--- a/src/main/scala/xiangshan/mem/pipeline/package.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/package.scala
@@ -100,6 +100,7 @@ class LoadAccessType extends Bundle {
   def isSwPrefetch(): Bool = isPrefetch() && PrefetchType.isSwPrefetch(pftType)
   def isInstrPrefetch(): Bool = isPrefetch() && PrefetchType.isInstrPrefetch(pftType)
   def isDataPrefetch(): Bool = isPrefetch() && PrefetchType.isDataPrefetch(pftType)
+  def isWritePrefetch(): Bool = isPrefetch() && pftCoh === PrefetchCoh.write
 }
 
 object LoadAccessType {
```
