# Commit Log
- Issue: #6263
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6263
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6263
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6263
- Changed files: 4
- Additions: 181
- Deletions: 191

## Files
- `src/main/scala/xiangshan/frontend/bpu/Bpu.scala`
- `src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/history/phr/Helpers.scala`
- `src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
index 9f1cffc6869..47358440889 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
@@ -523,20 +523,16 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
       }
   }
 
-  phr.io.train.s0_stall             := s0_stall
-  phr.io.train.stageCtrl            := stageCtrl
-  phr.io.train.redirect             := redirect
-  phr.io.train.s3_override          := s3_override
-  phr.io.train.s3_phrMeta           := s3_phrMeta
-  phr.io.train.s3_prediction        := s3_prediction
-  phr.io.train.s3_startPc           := s3_startPc.get
-  phr.io.s1Train.valid              := s1_fire
-  phr.io.s1Train.taken              := s1_prediction.taken
-  phr.io.s1Train.startPc            := s1_startPc.get
-  phr.io.s1Train.abtbValid          := s1_abtbValid
-  phr.io.s1Train.abtbFirstTakenBrOH := s1_abtbFirstTakenBrOH
-  phr.io.s1Train.ubtbPrediction     := s1_ubtbPredWithURas
-  phr.io.s1Train.abtbPrediction     := s1_abtbPredWithURas
+  phr.io.train.s0_stall      := s0_stall
+  phr.io.train.stageCtrl     := stageCtrl
+  phr.io.train.redirect      := redirect
+  phr.io.train.s3_override   := s3_override
+  phr.io.train.s3_phrMeta    := s3_phrMeta
+  phr.io.train.s3_prediction := s3_prediction
+  phr.io.train.s3_startPc    := s3_startPc.get
+  phr.io.s1Train.valid       := s1_fire
+  phr.io.s1Train.startPc     := s1_startPc.get
+  phr.io.s1Train.prediction  := s1_prediction
 
   phr.io.commit.valid := io.fromFtq.train.fire
   phr.io.commit.bits.fromBpuTrain(train)
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala
index cdaff4ea1cb..89e434fd714 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala
@@ -42,14 +42,10 @@ object PhrPtr {
     apply(!ptr.flag, ptr.value)
 }
 
-class S1Train(implicit p: Parameters) extends PhrBundle with HasPhrParameters {
-  val valid:              Bool                   = Bool()
-  val taken:              Bool                   = Bool() // actual s1_taken
-  val startPc:            PrunedAddr             = PrunedAddr(VAddrBits)
-  val abtbValid:          Bool                   = Bool()
-  val abtbFirstTakenBrOH: Vec[Bool]              = Vec(NumAheadBtbPredictionEntries, Bool())
-  val ubtbPrediction:     Valid[Prediction]      = Valid(new Prediction)
-  val abtbPrediction:     Vec[Valid[Prediction]] = Vec(NumAheadBtbPredictionEntries, Valid(new Prediction))
+class S1Train(implicit p: Parameters) extends PhrBundle {
+  val valid:      Bool       = Bool()
+  val startPc:    PrunedAddr = PrunedAddr(VAddrBits)
+  val prediction: Prediction = new Prediction
 }
 
 class PhrUpdateData(implicit p: Parameters) extends PhrBundle with HasPhrParameters {
@@ -152,48 +148,38 @@ class PhrFoldedHistory(val info: FoldedHistoryInfo, val maxUpdateNum: Int)(impli
 
     val fh         = WireInit(this)
     val hashFolded = computeFoldedHash(Cat(hashHigh, 0.U(maxUpdateNum.W)), info.FoldedLength)(info.HistoryLength)
-    dontTouch(newFoldedHist)
-    dontTouch(hashFolded)
     fh.foldedHist := newFoldedHist ^ hashFolded
     fh
   }
 }
 
-// class AheadFoldedHistoryOldestBits(val len: Int, val max_update_num: Int)(implicit p: Parameters) extends XSBundle {
-//   val bits = Vec(max_update_num * 2, Bool())
-//   // def info = (len, compLen)
-//   def getRealOb(brNumOH: UInt): Vec[Bool] = {
-//     val ob = Wire(Vec(max_update_num, Bool()))
-//     for (i <- 0 until max_update_num) {
-//       ob(i) := Mux1H(brNumOH, bits.drop(i).take(numBr + 1))
-//     }
-//     ob
-//   }
-// }
-
-// class AllAheadFoldedHistoryOldestBits(val gen: Seq[Tuple2[Int, Int]])(implicit p: Parameters) extends PhrBundle {
-//   val afhob = MixedVec(gen.filter(t => t._1 > t._2).map(_._1)
-//     .toSet.toList.map(l => new AheadFoldedHistoryOldestBits(l, numBr))) // remove duplicates
-//   require(gen.toSet.toList.equals(gen))
-//   def getObWithInfo(info: Tuple2[Int, Int]) = {
-//     val selected = afhob.filter(_.len == info._1)
-//     require(selected.length == 1)
-//     selected(0)
-//   }
-//   def read(ghv: Vec[Bool], ptr: PhrPtr) = {
-//     val hisLens      = afhob.map(_.len)
-//     val bitsToRead   = hisLens.flatMap(l => (0 until numBr * 2).map(i => l - i - 1)).toSet // remove duplicates
-//     val bitsWithInfo = bitsToRead.map(pos => (pos, ghv((ptr + (pos + 1).U).value)))
-//     for (ob <- afhob) {
-//       for (i <- 0 until numBr * 2) {
-//         val pos       = ob.len - i - 1
-//         val bit_found = bitsWithInfo.filter(_._1 == pos).toList
-//         require(bit_found.length == 1)
-//         ob.bits(i) := bit_found(0)._2
-//       }
-//     }
-//   }
-// }
+class PhrFoldedHistoryOldestBits(val info: FoldedHistoryInfo, val maxUpdateNum: Int)(implicit p: Parameters)
+    extends PhrBundle {
+  val bits: Vec[Bool] = Vec(maxUpdateNum, Bool())
+
+  def oldestBitToGetFromPhr: Seq[Int] = (0 until maxUpdateNum).map(info.HistoryLength - _ - 1)
+
+  def readFromPhr(phr: Vec[Bool], histPtr: PhrPtr): Unit =
+    bits := VecInit(oldestBitToGetFromPhr.map(i => phr(i)))
+}
+
+class PhrAllFoldedHistoryOldestBits(gen: Set[FoldedHistoryInfo])(implicit p: Parameters) extends PhrBundle
+    with HasPhrParameters {
+
+  val hist: MixedVec[PhrFoldedHistoryOldestBits] =
+    MixedVec(gen.toSeq.sortBy(_.asTuple).map(info => new PhrFoldedHistoryOldestBits(info, Shamt)))
+
+  def getHistWithInfo(info: FoldedHistoryInfo): PhrFoldedHistoryOldestBits = {
+    val selected = hist.filter(_.info.equals(info))
+    require(selected.length == 1)
+    selected.head
+  }
+
+  def read(phv: Vec[Bool], ptr: PhrPtr): Unit =
+    for (h <- hist) {
+      h.readFromPhr(phv, ptr)
+    }
+}
 
 class PhrAllFoldedHistories(gen: Set[FoldedHistoryInfo])(implicit p: Parameters) extends PhrBundle
     with HasPhrParameters with Helpers {
@@ -222,24 +208,22 @@ class PhrAllFoldedHistories(gen: Set[FoldedHistoryInfo])(implicit p: Parameters)
     }
     res
   }
-  // TODO: Enable ahead logic
-  // def update(afhob: AllAheadFoldedHistoryOldestBits, lastBrNumOH: UInt, shift: Int, taken: Bool): AllFoldedHistories = {
-  //   val res = WireInit(this)
-  //   for (i <- 0 until this.hist.length) {
-  //     val fh = this.hist(i)
-  //     if (fh.needOldestBits) {
-  //       val info          = fh.info
-  //       val selectedAfhob = afhob.getObWithInfo(info)
-  //       val ob            = selectedAfhob.getRealOb(lastBrNumOH)
-  //       res.hist(i) := this.hist(i).update(ob, shift, taken)
-  //     } else {
-  //       val dumb = Wire(Vec(numBr, Bool())) // not needed
-  //       dumb        := DontCare
-  //       res.hist(i) := this.hist(i).update(dumb, shift, taken)
-  //     }
-  //   }
-  //   res
-  // }
+
+  def update(
+      oldestBits: PhrAllFoldedHistoryOldestBits,
+      hashHigh:   UInt,
+      shift:      Int,
+      shiftBits:  UInt
+  ): PhrAllFoldedHistories = {
+    require(shiftBits.getWidth == shift)
+    require(hist.length == oldestBits.hist.length)
+    val res = WireInit(this)
+    for (i <- this.hist.indices) {
+      val info = this.hist(i).info
+      res.hist(i) := this.hist(i).update(oldestBits.getHistWithInfo(info).bits, shift, shiftBits, hashHigh)
+    }
+    res
+  }
 
   def display(cond: Bool): Unit =
     for (h <- hist) {
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/phr/Helpers.scala b/src/main/scala/xiangshan/frontend/bpu/history/phr/Helpers.scala
index fcbd4bfcbef..0fd233164f8 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/phr/Helpers.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/phr/Helpers.scala
@@ -123,4 +123,18 @@ trait Helpers extends HasPhrParameters with HalfAlignHelper with PhrHelper {
     }
     nextFoldedPhr
   }
+
+  def getNextFoldedPhr(
+      data:          PhrUpdateData,
+      oldestBits:    PhrAllFoldedHistoryOldestBits,
+      baseFoldedPhr: PhrAllFoldedHistories,
+      hashHigh:      UInt,
+      shiftBits:     UInt
+  ): PhrAllFoldedHistories = {
+    val nextFoldedPhr = WireInit(baseFoldedPhr)
+    when(data.taken) {
+      nextFoldedPhr := baseFoldedPhr.update(oldestBits, hashHigh, Shamt, shiftBits)
+    }
+    nextFoldedPhr
+  }
 }
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala b/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala
index d995ef12e8c..ada037f3aa1 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala
@@ -18,6 +18,7 @@ package xiangshan.frontend.bpu.history.phr
 import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
+import utility.XSError
 import utility.XSPerfAccumulate
 import utility.XSWarn
 import xiangshan.frontend.PrunedAddr
@@ -31,7 +32,7 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
     val s1_foldedPhr:   PhrAllFoldedHistories = Output(new PhrAllFoldedHistories(AllFoldedHistoryInfo))
     val s2_foldedPhr:   PhrAllFoldedHistories = Output(new PhrAllFoldedHistories(AllFoldedHistoryInfo))
     val s3_foldedPhr:   PhrAllFoldedHistories = Output(new PhrAllFoldedHistories(AllFoldedHistoryInfo))
-    val phr:            Vec[Bool]             = Output(Vec(PhrHistoryLength, Bool()))
+    val phr:            UInt                  = Output(UInt(PhrHistoryLength.W))
     val phrMeta:        PhrMeta               = Output(new PhrMeta)
     val train:          PhrUpdate             = Input(new PhrUpdate)    // redirect from backend
     val s1Train:        S1Train               = Input(new S1Train)
@@ -44,6 +45,15 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   private val phr    = RegInit(0.U.asTypeOf(Vec(PhrHistoryLength, Bool())))
   private val phrPtr = RegInit(0.U.asTypeOf(new PhrPtr))
 
+  // s1Train and s3 override commit to the physical PHR one cycle later.
+  // A redirect cancels any pending write; s3 override also cancels pending writes from s1.
+  private val pendingValid     = RegInit(false.B)
+  private val pendingTaken     = RegInit(false.B)
+  private val pendingLowBits   = RegInit(0.U(PathHashHighWidth.W))
+  private val pendingShiftBits = RegInit(0.U(Shamt.W))
+  private val pendingBits      = Cat(pendingLowBits, pendingShiftBits)
+
+  // Read PHR through the logical view, including pending-write bypass.
   private def getPhr(ptr: PhrPtr): UInt =
     (Cat(phr.asUInt, phr.asUInt) >> (ptr.value + 1.U))(PhrHistoryLength - 1, 0)
 
@@ -52,6 +62,17 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
     Cat(redirectErrorPhr(PhrHistoryLength - 1, PathHashHighWidth), phrMeta.phrLowBits)
   }
 
+  private val oldPhrValue = getPhr(phrPtr)
+  private val pendingPhrValue = Mux(
+    pendingValid,
+    Mux(
+      pendingTaken,
+      Cat(oldPhrValue(PhrHistoryLength - 1, PathHashWidth), pendingBits),
+      Cat(oldPhrValue(PhrHistoryLength - 1, PathHashHighWidth), pendingLowBits)
+    ),
+    oldPhrValue
+  )
+
   /*
    * PHR train from redirect/s2_prediction/s3_prediction
    */
@@ -61,6 +82,7 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   private val s0_fire  = io.train.stageCtrl.s0_fire
   private val s1_fire  = io.train.stageCtrl.s1_fire
   private val s2_fire  = io.train.stageCtrl.s2_fire
+  private val s3_fire  = io.train.stageCtrl.s3_fire
 
   private val histFoldedPhr = WireInit(0.U.asTypeOf(new PhrAllFoldedHistories(AllFoldedHistoryInfo))) // for diff
   private val s0_foldedPhr  = WireInit(0.U.asTypeOf(new PhrAllFoldedHistories(AllFoldedHistoryInfo)))
@@ -76,14 +98,19 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   private val s0_phrPtr = WireInit(0.U.asTypeOf(new PhrPtr))
   private val s1_phrPtr = RegEnable(s0_phrPtr, 0.U.asTypeOf(new PhrPtr), s0_fire)
 
-  private val s1_phrValue = getPhr(s1_phrPtr)
-  private val phrValue    = getPhr(phrPtr)
+  private val phrValue      = pendingPhrValue
+  private val s1_phrLowBits = pendingPhrValue(PathHashHighWidth - 1, 0)
+  private val s1_phrMeta    = WireInit(0.U.asTypeOf(new PhrMeta))
+  s1_phrMeta.phrPtr     := s1_phrPtr
+  s1_phrMeta.phrLowBits := s1_phrLowBits
+  s1_phrMeta.predFoldedHist.foreach(_ := s1_foldedPhrReg)
+  private val s2_phrMeta = RegEnable(s1_phrMeta, 0.U.asTypeOf(new PhrMeta), s1_fire)
+  private val s3_phrMeta = RegEnable(s2_phrMeta, 0.U.asTypeOf(new PhrMeta), s2_fire)
 
-  private val s1AbtbUpdateData = VecInit.fill(NumAheadBtbPredictionEntries)(0.U.asTypeOf(new PhrUpdateData))
-  private val s1UbtbUpdateData = WireInit(0.U.asTypeOf(new PhrUpdateData))
-  private val redirectData     = WireInit(0.U.asTypeOf(new PhrUpdateData))
-  private val s3_override      = WireInit(false.B)
-  private val s3_overrideData  = WireInit(0.U.asTypeOf(new PhrUpdateData))
+  private val s1UpdateData    = WireInit(0.U.asTypeOf(new PhrUpdateData))
+  private val redirectData    = WireInit(0.U.asTypeOf(new PhrUpdateData))
+  private val s3_override     = WireInit(false.B)
+  private val s3_overrideData = WireInit(0.U.asTypeOf(new PhrUpdateData))
 
   private val redirectS0PhrPtr     = WireInit(0.U.asTypeOf(new PhrPtr))
   private val redirectS0PhrLowBits = WireInit(0.U(PathHashHighWidth.W))
@@ -97,7 +124,6 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   private val s1S0PhrLowBits       = WireInit(0.U(PathHashHighWidth.W))
   private val s1S0FoldedPhr        = WireInit(0.U.asTypeOf(new PhrAllFoldedHistories(AllFoldedHistoryInfo)))
   private val s1Update             = WireInit(0.U.asTypeOf(new PhrUpdateResult))
-  private val updatePhrLowBits     = WireInit(0.U(PathHashHighWidth.W))
   private val redirectPhr          = WireInit(0.U(PhrHistoryLength.W))
 
   // Organize the input data into the structure required for PHR updates
@@ -115,30 +141,17 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   s3_overrideData.target  := io.train.s3_prediction.target
   s3_overrideData.phrMeta := io.train.s3_phrMeta
 
-  s1AbtbUpdateData.zip(io.s1Train.abtbPrediction).foreach { case (data, pred) =>
-    data.valid := s1_valid && pred.valid
-    // Since S1 does not require recovery, and because the "taken" signal provided by abtbPrediction may not reflect the actual branch outcome,
-    // we always assume "taken" when computing s1NextPhr and s1NextFoldedPhr.
-    // If the branch is actually not taken, we simply leave Phr unchanged
-    data.taken              := s1_valid && pred.valid
-    data.cfiPc              := getCfiPcFromPosition(io.s1Train.startPc, pred.bits.cfiPosition)
-    data.target             := pred.bits.target
-    data.phrMeta.phrPtr     := s1_phrPtr
-    data.phrMeta.phrLowBits := s1_phrValue(PathHashHighWidth - 1, 0)
-  }
-
-  s1UbtbUpdateData.valid  := s1_valid
-  s1UbtbUpdateData.taken  := io.s1Train.ubtbPrediction.bits.taken
-  s1UbtbUpdateData.cfiPc  := getCfiPcFromPosition(io.s1Train.startPc, io.s1Train.ubtbPrediction.bits.cfiPosition)
-  s1UbtbUpdateData.target := io.s1Train.ubtbPrediction.bits.target
-  s1UbtbUpdateData.phrMeta.phrPtr     := s1_phrPtr
-  s1UbtbUpdateData.phrMeta.phrLowBits := s1_phrValue(PathHashHighWidth - 1, 0)
+  s1UpdateData.valid              := s1_valid
+  s1UpdateData.taken              := io.s1Train.prediction.taken
+  s1UpdateData.cfiPc              := getCfiPcFromPosition(io.s1Train.startPc, io.s1Train.prediction.cfiPosition)
+  s1UpdateData.target             := io.s1Train.prediction.target
+  s1UpdateData.phrMeta.phrPtr     := s1_phrPtr
+  s1UpdateData.phrMeta.phrLowBits := s1_phrLowBits
 
   // Compute all ShiftBits values and the high bits of the hash
   private val redirectHashComponents = getPathHashComponents(redirectData.cfiPc, redirectData.target)
   private val s3HashComponents       = getPathHashComponents(s3_overrideData.cfiPc, s3_overrideData.target)
-  private val s1UbtbHashComponents   = getPathHashComponents(s1UbtbUpdateData.cfiPc, s1UbtbUpdateData.target)
-  private val s1AbtbHashComponents   = s1AbtbUpdateData.map(data => getPathHashComponents(data.cfiPc, data.target))
+  private val s1HashComponents       = getPathHashComponents(s1UpdateData.cfiPc, s1UpdateData.target)
 
   private val redirectShiftBits = redirectHashComponents._1
   private val redirectHashHigh  = redirectHashComponents._2
@@ -148,31 +161,15 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   // Compute all phrPtr and phrLowBits for updates
   redirectUpdate := getUpdatePtrs(redirectData, redirectHashHigh)
   s3Update       := getUpdatePtrs(s3_overrideData, s3HashHigh)
-  private val s1UbtbUpdate = getUpdatePtrs(s1UbtbUpdateData, s1UbtbHashComponents._2)
-  private val s1AbtbUpdateCandidates = s1AbtbUpdateData.zip(s1AbtbHashComponents).map { case (data, hash) =>
-    getUpdatePtrs(data, hash._2)
-  }
-  private val s1AbtbUpdateOH = Mux1H(io.s1Train.abtbFirstTakenBrOH, s1AbtbUpdateCandidates)
-
-  s1Update := Mux(io.s1Train.abtbValid, s1AbtbUpdateOH, s1UbtbUpdate)
-  private val s1AbtbShiftBits = Mux1H(io.s1Train.abtbFirstTakenBrOH, s1AbtbHashComponents.map(_._1))
-  private val s1ShiftBits     = Mux(io.s1Train.abtbValid, s1AbtbShiftBits, s1UbtbHashComponents._1)
+  s1Update       := getUpdatePtrs(s1UpdateData, s1HashComponents._2)
+  private val s1ShiftBits = s1HashComponents._1
 
   redirectS0PhrPtr     := redirectUpdate.phrPtr
   redirectS0PhrLowBits := redirectUpdate.phrLowBits
   s3S0PhrPtr           := s3Update.phrPtr
   s3S0PhrLowBits       := s3Update.phrLowBits
-  s1S0PhrPtr           := Mux(io.s1Train.taken, s1Update.phrPtr, s1_phrPtr)
-  s1S0PhrLowBits       := Mux(io.s1Train.taken, s1Update.phrLowBits, s1_phrValue(PathHashHighWidth - 1, 0))
-
-  private val shiftBits = MuxCase(
-    0.U(Shamt.W),
-    Seq(
-      redirectData.valid -> redirectShiftBits,
-      s3_override        -> s3ShiftBits,
-      s1_valid           -> s1ShiftBits
-    )
-  )
+  s1S0PhrPtr           := Mux(io.s1Train.prediction.taken, s1Update.phrPtr, s1_phrPtr)
+  s1S0PhrLowBits       := Mux(io.s1Train.prediction.taken, s1Update.phrLowBits, s1_phrLowBits)
 
   phrPtr := MuxCase(
     phrPtr,
@@ -190,14 +187,6 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
       s1_valid           -> s1S0PhrPtr
     )
   )
-  updatePhrLowBits := MuxCase(
-    0.U(PathHashHighWidth.W),
-    Seq(
-      redirectData.valid -> redirectS0PhrLowBits,
-      s3_override        -> s3S0PhrLowBits,
-      s1_valid           -> s1S0PhrLowBits
-    )
-  )
 
   redirectPhr := getRedirectPhr(redirectData.phrMeta)
   redirectS0FoldedPhr := getNextFoldedPhr(
@@ -207,50 +196,76 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
     redirectHashHigh,
     redirectShiftBits
   )
+
+  private val s2_oldestBits = Wire(new PhrAllFoldedHistoryOldestBits(AllFoldedHistoryInfo))
+  private val s2_phr        = getRedirectPhr(s2_phrMeta)
+  s2_oldestBits.read(VecInit(s2_phr.asBools), s2_phrMeta.phrPtr)
+  private val s3_oldestBits =
+    RegEnable(s2_oldestBits, 0.U.asTypeOf(new PhrAllFoldedHistoryOldestBits(AllFoldedHistoryInfo)), s2_fire)
+
+  XSError(
+    s3_fire && s3_override && s3_phrMeta.asUInt =/= io.train.s3_phrMeta.asUInt,
+    "s3_phrMeta mismatch!\n"
+  )
+
   s3S0FoldedPhr := getNextFoldedPhr(
+    s3_overrideData,
+    s3_oldestBits,
+    s3_foldedPhrReg,
+    s3HashHigh,
+    s3ShiftBits
+  )
+
+  private val s3S0FoldedPhrTest = getNextFoldedPhr(
     s3_overrideData,
     s3_foldedPhrReg,
     getRedirectPhr(s3_overrideData.phrMeta),
     s3HashHigh,
     s3ShiftBits
   )
-  private val s1UbtbS0FoldedPhr = getNextFoldedPhr(
-    s1UbtbUpdateData,
+  XSError(
+    s3_fire && s3_override && s3S0FoldedPhr.asUInt =/= s3S0FoldedPhrTest.asUInt,
+    "s3 next folded PHR logic has inconsistency between two implementations!\n"
+  )
+
+  private val s1_oldestBits = Wire(new PhrAllFoldedHistoryOldestBits(AllFoldedHistoryInfo))
+  s1_oldestBits.read(VecInit(pendingPhrValue.asBools), s1_phrPtr)
+  s1S0FoldedPhr := getNextFoldedPhr(
+    s1UpdateData,
+    s1_oldestBits,
     s1_foldedPhrReg,
-    getRedirectPhr(s1UbtbUpdateData.phrMeta),
-    s1UbtbHashComponents._2,
-    s1UbtbHashComponents._1
+    s1HashComponents._2,
+    s1HashComponents._1
   )
-  private val s1AbtbS0FoldedPhrCandidates = s1AbtbUpdateData.zip(s1AbtbHashComponents).map { case (data, hash) =>
-    getNextFoldedPhr(
-      data,
-      s1_foldedPhrReg,
-      getRedirectPhr(data.phrMeta),
-      hash._2,
-      hash._1
-    )
+
+  private val redirectBits = Cat(redirectS0PhrLowBits, redirectShiftBits)
+
+  private val s1UpdateWins = s1_valid && io.s1Train.prediction.taken && !redirectData.valid && !s3_override
+  private val s3UpdateWins = s3_override && !redirectData.valid
+  pendingValid := s3UpdateWins || s1UpdateWins
+  when(s3UpdateWins) {
+    pendingTaken     := s3_overrideData.taken
+    pendingLowBits   := s3S0PhrLowBits
+    pendingShiftBits := s3ShiftBits
+  }.elsewhen(s1UpdateWins) {
+    pendingTaken     := true.B
+    pendingLowBits   := s1S0PhrLowBits
+    pendingShiftBits := s1ShiftBits
   }
-  private val s1AbtbS0FoldedPhr = Mux1H(io.s1Train.abtbFirstTakenBrOH, s1AbtbS0FoldedPhrCandidates)
-  s1S0FoldedPhr := Mux(io.s1Train.abtbValid, s1AbtbS0FoldedPhr, s1UbtbS0FoldedPhr)
 
-  private val updateValid = redirectData.valid || s3_overrideData.valid || io.s1Train.valid
-  private val updateTaken = MuxCase(
-    false.B,
-    Seq(
-      redirectData.valid -> redirectData.taken,
-      s3_override        -> s3_overrideData.taken,
-      s1_valid           -> io.s1Train.taken
-    )
-  )
-  // If this update includes a taken branch, updatePtr should be s0_phrPtr + Shamt.U; otherwise, it should be s0_phrPtr.
-  private val updatePtr = Mux(updateTaken, s0_phrPtr + Shamt.U, s0_phrPtr)
-  when(updateValid) {
-    for (i <- 1 to PathHashHighWidth) {
-      phr((updatePtr + i.U).value) := updatePhrLowBits(i - 1)
-    }
-    when(updateTaken) {
-      for (i <- 0 until Shamt) {
-        phr((updatePtr - i.U).value) := shiftBits(Shamt - 1 - i)
+  private val phrWriteValid   = redirectData.valid || pendingValid
+  private val phrWriteTaken   = Mux(redirectData.valid, redirectData.taken, pendingTaken)
+  private val phrWritePtr     = Mux(redirectData.valid, s0_phrPtr, phrPtr)
+  private val phrWriteBits    = Mux(redirectData.valid, redirectBits, pendingBits)
+  private val phrWriteLowBits = Mux(redirectData.valid, redirectS0PhrLowBits, pendingLowBits)
+  when(phrWriteValid) {
+    when(phrWriteTaken) {
+      for (i <- 0 until PathHashWidth) {
+        phr((phrWritePtr + (i + 1).U).value) := phrWriteBits(i)
+      }
+    }.otherwise {
+      for (i <- 1 to PathHashHighWidth) {
+        phr((phrWritePtr + i.U).value) := phrWriteLowBits(i - 1)
       }
     }
   }
@@ -261,9 +276,9 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   s0_foldedPhr := MuxCase(
     s0_foldedPhrReg,
     Seq(
-      redirectData.valid             -> redirectS0FoldedPhr,
-      s3_override                    -> s3S0FoldedPhr,
-      (s1_valid && io.s1Train.taken) -> s1S0FoldedPhr
+      redirectData.valid                        -> redirectS0FoldedPhr,
+      s3_override                               -> s3S0FoldedPhr,
+      (s1_valid && io.s1Train.prediction.taken) -> s1S0FoldedPhr
     )
   )
 
@@ -292,10 +307,8 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
     )
   )
 
-  io.phrMeta.phrPtr     := s1_phrPtr
-  io.phrMeta.phrLowBits := s1_phrValue(PathHashHighWidth - 1, 0)
-  io.phrMeta.predFoldedHist.foreach(_ := s1_foldedPhrReg)
-  io.phr            := phr
+  io.phrMeta        := s1_phrMeta
+  io.phr            := phr.asUInt
   io.s0_foldedPhr   := s0_foldedPhr
   io.s1_foldedPhr   := s1_foldedPhrReg
   io.s2_foldedPhr   := s2_foldedPhrReg
@@ -332,7 +345,6 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
       commitHistPtr                           := commitHistPtr - 2.U
     }
 
-    val commitHistValue        = commitHist.asUInt
     val commitTrueHist         = getCommitHist(commitHistPtr)
     val commitFDiffPredictFVec = WireInit(0.U.asTypeOf(Vec(AllFoldedHistoryInfo.size, Bool())))
     AllFoldedHistoryInfo.zipWithIndex foreach { case (info, i) =>
@@ -357,16 +369,6 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
 
     XSPerfAccumulate(f"predictFHist_diff_commitTrueFHist", predictFHist_diff_commitTrueFHist)
     XSPerfAccumulate(f"predictHist_diff_commitHist", predictHist_diff_commitHist)
-    dontTouch(commitHistValue)
-    dontTouch(commitTrueHist)
-    dontTouch(commitShiftBits)
-    dontTouch(predictHist)
-    dontTouch(commitHistPtr)
-    dontTouch(predictFHist_diff_commitTrueFHist)
-    dontTouch(predictHist_diff_commitHist)
-    dontTouch(commitFDiffPredictFVec.asUInt)
-    dontTouch(commitTakenPc)
-    dontTouch(histFolded_diff_s0Folded)
   }
 
   if (io.commit.bits.meta.phr.predFoldedHist.isDefined) {
@@ -380,12 +382,6 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   }
 
   // TODO: remove dontTouch
-  dontTouch(s0_foldedPhr)
-  dontTouch(s1_foldedPhrReg)
-  dontTouch(s2_foldedPhrReg)
   dontTouch(phrValue)
   dontTouch(histFoldedPhr)
-  dontTouch(redirectPhr)
-  dontTouch(s0_phrPtr)
-  dontTouch(s1_phrPtr)
 }
```
