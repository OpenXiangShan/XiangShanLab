# Commit Log
- Issue: #6495
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6495
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6495
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6495
- Changed files: 2
- Additions: 12
- Deletions: 6

## Files
- `src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala
index c7f8048990f..71516b2a9e4 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala
@@ -31,7 +31,7 @@ class VMove(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFunc(cfg)
       mod.io.in.bits.info.vsew := VMoveOpcode.getElemWidth
       mod.io.in.bits.vs2 := ex0vs2
       mod.io.in.bits.vs1 := ex0vs1
-      mod.io.in.bits.mask := ex(0).data.v0.get // Todo: use 16b mask instead
+      mod.io.in.bits.mask := Fill(mod.io.in.bits.mask.getWidth, ex(0).bits.ctrl.vm.get) | ex(0).data.v0.get // Todo: use 16b mask instead
   }
 
   out.ex(0).data.int.foreach(_ := vMove.io.out.bits.vd)
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index 9ce860d86ad..0fcd2f7eade 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -123,6 +123,8 @@ class Exu(val param: ExuParam)(implicit val p: Parameters) extends Module with H
       val vd = Mux1H(fus.flatMap(_.out.ex.lift(i)).map(validIO =>
         validIO.valid -> validIO.bits.data.vec.get.normal
       )).suggestName(s"ex${i}_vd")
+      val isWholeVMove = FuType.FuTypeOrR(ex(i).bits.ctrl.fuType, Seq(FuType.vmove)) &&
+        Opcode.VMoveOpcodes.isNR(ex(i).bits.ctrl.opcode)
 
       mgu.in.valid := ex(i).valid
       mgu.in.ctrl.vma := ex(i).bits.ctrl.vtype.get.vma
@@ -130,11 +132,15 @@ class Exu(val param: ExuParam)(implicit val p: Parameters) extends Module with H
       mgu.in.data.mask := Fill(vlenb, ex(i).bits.ctrl.vm.get) | ex(i).bits.data.v0.get // Todo: use vlenb v0
       // since vstart is always 0 for vector arith instruction, begin is always 0
       mgu.in.data.begin := 0.U
-      mgu.in.data.end := Mux1H(Seq(
-        (vdIdx > vlMapVdIdx) -> 0.U,
-        (vdIdx === vlMapVdIdx) -> end,
-        (vdIdx < vlMapVdIdx) -> vlenb.U,
-      ))
+      mgu.in.data.end := Mux(
+        isWholeVMove,
+        vlenb.U,
+        Mux1H(Seq(
+          (vdIdx > vlMapVdIdx) -> 0.U,
+          (vdIdx === vlMapVdIdx) -> end,
+          (vdIdx < vlMapVdIdx) -> vlenb.U,
+        )),
+      )
       mgu.in.data.oldVd := ex(i).bits.data.src(2).toByteVec
       mgu.in.data.vd := vd.toByteVec
   }
```
