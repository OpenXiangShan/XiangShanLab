# Commit Log
- Issue: #6986
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6986
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6986
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6986
- Changed files: 4
- Additions: 23
- Deletions: 8

## Files
- `src/main/scala/xiangshan/frontend/BPU.scala`
- `src/main/scala/xiangshan/frontend/Composer.scala`
- `src/main/scala/xiangshan/frontend/Frontend.scala`
- `src/main/scala/xiangshan/frontend/ITTAGE.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/BPU.scala b/src/main/scala/xiangshan/frontend/BPU.scala
index 79f1befad9a..6d7ebaf6c3c 100644
--- a/src/main/scala/xiangshan/frontend/BPU.scala
+++ b/src/main/scala/xiangshan/frontend/BPU.scala
@@ -147,8 +147,9 @@ class BasePredictorInput(implicit p: Parameters) extends XSBundle with HasBPUCon
 class BasePredictorOutput(implicit p: Parameters) extends BranchPredictionResp {}
 
 class BasePredictorIO(implicit p: Parameters) extends XSBundle with HasBPUConst {
-  val reset_vector = Input(UInt(PAddrBits.W))
-  val in           = Flipped(DecoupledIO(new BasePredictorInput)) // TODO: Remove DecoupledIO
+  val reset_vector        = Input(UInt(PAddrBits.W))
+  val target_use_sign_ext = Input(Bool())
+  val in                  = Flipped(DecoupledIO(new BasePredictorInput)) // TODO: Remove DecoupledIO
   // val out = DecoupledIO(new BasePredictorOutput)
   val out = Output(new BasePredictorOutput)
   // val flush_out = Valid(UInt(VAddrBits.W))
@@ -245,10 +246,11 @@ class BpuToFtqIO(implicit p: Parameters) extends XSBundle {
 }
 
 class PredictorIO(implicit p: Parameters) extends XSBundle {
-  val bpu_to_ftq   = new BpuToFtqIO()
-  val ftq_to_bpu   = Flipped(new FtqToBpuIO)
-  val ctrl         = Input(new BPUCtrl)
-  val reset_vector = Input(UInt(PAddrBits.W))
+  val bpu_to_ftq          = new BpuToFtqIO()
+  val ftq_to_bpu          = Flipped(new FtqToBpuIO)
+  val ctrl                = Input(new BPUCtrl)
+  val reset_vector        = Input(UInt(PAddrBits.W))
+  val target_use_sign_ext = Input(Bool())
 }
 
 class Predictor(implicit p: Parameters) extends XSModule with HasBPUConst with HasPerfEvents
@@ -389,6 +391,7 @@ class Predictor(implicit p: Parameters) extends XSModule with HasBPUConst with H
   predictors.io.in.valid               := s0_fire_dup(0)
   predictors.io.in.bits.s0_pc          := VecInit(s0_pc_dup.map(_(VAddrBits - 1, 0)))
   predictors.io.in.bits.s0_pc_guard    := VecInit(s0_pc_dup.map(_(VAddrBits)))
+  predictors.io.target_use_sign_ext    := io.target_use_sign_ext
   predictors.io.in.bits.ghist          := s0_ghist
   predictors.io.in.bits.folded_hist    := s0_folded_gh_dup
   predictors.io.in.bits.s1_folded_hist := s1_folded_gh_dup
diff --git a/src/main/scala/xiangshan/frontend/Composer.scala b/src/main/scala/xiangshan/frontend/Composer.scala
index 8e81fcd6ecf..52ab5c75e27 100644
--- a/src/main/scala/xiangshan/frontend/Composer.scala
+++ b/src/main/scala/xiangshan/frontend/Composer.scala
@@ -39,6 +39,7 @@ class Composer(implicit p: Parameters) extends BasePredictor with HasBPUConst wi
     c.io.in.valid               := io.in.valid
     c.io.in.bits.s0_pc          := io.in.bits.s0_pc
     c.io.in.bits.s0_pc_guard    := io.in.bits.s0_pc_guard
+    c.io.target_use_sign_ext    := io.target_use_sign_ext
     c.io.in.bits.folded_hist    := io.in.bits.folded_hist
     c.io.in.bits.s1_folded_hist := io.in.bits.s1_folded_hist
     c.io.in.bits.ghist          := io.in.bits.ghist
diff --git a/src/main/scala/xiangshan/frontend/Frontend.scala b/src/main/scala/xiangshan/frontend/Frontend.scala
index 1fbb1a14fef..6bd79babd1f 100644
--- a/src/main/scala/xiangshan/frontend/Frontend.scala
+++ b/src/main/scala/xiangshan/frontend/Frontend.scala
@@ -130,6 +130,11 @@ class FrontendInlinedImp(outer: FrontendInlined) extends LazyModuleImp(outer)
   // bpu ctrl
   bpu.io.ctrl         := csrCtrl.bp_ctrl
   bpu.io.reset_vector := io.reset_vector
+  bpu.io.target_use_sign_ext := Mux(
+    tlbCsr.priv.virt,
+    tlbCsr.vsatp.mode === 8.U || tlbCsr.vsatp.mode === 9.U,
+    tlbCsr.priv.imode =/= 3.U && (tlbCsr.satp.mode === 8.U || tlbCsr.satp.mode === 9.U)
+  )
 
   // pmp
   val PortNumber = ICacheParameters().PortNumber
diff --git a/src/main/scala/xiangshan/frontend/ITTAGE.scala b/src/main/scala/xiangshan/frontend/ITTAGE.scala
index 8dd499b279d..c2575a04a42 100644
--- a/src/main/scala/xiangshan/frontend/ITTAGE.scala
+++ b/src/main/scala/xiangshan/frontend/ITTAGE.scala
@@ -594,8 +594,14 @@ class ITTage(implicit p: Parameters) extends BaseITTage {
   }.reduce(_ | _)
 
   s2_tageTarget := Mux1H(Seq(
-    (provided && !(providerNull && altProvided), Cat(s2_pc_guard_dup(0), providerCatTarget)),
-    (altProvided && providerNull, Cat(s2_pc_guard_dup(0), altproviderCatTarget)),
+    (
+      provided && !(providerNull && altProvided),
+      Cat(Mux(io.target_use_sign_ext, providerCatTarget(VAddrBits - 1), 0.U(1.W)), providerCatTarget)
+    ),
+    (
+      altProvided && providerNull,
+      Cat(Mux(io.target_use_sign_ext, altproviderCatTarget(VAddrBits - 1), 0.U(1.W)), altproviderCatTarget)
+    ),
     (!provided, baseTarget)
   ))
   s2_provided          := provided
```
