# Commit Log
- Issue: #6915
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6915
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6915
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6915
- Changed files: 1
- Additions: 3
- Deletions: 2

## Files
- `src/main/scala/xiangshan/backend/GPAMem.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/GPAMem.scala b/src/main/scala/xiangshan/backend/GPAMem.scala
index 811649750e6..46fb584b18d 100644
--- a/src/main/scala/xiangshan/backend/GPAMem.scala
+++ b/src/main/scala/xiangshan/backend/GPAMem.scala
@@ -35,11 +35,12 @@ class GPAMemImp(override val wrapper: GPAMem)(implicit p: Parameters) extends La
   private val gpaRvcOffset = Mux(isRVC, 0.U, 2.U)
   private val gpaOffset    = SignExt(gpaFtqOffset -& gpaRvcOffset, PAddrBitsMax)
 
+  private val isForVSnonLeafPTE = mem.io.rdata.head.isForVSnonLeafPTE
   private val gpabase = mem.io.rdata.head.gpaddr
   private val gpa = gpabase + gpaOffset
 
-  io.exceptionReadData.gpaddr := gpa
-  io.exceptionReadData.isForVSnonLeafPTE := mem.io.rdata.head.isForVSnonLeafPTE
+  io.exceptionReadData.gpaddr := Mux(isForVSnonLeafPTE, gpabase, gpa)
+  io.exceptionReadData.isForVSnonLeafPTE := isForVSnonLeafPTE
 
   def getGPAPage(vaddr: UInt): UInt = {
     require(vaddr.getWidth == GPAddrBits, s"The width of gpa should be $GPAddrBits")
```
