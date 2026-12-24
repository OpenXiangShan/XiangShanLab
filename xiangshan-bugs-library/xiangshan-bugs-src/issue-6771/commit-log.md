# Commit Log
- Issue: #6771
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6771
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6771
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6771
- Changed files: 6
- Additions: 45
- Deletions: 37

## Files
- `src/main/scala/xiangshan/frontend/bpu/Parameters.scala`
- `src/main/scala/xiangshan/frontend/bpu/Types.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/Parameters.scala b/src/main/scala/xiangshan/frontend/bpu/Parameters.scala
index a77adeabd90..9c8ad052517 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Parameters.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Parameters.scala
@@ -90,7 +90,7 @@ trait HasBpuParameters extends HasFrontendParameters {
   // phr history
   def AllFoldedHistoryInfo: Set[FoldedHistoryInfo] =
     bpuParameters.tageParameters.TableInfos.map {
-      _.getFoldedHistoryInfoSet(bpuParameters.tageParameters.NumBanks, bpuParameters.tageParameters.TagWidth)
+      _.getFoldedHistoryInfoSet(bpuParameters.tageParameters.TagWidth)
     }.reduce(_ ++ _) ++
       bpuParameters.ittageParameters.TableInfos.map {
         _.getFoldedHistoryInfoSet(bpuParameters.ittageParameters.TagWidth, bpuParameters.ittageParameters.NumBanks)
diff --git a/src/main/scala/xiangshan/frontend/bpu/Types.scala b/src/main/scala/xiangshan/frontend/bpu/Types.scala
index 55823388a89..4e164dfd9da 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Types.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Types.scala
@@ -46,17 +46,11 @@ class TageTableInfo(
   def asTuple: (Int, Int, Int) =
     (Size, NumWays, HistoryLength)
 
-  def getNumSets(numBanks: Int): Int = {
-    require(numBanks > 0, "numBanks must be > 0")
-    Size / NumWays / numBanks
-  }
-
-  def getFoldedHistoryInfoSet(numBanks: Int, tagWidth: Int): Set[FoldedHistoryInfo] = {
-    require(numBanks > 0, "numBanks must be > 0")
+  def getFoldedHistoryInfoSet(tagWidth: Int): Set[FoldedHistoryInfo] = {
     require(tagWidth > 0, "tagWidth must be > 0")
     if (HistoryLength > 0)
       Set( // FoldedHistoryInfo(unfolded history length, folded history length)
-        new FoldedHistoryInfo(HistoryLength, min(HistoryLength, log2Ceil(getNumSets(numBanks)))),
+        new FoldedHistoryInfo(HistoryLength, min(HistoryLength, log2Ceil(Size / NumWays))),
         new FoldedHistoryInfo(HistoryLength, min(HistoryLength, tagWidth)),
         new FoldedHistoryInfo(HistoryLength, min(HistoryLength, tagWidth - 1))
       )
@@ -64,12 +58,11 @@ class TageTableInfo(
       Set[FoldedHistoryInfo]()
   }
 
-  def getTageFoldedHistoryInfo(numBanks: Int, tagWidth: Int): List[FoldedHistoryInfo] = {
-    require(numBanks > 0, "numBanks must be > 0")
+  def getTageFoldedHistoryInfo(tagWidth: Int): List[FoldedHistoryInfo] = {
     require(tagWidth > 0, "tagWidth must be > 0")
     if (HistoryLength > 0)
       List( // FoldedHistoryInfo(unfolded history length, folded history length)
-        new FoldedHistoryInfo(HistoryLength, min(HistoryLength, log2Ceil(getNumSets(numBanks)))),
+        new FoldedHistoryInfo(HistoryLength, min(HistoryLength, log2Ceil(Size / NumWays))),
         new FoldedHistoryInfo(HistoryLength, min(HistoryLength, tagWidth)),
         new FoldedHistoryInfo(HistoryLength, min(HistoryLength, tagWidth - 1))
       )
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
index f504730d6ee..ae83cd801cc 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
@@ -128,8 +128,9 @@ class TageMeta(implicit p: Parameters) extends TageBundle {
 }
 
 class TageFoldedHist(implicit p: Parameters, info: TageTableInfo) extends TageBundle {
-  val forIdx: UInt      = UInt(SetIdxWidth.W)
-  val forTag: Vec[UInt] = Vec(2, UInt(TagWidth.W))
+  val forBankIdx: UInt      = UInt(BankIdxWidth.W)
+  val forSetIdx:  UInt      = UInt(SetIdxWidth.W)
+  val forTag:     Vec[UInt] = Vec(2, UInt(TagWidth.W))
 }
 
 class PredictTagMatchResult(implicit p: Parameters) extends TageBundle {
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala
index 8d3ad838264..2f3b43ea02b 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala
@@ -25,13 +25,15 @@ import xiangshan.frontend.bpu.history.phr.PhrAllFoldedHistories
 trait TopHelper extends HasTageParameters {
   def getFoldedHist(allFoldedPathHist: PhrAllFoldedHistories): Vec[TageFoldedHist] =
     VecInit(TableInfos.map { implicit tableInfo =>
-      val tageFoldedHist = tableInfo.getTageFoldedHistoryInfo(NumBanks, TagWidth).map { histInfo =>
+      val tageFoldedHist = tableInfo.getTageFoldedHistoryInfo(TagWidth).map { histInfo =>
         allFoldedPathHist.getHistWithInfo(histInfo).foldedHist
       }
+      val indexHist  = tageFoldedHist.head.pad(SetIdxWidth + BankIdxWidth)
       val foldedHist = Wire(new TageFoldedHist)
-      foldedHist.forIdx    := tageFoldedHist.head
-      foldedHist.forTag(0) := tageFoldedHist(1)
-      foldedHist.forTag(1) := Cat(tageFoldedHist(2), 0.U(1.W))
+      foldedHist.forBankIdx := indexHist(BankIdxWidth - 1, 0)
+      foldedHist.forSetIdx  := indexHist(SetIdxWidth + BankIdxWidth - 1, BankIdxWidth)
+      foldedHist.forTag(0)  := tageFoldedHist(1)
+      foldedHist.forTag(1)  := Cat(tageFoldedHist(2), 0.U(1.W))
       foldedHist
     })
 
@@ -39,7 +41,7 @@ trait TopHelper extends HasTageParameters {
     PriorityEncoderOH(hitTableMask.reverse).reverse
 }
 
-trait TableHelper extends TopHelper { // extends TopHelper for getBankIndex
+trait TableHelper extends TopHelper {
   // varies between different tables
   implicit val info: TageTableInfo
 
@@ -53,8 +55,8 @@ trait TableHelper extends TopHelper { // extends TopHelper for getBankIndex
     maxWidth = Option(VAddrBits)
   )
 
-  def getBankIndex(pc: PrunedAddr): UInt =
-    addrFields.extract("bankIdx", pc)
+  def getBankIndex(pc: PrunedAddr, hist: UInt): UInt =
+    addrFields.extract("bankIdx", pc) ^ hist
 
   def getSetIndex(pc: PrunedAddr, hist: UInt): UInt =
     addrFields.extract("setIdx", pc) ^ hist
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala
index 990b083f4d7..d5f1c978682 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala
@@ -66,14 +66,18 @@ trait HasTageParameters extends HasBpuParameters {
   def NumTables:     Int = TableInfos.length
   def TableIdxWidth: Int = log2Ceil(NumTables)
 
-  def MaxNumSets:     Int = TableInfos.map(_.getNumSets(NumBanks)).max
+  def MaxNumSets:     Int = TableInfos.map(NumSets(_)).max
   def MaxSetIdxWidth: Int = log2Ceil(MaxNumSets)
 
   def MaxNumWays:     Int = TableInfos.map(_.NumWays).max
   def MaxWayIdxWidth: Int = log2Ceil(MaxNumWays)
 
   // per table parameters
-  def NumSets(implicit info:     TageTableInfo): Int = info.getNumSets(NumBanks)
+  def NumSets(implicit info: TageTableInfo): Int = {
+    require(NumBanks > 0, "NumBanks must be > 0")
+    info.Size / info.NumWays / NumBanks
+  }
+
   def SetIdxWidth(implicit info: TageTableInfo): Int = log2Ceil(NumSets)
   def NumWays(implicit info:     TageTableInfo): Int = info.NumWays
   def WayIdxWidth(implicit info: TageTableInfo): Int = log2Ceil(NumWays)
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
index ce56196177b..40a37b5cbdf 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
@@ -68,17 +68,18 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
 
   private val s0_foldedHist = getFoldedHist(io.fromPhr.foldedPathHist)
   private val s0_setIdx = VecInit((tables zip s0_foldedHist).map { case (table, hist) =>
-    table.getSetIndex(s0_startPc, hist.forIdx)
+    table.getSetIndex(s0_startPc, hist.forSetIdx)
   })
 
-  // currently all tables share the same bank index
-  private val s0_bankIdx  = tables.head.getBankIndex(s0_startPc)
-  private val s0_bankMask = UIntToOH(s0_bankIdx, NumBanks)
+  private val s0_bankIdx = VecInit((tables zip s0_foldedHist).map { case (table, hist) =>
+    table.getBankIndex(s0_startPc, hist.forBankIdx)
+  })
+  private val s0_bankMask = VecInit(s0_bankIdx.map(UIntToOH(_, NumBanks)))
 
   tables.zipWithIndex.foreach { case (table, tableIdx) =>
     table.io.readReq(0).valid         := s0_fire
     table.io.readReq(0).bits.setIdx   := s0_setIdx(tableIdx)
-    table.io.readReq(0).bits.bankMask := s0_bankMask
+    table.io.readReq(0).bits.bankMask := s0_bankMask(tableIdx)
   }
 
   /* --------------------------------------------------------------------------------------------------------------
@@ -203,9 +204,11 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
   private val t0_startPc  = io.train.startPc
   private val t0_branches = io.train.branches
 
-  // currently all tables share the same bank index
-  private val t0_bankIdx  = tables.head.getBankIndex(t0_startPc)
-  private val t0_bankMask = UIntToOH(t0_bankIdx, NumBanks)
+  private val t0_foldedHist = getFoldedHist(io.fromPhr.foldedPathHistForTrain)
+  private val t0_bankIdx = VecInit((tables zip t0_foldedHist).map { case (table, hist) =>
+    table.getBankIndex(t0_startPc, hist.forBankIdx)
+  })
+  private val t0_bankMask = VecInit(t0_bankIdx.map(UIntToOH(_, NumBanks)))
 
   private val t0_condMask = VecInit(t0_branches.map(branch => branch.valid && branch.bits.attribute.isConditional))
   private val t0_hasCond  = t0_condMask.reduce(_ || _)
@@ -235,23 +238,25 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
   }.reduce(_ || _)
   private val t0_useMeta = !t0_needRead
 
-  private val t0_readBankConflict = t0_hasCond && t0_needRead && s0_fire && t0_bankIdx === s0_bankIdx
+  private val t0_readBankConflict = t0_needRead && s0_fire &&
+    t0_bankIdx.zip(s0_bankIdx).map { case (trainBank, predictBank) => trainBank === predictBank }.reduce(_ || _)
   io.trainReady := !t0_readBankConflict
 
   // t0_readBankConflict can be high even there's no train.valid, causing perf counters to be inaccurate
   // so we use a debug_ signal for perf counters
   private val debug_readBankConflict = io.debug_trainValid && t0_readBankConflict
+  private val debug_readBankNoConflict = io.debug_trainValid && t0_needRead && s0_fire &&
+    !t0_bankIdx.zip(s0_bankIdx).map { case (trainBank, predictBank) => trainBank === predictBank }.reduce(_ || _)
 
-  private val t0_foldedHist = getFoldedHist(io.fromPhr.foldedPathHistForTrain)
   private val t0_setIdx = VecInit((tables zip t0_foldedHist).map { case (table, hist) =>
-    table.getSetIndex(t0_startPc, hist.forIdx)
+    table.getSetIndex(t0_startPc, hist.forSetIdx)
   })
   dontTouch(t0_setIdx)
 
   tables.zipWithIndex.foreach { case (table, tableIdx) =>
     table.io.readReq(1).valid         := t0_fire && t0_needRead
     table.io.readReq(1).bits.setIdx   := t0_setIdx(tableIdx)
-    table.io.readReq(1).bits.bankMask := t0_bankMask
+    table.io.readReq(1).bits.bankMask := t0_bankMask(tableIdx)
   }
 
   // only for perf
@@ -264,7 +269,7 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
   private val debug_s1BankIdx               = RegEnable(s0_bankIdx, s0_fire)
   // pred target within align 64B,and not blocked by s2
   private val debug_readBankConflictShortLoop = debug_readBankConflictReg && s1_fire &&
-    (debug_s1BankIdx === s0_bankIdx) &&
+    debug_s1BankIdx.zip(s0_bankIdx).map { case (lastBank, bank) => lastBank === bank }.reduce(_ || _) &&
     (debug_s0AlignedPc.toUInt - debug_s1AlignedPc.toUInt <= FetchBlockSize.U ||
       debug_s1AlignedPc.toUInt - debug_s0AlignedPc.toUInt <= FetchBlockSize.U) && s0_fire
   private val debug_readBankConflictShortLoopReg = RegNext(debug_readBankConflictShortLoop)
@@ -612,7 +617,7 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
 
     table.io.writeReq.valid                := t3_fire && writeWayMask.reduce(_ || _)
     table.io.writeReq.bits.setIdx          := t3_setIdx(tableIdx)
-    table.io.writeReq.bits.bankMask        := t3_bankMask
+    table.io.writeReq.bits.bankMask        := t3_bankMask(tableIdx)
     table.io.writeReq.bits.wayMask         := writeWayMask.asUInt
     table.io.writeReq.bits.writeEntryEn    := writeEntryEn
     table.io.writeReq.bits.writeUsefulEn   := writeUsefulEn
@@ -733,7 +738,10 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
   )
   XSPerfAccumulate("total_train", io.stageCtrl.t0_fire)
   XSPerfAccumulate("train_has_cond", t0_fire)
+  XSPerfAccumulate("total_train_read", t0_fire && t0_needRead)
+  XSPerfAccumulate("both_read", s0_fire && io.debug_trainValid && t0_needRead)
   XSPerfAccumulate("read_conflict", debug_readBankConflict)
+  XSPerfAccumulate("read_no_conflict", debug_readBankNoConflict)
   XSPerfAccumulate("reset_useful", t3_usefulResetStart)
   XSPerfAccumulate(
     "allocate_not_needed_due_to_already_on_highest_table", {
```
