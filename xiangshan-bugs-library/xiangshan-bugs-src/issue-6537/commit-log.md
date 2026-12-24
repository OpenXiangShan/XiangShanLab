# Commit Log
- Issue: #6537
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6537
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6537
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6537
- Changed files: 7
- Additions: 33
- Deletions: 26

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopOhField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/UopInfoField.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
index 4413828a67b..1210dc9dff3 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
@@ -9,6 +9,7 @@ import utility.LookupTree
 import xiangshan.CommitType
 import xiangshan.backend.Bundles.UopIdx
 import xiangshan.backend.decode.ImmUnion
+import xiangshan.backend.decode.isa.Extensions.ExtBase
 import xiangshan.backend.decode.isa.bitfield.XSInstBitFields
 import xiangshan.backend.decode.isa.Instructions.ZICBOType
 import xiangshan.backend.decode.opcode.Opcode
@@ -27,7 +28,7 @@ import xiangshan.backend.vector.HasSimpleSettings
 import xiangshan._
 
 @instantiable
-class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters) extends Module with HasSimpleSettings with HasXSParameter {
+class SimpleDecodeChannel(instSeq: Seq[InstPattern], extensions: Seq[ExtBase])(implicit val p: Parameters) extends Module with HasSimpleSettings with HasXSParameter {
   import xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel._
   import SimpleDecodeChannel._
 
@@ -54,9 +55,11 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters)
   println("[tmp-SimpleDecodeChannel]")
   patternsCboI2f.foreach(println)
 
-  val uopInfoFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new UopInfoField(i))
-  val opcodeFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new OpcodeField(i))
-  val fuTypeFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new FuTypeField(i))
+  val uopInfoFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new UopInfoField(i, extensions))
+  val opcodeFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new OpcodeField(i, extensions))
+  val fuTypeFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new FuTypeField(i, extensions))
+  val numUopOhField = new NumUopOhField(extensions)
+  val numUopField = new NumUopField(extensions)
 
   val isJFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new IsJField(i))
   val isJrFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new IsJrField(i))
@@ -68,8 +71,8 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters)
     SelImmField,
     CommitTypeField,
     CanRobCompressField,
-    NumUopField,
-    NumUopOhField,
+    numUopField,
+    numUopOhField,
     NeedFsField,
     PrivExceptionCauseField,
     NumWbField,
@@ -98,8 +101,8 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters)
   val fflagsWen      = result(FFlagsWenField)
   val commitType     = result(CommitTypeField)
   val canRobCompress = result(CanRobCompressField)
