# Commit Log
- Issue: #3808
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/3808
- Issue state: closed
- Tested RTL commit: -
- Related PR: #3808
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/3808
- Changed files: 4
- Additions: 14
- Deletions: 3

## Files
- `coupledL2`
- `openLLC`
- `src/main/scala/top/Configs.scala`
- `src/main/scala/xiangshan/L2Top.scala`

## Diff
```diff
diff --git a/coupledL2 b/coupledL2
index c4ce81f4c93..f03c2f6126c 160000
--- a/coupledL2
+++ b/coupledL2
@@ -1 +1 @@
-Subproject commit c4ce81f4c932ea9a238b3e6df0079a007c2ba1ba
+Subproject commit f03c2f6126cfd23d61a7591f172395eee7f612ce
diff --git a/openLLC b/openLLC
index 13bc4abb0f3..84059288270 160000
--- a/openLLC
+++ b/openLLC
@@ -1 +1 @@
-Subproject commit 13bc4abb0f343f11d47cfc57eefe5d609a077a0e
+Subproject commit 84059288270622833c864e9d54dee448048e2fae
diff --git a/src/main/scala/top/Configs.scala b/src/main/scala/top/Configs.scala
index a80e8a0db7b..ac58bc3911f 100644
--- a/src/main/scala/top/Configs.scala
+++ b/src/main/scala/top/Configs.scala
@@ -295,6 +295,11 @@ class WithNKBL2
         )),
         reqField = Seq(utility.ReqSourceField()),
         echoField = Seq(huancun.DirtyField()),
+        tagECC = Some("secded"),
+        dataECC = Some("secded"),
+        enableTagECC = true,
+        enableDataECC = true,
+        dataCheck = Some("oddparity"),
         prefetch = Seq(BOPParameters()) ++
           (if (tp) Seq(TPParameters()) else Nil) ++
           (if (p.prefetcher.nonEmpty) Seq(PrefetchReceiverParams()) else Nil),
diff --git a/src/main/scala/xiangshan/L2Top.scala b/src/main/scala/xiangshan/L2Top.scala
index 6b037aaacf5..a93e98e32eb 100644
--- a/src/main/scala/xiangshan/L2Top.scala
+++ b/src/main/scala/xiangshan/L2Top.scala
@@ -177,7 +177,8 @@ class L2TopInlined()(implicit p: Parameters) extends LazyModule
 
     val resetDelayN = Module(new DelayN(UInt(PAddrBits.W), 5))
 
-    beu.module.io.errors <> io.beu_errors
+    beu.module.io.errors.icache := io.beu_errors.icache
+    beu.module.io.errors.dcache := io.beu_errors.dcache
     resetDelayN.io.in := io.reset_vector.fromTile
     io.reset_vector.toCore := resetDelayN.io.out
     io.hartId.toCore := io.hartId.fromTile
@@ -240,6 +241,9 @@ class L2TopInlined()(implicit p: Parameters) extends LazyModule
           io.chi.get <> l2.io_chi
         case l2cache: TL2TLCoupledL2 =>
       }
+
+      beu.module.io.errors.l2.ecc_error.valid := l2.io.error.valid
+      beu.module.io.errors.l2.ecc_error.bits := l2.io.error.address
     } else {
       io.l2_hint := 0.U.asTypeOf(io.l2_hint)
       io.debugTopDown <> DontCare
@@ -249,6 +253,8 @@ class L2TopInlined()(implicit p: Parameters) extends LazyModule
       io.l2_tlb_req.req_kill := DontCare
       io.l2_tlb_req.resp.ready := true.B
       io.perfEvents := DontCare
+
+      beu.module.io.errors.l2 := 0.U.asTypeOf(beu.module.io.errors.l2)
     }
   }
```
