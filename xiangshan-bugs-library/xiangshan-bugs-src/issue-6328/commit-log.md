# Commit Log
- Issue: #6328
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6328
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6328
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6328
- Changed files: 5
- Additions: 67
- Deletions: 64

## Files
- `src/main/scala/xiangshan/frontend/bpu/Bpu.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
index 586ce26f66e..686ba0cb225 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
@@ -245,6 +245,7 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
 
   tage.io.fromMainBtb.result             := mbtb.io.result
   tage.io.fromMainBtb.s1_positions       := mbtb.io.s1_positions
+  tage.io.fromMainBtb.baseConf           := VecInit(mbtb.io.meta.entries.flatten.map(_.counter.isSaturate))
   tage.io.fromPhr.foldedPathHist         := phr.io.s0_foldedPhr
   tage.io.fromPhr.foldedPathHistForTrain := phr.io.trainFoldedPhr
   tage.io.debug_trainValid               := io.fromFtq.train.valid // for perf counters
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
index 58fa49a0cfb..41279bdf3fe 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
@@ -69,6 +69,7 @@ class PhrToTageIO(implicit p: Parameters) extends TageBundle {
 class MainBtbToTageIO(implicit p: Parameters) extends TageBundle {
   val result:       Vec[Valid[Prediction]] = Input(Vec(NumBtbResultEntries, Valid(new Prediction)))
   val s1_positions: Vec[UInt]              = Input(Vec(NumBtbResultEntries, UInt(CfiPositionWidth.W)))
+  val baseConf:     Vec[Bool]              = Input(Vec(NumBtbResultEntries, Bool()))
 }
 
 class TageToScIO(implicit p: Parameters) extends TageBundle {
@@ -110,11 +111,13 @@ class TableWriteReq(implicit p: Parameters, info: TageTableInfo) extends TageBun
 
 class TageMetaEntry(implicit p: Parameters) extends TageBundle {
   val useProvider:       Bool            = Bool()
+  val hasAlt:            Bool            = Bool()
   val providerTableIdx:  UInt            = UInt(TableIdxWidth.W)
   val providerWayIdx:    UInt            = UInt(MaxNumWays.W)
   val providerTakenCtr:  SaturateCounter = TakenCounter()
   val providerUsefulCtr: SaturateCounter = UsefulCounter()
   val altOrBasePred:     Bool            = Bool()
+  val altConf:           Bool            = Bool()
 }
 
 class TageMeta(implicit p: Parameters) extends TageBundle {
@@ -168,6 +171,7 @@ class TrainInfo(implicit p: Parameters) extends TageBundle {
 
   val incUseAltOnNa: Bool = Bool()
   val decUseAltOnNa: Bool = Bool()
+  val useAltOnNaIdx: UInt = UInt(UseAltOnNaIdxWidth.W)
 
   val finalPred:   Bool = Bool()
   val actualTaken: Bool = Bool() // used for writeBuffer
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala
index 7fb3bdb947a..8d3ad838264 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Helpers.scala
@@ -37,11 +37,6 @@ trait TopHelper extends HasTageParameters {
 
   def getLongestHistTableOH(hitTableMask: Seq[Bool]): Seq[Bool] =
     PriorityEncoderOH(hitTableMask.reverse).reverse
-
-  def getUseAltOnNaIdx(pc: PrunedAddr): UInt = {
-    val useAltOnNaIdxWidth = log2Ceil(NumUseAltOnNa)
-    pc(useAltOnNaIdxWidth - 1 + instOffsetBits, instOffsetBits)
-  }
 }
 
 trait TableHelper extends TopHelper { // extends TopHelper for getBankIndex
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala
index 7b5dac9f676..990b083f4d7 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Parameters.scala
@@ -41,8 +41,7 @@ case class TageParameters(
     NumUsefulCtrSramFolds: Int = 8,
     WriteBufferSize:       Int = 4,
     UsefulResetCtrWidth:   Int = 8,
-    UseAltOnNaWidth:       Int = 7,
-    NumUseAltOnNa:         Int = 128,
+    UseAltOnNaWidth:       Int = 5,
     EnableTageTrace:       Boolean = false
 ) {}
 
@@ -59,7 +58,8 @@ trait HasTageParameters extends HasBpuParameters {
 
   def UsefulResetCtrWidth: Int = tageParameters.UsefulResetCtrWidth
   def UseAltOnNaWidth:     Int = tageParameters.UseAltOnNaWidth
-  def NumUseAltOnNa:       Int = tageParameters.NumUseAltOnNa
+  def NumUseAltOnNa:       Int = 2 * NumTables // each table corresponds to two counters
+  def UseAltOnNaIdxWidth:  Int = log2Ceil(NumUseAltOnNa)
 
   def TableInfos: Seq[TageTableInfo] = tageParameters.TableInfos
 
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
index e8eb0b4d466..1da361c444d 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
@@ -51,7 +51,7 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
   private val usefulResetInFlight = RegInit(false.B)
 
   // use the alternate prediction when counter is positive
-  private val useAltOnNaVec = RegInit(VecInit.fill(NumUseAltOnNa)(UseAltOnNaCounter.Zero))
+  private val useAltOnNaVec = RegInit(VecInit.fill(NumUseAltOnNa)(UseAltOnNaCounter.WeakPositive))
 
   /* *** reset *** */
   io.sramResetDone := tables.map(_.io.sramResetDone).reduce(_ && _)
@@ -112,10 +112,7 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
   private val s2_branches = io.fromMainBtb.result
 
   s2_branches.zipWithIndex.foreach { case (branch, i) =>
-    val position      = branch.bits.cfiPosition
-    val cfiPc         = getCfiPcFromPosition(s2_startPc, position)
-    val useAltOnNaIdx = getUseAltOnNaIdx(cfiPc)
-    val useAltOnNa    = useAltOnNaVec(useAltOnNaIdx).isPositive
+    val position = branch.bits.cfiPosition
 
     // compare tags of each branch with all tables
     val allTableTagMatchResults = s2_readResp.zipWithIndex.map { case (tableReadResp, tableIdx) =>
@@ -143,6 +140,13 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
     val altTableOH             = getLongestHistTableOH(hitTableMaskNoProvider)
     val alt                    = Mux1H(altTableOH, allTableTagMatchResults)
 
+    val altConf          = Mux(hasAlt, !alt.takenCtr.isWeak, io.fromMainBtb.baseConf(i))
+    val providerTableIdx = OHToUInt(providerTableOH)
+    val useAltOnNaIdx    = Cat(providerTableIdx, altConf)
+    val useAltOnNa       = useAltOnNaVec(useAltOnNaIdx).isPositive
+
+    // If the entry is recognized as a newly allocated entry and USE_ALT_ON_NA is positive,
+    // use the alternate prediction.
     val useProvider = hasProvider && !(useAltOnNa && provider.takenCtr.isWeak)
 
     io.prediction.takenVec(i).valid := useProvider || hasAlt
@@ -152,11 +156,13 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
     io.toSc.providerTakenCtrVec(i).bits  := provider.takenCtr
 
     io.meta.entries(i).useProvider       := useProvider
-    io.meta.entries(i).providerTableIdx  := OHToUInt(providerTableOH)
+    io.meta.entries(i).hasAlt            := hasAlt
+    io.meta.entries(i).providerTableIdx  := providerTableIdx
     io.meta.entries(i).providerWayIdx    := OHToUInt(provider.hitWayMaskOH)
     io.meta.entries(i).providerTakenCtr  := provider.takenCtr
     io.meta.entries(i).providerUsefulCtr := provider.usefulCtr
     io.meta.entries(i).altOrBasePred     := Mux(hasAlt, alt.takenCtr.isPositive, branch.bits.taken)
+    io.meta.entries(i).altConf           := altConf
 
     XSPerfAccumulate(
       s"s2_branch_${i}_multihit_on_same_table",
@@ -182,15 +188,15 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
 
   private val t0_fire = io.stageCtrl.t0_fire && t0_hasCond && io.enable
 
-  private val (t0_mbtbHitMask, t0_basePred, t0_meta) = t0_branches.map { branch =>
+  private val (t0_mbtbHitMask, t0_baseCtr, t0_meta) = t0_branches.map { branch =>
     val mbtbMeta  = io.train.meta.mbtb.entries.flatten
     val tageMeta  = io.train.meta.tage.entries
     val hitMask   = mbtbMeta.map(_.hit(branch.bits))
     val hitMaskOH = PriorityEncoderOH(hitMask)
     val mbtbHit   = hitMask.reduce(_ || _)
-    val basePred  = Mux1H(hitMaskOH, mbtbMeta.map(_.counter.isPositive))
+    val baseCtr   = Mux1H(hitMaskOH, mbtbMeta.map(_.counter))
     val meta      = Mux1H(hitMaskOH, tageMeta)
-    (mbtbHit, basePred, meta)
+    (mbtbHit, baseCtr, meta)
   }.unzip3
 
   // if all hit conditional branches use provider and no mispredict, use meta to train
@@ -270,7 +276,7 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
 
   private val t1_useMeta     = RegEnable(t0_useMeta, t0_fire)
   private val t1_meta        = RegEnable(VecInit(t0_meta), t0_fire)
-  private val t1_basePred    = RegEnable(VecInit(t0_basePred), t0_fire)
+  private val t1_baseCtr     = RegEnable(VecInit(t0_baseCtr), t0_fire)
   private val t1_mbtbHitMask = RegEnable(VecInit(t0_mbtbHitMask), t0_fire)
 
   private val t1_foldedHist = RegEnable(t0_foldedHist, t0_fire)
@@ -297,22 +303,15 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
 
   private val t2_useMeta     = RegEnable(t1_useMeta, t1_fire)
   private val t2_meta        = RegEnable(t1_meta, t1_fire)
-  private val t2_basePred    = RegEnable(t1_basePred, t1_fire)
+  private val t2_baseCtr     = RegEnable(t1_baseCtr, t1_fire)
   private val t2_mbtbHitMask = RegEnable(t1_mbtbHitMask, t1_fire)
 
-  private val t2_cfiUseAltOnNaIdxVec = VecInit(t2_branches.map { branch =>
-    val cfiPc = getCfiPcFromPosition(t2_startPc, branch.bits.cfiPosition)
-    getUseAltOnNaIdx(cfiPc)
-  })
-
   private val t2_trainInfoVec = VecInit(t2_branches.zipWithIndex.map { case (branch, i) =>
-    val isCond        = branch.valid && branch.bits.attribute.isConditional
-    val mbtbHit       = t2_mbtbHitMask(i)
-    val meta          = t2_meta(i)
-    val position      = branch.bits.cfiPosition
-    val actualTaken   = branch.bits.taken
-    val useAltOnNaIdx = t2_cfiUseAltOnNaIdxVec(i)
-    val useAltOnNa    = useAltOnNaVec(useAltOnNaIdx).isPositive
+    val isCond      = branch.valid && branch.bits.attribute.isConditional
+    val mbtbHit     = t2_mbtbHitMask(i)
+    val meta        = t2_meta(i)
+    val position    = branch.bits.cfiPosition
+    val actualTaken = branch.bits.taken
 
     val allTableTagMatchResults = t2_readResp.zipWithIndex.map { case (tableReadResp, tableIdx) =>
       val tag          = t2_rawTag(tableIdx) ^ position
@@ -357,8 +356,6 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
       altTableOH := 0.U
       alt        := 0.U.asTypeOf(new TrainTagMatchResult)
 
-      useProvider   := true.B
-      useAlt        := false.B
       altOrBasePred := meta.altOrBasePred
     }.otherwise { // use result from sram read resp
       hasProvider     := hitTableMask.reduce(_ || _)
@@ -370,11 +367,15 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
       altTableOH := getLongestHistTableOH(hitTableMaskNoProvider).asUInt
       alt        := Mux1H(altTableOH, allTableTagMatchResults)
 
-      useProvider   := hasProvider && (!useAltOnNa || !provider.takenCtr.isWeak)
-      useAlt        := !useProvider && hasAlt
-      altOrBasePred := Mux(hasAlt, alt.takenCtr.isPositive, t2_basePred(i))
+      altOrBasePred := Mux(hasAlt, alt.takenCtr.isPositive, t2_baseCtr(i).isPositive)
     }
 
+    val altConf       = Mux(t2_useMeta, meta.altConf, Mux(hasAlt, !alt.takenCtr.isWeak, t2_baseCtr(i).isSaturate))
+    val useAltOnNaIdx = Cat(OHToUInt(providerTableOH), altConf)
+    val useAltOnNa    = useAltOnNaVec(useAltOnNaIdx).isPositive
+    useProvider := Mux(t2_useMeta, true.B, hasProvider && !(useAltOnNa && provider.takenCtr.isWeak))
+    useAlt      := !t2_useMeta && !useProvider && hasAlt
+
     val providerPred = provider.takenCtr.isPositive
     val finalPred    = Mux(useProvider, providerPred, altOrBasePred)
 
@@ -396,8 +397,11 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
 
     val needUpdateAltCtr = !alt.takenCtr.shouldHold(actualTaken) && useAlt
 
-    val incUseAltOnNa = hasProvider && provider.takenCtr.isWeak && altOrBasePred === actualTaken
-    val decUseAltOnNa = hasProvider && provider.takenCtr.isWeak && altOrBasePred =/= actualTaken
+    // Train the selector only when it can change the prediction.
+    // When the weak provider and alternate/base disagree, exactly one of them is correct.
+    val trainUseAltOnNa = hasProvider && provider.takenCtr.isWeak && providerPred =/= altOrBasePred
+    val incUseAltOnNa   = trainUseAltOnNa && altOrBasePred === actualTaken
+    val decUseAltOnNa   = trainUseAltOnNa && providerPred === actualTaken
 
     val trainInfo = Wire(new TrainInfo).suggestName(s"t2_branch_${i}_trainInfo")
     trainInfo.valid := isCond && mbtbHit // Only consider update if conditional branch
@@ -428,6 +432,7 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
 
     trainInfo.incUseAltOnNa := incUseAltOnNa
     trainInfo.decUseAltOnNa := decUseAltOnNa
+    trainInfo.useAltOnNaIdx := useAltOnNaIdx
 
     trainInfo.finalPred   := finalPred
     trainInfo.actualTaken := actualTaken
@@ -444,17 +449,16 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
      - allocate a new entry when mispredict
      -------------------------------------------------------------------------------------------------------------- */
 
-  private val t3_fire                = RegNext(t2_fire, init = false.B)
-  private val t3_branches            = RegEnable(t2_branches, t2_fire)
-  private val t3_startPc             = RegEnable(t2_startPc, t2_fire)
-  private val t3_setIdx              = RegEnable(t2_setIdx, t2_fire)
-  private val t3_bankMask            = RegEnable(t2_bankMask, t2_fire)
-  private val t3_rawTag              = RegEnable(t2_rawTag, t2_fire)
-  private val t3_readResp            = RegEnable(t2_readResp, t2_fire)
-  private val t3_useMeta             = RegEnable(t2_useMeta, t2_fire)
-  private val t3_mbtbHitMask         = RegEnable(t2_mbtbHitMask, t2_fire)
-  private val t3_cfiUseAltOnNaIdxVec = RegEnable(t2_cfiUseAltOnNaIdxVec, t2_fire)
-  private val t3_trainInfoVec        = RegEnable(t2_trainInfoVec, t2_fire)
+  private val t3_fire         = RegNext(t2_fire, init = false.B)
+  private val t3_branches     = RegEnable(t2_branches, t2_fire)
+  private val t3_startPc      = RegEnable(t2_startPc, t2_fire)
+  private val t3_setIdx       = RegEnable(t2_setIdx, t2_fire)
+  private val t3_bankMask     = RegEnable(t2_bankMask, t2_fire)
+  private val t3_rawTag       = RegEnable(t2_rawTag, t2_fire)
+  private val t3_readResp     = RegEnable(t2_readResp, t2_fire)
+  private val t3_useMeta      = RegEnable(t2_useMeta, t2_fire)
+  private val t3_mbtbHitMask  = RegEnable(t2_mbtbHitMask, t2_fire)
+  private val t3_trainInfoVec = RegEnable(t2_trainInfoVec, t2_fire)
 
   private val t3_needAllocateBranchOH = t3_trainInfoVec.map(info => info.valid && info.needAllocate)
   when(t3_fire) {
@@ -592,27 +596,26 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
     usefulResetCtr.selfIncrease()
   }
 
-  useAltOnNaVec.zipWithIndex.map { case (ctr, i) =>
-    val idxMatchMask = t3_cfiUseAltOnNaIdxVec.map(_ === i.U)
+  useAltOnNaVec.zipWithIndex.foreach { case (ctr, i) =>
+    val idxMatchMask = t3_trainInfoVec.map(updateInfo => updateInfo.valid && updateInfo.useAltOnNaIdx === i.U)
     val increaseMask = idxMatchMask.zip(t3_trainInfoVec).map { case (idxMatch, updateInfo) =>
-      idxMatch && updateInfo.valid && updateInfo.incUseAltOnNa
+      idxMatch && updateInfo.incUseAltOnNa
     }
     val decreaseMask = idxMatchMask.zip(t3_trainInfoVec).map { case (idxMatch, updateInfo) =>
-      idxMatch && updateInfo.valid && updateInfo.decUseAltOnNa
+      idxMatch && updateInfo.decUseAltOnNa
     }
-    val increase = increaseMask.reduce(_ || _)
-    val decrease = decreaseMask.reduce(_ || _)
+    val increaseCount = PopCount(increaseMask)
+    val decreaseCount = PopCount(decreaseMask)
+    val increase      = increaseCount >= decreaseCount
+    val step          = Mux(increase, increaseCount - decreaseCount, decreaseCount - increaseCount)
+    val updatedCtr = Mux(
+      increase,
+      ctr.getIncrease(step, en = step.orR),
+      ctr.getDecrease(step, en = step.orR)
+    )
 
     when(t3_fire) {
-      assert(PopCount(increaseMask) <= 1.U)
-      assert(PopCount(decreaseMask) <= 1.U)
-      assert(!(increase && decrease))
-
-      when(increase) {
-        ctr.selfIncrease()
-      }.elsewhen(decrease) {
-        ctr.selfDecrease()
-      }
+      ctr := updatedCtr
     }
   }
```
