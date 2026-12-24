# Commit Log
- Issue: #6720
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6720
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6720
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6720
- Changed files: 18
- Additions: 101
- Deletions: 74

## Files
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala`
- `src/main/scala/xiangshan/cache/mmu/TLB.scala`
- `src/main/scala/xiangshan/frontend/BPU.scala`
- `src/main/scala/xiangshan/frontend/Composer.scala`
- `src/main/scala/xiangshan/frontend/FTB.scala`
- `src/main/scala/xiangshan/frontend/FauFTB.scala`
- `src/main/scala/xiangshan/frontend/FrontendBundle.scala`
- `src/main/scala/xiangshan/frontend/IFU.scala`
- `src/main/scala/xiangshan/frontend/ITTAGE.scala`
- `src/main/scala/xiangshan/frontend/NewFtq.scala`
- `src/main/scala/xiangshan/frontend/newRAS.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala`
- `src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index abcf157c60d..5ac2852a117 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -94,7 +94,7 @@ class PredictorAnswer(implicit p: Parameters) extends XSBundle {
 
 class CfiUpdateInfo(implicit p: Parameters) extends XSBundle with HasBPUParameter {
   // from backend
-  val pc = UInt(VAddrBits.W)
+  val pc = UInt((VAddrBits + 1).W)
   // frontend -> backend -> frontend
   val pd = new PreDecodeInfo
   val ssp = UInt(log2Up(RasSize).W)
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index a65aba03b61..d0a38f62cb7 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -325,8 +325,7 @@ class CtrlBlockImp(
   val loadRedirectPcRead = pcMem.io.rdata(pcMemRdIndexes("redirect").head).startAddr + loadRedirectPcFtqOffset
 
   redirectGen.io.loadReplay.bits.cfiUpdate.pc := loadRedirectPcRead
-  val load_target = loadRedirectPcRead
-  redirectGen.io.loadReplay.bits.cfiUpdate.target := SignExt(load_target, VAddrBits + 1)
+  redirectGen.io.loadReplay.bits.cfiUpdate.target := loadRedirectPcRead
 
   redirectGen.io.robFlush := s1_robFlushRedirect
 
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
index a047a2766bb..8b8a759f1d6 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
@@ -61,7 +61,7 @@ class BranchUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg) {
       redirect.bits.cfiUpdate.taken := dataModule.io.taken
       redirect.bits.cfiUpdate.predTaken := dataModule.io.pred_taken
       redirect.bits.cfiUpdate.target := addModule.io.target
-      redirect.bits.cfiUpdate.pc := io.in.bits.data.pc.get
+      redirect.bits.cfiUpdate.pc := pcExtend(VAddrBits, 0)
       redirect.bits.cfiUpdate.backendIAF := false.B
       redirect.bits.cfiUpdate.backendIPF := false.B
       redirect.bits.cfiUpdate.backendIGPF := false.B
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
index c5b64dceae4..81be14dad5d 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
@@ -45,7 +45,7 @@ class JumpUnit(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg)
   redirect.cfiUpdate.predTaken := true.B
   redirect.cfiUpdate.taken := true.B
   redirect.cfiUpdate.target := jumpDataModule.io.target
-  redirect.cfiUpdate.pc := io.in.bits.data.pc.get
+  redirect.cfiUpdate.pc := pc(VAddrBits, 0)
   redirect.cfiUpdate.isMisPred := jumpDataModule.io.target(VAddrData().dataWidth - 1, 0) =/= jmpTarget || !predTaken
   redirect.cfiUpdate.backendIAF := io.instrAddrTransType.get.checkAccessFault(jumpDataModule.io.target)
   redirect.cfiUpdate.backendIPF := io.instrAddrTransType.get.checkPageFault(jumpDataModule.io.target)
diff --git a/src/main/scala/xiangshan/cache/mmu/TLB.scala b/src/main/scala/xiangshan/cache/mmu/TLB.scala
index d660979d327..03563450287 100644
--- a/src/main/scala/xiangshan/cache/mmu/TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/TLB.scala
@@ -222,16 +222,7 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
     val checkedVa = Seq(EffectiveVa(i), lastVa)
     val pf48 = VecInit(checkedVa.map(va => SignExt(va(47, 0), XLEN) =/= va)).asUInt
     val pf39 = VecInit(checkedVa.map(va => SignExt(va(38, 0), XLEN) =/= va)).asUInt
-    val gpf48 = VecInit(checkedVa.map(va => Mux(
-      // ITLB uses fullva SignExt-ed from 50bit pc,
-      // it can wrongly SignExt a canonical Sv48x4 address into a non-canonical one,
-      // so here we check if EffectiveVa(49) is 0:
-      //   if it is, then an pc overflow happened, a gpf should be raised.
-      //   otherwise, EffectiveVa(63..50) is SignExt-ed from EffectiveVa(49) and we should ignore it.
-      TlbCmd.isExec(req_in(i).bits.cmd),
-      va(XLEN - 1, 48 + 2) =/= 0.U && va(48 + 2 - 1) === 0.U,
-      va(XLEN - 1, 48 + 2) =/= 0.U,
-    ))).asUInt
+    val gpf48 = VecInit(checkedVa.map(va => va(XLEN - 1, 48 + 2) =/= 0.U)).asUInt
     val gpf39 = VecInit(checkedVa.map(va => va(XLEN - 1, 39 + 2) =/= 0.U)).asUInt
     val af = VecInit(checkedVa.map(va => va(XLEN - 1, PAddrBits) =/= 0.U)).asUInt
     when (req(i).valid && req(i).bits.checkfullva) {
diff --git a/src/main/scala/xiangshan/frontend/BPU.scala b/src/main/scala/xiangshan/frontend/BPU.scala
index 68447bd345d..79f1befad9a 100644
--- a/src/main/scala/xiangshan/frontend/BPU.scala
+++ b/src/main/scala/xiangshan/frontend/BPU.scala
@@ -108,9 +108,15 @@ trait BPUUtils extends HasXSParameter {
   }
 
   def getFallThroughAddr(start: UInt, carry: Bool, pft: UInt) = {
-    val higher = SignExt(start, VAddrBits + 1)
-      .head(VAddrBits + 1 - log2Ceil(PredictWidth) - instOffsetBits)
-    Cat(Mux(carry, higher + 1.U, higher), pft, 0.U(instOffsetBits.W))
+    require(start.getWidth == VAddrBits + 1)
+    val lowBits = log2Ceil(PredictWidth) + instOffsetBits
+    val base    = Cat(start(VAddrBits, lowBits), pft, 0.U(instOffsetBits.W))
+    val carryOffset = Mux(
+      carry,
+      (1 << lowBits).U((VAddrBits + 1).W),
+      0.U((VAddrBits + 1).W)
+    )
+    (base +& carryOffset)(VAddrBits, 0)
   }
 
   def foldTag(tag: UInt, l: Int): UInt = {
@@ -123,7 +129,8 @@ trait BPUUtils extends HasXSParameter {
 class BasePredictorInput(implicit p: Parameters) extends XSBundle with HasBPUConst {
   def nInputs = 1
 
-  val s0_pc = Vec(numDup, UInt(VAddrBits.W))
+  val s0_pc       = Vec(numDup, UInt(VAddrBits.W))
+  val s0_pc_guard = Vec(numDup, Bool())
 
   val folded_hist    = Vec(numDup, new AllFoldedHistories(foldedGHistInfos))
   val s1_folded_hist = Vec(numDup, new AllFoldedHistories(foldedGHistInfos))
@@ -207,9 +214,20 @@ abstract class BasePredictor(implicit p: Parameters) extends XSModule
     SegmentedAddrNext(s2_pc, s2_fire, Some("s3_pc"))
   }
 
-  io.out.s1.pc := s1_pc_dup.map(SignExt(_, VAddrBits + 1))
-  io.out.s2.pc := s2_pc_dup.map(pc => SignExt(pc.getAddr(), VAddrBits + 1))
-  io.out.s3.pc := s3_pc_dup.map(pc => SignExt(pc.getAddr(), VAddrBits + 1))
+  val s0_pc_guard_dup = WireInit(io.in.bits.s0_pc_guard)
+  val s1_pc_guard_dup = s0_pc_guard_dup.zip(io.s0_fire).map { case (guard, fire) =>
+    RegEnable(guard, false.B, fire)
+  }
+  val s2_pc_guard_dup = s1_pc_guard_dup.zip(io.s1_fire).map { case (guard, fire) =>
+    RegEnable(guard, false.B, fire)
+  }
+  val s3_pc_guard_dup = s2_pc_guard_dup.zip(io.s2_fire).map { case (guard, fire) =>
+    RegEnable(guard, false.B, fire)
+  }
+
+  io.out.s1.pc := s1_pc_dup.zip(s1_pc_guard_dup).map { case (pc, guard) => Cat(guard, pc) }
+  io.out.s2.pc := s2_pc_dup.zip(s2_pc_guard_dup).map { case (pc, guard) => Cat(guard, pc.getAddr()) }
+  io.out.s3.pc := s3_pc_dup.zip(s3_pc_guard_dup).map { case (pc, guard) => Cat(guard, pc.getAddr()) }
 
   val perfEvents: Seq[(String, UInt)] = Seq()
 
@@ -369,7 +387,8 @@ class Predictor(implicit p: Parameters) extends XSModule with HasBPUConst with H
 
   // predictors.io := DontCare
   predictors.io.in.valid               := s0_fire_dup(0)
-  predictors.io.in.bits.s0_pc          := s0_pc_dup
+  predictors.io.in.bits.s0_pc          := VecInit(s0_pc_dup.map(_(VAddrBits - 1, 0)))
+  predictors.io.in.bits.s0_pc_guard    := VecInit(s0_pc_dup.map(_(VAddrBits)))
   predictors.io.in.bits.ghist          := s0_ghist
   predictors.io.in.bits.folded_hist    := s0_folded_gh_dup
   predictors.io.in.bits.s1_folded_hist := s1_folded_gh_dup
@@ -918,6 +937,11 @@ class Predictor(implicit p: Parameters) extends XSModule with HasBPUConst with H
     io.ftq_to_bpu.update.valid,
     Some("predictors_io_update_pc")
   ).getAddr()
+  predictors.io.update.bits.pcGuard := RegEnable(
+    io.ftq_to_bpu.update.bits.pcGuard,
+    false.B,
+    io.ftq_to_bpu.update.valid
+  )
 
   val redirect_dup = do_redirect_dup.map(_.bits)
   predictors.io.redirect := do_redirect_dup(0)
diff --git a/src/main/scala/xiangshan/frontend/Composer.scala b/src/main/scala/xiangshan/frontend/Composer.scala
index ed21c0b604c..8e81fcd6ecf 100644
--- a/src/main/scala/xiangshan/frontend/Composer.scala
+++ b/src/main/scala/xiangshan/frontend/Composer.scala
@@ -38,6 +38,7 @@ class Composer(implicit p: Parameters) extends BasePredictor with HasBPUConst wi
     c.io.reset_vector           := io.reset_vector
     c.io.in.valid               := io.in.valid
     c.io.in.bits.s0_pc          := io.in.bits.s0_pc
+    c.io.in.bits.s0_pc_guard    := io.in.bits.s0_pc_guard
     c.io.in.bits.folded_hist    := io.in.bits.folded_hist
     c.io.in.bits.s1_folded_hist := io.in.bits.s1_folded_hist
     c.io.in.bits.ghist          := io.in.bits.ghist
diff --git a/src/main/scala/xiangshan/frontend/FTB.scala b/src/main/scala/xiangshan/frontend/FTB.scala
index 19eb4c98cc7..9be8cc81865 100644
--- a/src/main/scala/xiangshan/frontend/FTB.scala
+++ b/src/main/scala/xiangshan/frontend/FTB.scala
@@ -73,16 +73,18 @@ class FtbSlot(val offsetLen: Int, val subOffsetLen: Option[Int] = None)(implicit
 
   def getTarget(pc: UInt, last_stage: Option[Tuple2[UInt, Bool]] = None) = {
     def getTarget(offLen: Int)(pc: UInt, lower: UInt, stat: UInt, last_stage: Option[Tuple2[UInt, Bool]] = None) = {
-      val h                = pc(VAddrBits - 1, offLen + 1)
-      val higher           = Wire(UInt((VAddrBits - offLen - 1).W))
-      val higher_plus_one  = Wire(UInt((VAddrBits - offLen - 1).W))
-      val higher_minus_one = Wire(UInt((VAddrBits - offLen - 1).W))
+      val addrWidth        = pc.getWidth
+      val h                = pc(addrWidth - 1, offLen + 1)
+      val higher           = Wire(UInt((addrWidth - offLen - 1).W))
+      val higher_plus_one  = Wire(UInt((addrWidth - offLen - 1).W))
+      val higher_minus_one = Wire(UInt((addrWidth - offLen - 1).W))
 
       // Switch between previous stage pc and current stage pc
       // Give flexibility for timing
       if (last_stage.isDefined) {
-        val last_stage_pc   = last_stage.get._1
-        val last_stage_pc_h = last_stage_pc(VAddrBits - 1, offLen + 1)
+        val last_stage_pc = last_stage.get._1
+        require(last_stage_pc.getWidth == addrWidth)
+        val last_stage_pc_h = last_stage_pc(addrWidth - 1, offLen + 1)
         val stage_en        = last_stage.get._2
         higher           := RegEnable(last_stage_pc_h, stage_en)
         higher_plus_one  := RegEnable(last_stage_pc_h + 1.U, stage_en)
@@ -102,7 +104,7 @@ class FtbSlot(val offsetLen: Int, val subOffsetLen: Option[Int] = None)(implicit
           lower(offLen - 1, 0),
           0.U(1.W)
         )
-      require(target.getWidth == VAddrBits)
+      require(target.getWidth == addrWidth)
       require(offLen != 0)
       target
     }
@@ -218,21 +220,23 @@ class FTBEntry(implicit p: Parameters) extends FTBEntry_part with FTBParams with
     and the high bits last_stage_pc_middle that need to be added and subtracted from each other,
     and then concatenate them according to the carry situation to obtain brtarget and jmptarget
      */
-    val h_br                  = pc(VAddrBits - 1, BR_OFFSET_LEN + 1)
-    val higher_br             = Wire(UInt((VAddrBits - BR_OFFSET_LEN - 1).W))
-    val higher_plus_one_br    = Wire(UInt((VAddrBits - BR_OFFSET_LEN - 1).W))
-    val higher_minus_one_br   = Wire(UInt((VAddrBits - BR_OFFSET_LEN - 1).W))
-    val h_tail                = pc(VAddrBits - 1, JMP_OFFSET_LEN + 1)
-    val higher_tail           = Wire(UInt((VAddrBits - JMP_OFFSET_LEN - 1).W))
-    val higher_plus_one_tail  = Wire(UInt((VAddrBits - JMP_OFFSET_LEN - 1).W))
-    val higher_minus_one_tail = Wire(UInt((VAddrBits - JMP_OFFSET_LEN - 1).W))
+    val addrWidth             = pc.getWidth
+    val h_br                  = pc(addrWidth - 1, BR_OFFSET_LEN + 1)
+    val higher_br             = Wire(UInt((addrWidth - BR_OFFSET_LEN - 1).W))
+    val higher_plus_one_br    = Wire(UInt((addrWidth - BR_OFFSET_LEN - 1).W))
+    val higher_minus_one_br   = Wire(UInt((addrWidth - BR_OFFSET_LEN - 1).W))
+    val h_tail                = pc(addrWidth - 1, JMP_OFFSET_LEN + 1)
+    val higher_tail           = Wire(UInt((addrWidth - JMP_OFFSET_LEN - 1).W))
+    val higher_plus_one_tail  = Wire(UInt((addrWidth - JMP_OFFSET_LEN - 1).W))
+    val higher_minus_one_tail = Wire(UInt((addrWidth - JMP_OFFSET_LEN - 1).W))
     if (last_stage.isDefined) {
-      val last_stage_pc                  = last_stage.get._1
+      val last_stage_pc = last_stage.get._1
+      require(last_stage_pc.getWidth == addrWidth)
       val stage_en                       = last_stage.get._2
-      val last_stage_pc_higher           = RegEnable(last_stage_pc(VAddrBits - 1, JMP_OFFSET_LEN + 1), stage_en)
+      val last_stage_pc_higher           = RegEnable(last_stage_pc(addrWidth - 1, JMP_OFFSET_LEN + 1), stage_en)
       val last_stage_pc_middle           = RegEnable(last_stage_pc(JMP_OFFSET_LEN, BR_OFFSET_LEN + 1), stage_en)
-      val last_stage_pc_higher_plus_one  = RegEnable(last_stage_pc(VAddrBits - 1, JMP_OFFSET_LEN + 1) + 1.U, stage_en)
-      val last_stage_pc_higher_minus_one = RegEnable(last_stage_pc(VAddrBits - 1, JMP_OFFSET_LEN + 1) - 1.U, stage_en)
+      val last_stage_pc_higher_plus_one  = RegEnable(last_stage_pc(addrWidth - 1, JMP_OFFSET_LEN + 1) + 1.U, stage_en)
+      val last_stage_pc_higher_minus_one = RegEnable(last_stage_pc(addrWidth - 1, JMP_OFFSET_LEN + 1) - 1.U, stage_en)
       val last_stage_pc_middle_plus_one =
         RegEnable(Cat(0.U(1.W), last_stage_pc(JMP_OFFSET_LEN, BR_OFFSET_LEN + 1)) + 1.U, stage_en)
       val last_stage_pc_middle_minus_one =
@@ -272,7 +276,7 @@ class FTBEntry(implicit p: Parameters) extends FTBEntry_part with FTBParams with
         0.U(1.W)
       )
     ))
-    val tail_target = Wire(UInt(VAddrBits.W))
+    val tail_target = Wire(UInt(addrWidth.W))
     if (tailSlot.subOffsetLen.isDefined) {
       tail_target := Mux(
         tailSlot.sharing,
@@ -307,8 +311,8 @@ class FTBEntry(implicit p: Parameters) extends FTBEntry_part with FTBParams with
       )
     }
 
-    br_slots_targets.map(t => require(t.getWidth == VAddrBits))
-    require(tail_target.getWidth == VAddrBits)
+    br_slots_targets.map(t => require(t.getWidth == addrWidth))
+    require(tail_target.getWidth == addrWidth)
     val targets = VecInit(br_slots_targets :+ tail_target)
     targets
   }
@@ -789,9 +793,9 @@ class FTB(implicit p: Parameters) extends BasePredictor with FTBParams with BPUU
   ) {
     full_pred.fromFtbEntry(
       s2_ftb_entry,
-      s2_pc.getAddr(),
+      Cat(s2_pc_guard_dup(0), s2_pc.getAddr()),
       // Previous stage meta for better timing
-      Some(s1_pc, s1_fire),
+      Some(Cat(s1_pc_guard_dup(0), s1_pc), s1_fire),
       Some(s1_read_resp, s1_fire)
     )
   }
@@ -802,7 +806,11 @@ class FTB(implicit p: Parameters) extends BasePredictor with FTBParams with BPUU
     full_pred & s3_ftb_entry & s3_pc & s2_pc & s2_fire <-
       io.out.s3.full_pred zip s3_ftb_entry_dup zip s3_pc_dup zip s2_pc_dup zip io.s2_fire
   )
-    full_pred.fromFtbEntry(s3_ftb_entry, s3_pc.getAddr(), Some((s2_pc.getAddr(), s2_fire)))
+    full_pred.fromFtbEntry(
+      s3_ftb_entry,
+      Cat(s3_pc_guard_dup(0), s3_pc.getAddr()),
+      Some((Cat(s2_pc_guard_dup(0), s2_pc.getAddr()), s2_fire))
+    )
 
   // Overwrite the fallThroughErr value
   io.out.s3.full_pred.zipWithIndex.map { case (fp, i) => fp.fallThroughErr := real_s3_fallThroughErr_dup(i) }
@@ -843,8 +851,9 @@ class FTB(implicit p: Parameters) extends BasePredictor with FTBParams with BPUU
   val u_meta  = update.meta.asTypeOf(new FTBMeta)
   val u_valid = update_valid && !update.old_entry && !s0_close_ftb_req
 
-  val (_, delay2_pc)    = DelayNWithValid(update_pc, u_valid, 2)
-  val (_, delay2_entry) = DelayNWithValid(update.ftb_entry, u_valid, 2)
+  val (_, delay2_pc)       = DelayNWithValid(update_pc, u_valid, 2)
+  val (_, delay2_pc_guard) = DelayNWithValid(io.update.bits.pcGuard, u_valid, 2)
+  val (_, delay2_entry)    = DelayNWithValid(update.ftb_entry, u_valid, 2)
 
   val update_now       = u_valid && u_meta.hit
   val update_need_read = u_valid && !u_meta.hit
@@ -858,8 +867,9 @@ class FTB(implicit p: Parameters) extends BasePredictor with FTBParams with BPUU
   ftb_write.entry := Mux(update_now, update.ftb_entry, delay2_entry)
   ftb_write.tag   := ftbAddr.getTag(Mux(update_now, update_pc, delay2_pc))(tagLength - 1, 0)
 
-  val write_valid = (update_now || DelayN(u_valid && !u_meta.hit, 2)) && !update_need_read
-  val write_pc    = Mux(update_now, update_pc, delay2_pc)
+  val write_valid         = (update_now || DelayN(u_valid && !u_meta.hit, 2)) && !update_need_read
+  val write_pc            = Mux(update_now, update_pc, delay2_pc)
+  val write_pc_with_guard = Cat(Mux(update_now, io.update.bits.pcGuard, delay2_pc_guard), write_pc)
 
   ftbBank.io.update_write_data.valid := write_valid
   ftbBank.io.update_write_data.bits  := ftb_write
@@ -877,10 +887,10 @@ class FTB(implicit p: Parameters) extends BasePredictor with FTBParams with BPUU
   ftbBank.io.update_access := u_valid && !u_meta.hit
   ftbBank.io.s1_fire       := io.s1_fire(0)
 
-  val ftb_write_fallThrough = ftb_write.entry.getFallThrough(write_pc)
+  val ftb_write_fallThrough = ftb_write.entry.getFallThrough(write_pc_with_guard)
   when(write_valid) {
     assert(
-      SignExt(write_pc, VAddrBits + 1) + (FetchWidth * 4).U >= ftb_write_fallThrough,
+      write_pc_with_guard + (FetchWidth * 4).U >= ftb_write_fallThrough,
       s"FTB write_entry fallThrough address error!"
     )
   }
diff --git a/src/main/scala/xiangshan/frontend/FauFTB.scala b/src/main/scala/xiangshan/frontend/FauFTB.scala
index 949cfe7d984..ba02761414f 100644
--- a/src/main/scala/xiangshan/frontend/FauFTB.scala
+++ b/src/main/scala/xiangshan/frontend/FauFTB.scala
@@ -102,7 +102,7 @@ class FauFTB(implicit p: Parameters) extends BasePredictor with FauFTBParams {
   for (c & fp & e <- ctrs zip s1_possible_full_preds zip s1_all_entries) {
     fp.hit      := DontCare
     fp.multiHit := false.B
-    fp.fromFtbEntry(e, s1_pc_dup(0))
+    fp.fromFtbEntry(e, Cat(s1_pc_guard_dup(0), s1_pc_dup(0)))
     for (i <- 0 until numBr) {
       fp.br_taken_mask(i) := c(i)(1) || e.strong_bias(i)
     }
@@ -175,11 +175,11 @@ class FauFTB(implicit p: Parameters) extends BasePredictor with FauFTBParams {
   }
 
   // Illegal check for FTB entry writing
-  val uftb_write_pc          = RegEnable(u_pc, u_valid)
+  val uftb_write_pc          = RegEnable(Cat(io.update.bits.pcGuard, u_pc), u_valid)
   val uftb_write_fallThrough = u_s1_ftb_entry.getFallThrough(uftb_write_pc)
   when(u_s1_valid && u_s1_hit) {
     assert(
-      SignExt(uftb_write_pc, VAddrBits + 1) + (FetchWidth * 4).U >= uftb_write_fallThrough,
+      uftb_write_pc + (FetchWidth * 4).U >= uftb_write_fallThrough,
       s"FauFTB write entry fallThrough address error!"
     )
   }
diff --git a/src/main/scala/xiangshan/frontend/FrontendBundle.scala b/src/main/scala/xiangshan/frontend/FrontendBundle.scala
index 3408696d74a..eb877e79e56 100644
--- a/src/main/scala/xiangshan/frontend/FrontendBundle.scala
+++ b/src/main/scala/xiangshan/frontend/FrontendBundle.scala
@@ -92,7 +92,7 @@ class FtqToICacheRequestBundle(implicit p: Parameters) extends XSBundle with Has
 }
 
 class PredecodeWritebackBundle(implicit p: Parameters) extends XSBundle {
-  val pc         = Vec(PredictWidth, UInt(VAddrBits.W))
+  val pc         = Vec(PredictWidth, UInt((VAddrBits + 1).W))
   val pd         = Vec(PredictWidth, new PreDecodeInfo) // TODO: redefine Predecode
   val ftqIdx     = new FtqPtr
   val ftqOffset  = UInt(log2Ceil(PredictWidth).W)
@@ -651,7 +651,7 @@ class FullBranchPrediction(val isNotS3: Boolean)(implicit p: Parameters) extends
   ) = {
     slot_valids := entry.brSlots.map(_.valid) :+ entry.tailSlot.valid
     // Keep FTB target generation at VAddrBits and extend only when entering the full prediction path.
-    targets              := VecInit(entry.getTargetVec(pc, last_stage_pc).map(SignExt(_, VAddrBits + 1)))
+    targets              := entry.getTargetVec(pc, last_stage_pc)
     jalr_target          := targets.last
     offsets              := entry.getOffsetVec
     is_jal               := entry.tailSlot.valid && entry.isJal
@@ -667,7 +667,7 @@ class FullBranchPrediction(val isNotS3: Boolean)(implicit p: Parameters) extends
     fallThroughErr := startLower >= endLowerwithCarry || endLowerwithCarry > (startLower + PredictWidth.U)
     fallThroughAddr := Mux(
       fallThroughErr,
-      SignExt(pc, VAddrBits + 1) + (FetchWidth * 4).U,
+      pc + (FetchWidth * 4).U,
       entry.getFallThrough(pc, last_stage_entry)
     )
   }
@@ -754,6 +754,7 @@ class BpuToFtqBundle(implicit p: Parameters) extends BranchPredictionResp {}
 
 class BranchPredictionUpdate(implicit p: Parameters) extends XSBundle with HasBPUConst {
   val pc        = UInt(VAddrBits.W)
+  val pcGuard   = Bool()
   val spec_info = new SpeculativeInfo
   val ftb_entry = new FTBEntry()
 
diff --git a/src/main/scala/xiangshan/frontend/IFU.scala b/src/main/scala/xiangshan/frontend/IFU.scala
index 04698bb7fef..7a771ac5e49 100644
--- a/src/main/scala/xiangshan/frontend/IFU.scala
+++ b/src/main/scala/xiangshan/frontend/IFU.scala
@@ -1104,8 +1104,8 @@ class NewIFU(implicit p: Parameters) extends XSModule
   val wb_instr_range         = RegEnable(io.toIbuffer.bits.enqEnable, wb_enable)
 
   val wb_pc_lower_result = RegEnable(f3_pc_lower_result, wb_enable)
-  val wb_pc_high         = RegEnable(f3_pc_high(VAddrBits - PcCutPoint - 1, 0), wb_enable)
-  val wb_pc_high_plus1   = RegEnable(f3_pc_high_plus1(VAddrBits - PcCutPoint - 1, 0), wb_enable)
+  val wb_pc_high         = RegEnable(f3_pc_high, wb_enable)
+  val wb_pc_high_plus1   = RegEnable(f3_pc_high_plus1, wb_enable)
   val wb_pc              = CatPC(wb_pc_lower_result, wb_pc_high, wb_pc_high_plus1)
 
   // val wb_pc             = RegEnable(f3_pc, wb_enable)
diff --git a/src/main/scala/xiangshan/frontend/ITTAGE.scala b/src/main/scala/xiangshan/frontend/ITTAGE.scala
index cd86fe3aa51..8dd499b279d 100644
--- a/src/main/scala/xiangshan/frontend/ITTAGE.scala
+++ b/src/main/scala/xiangshan/frontend/ITTAGE.scala
@@ -443,7 +443,7 @@ class ITTage(implicit p: Parameters) extends BaseITTage {
   val debug_pc_s2 = RegEnable(debug_pc_s1, io.s1_fire(3))
   val debug_pc_s3 = RegEnable(debug_pc_s2, io.s2_fire(3))
 
-  val s2_tageTarget        = Wire(UInt(VAddrBits.W))
+  val s2_tageTarget        = Wire(UInt((VAddrBits + 1).W))
   val s2_providerTarget    = Wire(UInt(VAddrBits.W))
   val s2_altProviderTarget = Wire(UInt(VAddrBits.W))
   val s2_provided          = Wire(Bool())
@@ -594,9 +594,9 @@ class ITTage(implicit p: Parameters) extends BaseITTage {
   }.reduce(_ | _)
 
   s2_tageTarget := Mux1H(Seq(
-    (provided && !(providerNull && altProvided), providerCatTarget),
-    (altProvided && providerNull, altproviderCatTarget),
-    (!provided, baseTarget(VAddrBits - 1, 0))
+    (provided && !(providerNull && altProvided), Cat(s2_pc_guard_dup(0), providerCatTarget)),
+    (altProvided && providerNull, Cat(s2_pc_guard_dup(0), altproviderCatTarget)),
+    (!provided, baseTarget)
   ))
   s2_provided          := provided
   s2_provider          := providerInfo.tableIdx
@@ -614,7 +614,7 @@ class ITTage(implicit p: Parameters) extends BaseITTage {
     fp & s3_tageTarget <-
       io.out.s3.full_pred zip s3_tageTarget_dup
   )
-    yield fp.jalr_target := SignExt(s3_tageTarget, VAddrBits + 1)
+    yield fp.jalr_target := s3_tageTarget
 
   resp_meta.provider.valid    := s3_provided
   resp_meta.provider.bits     := s3_provider
diff --git a/src/main/scala/xiangshan/frontend/NewFtq.scala b/src/main/scala/xiangshan/frontend/NewFtq.scala
index 3b33401352c..5c972cc6f53 100644
--- a/src/main/scala/xiangshan/frontend/NewFtq.scala
+++ b/src/main/scala/xiangshan/frontend/NewFtq.scala
@@ -1478,6 +1478,7 @@ class Ftq(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHelpe
   val update = io.toBpu.update.bits
   update.false_hit   := commit_hit === h_false_hit
   update.pc          := commit_pc_bundle.startAddr(VAddrBits - 1, 0)
+  update.pcGuard     := commit_pc_bundle.startAddr(VAddrBits)
   update.meta        := commit_meta
   update.cfi_idx     := commit_cfi
   update.full_target := commit_target(VAddrBits - 1, 0)
@@ -1669,7 +1670,7 @@ class Ftq(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHelpe
   val ftb_modified_entry_strong_bias          = ftb_modified_entry && ftbEntryGen.is_strong_bias_modified
 
   def getFtbEntryLen(pc: UInt, entry: FTBEntry) = (entry.getFallThrough(pc) - pc) >> instOffsetBits
-  val gen_ftb_entry_len = getFtbEntryLen(update.pc, ftbEntryGen.new_entry)
+  val gen_ftb_entry_len = getFtbEntryLen(commit_pc_bundle.startAddr, ftbEntryGen.new_entry)
   XSPerfHistogram("ftb_init_entry_len", gen_ftb_entry_len, ftb_new_entry, 0, PredictWidth + 1, 1)
   XSPerfHistogram("ftb_modified_entry_len", gen_ftb_entry_len, ftb_modified_entry, 0, PredictWidth + 1, 1)
   val s3_ftb_entry_len = getFtbEntryLen(from_bpu.s3.pc(0), from_bpu.last_stage_ftb_entry)
diff --git a/src/main/scala/xiangshan/frontend/newRAS.scala b/src/main/scala/xiangshan/frontend/newRAS.scala
index 6a7dd0d3ef8..9cec75d8bf1 100644
--- a/src/main/scala/xiangshan/frontend/newRAS.scala
+++ b/src/main/scala/xiangshan/frontend/newRAS.scala
@@ -723,7 +723,7 @@ class RAS(implicit p: Parameters) extends BasePredictor with HasCircularQueuePtr
   stack.redirect_meta_TOSW := recover_cfi.TOSW
   stack.redirect_meta_TOSR := recover_cfi.TOSR
   stack.redirect_meta_NOS  := recover_cfi.NOS
-  stack.redirect_callAddr  := SignExt(recover_cfi.pc, VAddrBits + 1) + Mux(recover_cfi.pd.isRVC, 2.U, 4.U)
+  stack.redirect_callAddr  := recover_cfi.pc + Mux(recover_cfi.pd.isRVC, 2.U, 4.U)
 
   val updateValid = RegNext(io.update.valid, init = false.B)
   val update      = Wire(new BranchPredictionUpdate)
@@ -742,7 +742,7 @@ class RAS(implicit p: Parameters) extends BasePredictor with HasCircularQueuePtr
   stack.commit_valid      := updateValid
   stack.commit_push_valid := updateValid && update.is_call_taken
   stack.commit_pop_valid  := updateValid && update.is_ret_taken
-  stack.commit_push_addr := update.ftb_entry.getFallThrough(update_pc) + Mux(
+  stack.commit_push_addr := update.ftb_entry.getFallThrough(Cat(io.update.bits.pcGuard, update_pc)) + Mux(
     update.ftb_entry.last_may_be_rvi_call,
     2.U,
     0.U
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala
index a6551135052..fee8ddd7740 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala
@@ -355,7 +355,7 @@ class LoadQueueRAW(implicit p: Parameters) extends XSModule
     redirect.bits.stFtqOffset := stFtqOffset(i)
     redirect.bits.satpFlush   := false.B
     redirect.bits.level       := RedirectLevel.flush
-    redirect.bits.cfiUpdate.target := SignExt(rollbackLqWb(i).bits.pc, VAddrBits + 1)
+    redirect.bits.cfiUpdate.target := DontCare
     redirect.bits.debug_runahead_checkpoint_id := rollbackLqWb(i).bits.debugInfo.runahead_checkpoint_id
     redirect
   })
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
index 444db8f706a..18ceaf85d79 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
@@ -572,7 +572,7 @@ class LoadQueueUncache(implicit p: Parameters) extends XSModule
     redirect.bits.ftqOffset   := reqSelUops(i).ftqOffset
     redirect.bits.level       := RedirectLevel.flush
     redirect.bits.satpFlush   := false.B
-    redirect.bits.cfiUpdate.target := SignExt(reqSelUops(i).pc, VAddrBits + 1) // TODO: check if need pc
+    redirect.bits.cfiUpdate.target := DontCare
     redirect.bits.debug_runahead_checkpoint_id := reqSelUops(i).debugInfo.runahead_checkpoint_id
     redirect
   })
diff --git a/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala b/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala
index bf712dfa791..fdc5c3fd0c5 100644
--- a/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala
@@ -1214,7 +1214,7 @@ class HybridUnit(implicit p: Parameters) extends XSModule
   io.ldu_io.rollback.bits.ftqOffset   := s3_out.bits.uop.ftqOffset
   io.ldu_io.rollback.bits.satpFlush   := false.B
   io.ldu_io.rollback.bits.level       := Mux(s3_rep_frm_fetch, RedirectLevel.flush, RedirectLevel.flushAfter)
-  io.ldu_io.rollback.bits.cfiUpdate.target := SignExt(s3_out.bits.uop.pc, VAddrBits + 1)
+  io.ldu_io.rollback.bits.cfiUpdate.target := DontCare
   io.ldu_io.rollback.bits.debug_runahead_checkpoint_id := s3_out.bits.uop.debugInfo.runahead_checkpoint_id
   /* <------- DANGEROUS: Don't change sequence here ! -------> */
   io.ldu_io.lsq.ldin.bits.uop := s3_out.bits.uop
diff --git a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
index aed49c5b28a..5e308d37298 100644
--- a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
@@ -1694,7 +1694,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   io.rollback.bits.ftqOffset   := s3_out.bits.uop.ftqOffset
   io.rollback.bits.satpFlush   := false.B
   io.rollback.bits.level       := Mux(s3_rep_frm_fetch || s3_frm_mis_flush, RedirectLevel.flush, RedirectLevel.flushAfter)
-  io.rollback.bits.cfiUpdate.target := SignExt(s3_out.bits.uop.pc, VAddrBits + 1)
+  io.rollback.bits.cfiUpdate.target := DontCare
   io.rollback.bits.debug_runahead_checkpoint_id := s3_out.bits.uop.debugInfo.runahead_checkpoint_id
   /* <------- DANGEROUS: Don't change sequence here ! -------> */
```
