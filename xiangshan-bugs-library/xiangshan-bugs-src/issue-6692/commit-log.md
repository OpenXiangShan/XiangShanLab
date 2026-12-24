# Commit Log
- Issue: #6692
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6692
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6692
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6692
- Changed files: 2
- Additions: 21
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/decode/isa/Extensions.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/decode/isa/Extensions.scala b/src/main/scala/xiangshan/backend/decode/isa/Extensions.scala
index 968131fd896..2e3b79b38c1 100644
--- a/src/main/scala/xiangshan/backend/decode/isa/Extensions.scala
+++ b/src/main/scala/xiangshan/backend/decode/isa/Extensions.scala
@@ -134,6 +134,8 @@ object Extensions {
 
   case object Smmtt extends PrivExt(Seq(SMMTTType), tableSmmtt)
 
+  case object Sdext extends PrivExt(Seq(SDEXTType), tableSdext)
+
   case object Sdtrig extends PrivExt
 //  case object Sha extends PrivExt
   case object Shcounterenw extends PrivExt
@@ -143,6 +145,8 @@ object Extensions {
   case object Shvsatpa extends PrivExt
   case object Shvstvala extends PrivExt
 
+  case object Smrnmi extends PrivExt(Seq(SMRNMIType), tableSmrnmi)
+
   case object Svinval extends PrivExt(Seq(SVINVALType, SVINVAL_HType), tableSvinval)
 
   case object System extends PrivExt(Seq(SYSTEMType), tableSystem)
@@ -155,7 +159,7 @@ object Extensions {
 
   def extensions(implicit p: Parameters): Seq[ExtBase] = Seq(
     I, M, A, F, D, Zicsr,
-    System, S, Svinval,
+    Sdext, Smrnmi, System, S, Svinval,
     Za64rs, Zabha, Zacas, ZacasZabha, Zawrs,
     Zba, Zbb, Zbc, Zbs, Zbkb, Zbkc, Zbkx,
     V, H,
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala b/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala
index ea385375155..fe5bda65b00 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala
@@ -365,6 +365,22 @@ object ScalaUopTable {
     )
   }
 
+  val tableSdext = {
+    import xiangshan.backend.decode.isa.Instructions.SDEXTType
+
+    SDEXTType.mapUopcode(
+      _.DRET -> jmp, // system i-type
+    )
+  }
+
+  val tableSmrnmi = {
+    import xiangshan.backend.decode.isa.Instructions.SMRNMIType
+
+    SMRNMIType.mapUopcode(
+      _.MNRET -> jmp, // system i-type
+    )
+  }
+
   val tableS = {
     import xiangshan.backend.decode.isa.Instructions.SType
```
