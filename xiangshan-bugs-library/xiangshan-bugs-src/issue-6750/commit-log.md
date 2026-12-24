# Commit Log
- Issue: #6750
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6750
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6750
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6750
- Changed files: 2
- Additions: 33
- Deletions: 19

## Files
- `src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtb.scala`
- `src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtb.scala b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtb.scala
index 2491f7a4f3c..c839276709a 100644
--- a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtb.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtb.scala
@@ -147,7 +147,7 @@ class MainBtb(implicit p: Parameters) extends BasePredictor with HasMainBtbParam
     b.io.write.req.bits.needWrite     := t1_writeAlignBankMask(i)
     b.io.write.req.bits.startPc       := t1_startPcVec(i)
     b.io.write.req.bits.branches      := t1_train.branches
-    b.io.write.req.bits.meta          := VecInit(t1_meta.entries(i).take(NumWay))
+    b.io.write.req.bits.meta          := t1_meta.entries(i)
     b.io.write.req.bits.posHigherBits := t1_posBitsHigherVec(i)
     // see comments in MainBtbAlignBank.scala
     b.io.write.req.bits.mispredictInfo := t1_mispredictInfo
diff --git a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
index eb2c6f44002..296c3651483 100644
--- a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
@@ -60,8 +60,8 @@ class MainBtbAlignBank(
         // similar to Read.Req.startPc, calculated in MainBtb top
         val startPc:  Pc                     = new Pc
         val branches: Vec[Valid[BranchInfo]] = Vec(ResolveEntryBranchNumber, Valid(new BranchInfo))
-        // Training only requires SRAM meta; VBTB will re-read it
-        val meta:          Vec[MainBtbMetaEntry] = Vec(NumWay, new MainBtbMetaEntry)
+        // SRAM metadata followed by the VBTB entry actually exposed during prediction.
+        val meta:          Vec[MainBtbMetaEntry] = Vec(NumWay + 1, new MainBtbMetaEntry)
         val posHigherBits: UInt                  = UInt(AlignBankIdxLen.W)
         // mispredictBranch is actually Mux1H(branches.map(b => b.valid && b.mispredict), b.bits),
         // but we still pass it through a port anyway,
@@ -235,7 +235,8 @@ class MainBtbAlignBank(
   private val t1_needWrite        = w.req.bits.needWrite
   private val t1_startPc          = w.req.bits.startPc
   private val t1_branches         = w.req.bits.branches
-  private val t1_meta             = w.req.bits.meta
+  private val t1_meta             = w.req.bits.meta.take(NumWay)
+  private val t1_vbtbMeta         = w.req.bits.meta.last
   private val t1_posHigherBits    = w.req.bits.posHigherBits
   private val t1_mispredictInfo   = w.req.bits.mispredictInfo
   private val t1_setIdx           = getSetIndex(t1_startPc)
@@ -262,16 +263,28 @@ class MainBtbAlignBank(
   )
   private val t1_vbtbHit = t1_vbtbHitMask.orR
 
-  // Write entry only when there's a mispredict, and if:
-  private val t1_entryNeedWrite = t1_needWrite && !t1_vbtbHit && t1_mispredictInfo.valid && (
-    // 1. not hit, always write a new entry, use mbtb replacer's victim way.
-    !t1_hit ||
-      // 2. hit, do write only if:
-      //   a. it's an OtherIndirect-type branch (to update target and play the role of Ittage's base table).
-      t1_mispredictInfo.bits.attribute.needIttage ||
-      //   b. attribute changed, probably indicating a software self-modification.
-      t1_mispredictInfo.bits.attribute =/= Mux1H(t1_hitMask, t1_meta.map(_.attribute))
-  )
+  // A resident VBTB entry may have been hidden by an earlier-position entry.
+  // Only repair in place if this branch was actually exposed during prediction
+  // and is still resident; otherwise let the mispredict allocate in MainBtb.
+  private val t1_vbtbPredHit      = t1_vbtbMeta.hit(t1_mispredictInfo.bits)
+  private val t1_vbtbTrainInPlace = t1_vbtbHit && t1_vbtbPredHit
+
+  // A not-taken conditional resolve carries the sequential next PC, not the
+  // branch target. Train its counters without rewriting the entry payload.
+  // Keep non-conditional updates enabled so IFU can invalidate false BTB hits
+  // with attribute=None and taken=false.
+  private val t1_canWriteEntry = !t1_mispredictInfo.bits.attribute.isConditional || t1_mispredictInfo.bits.taken
+
+  private val t1_entryNeedWrite = t1_needWrite && !t1_vbtbTrainInPlace &&
+    t1_mispredictInfo.valid && t1_canWriteEntry && (
+      // 1. not hit, always write a new entry, use mbtb replacer's victim way.
+      !t1_hit ||
+        // 2. hit, do write only if:
+        //   a. it's an OtherIndirect-type branch (to update target and play the role of Ittage's base table).
+        t1_mispredictInfo.bits.attribute.needIttage ||
+        //   b. attribute changed, probably indicating a software self-modification.
+        t1_mispredictInfo.bits.attribute =/= Mux1H(t1_hitMask, t1_meta.map(_.attribute))
+    )
   // Use hit wayMask if hit, else use replacer's victim way
   private val t1_entryWayMask = Mux(t1_hit, t1_hitMask, t1_victimMask)
 
@@ -293,11 +306,12 @@ class MainBtbAlignBank(
     b.io.writeEntry.req.bits.hit     := t1_hit
   }
 
-  // Update an existing VBTB entry when the exact entry was hit.
-  private val t1_vbtbEntryNeedUpdate = t1_needWrite && t1_vbtbHit && t1_mispredictInfo.valid && (
-    t1_mispredictInfo.bits.attribute.needIttage ||
-      !(t1_mispredictInfo.bits.attribute === Mux1H(t1_vbtbHitMask, vbtbEntries.map(_.entry.attribute)))
-  )
+  // Repair the VBTB payload only when the branch is being trained in place.
+  private val t1_vbtbEntryNeedUpdate = t1_needWrite && t1_vbtbTrainInPlace &&
+    t1_mispredictInfo.valid && t1_canWriteEntry && (
+      t1_mispredictInfo.bits.attribute.needIttage ||
+        !(t1_mispredictInfo.bits.attribute === Mux1H(t1_vbtbHitMask, vbtbEntries.map(_.entry.attribute)))
+    )
 
   /* *** update counter *** */
   private val t1_newCounters    = Wire(Vec(NumWay, TakenCounter()))
```
