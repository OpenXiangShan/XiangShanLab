# Commit Log
- Issue: #6837
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6837
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6837
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6837
- Changed files: 1
- Additions: 1
- Deletions: 2

## Files
- `src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala b/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala
index d13cb074e06..795acecc665 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala
@@ -170,13 +170,12 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
   private val updateUsefulCntMask   = WireInit(0.U.asTypeOf(Vec(NumTables, Bool())))
   private val updateResetUsefulCnt  = WireInit(false.B)
   private val updateCorrect         = Wire(Vec(NumTables, Bool()))
-  private val updateAlloc           = Wire(Vec(NumTables, Bool()))
+  private val updateAlloc           = WireInit(0.U.asTypeOf(Vec(NumTables, Bool())))
   private val updateOldCnt          = Wire(Vec(NumTables, ConfidenceCounter()))
   private val updateUsefulCnt       = Wire(Vec(NumTables, UsefulCounter()))
   private val updateTargetOffset    = Wire(Vec(NumTables, new IttageOffset))
   private val updateOldTargetOffset = Wire(Vec(NumTables, new IttageOffset))
   updateCorrect         := DontCare
-  updateAlloc           := DontCare
   updateOldCnt          := DontCare
   updateUsefulCnt       := DontCare
   updateTargetOffset    := DontCare
```
