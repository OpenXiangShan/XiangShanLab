# Commit Log
- Issue: #7088
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7088
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7088
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7088
- Changed files: 3
- Additions: 129
- Deletions: 227

## Files
- `src/main/scala/xiangshan/backend/rename/CompressUnit.scala`
- `src/main/scala/xiangshan/backend/rename/Rename.scala`
- `src/main/scala/xiangshan/backend/rename/freelist/StdFreeList.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/rename/CompressUnit.scala b/src/main/scala/xiangshan/backend/rename/CompressUnit.scala
index 24379233cb6..dfe1aa58573 100644
--- a/src/main/scala/xiangshan/backend/rename/CompressUnit.scala
+++ b/src/main/scala/xiangshan/backend/rename/CompressUnit.scala
@@ -149,28 +149,12 @@ class CompressUnit(implicit p: Parameters) extends XSModule{
 
   val simpleStart = Wire(Vec(RenameWidth, Bool()))
   val tokenStart = Wire(Vec(RenameWidth, Bool()))
-  val tokenIdOfInstr = Wire(Vec(RenameWidth, UInt(log2Ceil(RenameWidth).W)))
-  val tokenMaskFromStart = Wire(Vec(RenameWidth, UInt(RenameWidth.W)))
   val hasDestFromStart = VecInit(io.in.map(x => x.valid && (x.bits.rfWen || x.bits.fpWen)))
 
   for (i <- 0 until RenameWidth) {
     val prevSimple = if (i == 0) false.B else simpleVec(i - 1)
     simpleStart(i) := simpleVec(i) && !prevSimple
     tokenStart(i) := validVec(i) && (simpleStart(i) || complexVec(i) || noCompressTypeVec(i))
-    tokenIdOfInstr(i) := Mux(validVec(i), PopCount(tokenStart.take(i + 1)) - 1.U, 0.U)
-
-    val simpleCont = Wire(Vec(RenameWidth, Bool()))
-    for (j <- 0 until RenameWidth) {
-      if (j < i) {
-        simpleCont(j) := false.B
-      } else if (j == i) {
-        simpleCont(j) := simpleVec(i)
-      } else {
-        simpleCont(j) := simpleCont(j - 1) && simpleVec(j)
-      }
-    }
-    val simpleRunMask = Cat(simpleCont.reverse)
-    tokenMaskFromStart(i) := Mux(simpleStart(i), simpleRunMask, 1.U(RenameWidth.W) << i)
   }
 
   // Each lane contributes a unary Boolean transform to the open-pair state:
@@ -202,146 +186,72 @@ class CompressUnit(implicit p: Parameters) extends XSModule{
     tokenStart(i) && !noCompressTypeVec(i) && openPairBeforeLane(i)
   })
 
-  val tokenMask = Wire(Vec(RenameWidth, UInt(RenameWidth.W)))
-  val tokenNoCompress = Wire(Vec(RenameWidth, Bool()))
-  val tokenSimple = Wire(Vec(RenameWidth, Bool()))
-  val tokenComplex = Wire(Vec(RenameWidth, Bool()))
-  val tokenComplexHasDest = Wire(Vec(RenameWidth, Bool()))
-  val tokenIsSecond = Wire(Vec(RenameWidth, Bool()))
-  for (t <- 0 until RenameWidth) {
-    val tokenSelAtStart = (0 until RenameWidth).map(i => tokenStart(i) && tokenIdOfInstr(i) === t.U)
-    tokenMask(t) := tokenSelAtStart.zip(tokenMaskFromStart).map { case (sel, mask) =>
-      Mux(sel, mask, 0.U(RenameWidth.W))
-    }.reduce(_ | _)
-    tokenNoCompress(t) := tokenSelAtStart.zip(noCompressTypeVec).map { case (sel, noComp) =>
-      sel && noComp
-    }.reduce(_ || _)
-    tokenSimple(t) := tokenSelAtStart.zip(simpleStart).map { case (sel, s) =>
-      sel && s
-    }.reduce(_ || _)
-    tokenComplex(t) := tokenSelAtStart.zip(complexVec).map { case (sel, c) =>
-      sel && c
-    }.reduce(_ || _)
-    tokenComplexHasDest(t) := tokenSelAtStart.zip(hasDestFromStart).map { case (sel, d) =>
-      sel && d
-    }.reduce(_ || _)
-    tokenIsSecond(t) := tokenSelAtStart.zip(tokenIsSecondAtStart).map { case (sel, second) =>
-      sel && second
-    }.reduce(_ || _)
-  }
-
   val unsafeMaskBits = Cat(io.in.zip(allowInterruptsVec).map { case (in, allow) => in.valid && !allow }.reverse)
   val actualMaskBits = Cat(actualValidVec.reverse)
   val storeMaskBits = Cat(io.in.map(in => in.valid && FuType.isStore(in.bits.fuType)).reverse)
   val flushMaskBits = Cat(io.in.zip(slotNeedsFlushVec).map { case (in, flush) => in.valid && flush }.reverse)
   val rvcMaskBits = Cat(io.in.map(in => in.valid && in.bits.isRVC).reverse)
 
-  val entryMaskByToken = Wire(Vec(RenameWidth, UInt(RenameWidth.W)))
-  val entryFormerMaskByToken = Wire(Vec(RenameWidth, UInt(RenameWidth.W)))
-  val entryLatterMaskByToken = Wire(Vec(RenameWidth, UInt(RenameWidth.W)))
-  val entryActualMaskByToken = Wire(Vec(RenameWidth, UInt(RenameWidth.W)))
-  val entryPairTypeByToken = Wire(Vec(RenameWidth, CompressType()))
-  val entrySlotNeedFlushMaskByToken = Wire(Vec(RenameWidth, UInt(2.W)))
-  val entryInterruptSafeByToken = Wire(Vec(RenameWidth, Bool()))
-  val entrySlotHeadRvcMaskByToken = Wire(Vec(RenameWidth, UInt(2.W)))
-  val entryHasStoreByToken = Wire(Vec(RenameWidth, Bool()))
-  val entryComplexSlotHasDestByToken = Wire(Vec(RenameWidth, UInt(1.W)))
-  val entryNoCompressReasonByToken = Wire(Vec(RenameWidth, NoCompressReason()))
-
-  for (t <- 0 until RenameWidth) {
-    val isSecond = tokenIsSecond(t)
-    val previousMask = if (t == 0) 0.U(RenameWidth.W) else tokenMask(t - 1)
-    val nextMask = if (t == RenameWidth - 1) 0.U(RenameWidth.W) else tokenMask(t + 1)
-    val nextIsSecond = if (t == RenameWidth - 1) false.B else tokenIsSecond(t + 1)
-
-    entryFormerMaskByToken(t) := Mux(isSecond, previousMask, tokenMask(t))
-    entryLatterMaskByToken(t) := Mux(isSecond, tokenMask(t), Mux(nextIsSecond, nextMask, 0.U))
-    entryMaskByToken(t) := entryFormerMaskByToken(t) | entryLatterMaskByToken(t)
-    entryActualMaskByToken(t) := entryMaskByToken(t) & actualMaskBits
-
-    val previousIsComplex = if (t == 0) false.B else tokenComplex(t - 1)
-    val previousIsSimple = if (t == 0) false.B else tokenSimple(t - 1)
-    val previousNoCompress = if (t == 0) false.B else tokenNoCompress(t - 1)
-    val previousComplexHasDest = if (t == 0) false.B else tokenComplexHasDest(t - 1)
-    val nextIsComplex = if (t == RenameWidth - 1) false.B else tokenComplex(t + 1)
-    val nextIsSimple = if (t == RenameWidth - 1) false.B else tokenSimple(t + 1)
-    val nextComplexHasDest = if (t == RenameWidth - 1) false.B else tokenComplexHasDest(t + 1)
-
-    val formerIsComplex = Mux(isSecond, previousIsComplex, tokenComplex(t))
-    val formerIsSimple = Mux(isSecond, previousIsSimple, tokenSimple(t))
-    val latterIsComplex = Mux(isSecond, tokenComplex(t), nextIsSecond && nextIsComplex)
-    val latterIsSimple = Mux(isSecond, tokenSimple(t), nextIsSecond && nextIsSimple)
-    val formerNoCompress = Mux(isSecond, previousNoCompress, tokenNoCompress(t))
-    val formerComplexHasDest = Mux(isSecond, previousComplexHasDest, tokenComplexHasDest(t))
-    val latterComplexHasDest = Mux(isSecond, tokenComplexHasDest(t), nextIsSecond && nextComplexHasDest)
-    val hasLatter = entryLatterMaskByToken(t).orR
+  // Work in physical lane order. A token spans adjacent simple lanes, or one
+  // complex/non-compressible lane. Invalid lanes can separate paired tokens.
+  def sameToken(i: Int, j: Int): Bool = {
+    if (i == j) validVec(i)
+    else simpleVec.slice(i min j, (i max j) + 1).reduce(_ && _)
+  }
 
-    entryPairTypeByToken(t) := Mux(
-      !hasLatter,
-      CompressType.NORMAL,
-      Mux(
-        formerIsComplex && latterIsComplex,
-        CompressType.CC,
-        Mux(
-          formerIsComplex && latterIsSimple,
-          CompressType.CS,
-          Mux(
-            formerIsSimple && latterIsComplex,
-            CompressType.SC,
-            CompressType.CC
-          )
-        )
-      )
-    )
-    entrySlotNeedFlushMaskByToken(t) := Cat(
-      (entryLatterMaskByToken(t) & flushMaskBits).orR,
-      (entryFormerMaskByToken(t) & flushMaskBits).orR
-    )
-    entryInterruptSafeByToken(t) := !(entryMaskByToken(t) & unsafeMaskBits).orR
-    val formerFirstMask = PriorityEncoderOH(entryFormerMaskByToken(t))
-    val latterFirstMask = PriorityEncoderOH(entryLatterMaskByToken(t))
-    entrySlotHeadRvcMaskByToken(t) := Cat(
-      (latterFirstMask & rvcMaskBits).orR,
-      (formerFirstMask & rvcMaskBits).orR
-    )
-    entryHasStoreByToken(t) := (entryMaskByToken(t) & storeMaskBits).orR
-    entryComplexSlotHasDestByToken(t) := Mux(
-      formerIsComplex,
-      formerComplexHasDest,
-      Mux(latterIsComplex, latterComplexHasDest, false.B)
-    ).asUInt
-    entryNoCompressReasonByToken(t) := Mux(
-      hasLatter || PopCount(entryFormerMaskByToken(t)) > 1.U,
-      NoCompressReason.compressed,
-      Mux(formerNoCompress, NoCompressReason.cannotCompress, NoCompressReason.noEnoughInstr)
-    )
+  // A continuation inherits its token start's pair phase.
+  val secondAtLane = (0 until RenameWidth).map { i =>
+    PriorityMux((0 to i).reverse.map(j => tokenStart(j) -> tokenIsSecondAtStart(j)) :+ (true.B -> false.B))
   }
+  // A later actual lane belongs to the same entry if no token starts
+  // between the lanes, or if the only such start opens the latter slot.
+  val sameEntry = (0 until RenameWidth).map { i =>
+    (0 until RenameWidth).map { j =>
+      val lo = i min j
+      val hi = i max j
+      val starts = tokenStart.slice(lo + 1, hi + 1)
+      if (starts.isEmpty) true.B
+      else {
+        val anyStart = VecInit(starts).asUInt.orR
+        val anySolo = VecInit(noCompressTypeVec.slice(lo + 1, hi + 1)).asUInt.orR
+        val multiple = PopCount(starts) > 1.U
+        !anyStart || (pairStatePrefix(lo)._2 && !anySolo && !multiple)
+      }
+    }
+  }
+  val same = (0 until RenameWidth).map(i => VecInit((0 until RenameWidth).map(j => sameToken(i, j))).asUInt)
 
   for (i <- 0 until RenameWidth) {
+    val former = VecInit((0 until RenameWidth).map { j =>
+      val inFormer = if (j < i) !same(i)(j) || !secondAtLane(i) else if (j > i) same(i)(j) && !secondAtLane(i)
+                     else !secondAtLane(i)
+      validVec(j) && sameEntry(i)(j) && inFormer
+    }).asUInt
+    val latter = VecInit((0 until RenameWidth).map { j =>
+      val inLatter = if (j > i) !same(i)(j) || secondAtLane(i) else if (j < i) same(i)(j) && secondAtLane(i)
+                     else secondAtLane(i)
+      validVec(j) && sameEntry(i)(j) && inLatter
+    }).asUInt
+    val members = former | latter
+    val actual = VecInit(sameEntry(i)).asUInt & actualMaskBits
+    val hasLatter = latter.orR
+    val formerComplex = (former & complexVec.asUInt).orR
+    val latterComplex = (latter & complexVec.asUInt).orR
     when(actualValidVec(i)) {
-      val tokenId = tokenIdOfInstr(i)
-      val eActualMask = entryActualMaskByToken(tokenId)
-      val hasLaterActualInEntry = if (i == RenameWidth - 1) {
-        false.B
-      } else {
-        eActualMask(RenameWidth - 1, i + 1).orR
-      }
-      val hasEarlierActualInEntry = if (i == 0) {
-        false.B
-      } else {
-        eActualMask(i - 1, 0).orR
-      }
-      io.out.isEntryTailLane(i)      := !hasLaterActualInEntry
-      io.out.isEntryHeadLane(i)     := !hasEarlierActualInEntry
-      io.out.formerSlotMask(i)       := entryFormerMaskByToken(tokenId)
-      io.out.latterSlotMask(i)       := entryLatterMaskByToken(tokenId)
-      io.out.entryPairType(i)        := entryPairTypeByToken(tokenId)
-      io.out.slotNeedFlushMask(i)    := entrySlotNeedFlushMaskByToken(tokenId)
-      io.out.interruptSafe(i)        := entryInterruptSafeByToken(tokenId)
-      io.out.slotHeadRvcMask(i)      := entrySlotHeadRvcMaskByToken(tokenId)
-      io.out.complexSlotHasDest(i)   := entryComplexSlotHasDestByToken(tokenId)
-      io.out.entryHasStore(i)        := entryHasStoreByToken(tokenId)
-      io.out.noCompressReason(i)     := entryNoCompressReasonByToken(tokenId)
+      io.out.isEntryHeadLane(i) := (if (i == 0) true.B else !actual(i - 1, 0).orR)
+      io.out.isEntryTailLane(i) := (if (i == RenameWidth - 1) true.B else !actual(RenameWidth - 1, i + 1).orR)
+      io.out.formerSlotMask(i) := former
+      io.out.latterSlotMask(i) := latter
+      io.out.entryPairType(i) := Mux(!hasLatter, CompressType.NORMAL,
+        Mux(formerComplex === latterComplex, CompressType.CC, Mux(formerComplex, CompressType.CS, CompressType.SC)))
+      io.out.slotNeedFlushMask(i) := Cat((latter & flushMaskBits).orR, (former & flushMaskBits).orR)
+      io.out.interruptSafe(i) := !(members & unsafeMaskBits).orR
+      io.out.slotHeadRvcMask(i) := Cat((PriorityEncoderOH(latter) & rvcMaskBits).orR,
+        (PriorityEncoderOH(former) & rvcMaskBits).orR)
+      io.out.complexSlotHasDest(i) := (Mux(formerComplex, former, latter) & complexVec.asUInt & hasDestFromStart.asUInt).orR
+      io.out.entryHasStore(i) := (members & storeMaskBits).orR
+      io.out.noCompressReason(i) := Mux(hasLatter || PopCount(former) > 1.U, NoCompressReason.compressed,
+        Mux(noCompressTypeVec(i), NoCompressReason.cannotCompress, NoCompressReason.noEnoughInstr))
     }
   }
 }
diff --git a/src/main/scala/xiangshan/backend/rename/Rename.scala b/src/main/scala/xiangshan/backend/rename/Rename.scala
index 2c9f5406fbc..329fce08154 100644
--- a/src/main/scala/xiangshan/backend/rename/Rename.scala
+++ b/src/main/scala/xiangshan/backend/rename/Rename.scala
@@ -278,17 +278,14 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     fl.io.walk := io.rabCommits.isWalk
   }
   vlFreeList.io.walk := io.vlCommits.isWalk
-  // only when all free list and dispatch1 has enough space can we do allocation
-  // when lsqEnqCtrl recover finish, it can allocate freelist.
-  // when isWalk, freelist can definitely allocate
-  intFreeList.io.doAllocate := fpFreeList.io.canAllocate && vecFreeList.io.canAllocate && vlFreeList.io.canAllocate && io.toLsqEnqCtrl.canAccept && dispatchCanAcc || io.rabCommits.isWalk
-  fpFreeList.io.doAllocate := intFreeList.io.canAllocate && vecFreeList.io.canAllocate && vlFreeList.io.canAllocate && io.toLsqEnqCtrl.canAccept && dispatchCanAcc || io.rabCommits.isWalk
-  vecFreeList.io.doAllocate := intFreeList.io.canAllocate && fpFreeList.io.canAllocate && vlFreeList.io.canAllocate && io.toLsqEnqCtrl.canAccept && dispatchCanAcc || io.rabCommits.isWalk
-  vlFreeList.io.doAllocate := intFreeList.io.canAllocate && fpFreeList.io.canAllocate && vecFreeList.io.canAllocate && io.toLsqEnqCtrl.canAccept && dispatchCanAcc || io.vlCommits.isWalk
-
-  //           dispatch1 ready ++ float point free list ready ++ int free list ready ++ vec free list ready     ++ not walk
   val canOut = dispatchCanAcc && fpFreeList.io.canAllocate && intFreeList.io.canAllocate && vecFreeList.io.canAllocate && vlFreeList.io.canAllocate && !io.rabCommits.isWalk && !io.vlCommits.isWalk && io.toLsqEnqCtrl.canAccept
 
+  // Each list can walk independently of normal rename.
+  intFreeList.io.doAllocate := canOut || io.rabCommits.isWalk
+  fpFreeList.io.doAllocate  := canOut || io.rabCommits.isWalk
+  vecFreeList.io.doAllocate := canOut || io.rabCommits.isWalk
+  vlFreeList.io.doAllocate  := canOut || io.vlCommits.isWalk
+
   val isFusionVec = io.isFusionVec
   // Decode clears the second uop of every fusion pair. CompressUnit sees the
   // pre-clear validVec, so the fused architectural member is still represented.
@@ -337,9 +334,10 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     in.valid && in.bits.lastUop && isEntryTail
   }) // number of physical ROB entries allocated by the emitted uops
   val robIdxHead = RegInit(RobPtr(false.B, 0.U))
+  val robIdxByCount = VecInit((0 to RenameWidth).map(n => robIdxHead.addEntries(n.U).asFormer))
   val robIdxHeadNext = Mux(io.redirect.valid,
       Mux(io.redirect.bits.robIdx.isFormer && io.redirect.bits.flushItself(), io.redirect.bits.robIdx.asFormer, io.redirect.bits.robIdx.addEntries(1.U).asFormer), // redirect: move ptr to given rob index
-           Mux(canOut, robIdxHead.addEntries(validCount).asFormer, // instructions successfully entered next stage: increase robIdx
+           Mux(canOut, robIdxByCount(validCount), // instructions successfully entered next stage: increase robIdx
                       /* default */  robIdxHead)) // no instructions passed by this cycle: stick to old value
   robIdxHead := robIdxHeadNext
 
@@ -501,9 +499,9 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     // no valid instruction from decode stage || all resources (dispatch1 + both free lists) ready
     io.in(i).ready := !io.in(0).valid || canOut
 
-    uops(i).robIdx := robIdxHead.addEntries(PopCount(io.in.zip(isEntryTailLane).take(i).map { case (in, isEntryTail) =>
+    uops(i).robIdx := robIdxByCount(PopCount(io.in.zip(isEntryTailLane).take(i).map { case (in, isEntryTail) =>
       in.valid && in.bits.lastUop && isEntryTail
-    })).asFormer
+    }))
     uops(i).robIdx.isFormer := slotIsFormer(i)
     uops(i).chanelIdx := i.U
     uops(i).firstUop := io.in(i).bits.firstUop && isEntryHeadLane(i)
@@ -645,29 +643,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
    */
   val inVec = io.in.map(_.bits)
   val isRVCVec = inVec.map(_.isRVC)
-  val nonRVCNumVec = (0 until RenameWidth).map{
-    i => compressMaskVec(i).asBools.zip(isRVCVec).map{
-      case (mask, isRVC) => (mask && !isRVC).asUInt
-    }
-  }
-  val formerNonRVCNumVec = (0 until RenameWidth).map{
-    i => formerSlotMaskVec(i).asBools.zip(isRVCVec).map{
-      case (mask, isRVC) => (mask && !isRVC).asUInt
-    }
-  }
-
-  /*
-  encode: instrNum, nonRVCNum => commitinfo.iretire
-  (instrNum((log2Ceil(RenameWidth + 1)).W), nonRVCNum(IretireWidthInPipe.W), encode(IretireWidthEncode.W))
-  val instrSizeTable = Seq(
-    (1, 0, 1), (1, 1, 2),
-    (2, 0, 3), (2, 1, 4), (2, 2, 5),
-    (3, 0, 6), (3, 1, 7), (3, 2, 8), (3, 3, 9),
-    (4, 0, 10), (4, 1, 11), (4, 2, 12), (4, 3, 13), (4, 4, 14),
-    (5, 0, 15), (5, 1, 16), (5, 2, 17), (5, 3, 18), (5, 4, 19), (5, 5, 20),
-    (6, 0, 21), (6, 1, 22), (6, 2, 23), (6, 3, 24), (6, 4, 25), (6, 5, 26), (6, 6, 27),
-  )
-   */
+  val nonRVCMask = ~VecInit(isRVCVec).asUInt
 
   val instrSizeTable = (1 to RenameWidth).map{ instrNum =>
     (0 to instrNum).map( nonRVCNum => (instrNum, nonRVCNum) )
@@ -693,30 +669,21 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
 
   for (i <- 0 until RenameWidth) {
     // iretire
-    val nonRVCNum = Wire(UInt((log2Ceil(RenameWidth + 1).W)))
-    nonRVCNum := nonRVCNumVec(i).reduce(_ +& _)
-    uops(i).traceBlockInPipe.iretire := chisel3.util.experimental.decode.decoder(
-      (entryInstrCount(i) ## nonRVCNum),
-      TruthTable(
-        instrSizeTable.zipWithIndex.map { case (table, encode) =>
-          (BitPat(((table._1 << log2Ceil(RenameWidth + 1)) + table._2).U((2 * log2Ceil(RenameWidth + 1)).W)),
-            BitPat((encode + 1).U(IretireWidthEncoded.W)))
-        },
-        BitPat.N(IretireWidthEncoded)
-      )
-    )
-    val formerNonRVCNum = Wire(UInt((log2Ceil(RenameWidth + 1).W)))
-    formerNonRVCNum := formerNonRVCNumVec(i).reduce(_ +& _)
-    uops(i).formerTraceIretire := chisel3.util.experimental.decode.decoder(
-      (formerInstrCount(i) ## formerNonRVCNum),
-      TruthTable(
-        instrSizeTable.zipWithIndex.map { case (table, encode) =>
-          (BitPat(((table._1 << log2Ceil(RenameWidth + 1)) + table._2).U((2 * log2Ceil(RenameWidth + 1)).W)),
-            BitPat((encode + 1).U(IretireWidthEncoded.W)))
-        },
-        BitPat.N(IretireWidthEncoded)
+    def traceIretire(mask: UInt, instrCount: UInt): UInt = {
+      val nonRVCNum = PopCount(mask & nonRVCMask)
+      chisel3.util.experimental.decode.decoder(
+        instrCount ## nonRVCNum,
+        TruthTable(
+          instrSizeTable.zipWithIndex.map { case (table, encode) =>
+            (BitPat(((table._1 << log2Ceil(RenameWidth + 1)) + table._2).U((2 * log2Ceil(RenameWidth + 1)).W)),
+              BitPat((encode + 1).U(IretireWidthEncoded.W)))
+          },
+          BitPat.N(IretireWidthEncoded)
+        )
       )
-    )
+    }
+    uops(i).traceBlockInPipe.iretire := traceIretire(compressMaskVec(i), entryInstrCount(i))
+    uops(i).formerTraceIretire := traceIretire(formerSlotMaskVec(i), formerInstrCount(i))
     // A fused follower has no emitted uop.  Carry each half's youngest
     // architectural classification on its emitted representative so ROB trace
     // state remains exact for both a full commit and a latter-half squash.
@@ -750,7 +717,6 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     *                                                 rat_out(N))...)),
     *                           freelist_out(N))
     */
-  // a simple functional model for now
   io.out(0).bits.pdest := Mux(isMove(0), uops(0).psrc.head, uops(0).pdest)
 
   // psrc(n) + pdest(1)
@@ -763,6 +729,14 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
   require(io.in(0).bits.srcType.size == io.in(0).bits.numSrc)
   private val pdestLoc = io.in.head.bits.srcType.size // 2 vector src: v0, vl&vtype
   println(s"[Rename] idx of pdest in bypassCond $pdestLoc")
+  // Within each group, resolve chains of eliminated moves on the producer
+  // selects. A tag from an earlier group crosses only one data mux per group.
+  val moveGroupWidth = 4
+  val moveOrigin = Wire(Vec(RenameWidth, UInt(RenameWidth.W)))
+  val localPdest = Wire(Vec(RenameWidth, chiselTypeOf(io.out(0).bits.pdest)))
+  moveOrigin(0) := 1.U
+  localPdest(0) := io.out(0).bits.pdest
+
   for (i <- 1 until RenameWidth) {
     val vecCond = io.in(i).bits.srcType.map(_ === SrcType.vp)
     val fpCond  = io.in(i).bits.srcType.map(_ === SrcType.fp)
@@ -807,7 +781,17 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
       uops(i).psrcVl,
       (bypassCondVl(i-1).asBools zip io.out.take(i).map(_.bits.pdestVl)).reverse
     )
-    io.out(i).bits.pdest := Mux(isMove(i), io.out(i).bits.psrcIntForMove, uops(i).pdest)
+    val groupStart = i / moveGroupWidth * moveGroupWidth
+    val producer = Reverse(PriorityEncoderOH(Reverse(bypassCond(0)(i - 1))))
+    val forwardMove = isMove(i) && !io.out(i).bits.isLUI && producer.orR
+    val origins = (0 until i).map { k =>
+      if (k < groupStart) (BigInt(1) << k).U(RenameWidth.W) else moveOrigin(k)
+    }
+    moveOrigin(i) := Mux(forwardMove, Mux1H(producer.asBools, origins), (BigInt(1) << i).U)
+    localPdest(i) := Mux(isMove(i), Mux(io.out(i).bits.isLUI, 0.U, uops(i).psrcIntForMove), uops(i).pdest)
+    val tags = (0 to i).map(k => if (k < groupStart) io.out(k).bits.pdest else localPdest(k))
+    io.out(i).bits.pdest := Mux1H(moveOrigin(i)(i, 0).asBools, tags)
+
 
     // Todo: better implementation for fields reuse
     // For fused-lui-load, load.src(0) is replaced by the imm.
@@ -840,7 +824,11 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
   lastCycleCreateSnpt := genSnapshot && !io.snptIsFull
   val sameSnptDistance = (RobCommitWidth * 4).U
   // notInSameSnpt: 1.robidxHead - snapLastEnq >= sameSnptDistance 2.no snap
-  val notInSameSnpt = GatedValidRegNext(distanceBetween(robIdxHeadNext, io.snptLastEnq.bits) >= sameSnptDistance || !io.snptLastEnq.valid)
+  // robIdxHead already registers robIdxHeadNext. Register the other operand
+  // alongside it so the distance check does not extend the compression path.
+  val lastSnptEnq = RegNext(io.snptLastEnq)
+  val notInSameSnpt = RegNext(true.B, false.B) &&
+    (!lastSnptEnq.valid || distanceBetween(robIdxHead, lastSnptEnq.bits) >= sameSnptDistance)
   val allowSnpt = if (EnableRenameSnapshot) notInSameSnpt && !lastCycleCreateSnpt && io.in.head.bits.firstUop else false.B
   uops.zip(io.in).foreach{ case (uop, in) => uop.snapshot := allowSnpt && FuType.isJump(in.bits.fuType) && in.fire }
   uops.map{ x =>
@@ -974,7 +962,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
 
   // bad pseculation  (rabwalk)
   val debugRedirect = RegEnable(io.redirect.bits, io.redirect.valid)
-  val recStall      = io.rabCommits.isWalk
+  val recStall      = io.rabCommits.isWalk || io.vlCommits.isWalk
   val ctrlRecStall  = debugRedirect.debugIsCtrl
   val mvioRecStall  = debugRedirect.debugIsMemVio
   val otherRecStall = recStall && !(ctrlRecStall || mvioRecStall)
@@ -1096,7 +1084,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
   XSPerfAccumulate("stall_cycle_int",      stallForIntFL)
   XSPerfAccumulate("stall_cycle_fp",       stallForFpFL)
   XSPerfAccumulate("stall_cycle_vec",      stallForVecFL)
-  XSPerfAccumulate("stall_cycle_vec",      stallForVlFL)
+  XSPerfAccumulate("stall_cycle_vl",       stallForVlFL)
   XSPerfAccumulate("stall_cycle_lsq_recover", stallForlsq)
 
   XSPerfHistogram("in_valid_range",  PopCount(io.in.map(_.valid)),  true.B, 0, DecodeWidth + 1, 1)
diff --git a/src/main/scala/xiangshan/backend/rename/freelist/StdFreeList.scala b/src/main/scala/xiangshan/backend/rename/freelist/StdFreeList.scala
index b55a48cfb14..4664674d875 100644
--- a/src/main/scala/xiangshan/backend/rename/freelist/StdFreeList.scala
+++ b/src/main/scala/xiangshan/backend/rename/freelist/StdFreeList.scala
@@ -41,31 +41,35 @@ class StdFreeList(
   //
   // free committed instructions' `old_pdest` reg
   //
-  val freePtr = VecInit(Seq.tabulate(commitWidth)(i => tailPtr + PopCount(io.freeReq.take(i))))
+  // First pack this cycle's freed tags by rank. Decode each possible
+  // tail offset in parallel, including wraparound for non-power-of-two lists.
+  val freeCount = PopCount(io.freeReq)
+  val freeRank = (0 until commitWidth).map(i => PopCount(io.freeReq.take(i)))
+  val packedFree = (0 until commitWidth).map { rank =>
+    Mux1H((rank until commitWidth).map(i => (io.freeReq(i) && freeRank(i) === rank.U) -> io.freePhyReg(i)))
+  }
   for (i <- 0 until freeListSize) {
-    val freeReqOH = VecInit(io.freeReq.zipWithIndex.map { case (w, idx) =>
-      w && freePtr(idx).value === i.U
-    })
-    val freePhyReg = Mux1H(freeReqOH, io.freePhyReg)
-    when(freeReqOH.asUInt.orR) {
-      freeList(i) := freePhyReg
+    val writeSel = (0 until commitWidth).map { rank =>
+      tailPtr.value === Math.floorMod(i - rank, freeListSize).U && freeCount > rank.U
+    }
+    when(writeSel.reduce(_ || _)) {
+      freeList(i) := Mux1H(writeSel, packedFree)
     }
   }
   for (i <- 0 until commitWidth) {
-    // Why RegNext (from RAT and Rename): for better timing
-    // Why we can RegNext: these free registers won't be used in the next cycle,
-    // since we set canAllocate only when the current free regs > RenameWidth.
     XSDebug(io.freeReq(i), p"req#$i free physical reg: ${io.freePhyReg(i)}\n")
   }
 
-  tailPtrNext := tailPtr + PopCount(io.freeReq)
+  tailPtrNext := tailPtr + freeCount
   tailPtr := tailPtrNext
 
   //
   // allocate new physical registers for instructions at rename stage
   //
-  val freeRegCnt = Wire(UInt()) // number of free registers in free list
-  io.canAllocate := GatedValidRegNext(freeRegCnt >= RenameWidth.U) // use RegNext for better timing
+  val freeRegCnt = Wire(UInt()) // number of free registers after this edge
+  val freeRegCntReg = RegNext(freeRegCnt, freeListSize.U)
+  val numRequested = PopCount(io.allocateReq)
+  io.canAllocate := freeRegCntReg >= numRequested
   XSDebug(p"freeRegCnt: $freeRegCnt\n")
 
   val freeListVec = Wire(Vec(freeListSize, Vec(RenameWidth, UInt(PhyRegIdxWidth.W))))
@@ -95,15 +99,16 @@ class StdFreeList(
   val isWalkAlloc = io.walk && io.doAllocate
   val isNormalAlloc = io.canAllocate && io.doAllocate
   val isAllocate = isWalkAlloc || isNormalAlloc
-  val numAllocate = Mux(io.walk, PopCount(io.walkReq), PopCount(io.allocateReq))
+  val numAllocate = Mux(io.walk, PopCount(io.walkReq), numRequested)
   val headPtrAllocate = Mux(lastCycleRedirect, redirectedHeadPtr, headPtr + numAllocate)
   val headPtrOHAllocate = Mux(lastCycleRedirect, redirectedHeadPtrOH, headPtrOHVec(numAllocate))
-  freeRegCnt := Mux(isWalkAlloc && !lastCycleRedirect, distanceBetween(tailPtrNext, headPtr) - PopCount(io.walkReq),
-                Mux(isNormalAlloc,                     distanceBetween(tailPtrNext, headPtr) - PopCount(io.allocateReq),
-                                                       distanceBetween(tailPtrNext, headPtr)))
 
   // priority: (1) exception and flushPipe; (2) walking; (3) mis-prediction; (4) normal dequeue
   val realDoAllocate = !io.redirect && isAllocate
+  val available = distanceBetween(tailPtrNext, headPtr)
+  freeRegCnt := Mux(realDoAllocate,
+    Mux(lastCycleRedirect, distanceBetween(tailPtrNext, redirectedHeadPtr), available - numAllocate),
+    available)
   headPtr := Mux(realDoAllocate, headPtrAllocate, headPtr)
   headPtrOH := Mux(realDoAllocate, headPtrOHAllocate, headPtrOH)
 
@@ -124,9 +129,8 @@ class StdFreeList(
 
   XSPerfAccumulate("utilization", PopCount(io.allocateReq))
   XSPerfAccumulate("allocation_blocked_cycle", !io.canAllocate)
-  XSPerfAccumulate("can_alloc_wrong", !io.canAllocate && freeRegCnt >= RenameWidth.U)
+  XSPerfAccumulate("can_alloc_wrong", !io.canAllocate && freeRegCnt >= numRequested)
 
-  val freeRegCntReg = RegNext(freeRegCnt)
   val perfEvents = Seq(
     ("std_freelist_1_4_valid", freeRegCntReg <  (freeListSize / 4).U                                            ),
     ("std_freelist_2_4_valid", freeRegCntReg >= (freeListSize / 4).U && freeRegCntReg < (freeListSize / 2).U    ),
```
