# Commit Log
- Issue: #6440
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6440
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6440
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6440
- Changed files: 2
- Additions: 5
- Deletions: 2

## Files
- `src/main/scala/xiangshan/backend/rename/Rename.scala`
- `src/main/scala/xiangshan/backend/rob/DiffRatStateBuffer.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/rename/Rename.scala b/src/main/scala/xiangshan/backend/rename/Rename.scala
index eb13099faac..ba56a868e93 100644
--- a/src/main/scala/xiangshan/backend/rename/Rename.scala
+++ b/src/main/scala/xiangshan/backend/rename/Rename.scala
@@ -206,6 +206,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
       update.valid := renameOut.fire && !io.redirect.valid
       update.bits.ldest := renameOut.bits.ldest
       update.bits.pdest := renameOut.bits.pdest
+      update.bits.pdestVl := renameOut.bits.pdestVl
       update.bits.rfWen := renameOut.bits.rfWen
       update.bits.fpWen := renameOut.bits.fpWen
       update.bits.vecWen := renameOut.bits.vecWen
diff --git a/src/main/scala/xiangshan/backend/rob/DiffRatStateBuffer.scala b/src/main/scala/xiangshan/backend/rob/DiffRatStateBuffer.scala
index 39f2c6241c0..fdacd2c2809 100644
--- a/src/main/scala/xiangshan/backend/rob/DiffRatStateBuffer.scala
+++ b/src/main/scala/xiangshan/backend/rob/DiffRatStateBuffer.scala
@@ -49,6 +49,7 @@ class DiffRatState(val params: DiffRatStateParams)(implicit p: Parameters) exten
 class DiffRatRenameUpdate(implicit p: Parameters) extends XSBundle {
   val ldest = UInt(LogicRegsWidth.W)
   val pdest = UInt(PhyRegIdxWidth.W)
+  val pdestVl = UInt(VlPhyRegIdxWidth.W)
   val rfWen = Bool()
   val fpWen = Bool()
   val vecWen = Bool()
@@ -106,8 +107,9 @@ class DiffRatStateBuffer(implicit p: Parameters) extends XSModule {
       next.vecRat(reg) := Mux(hit, req.bits.pdest, prev.vecRat(reg))
     }
     for (reg <- 0 until params.vlEntries) {
-      val hit = req.valid && req.bits.vlWen && req.bits.ldest === reg.U
-      next.vlRat(reg) := Mux(hit, req.bits.pdest, prev.vlRat(reg))
+      // VL has a single logical register indexed 0, so it does not use the generic ldest.
+      val hit = req.valid && req.bits.vlWen
+      next.vlRat(reg) := Mux(hit, req.bits.pdestVl, prev.vlRat(reg))
     }
   }
```
