# Commit Log
- Issue: #6465
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6465
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6465
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6465
- Changed files: 3
- Additions: 5
- Deletions: 2

## Files
- `src/main/scala/xiangshan/backend/decode/VTypeGen.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/VSet.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/VSetFuncUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/decode/VTypeGen.scala b/src/main/scala/xiangshan/backend/decode/VTypeGen.scala
index 6f4531c63f0..71d087529fa 100644
--- a/src/main/scala/xiangshan/backend/decode/VTypeGen.scala
+++ b/src/main/scala/xiangshan/backend/decode/VTypeGen.scala
@@ -58,6 +58,7 @@ class VTypeGen(implicit p: Parameters) extends XSModule {
     vsetModule.in.vlFromImm.bits := instFieldVec(i).UIMM_VSETIVLI
     vsetModule.in.vlFromVl.valid := false.B
     vsetModule.in.vlFromVl.bits := DontCare
+    vsetModule.in.vill := false.B
   }
 
   private val vtypeNewVec = vsetModuleVec.map(_.out.vtype)
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VSet.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VSet.scala
index f7a7758d039..c0c7ff8de7c 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VSet.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VSet.scala
@@ -150,6 +150,7 @@ class VSetUnit(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg)
   vsetFu.in.vlFromVl.bits := in.data.vl.get // vl
   vsetFu.in.vlFromImm.valid := VSetOpcodes.vlIsImm(op)
   vsetFu.in.vlFromImm.bits := Imm_VSETIVLI().getAvl(imm)
+  vsetFu.in.vill := VSetOpcodes.isIll(op)
 
   private val vl = vsetFu.out.vl
   private val vlmax = vsetFu.out.vlmax
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/VSetFuncUnit.scala b/src/main/scala/xiangshan/backend/vector/Decoder/VSetFuncUnit.scala
index aa17fd96074..7fe804285ce 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/VSetFuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/VSetFuncUnit.scala
@@ -58,9 +58,9 @@ class VSetFuncUnit(
   private val villFromVTypeImm = newVTypeDecodeBundle(villField)
 
   // vlmax is OH, use |(a&b) will be cheaper than =/=
-  private val vlmaxChange = (vlmax & oldVlmax).orR && oldVType.valid
+  private val vlmaxChange = !((vlmax & oldVlmax).orR) && oldVType.valid
 
-  private val vill = vtype.illegal || villFromVTypeImm || in.rdIsZero && in.rs1IsZero && vlmaxChange
+  private val vill = in.vill || vtype.illegal || villFromVTypeImm || in.rdIsZero && in.rs1IsZero && vlmaxChange
 
   private val vl =
     Mux(
@@ -103,6 +103,7 @@ object VSetFuncUnit {
     val vlFromImm = ValidIO(UInt(5.W))
     // vl from vl regfile
     val vlFromVl = ValidIO(Vl(vlen))
+    val vill = Bool()
   }
 
   class Out(vlen: Int) extends Bundle {
```
