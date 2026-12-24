# Commit Log
- Issue: #6348
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6348
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6348
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6348
- Changed files: 3
- Additions: 33
- Deletions: 56

## Files
- `src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala`
- `src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala`
- `src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbReplacer.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala b/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala
index 00c62d19a79..224119acf4e 100644
--- a/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala
@@ -237,12 +237,6 @@ class AheadBtb(implicit p: Parameters) extends BasePredictor with Helpers {
   // used for check abtb output
   io.debug_startPc := s2_startPc
 
-  replacers.zipWithIndex.foreach { case (r, i) =>
-    r.io.readValid   := s2_valid && s2_hit && s2_bankMask(i)
-    r.io.readSetIdx  := s2_setIdx
-    r.io.readWayMask := s2_hitMask
-  }
-
   /* --------------------------------------------------------------------------------------------------------------
      train pipeline stage 0
      - receive train request
@@ -336,6 +330,9 @@ class AheadBtb(implicit p: Parameters) extends BasePredictor with Helpers {
   private val t2_needWriteNewEntry = RegNext(t1_needWriteNewEntry)
   private val t2_needCorrectTarget = RegNext(t1_needCorrectTarget)
   private val t2_writeEntry        = RegNext(t1_writeEntry)
+  private val t2_hit               = RegNext(t1_hit)
+  private val t2_hitMask           = RegNext(VecInit(t1_hitMask))
+  private val t2_trainTaken        = RegNext(t1_trainTaken)
 
   banks.zipWithIndex.foreach { case (b, i) =>
     when(t2_fire && t2_needWriteNewEntry && t2_bankMask(i)) {
@@ -367,6 +364,13 @@ class AheadBtb(implicit p: Parameters) extends BasePredictor with Helpers {
     r.io.writeSetIdx := b.io.writeResp.bits.setIdx
     r.io.writeWayIdx := b.io.writeResp.bits.wayIdx
   }
+  // update replacer -- Allocation touch and training touch are triggered at different times,
+  // so they cannot share the same interface.
+  replacers.zipWithIndex.foreach { case (r, i) =>
+    r.io.readValid   := t2_fire && t2_trainTaken && t2_bankMask(i) && t2_hit
+    r.io.readSetIdx  := t2_setIdx
+    r.io.readWayMask := t2_hitMask
+  }
 
   /* --------------------------------------------------------------------------------------------------------------
      performance counter
diff --git a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
index 594d1cccdb6..7620a0fdfc5 100644
--- a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
@@ -189,11 +189,6 @@ class MainBtbAlignBank(
   private val s3_replacerSetIdx = RegEnable(getReplacerSetIndex(s2_startPc), s2_fire)
   private val s3_takenMask      = io.s3_takenMask
 
-  // touch taken entries only: not-taken conditional entries are considered not very useful and should be killed first
-  replacer.io.predict.touch.valid        := s3_fire && s3_takenMask.reduce(_ || _)
-  replacer.io.predict.touch.bits.setIdx  := s3_replacerSetIdx
-  replacer.io.predict.touch.bits.wayMask := s3_takenMask.asUInt
-
   /* *** t0 ***
    * read replacer in advance for better timing
    */
@@ -256,11 +251,6 @@ class MainBtbAlignBank(
     b.io.writeEntry.req.bits.entry   := t1_entry
   }
 
-  // update replacer
-  replacer.io.train.t1_touch.valid        := t1_fire && t1_entryNeedWrite
-  replacer.io.train.t1_touch.bits.setIdx  := getReplacerSetIndex(t1_startPc)
-  replacer.io.train.t1_touch.bits.wayMask := t1_entryWayMask
-
   /* *** update counter *** */
   private val t1_newCounters    = Wire(Vec(NumWay, TakenCounter()))
   private val t1_counterWayMask = Wire(Vec(NumWay, Bool()))
@@ -276,6 +266,19 @@ class MainBtbAlignBank(
     t1_counterWayMask(i) := entryOverridden || hitMask.reduce(_ || _)
     t1_newCounters(i)    := Mux(entryOverridden, TakenCounter.WeakPositive, meta.counter.getUpdate(actualTaken))
   }
+  private val t1_actualTakenMask = VecInit(t1_meta.zipWithIndex.map { case (meta, i) =>
+    val hitMask = t1_branches.map(branch =>
+      branch.valid && meta.position === branch.bits.cfiPosition && meta.rawHit && branch.bits.taken
+    )
+    hitMask.reduce(_ || _)
+  })
+  private val t1_actualTakenOH = PriorityEncoderOH(t1_actualTakenMask.asUInt)
+
+  private val t1_replacerSetIdx = getReplacerSetIndex(t1_startPc)
+  // update replacer -- Allocation touch and training touch are co-timed and share the same replacer interface.
+  replacer.io.train.t1_touch.valid        := t1_fire && (t1_entryNeedWrite || t1_actualTakenMask.reduce(_ || _))
+  replacer.io.train.t1_touch.bits.setIdx  := t1_replacerSetIdx
+  replacer.io.train.t1_touch.bits.wayMask := Mux(t1_entryNeedWrite, t1_entryWayMask, t1_actualTakenOH)
 
   // write counter anytime when needed
   private val t1_counterNeedWrite = t1_counterWayMask.reduce(_ || _)
diff --git a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbReplacer.scala b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbReplacer.scala
index a885f7e9a4a..b9750577900 100644
--- a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbReplacer.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbReplacer.scala
@@ -28,10 +28,6 @@ class MainBtbReplacer(implicit p: Parameters) extends MainBtbModule {
       val wayMask: UInt = UInt(NumWay.W)
     }
 
-    class Predict extends Bundle {
-      val touch: Valid[Touch] = Flipped(Valid(new Touch))
-    }
-
     class Train extends Bundle {
       val t0_setIdx: UInt         = Input(UInt(SetIdxLen.W))
       val t0_fire:   Bool         = Input(Bool())
@@ -39,39 +35,20 @@ class MainBtbReplacer(implicit p: Parameters) extends MainBtbModule {
       val t1_touch:  Valid[Touch] = Flipped(Valid(new Touch))
     }
 
-    val predict: Predict = new Predict
-    val train:   Train   = new Train
+    val train: Train = new Train
   }
 
   val io: MainBtbReplacerIO = IO(new MainBtbReplacerIO)
 
-  private val predictStateGen = Module(ReplacerStateGen(Replacer, NumWay, accessSize = NumWay))
-  private val trainStateGen   = Module(ReplacerStateGen(Replacer, NumWay))
-  private val victimStateGen  = Module(ReplacerStateGen(Replacer, NumWay))
-  private val stateBank       = Module(new ReplacerState(NumSets, predictStateGen.StateWidth))
-
-  /* *** predict *** */
-  // read current state
-  stateBank.io.predictRead.setIdx := io.predict.touch.bits.setIdx
-  private val predictState = stateBank.io.predictRead.state
-
-  // compose touch way vec
-  private val predictTouchWay = VecInit((0 until NumWay).map { i =>
-    val wayValid = Wire(Valid(UInt(log2Up(NumWay).W)))
-    wayValid.valid := io.predict.touch.valid && io.predict.touch.bits.wayMask(i)
-    wayValid.bits  := i.U
-    wayValid
-  })
+  private val trainStateGen  = Module(ReplacerStateGen(Replacer, NumWay))
+  private val victimStateGen = Module(ReplacerStateGen(Replacer, NumWay))
+  private val stateBank      = Module(new ReplacerState(NumSets, trainStateGen.StateWidth))
 
-  // generate next state
-  predictStateGen.io.state   := predictState
-  predictStateGen.io.touches := predictTouchWay
-  private val predictNextState = predictStateGen.io.nextState
-
-  // write back next state
-  stateBank.io.predictWrite.valid       := io.predict.touch.valid
-  stateBank.io.predictWrite.bits.setIdx := io.predict.touch.bits.setIdx
-  stateBank.io.predictWrite.bits.state  := predictNextState
+  // Shared class, fields zeroed out (interface unused here)
+  stateBank.io.predictRead.setIdx       := 0.U
+  stateBank.io.predictWrite.valid       := false.B
+  stateBank.io.predictWrite.bits.setIdx := 0.U
+  stateBank.io.predictWrite.bits.state  := 0.U
 
   /* *** train t0 *** */
   // read current state
@@ -80,14 +57,7 @@ class MainBtbReplacer(implicit p: Parameters) extends MainBtbModule {
   // if t1 is about to write the same set as t0 read, we need to use the updated state (trainStateGen.io.nextState)
   private val trainNextState = trainStateGen.io.nextState
   private val trainSameSet   = io.train.t1_touch.valid && (io.train.t1_touch.bits.setIdx === io.train.t0_setIdx)
-  private val predictSameSet = io.predict.touch.valid && (io.predict.touch.bits.setIdx === io.train.t0_setIdx)
-  private val trainState = MuxCase(
-    stateBank.io.trainRead.state,
-    Seq(
-      trainSameSet   -> trainNextState, // trainNextState has higher priority, see ReplacerState.scala
-      predictSameSet -> predictNextState
-    )
-  )
+  private val trainState     = Mux(trainSameSet, trainNextState, stateBank.io.trainRead.state)
 
   // generate victim
   victimStateGen.io.state   := trainState
```
