# Commit Log
- Issue: #6564
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6564
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6564
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6564
- Changed files: 1
- Additions: 13
- Deletions: 3

## Files
- `src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala
index 71516b2a9e4..8e552e87700 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VMove.scala
@@ -8,6 +8,7 @@ import xiangshan.backend.fu.FuConfig
 import xiangshan.backend.fu.vector.Bundles.VLmul
 import xiangshan.backend.fu.vector.Utils.VecDataToMaskDataVec
 import xiangshan.backend.fu.vector.{Mgu, VecPipedFuncUnit}
+import xiangshan.backend.fu.fpu.FPU
 import yunsuan.encoding.Opcode.Opcodes.VMoveOpcode
 import yunsuan.vector.VectorMove.VectorMove
 import xiangshan.backend.vector.fu._
@@ -23,19 +24,28 @@ class VMove(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFunc(cfg)
 
   private val vMove = Module(new VectorMove)
 
+  private val elemWidth: UInt = VMoveOpcode.getElemWidth
+
   vMove match {
     case mod =>
       mod.io.in.valid := ex(0).valid
       mod.io.in.bits.opcode := fuOpType.take(VMoveOpcode.getWidth)
       mod.io.in.bits.info.vm := ex0vm
-      mod.io.in.bits.info.vsew := VMoveOpcode.getElemWidth
+      mod.io.in.bits.info.vsew := elemWidth
       mod.io.in.bits.vs2 := ex0vs2
       mod.io.in.bits.vs1 := ex0vs1
       mod.io.in.bits.mask := Fill(mod.io.in.bits.mask.getWidth, ex(0).bits.ctrl.vm.get) | ex(0).data.v0.get // Todo: use 16b mask instead
   }
 
-  out.ex(0).data.int.foreach(_ := vMove.io.out.bits.vd)
-  out.ex(0).data.fp.foreach(_ := vMove.io.out.bits.vd)
+  private val intResult = vMove.io.out.bits.vd
+  private val fpResult = Mux1H(Seq(
+    (elemWidth === VSew.e16) -> FPU.box(intResult, FPU.f16),
+    (elemWidth === VSew.e32) -> FPU.box(intResult, FPU.f32),
+    (elemWidth === VSew.e64) -> FPU.box(intResult, FPU.f64),
+  ))
+
+  out.ex(0).data.int.foreach(_ := intResult)
+  out.ex(0).data.fp.foreach(_ := fpResult)
   out.ex(0).data.vec.foreach(_.normal := vMove.io.out.bits.vd)
   out.ex(0).data.vec.foreach(_.narrow := 0.U)
   out.ex(0).data.vec.foreach(_.maskE8 := 0.U)
```
