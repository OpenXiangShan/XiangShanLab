# Commit Log
- Issue: #6414
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6414
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6414
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6414
- Changed files: 1
- Additions: 36
- Deletions: 53

## Files
- `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
index 4c96a76c494..b34ed7f25dc 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
@@ -350,22 +350,14 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
     })
   })
 
-  private val s1_tlCorrupt = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
-    VecInit((0 until PortNumber).map { portIdx =>
-      RegEnable(
-        s1_mshrValid(reqIdx)(portIdx) && fromMiss.bits.corrupt,
-        s1_mshrValid(reqIdx)(portIdx) || s0_fire
-      )
-    })
-  })
-
-  private val s1_tlDenied = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
-    VecInit((0 until PortNumber).map { portIdx =>
-      RegEnable(
-        s1_mshrValid(reqIdx)(portIdx) && fromMiss.bits.denied,
-        s1_mshrValid(reqIdx)(portIdx) || s0_fire
-      )
-    })
+  private val s1_tlException = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
+    val reg = Reg(new ExceptionType)
+    when(s1_mshrValid(reqIdx).reduce(_ || _)) {
+      reg := reg || ExceptionType.fromTileLink(fromMiss.bits.corrupt, fromMiss.bits.denied, canAssert = fromMiss.valid)
+    }.elsewhen(s0_fire) {
+      reg := ExceptionType.None
+    }
+    reg
   })
 
   /* *** Update replacer on a hit (miss will be handled in MissUnit) *** */
@@ -387,7 +379,8 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
   private val s1_pmpMmio      = fromPmp.mmio
 
   // merge s1 itlb/pmp exceptions, itlb has the highest priority, pmp next, note this `||` is overloaded
-  private val s1_exception = s1_exceptionInfo(0).itlbException || s1_pmpException
+  // TODO: remove pmp check (do pmp check on ITLB refill), then we can remove this and allow cross-page 2-fetch
+  private val s1_exception = VecInit(s1_exceptionInfo.map(info => info.itlbException || s1_pmpException))
 
   private val s1_vAddr = VecInit(s1_req.flatMap(req => req.vAddr))
 
@@ -399,7 +392,7 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
     (0 until PortNumber).map { portIdx =>
       !s1_hits(reqIdx)(portIdx) &&
       s1_lineValid(reqIdx)(portIdx) &&
-      s1_exception.isNone && !s1_isMmio
+      s1_exception(reqIdx).isNone && !s1_isMmio
     }
   })
 
@@ -429,20 +422,9 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
 
   private val s1_fetchFinish = !s1_shouldFetch.reduce(_ || _)
 
-  private val s1_portValid = VecInit(s1_lineValid.flatten)
-
-  // also raise af if l2 corrupt is detected
-  private val s1_tlException =
-    (s1_tlCorrupt.flatten zip s1_tlDenied.flatten).zipWithIndex.map { case ((corrupt, denied), i) =>
-      val portValid   = s1_portValid(i)
-      val realCorrupt = corrupt && portValid
-      val realDenied  = denied && portValid
-      val canAssert   = s1_valid && portValid
-      ExceptionType.fromTileLink(realCorrupt, realDenied, canAssert)
-    }.reduce(_ || _)
-
-  // merge all exceptions, itlb/pmp has the highest priority, then l2/ecc
-  private val s1_exceptionOut = s1_exception || s1_tlException
+  // merge all exceptions, itlb/pmp has the highest priority, then from bus
+  // parity check is deferred to s2 stage and sent to ifu via a separate port, not included here
+  private val s1_exceptionOut = VecInit((s1_exception zip s1_tlException).map { case (e, tl) => e || tl })
 
   io.toIfu.req.valid := s1_valid && s1_fetchFinish && !s1_flush
   io.toIfu.req.bits.maybeRvcMap :=
@@ -459,7 +441,7 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
     req.data                 := s1_data(i)
     req.perf_isCrossLine     := s1_isCrossLine(i)
 
-    req.icacheMeta.exception          := s1_exceptionOut
+    req.icacheMeta.exception          := s1_exceptionOut(i)
     req.icacheMeta.pmpMmio            := s1_pmpMmio
     req.icacheMeta.isBackendException := s1_req(i).hasBackendException
     req.icacheMeta.hasSatpFlush       := s1_req(i).hasSatpFlush
@@ -586,8 +568,7 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
   /* *** perf *** */
   // when fired, tell ifu raw hit state of each cache line
   // NOTE: we cannot use s2_hits, it will be reset when refilled from L2
-  private val s1_rawHits = s1_sramHits(0) // FIXME
-  io.perf.rawHits := s1_rawHits
+  io.perf.rawHits := s1_sramHits(0) // FIXME
   // tell ICache top when handling miss
   io.perf.pendingMiss := s1_valid && !s1_fetchFinish
 
@@ -616,24 +597,26 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
     perf_waitRefill := 0.U
   }
 
-  private val accessTrace = Wire(new AccessTrace)
-  accessTrace.vAddr      := s1_vAddr(0).toUInt
-  accessTrace.pAddr      := getPAddrFromPTag(s1_vAddr(0), s1_pTag).toUInt
-  accessTrace.wayMask    := s1_wayMask(0)
-  accessTrace.crossLine  := s1_isCrossLine(0)
-  accessTrace.waitRefill := perf_waitRefill
-  accessTrace.exception  := s1_exceptionOut
-  accessTrace.pmpMmio    := s1_pmpMmio
-  accessTrace.itlbPbmt   := s1_wayLookupEntry(0).itlbPbmt
-  accessTrace.rawHits    := s1_rawHits
-
-  private val accessTable = ChiselDB.createTable("ICacheAccessTable", new AccessTrace, EnableTrace)
-  accessTable.log(
-    data = accessTrace,
-    en = s1_fire,
-    clock = clock,
-    reset = reset
-  )
+  (0 until MaxFetchReqNum).foreach { i =>
+    val accessTrace = Wire(new AccessTrace)
+    accessTrace.vAddr      := s1_vAddr(i).toUInt
+    accessTrace.pAddr      := getPAddrFromPTag(s1_vAddr(i), s1_pTag).toUInt
+    accessTrace.wayMask    := s1_wayMask(i)
+    accessTrace.crossLine  := s1_isCrossLine(i)
+    accessTrace.waitRefill := perf_waitRefill
+    accessTrace.exception  := s1_exceptionOut(i)
+    accessTrace.pmpMmio    := s1_pmpMmio
+    accessTrace.itlbPbmt   := s1_wayLookupEntry(i).itlbPbmt
+    accessTrace.rawHits    := s1_sramHits(i)
+
+    val accessTable = ChiselDB.createTable(s"ICacheAccessTable$i", new AccessTrace, EnableTrace)
+    accessTable.log(
+      data = accessTrace,
+      en = s1_fire && s1_req(i).valid,
+      clock = clock,
+      reset = reset
+    )
+  }
 
   /* *** difftest refill check *** */
 //  if (env.EnableDifftest) {
```
