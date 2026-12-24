# Commit Log
- Issue: #6911
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6911
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6911
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6911
- Changed files: 2
- Additions: 8
- Deletions: 3

## Files
- `src/main/scala/xiangshan/backend/GPAMem.scala`
- `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/GPAMem.scala b/src/main/scala/xiangshan/backend/GPAMem.scala
index a16ba9acc7f..eff780a99c2 100644
--- a/src/main/scala/xiangshan/backend/GPAMem.scala
+++ b/src/main/scala/xiangshan/backend/GPAMem.scala
@@ -29,10 +29,12 @@ class GPAMemImp(override val wrapper: GPAMem)(implicit p: Parameters) extends La
   private val ftqOffset = RegEnable(io.exceptionReadAddr.bits.ftqOffset, io.exceptionReadAddr.valid)
 
   private val gpabase = mem.io.rdata.head.gpaddr
+  private val isForVSnonLeafPTE = mem.io.rdata.head.isForVSnonLeafPTE
   private val gpa = gpabase + Cat(ftqOffset, 0.U(instOffsetBits.W))
 
-  io.exceptionReadData.gpaddr := gpa
-  io.exceptionReadData.isForVSnonLeafPTE := mem.io.rdata.head.isForVSnonLeafPTE
+  // if isForVSnonLeafPTE, gpabase itself is the gpaddr of the faulting PTE, should not apply offset to it
+  io.exceptionReadData.gpaddr := Mux(isForVSnonLeafPTE, gpabase, gpa)
+  io.exceptionReadData.isForVSnonLeafPTE := isForVSnonLeafPTE
 
   def getGPAPage(vaddr: UInt): UInt = {
     require(vaddr.getWidth == GPAddrBits, s"The width of gpa should be $GPAddrBits")
diff --git a/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala b/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala
index 7eafe8d1f79..9d66d033c1f 100644
--- a/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala
+++ b/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala
@@ -245,9 +245,12 @@ class IPrefetchPipe(implicit p: Parameters) extends IPrefetchModule with HasICac
    *       for port(i), its base gpaddr is actually (gpaddr - i * blocksize)
    *       see GPAMem: https://github.com/OpenXiangShan/XiangShan/blob/344cf5d55568dd40cd658a9ee66047a505eeb504/src/main/scala/xiangshan/backend/GPAMem.scala#L33-L34
    *       see also: https://github.com/OpenXiangShan/XiangShan/blob/344cf5d55568dd40cd658a9ee66047a505eeb504/src/main/scala/xiangshan/frontend/IFU.scala#L374-L375
+   * Note: if is for VS non-leaf PTE, the gpaddr points to the PTE (instead of the fetch block), we should keep the original
    */
   private val s1_req_gpaddr = PriorityMuxDefault(
-    s1_itlb_exception_gpf zip (0 until PortNumber).map(i => s1_req_gpaddr_tmp(i) - (i << blockOffBits).U),
+    s1_itlb_exception_gpf zip (0 until PortNumber).map { i =>
+      Mux(s1_req_isForVSnonLeafPTE_tmp(i), s1_req_gpaddr_tmp(i), s1_req_gpaddr_tmp(i) - (i << blockOffBits).U)
+    },
     0.U.asTypeOf(s1_req_gpaddr_tmp(0))
   )
```
