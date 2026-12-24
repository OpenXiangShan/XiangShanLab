# Commit Log
- Issue: #7045
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7045
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7045
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7045
- Changed files: 1
- Additions: 4
- Deletions: 4

## Files
- `src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
index a597cc32d3f..5a3341e2a1b 100644
--- a/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala
@@ -193,7 +193,8 @@ class AtomicsUnit(implicit p: Parameters) extends XSModule
   val backendTriggerTimingVec = VecInit(tdata.map(_.timing))
   val backendTriggerChainVec = VecInit(tdata.map(_.chain))
   val backendTriggerHitVec = WireInit(VecInit(Seq.fill(TriggerNum)(false.B)))
-  val backendTriggerCanFireVec = RegInit(VecInit(Seq.fill(TriggerNum)(false.B)))
+  val backendTriggerCanFireVec = WireInit(VecInit(Seq.fill(TriggerNum)(false.B)))
+  val triggerVa = io.dtlb.resp.bits.triggerVa
 
   assert(state === s_invalid ||
     uop.fuOpType(1,0) === "b10".U ||
@@ -206,7 +207,7 @@ class AtomicsUnit(implicit p: Parameters) extends XSModule
   val store_hit = Wire(Vec(TriggerNum, Bool()))
   for (j <- 0 until TriggerNum) {
     store_hit(j) := !tdata(j).select && !debugMode && isNotLr && TriggerCmp(
-      vaddr,
+      triggerVa,
       tdata(j).tdata2,
       tdata(j).matchType,
       tEnableVec(j) && tdata(j).store
@@ -216,14 +217,13 @@ class AtomicsUnit(implicit p: Parameters) extends XSModule
   val load_hit = Wire(Vec(TriggerNum, Bool()))
   for (j <- 0 until TriggerNum) {
     load_hit(j) := !tdata(j).select && !debugMode && isNotSc && TriggerCmp(
-      vaddr,
+      triggerVa,
       tdata(j).tdata2,
       tdata(j).matchType,
       tEnableVec(j) && tdata(j).load
     )
   }
   backendTriggerHitVec := store_hit.zip(load_hit).map { case (sh, lh) => sh || lh }
-  // triggerCanFireVec will update at T+1
   TriggerCheckCanFire(TriggerNum, backendTriggerCanFireVec, backendTriggerHitVec,
     backendTriggerTimingVec, backendTriggerChainVec)
```
