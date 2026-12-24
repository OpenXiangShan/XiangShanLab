# Commit Log
- Issue: #6492
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6492
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6492
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6492
- Changed files: 1
- Additions: 6
- Deletions: 2

## Files
- `src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala
index ef962e92949..1b27c4d666a 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VIAluWrapper.scala
@@ -23,6 +23,8 @@ class VIAluWrapper(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFu
   // modules
   private val vs2Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
   private val vs1Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
+  private val vs2Ex1Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
+  private val vs1Ex1Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
   private val vialus = Seq.fill(numVecModule)(Module(new VIAlu))
 
   private val resultStages = cfg.latency + 1
@@ -61,6 +63,8 @@ class VIAluWrapper(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFu
 
   vs2Split.io.inVecData := ex0vs2
   vs1Split.io.inVecData := ex0vs1
+  vs2Ex1Split.io.inVecData := vs2Ex(1)
+  vs1Ex1Split.io.inVecData := vs1Ex(1)
 
   private val vs2Vec: Vec[UInt] = Wire(Vec(numVecModule, UInt(XLEN.W)))
   private val vs1Vec: Vec[UInt] = Wire(Vec(numVecModule, UInt(XLEN.W)))
@@ -137,8 +141,8 @@ class VIAluWrapper(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFu
         fixPointCtrl.isMax    := isMax.ex1
         fixPointCtrl.isNClip  := isNClip.ex1
       }
-      mod.in.ex1.bits.data.vs2 := vs2Ex(1)
-      mod.in.ex1.bits.data.vs1 := vs1Ex(1)
+      mod.in.ex1.bits.data.vs2 := vs2Ex1Split.io.outVec64b(i)
+      mod.in.ex1.bits.data.vs1 := vs1Ex1Split.io.outVec64b(i)
   }
 
   out.ex(0).bits.data.vec.foreach {
```
