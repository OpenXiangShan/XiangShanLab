# Commit Log
- Issue: #6947
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6947
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6947
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6947
- Changed files: 2
- Additions: 3
- Deletions: 3

## Files
- `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala`
- `src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
index edd76d11d68..f50116a0366 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
@@ -378,7 +378,7 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
   // if itlb has exception, pAddr can be invalid, therefore pmp check can be skipped do not do this now for timing
   toPmp.valid     := s1_valid // && !ExceptionType.hasException(s1_itlbException(i))
   toPmp.bits.addr := getPAddrFromPTag(s1_req(0).startVAddr, s1_pTag).toUInt
-  toPmp.bits.size := 3.U
+  toPmp.bits.size := 1.U
   toPmp.bits.cmd  := TlbCmd.exec
   private val s1_pmpException = ExceptionType.fromPmpResp(fromPmp)
   private val s1_pmpMmio      = fromPmp.mmio
diff --git a/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
index 6d1610cdfdc..238a49718cf 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
@@ -171,7 +171,7 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
 
   toItlb.valid             := s1_needItlb || s0_valid
   toItlb.bits              := DontCare
-  toItlb.bits.size         := 3.U
+  toItlb.bits.size         := 1.U
   toItlb.bits.vaddr        := itlbVAddr.toUInt(VAddrBits - 1, 0)
   toItlb.bits.debug.pc     := itlbFullVa
   toItlb.bits.cmd          := TlbCmd.exec
@@ -356,7 +356,7 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
   // if itlb has exception, pAddr can be invalid, therefore pmp check can be skipped
   toPmp.valid     := s1_valid // !ExceptionType.hasException(s1_itlbException(i)) // bad for timing
   toPmp.bits.addr := getPAddrFromPTag(s1_req(0).startVAddr, s1_pTag).toUInt
-  toPmp.bits.size := 3.U
+  toPmp.bits.size := 1.U
   toPmp.bits.cmd  := TlbCmd.exec
   private val s1_pmpException = ExceptionType.fromPmpResp(fromPmp)
   private val s1_pmpMmio      = fromPmp.mmio
```
