# Commit Log
- Issue: #6945
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6945
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6945
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6945
- Changed files: 2
- Additions: 3
- Deletions: 3

## Files
- `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala`
- `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
index 969bca71fd9..2d2c28660bf 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
@@ -296,7 +296,7 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule with HasICache
     // if itlb has exception, paddr can be invalid, therefore pmp check can be skipped do not do this now for timing
     p.valid     := s1_valid // && !ExceptionType.hasException(s1_itlb_exception(i))
     p.bits.addr := s1_req_paddr(i)
-    p.bits.size := 3.U
+    p.bits.size := 1.U
     p.bits.cmd  := TlbCmd.exec
   }
 
diff --git a/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala b/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala
index 6f0a67ce8f9..5663aaa7951 100644
--- a/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala
+++ b/src/main/scala/xiangshan/frontend/icache/IPrefetch.scala
@@ -174,7 +174,7 @@ class IPrefetchPipe(implicit p: Parameters) extends IPrefetchModule with HasICac
     val vaddr = Mux(s1_need_itlb(i), s1_req_vaddr(i), s0_req_vaddr(i))
     toITLB(i).valid               := s1_need_itlb(i) || (s0_valid && (if (i == 0) true.B else s0_doubleline))
     toITLB(i).bits                := DontCare
-    toITLB(i).bits.size           := 3.U
+    toITLB(i).bits.size           := 1.U
     toITLB(i).bits.vaddr          := vaddr
     toITLB(i).bits.debug.pc       := SignExt(vaddr, XLEN)
     toITLB(i).bits.cmd            := TlbCmd.exec
@@ -411,7 +411,7 @@ class IPrefetchPipe(implicit p: Parameters) extends IPrefetchModule with HasICac
     // if itlb has exception, paddr can be invalid, therefore pmp check can be skipped
     p.valid     := s1_valid // !ExceptionType.hasException(s1_itlb_exception(i))
     p.bits.addr := s1_req_paddr(i)
-    p.bits.size := 3.U
+    p.bits.size := 1.U
     p.bits.cmd  := TlbCmd.exec
   }
```