-  val numUop         = result(NumUopField)
-  val numUopOH       = result(NumUopOhField)
+  val numUop         = result(numUopField)
+  val numUopOH       = result(numUopOhField)
   val numWb          = result(NumWbField)
 
   val imm = LookupTree(selImm.bits, ImmUnion.immSelMap.map {
@@ -222,7 +225,7 @@ object SimpleDecodeChannelMain extends App {
   val targetDir = "build/decoder"
 
   Verilog.emitVerilog(
-    new SimpleDecodeChannel(insts)(defaultConfig),
+    new SimpleDecodeChannel(insts, extensions)(defaultConfig),
     Array("--full-stacktrace", "--target-dir", targetDir),
   )
 
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
index e95d677d4d9..d7e8696fdf5 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
@@ -91,7 +91,7 @@ class DecodeChannels(
 //  lazy val vecDecodeChannelM2: Definition[VecDecodeChannel] = Definition(new VecDecodeChannel(vecInstPatterns, enableM2M4M8 = (true, false, false)))
 //  lazy val vecDecodeChannelM1: Definition[VecDecodeChannel] = Definition(new VecDecodeChannel(vecInstPatterns, enableM2M4M8 = (false, false, false)))
 
-  val simpleDecodeChannelM2: Definition[SimpleDecodeChannel] = Definition(new SimpleDecodeChannel(simpleInsts))
+  val simpleDecodeChannelM2: Definition[SimpleDecodeChannel] = Definition(new SimpleDecodeChannel(simpleInsts, extensions))
   val pseudoDecodeChannel: Definition[PseudoDecodeChannel] = Definition(new PseudoDecodeChannel())
 
 //  out.bits.imm := Mux1HLookUp(
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala
index aa3b3f4f248..a2725ad5ec4 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala
@@ -2,6 +2,7 @@ package xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel
 
 import chisel3.UInt
 import chisel3.util.BitPat
+import xiangshan.backend.decode.isa.Extensions.ExtBase
 import xiangshan.backend.decode.opcode.Opcode
 import xiangshan.backend.decode.opcode.Opcode.Opcode
 import xiangshan.backend.fu.FuType
@@ -12,13 +13,13 @@ import xiangshan.backend.vector.Decoder.util.DecodeField
 import scala.language.implicitConversions
 
 
-class FuTypeField(uopIdx: Int) extends DecodeField[InstPattern, UInt]{
+class FuTypeField(uopIdx: Int, extensions: Seq[ExtBase]) extends DecodeField[InstPattern, UInt]{
   override def name: String = s"fuType$uopIdx"
 
   override def chiselType: UInt = FuType()
 
   override def genTable(op: InstPattern): BitPat = {
-    val uopSeq = UopInfoFieldSimple.genUopSeq(op)
+    val uopSeq = UopInfoFieldSimple.genUopSeq(op, extensions)
     if (!uopSeq.isDefinedAt(uopIdx)) {
       return default
     }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala
index b4dfdf00b31..f464c936593 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala
@@ -2,18 +2,19 @@ package xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel
 
 import chisel3._
 import chisel3.util.BitPat
+import xiangshan.backend.decode.isa.Extensions.ExtBase
 import xiangshan.backend.vector.Decoder.InstPattern._
 import xiangshan.backend.vector.Decoder.Types.NumUop
 import xiangshan.backend.vector.Decoder.util.DecodeField
 import xiangshan.backend.vector.util.ChiselTypeExt.UIntToUIntField
 
-object NumUopField extends DecodeField[InstPattern, UInt] {
+class NumUopField(extensions: Seq[ExtBase]) extends DecodeField[InstPattern, UInt] {
   override def name: String = "numUop"
 
   override def chiselType: UInt = NumUop()
 
   override def genTable(op: InstPattern): BitPat = {
-    val num = UopInfoFieldSimple.genUopSeq(op).length
+    val num = UopInfoFieldSimple.genUopSeq(op, extensions).length
     0.max(num - 1).U(NumUop.width.W).toBitPat
   }
 }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopOhField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopOhField.scala
index 2f911fe152d..05e2079a0e5 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopOhField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopOhField.scala
@@ -2,12 +2,13 @@ package xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel
 
 import chisel3._
 import chisel3.util.BitPat
+import xiangshan.backend.decode.isa.Extensions.ExtBase
 import xiangshan.backend.vector.Decoder.InstPattern._
 import xiangshan.backend.vector.Decoder.NumUopOH
 import xiangshan.backend.vector.Decoder.util.DecodeField
 import xiangshan.backend.vector.util.ChiselTypeExt.UIntToUIntField
 
-object NumUopOhField extends DecodeField[
+class NumUopOhField(extensions: Seq[ExtBase]) extends DecodeField[
   InstPattern,
   UInt,
 ] {
@@ -16,7 +17,7 @@ object NumUopOhField extends DecodeField[
   override def chiselType: UInt = NumUopOH()
 
   override def genTable(op: InstPattern): BitPat = {
-    val uopSeq = UopInfoFieldSimple.genUopSeq(op)
+    val uopSeq = UopInfoFieldSimple.genUopSeq(op, extensions)
 
     uopSeq.length match {
       // produce 1 uop to hold illegal instruction info
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala
index 16ded6ea7d7..29428a7bb9f 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala
@@ -5,12 +5,13 @@ import chisel3.util.BitPat
 import xiangshan.FuOpType
 import xiangshan.backend.decode.opcode.Opcode
 import xiangshan.backend.decode.opcode.Opcode.Opcode
+import xiangshan.backend.decode.isa.Extensions.ExtBase
 import xiangshan.backend.vector.Decoder.InstPattern.InstPattern
 import xiangshan.backend.vector.Decoder.Uop.ScalaUopTable
 import xiangshan.backend.vector.Decoder.util.DecodeField
 import xiangshan.backend.vector.util.ChiselTypeExt.{BitPatToExt, UIntToUIntField}
 
-class OpcodeField(uopIdx: Int) extends DecodeField[InstPattern, UInt] {
+class OpcodeField(uopIdx: Int, extensions: Seq[ExtBase]) extends DecodeField[InstPattern, UInt] {
 
   override def name: String = s"opcode$uopIdx"
 
@@ -26,7 +27,7 @@ class OpcodeField(uopIdx: Int) extends DecodeField[InstPattern, UInt] {
     //   case e: Throwable => throw e
     // }
 
-    val uopSeq = UopInfoFieldSimple.genUopSeq(op)
+    val uopSeq = UopInfoFieldSimple.genUopSeq(op, extensions)
     if (uopSeq.isDefinedAt(uopIdx)) {
       uopSeq(uopIdx).encode.pad0To(Opcode.getWidth)
     } else {
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/UopInfoField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/UopInfoField.scala
index 001796beb39..58139c76384 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/UopInfoField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/UopInfoField.scala
@@ -2,7 +2,7 @@ package xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel
 
 import chisel3._
 import chisel3.util.{BitPat, ValidIO}
-import xiangshan.backend.decode.isa.Extensions
+import xiangshan.backend.decode.isa.Extensions.ExtBase
 import xiangshan.backend.decode.opcode.Opcode.Opcode
 import xiangshan.backend.vector.Decoder.InstPattern._
 import xiangshan.backend.vector.Decoder.Uop.UopInfoRenameSimple
@@ -11,7 +11,7 @@ import xiangshan.backend.vector.Decoder.util.DecodeField
 import xiangshan.backend.vector.util.ChiselTypeExt.BitPatToExt
 
 
-class UopInfoField(uopIdx: Int) extends DecodeField[InstPattern, ValidIO[UopInfoRenameSimple]] {
+class UopInfoField(uopIdx: Int, extensions: Seq[ExtBase]) extends DecodeField[InstPattern, ValidIO[UopInfoRenameSimple]] {
 
   override def name: String = s"uopInfo$uopIdx"
 
@@ -29,8 +29,8 @@ class UopInfoField(uopIdx: Int) extends DecodeField[InstPattern, ValidIO[UopInfo
     //   case e: Throwable => throw e
     // }
 
-    if (UopInfoFieldSimple.genUopSeq(op).isDefinedAt(uopIdx)) {
-      BitPat.Y(1) ## UopInfoFieldSimple.genUopSeq(op)(uopIdx).genUopInfoRenameSimpleBitPat
+    if (UopInfoFieldSimple.genUopSeq(op, extensions).isDefinedAt(uopIdx)) {
+      BitPat.Y(1) ## UopInfoFieldSimple.genUopSeq(op, extensions)(uopIdx).genUopInfoRenameSimpleBitPat
     } else {
       default
     }
@@ -40,12 +40,12 @@ class UopInfoField(uopIdx: Int) extends DecodeField[InstPattern, ValidIO[UopInfo
 
 object UopInfoFieldSimple {
 
-  def genUopSeq(op: InstPattern): Seq[Opcode] = {
-    this.genUopSeqImpl(op)
+  def genUopSeq(op: InstPattern, extensions: Seq[ExtBase]): Seq[Opcode] = {
+    this.genUopSeqImpl(op, extensions)
   }
 
-  def genUopSeqImpl(instP: InstPattern): Seq[Opcode] = {
-    Extensions.extensions.map(_.table).reduce(_ ++ _)(instP.bitPat)
+  def genUopSeqImpl(instP: InstPattern, extensions: Seq[ExtBase]): Seq[Opcode] = {
+    extensions.map(_.table).reduce(_ ++ _)(instP.bitPat)
   }
 
 }
```
