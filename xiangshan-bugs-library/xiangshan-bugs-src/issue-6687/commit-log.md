# Commit Log
- Issue: #6687
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6687
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6687
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6687
- Changed files: 5
- Additions: 10
- Deletions: 63

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/PrivExceptionCauseField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ExceptionIIField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/InstPattern/InstPattern.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
index 01f96794a10..dfc7a522f1d 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
@@ -129,8 +129,6 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern], extensions: Seq[ExtBase])(i
     (PrivExceptionCause.cboZ,       !HasCMO.B || in.fromCSR.illegalInst.cboZ,      in.fromCSR.virtualInst.cboZ),
     (PrivExceptionCause.cboCF,      !HasCMO.B || in.fromCSR.illegalInst.cboCF,     in.fromCSR.virtualInst.cboCF),
     (PrivExceptionCause.cboI,       !HasCMO.B || in.fromCSR.illegalInst.cboI,      in.fromCSR.virtualInst.cboI),
-    (PrivExceptionCause.aes64ks1i,  true.B,                                        false.B),
-    (PrivExceptionCause.amocasQ,    true.B,                                        false.B),
   )
 
   val privExceptionII = Mux1H(privExceptionSources.map {
@@ -141,6 +139,9 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern], extensions: Seq[ExtBase])(i
     case (cause, _, virtual) => (privCause === cause) -> virtual
   })
 
+  val isAes64ks1i = instFields.FUNCT7 === "b0011000".U && instFields.OPCODE === "b0010011".U && instFields.FUNCT3 === "b001".U && instFields.RS2(4) === "b1".U
+  val reserveExceptionII = isAes64ks1i && instFields.RS2(3, 0) > 10.U
+
   for (i <- 0 until maxSimpleSplitUopNum) {
     val frmExceptionII = out.uop(i).bits.frmRen && (out.uop(i).bits.frmIll || (out.uop(i).bits.frm === Frm.DYN && in.fromCSR.illegalInst.frm))
 
@@ -168,7 +169,7 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern], extensions: Seq[ExtBase])(i
     out.uop(i).bits.isJ := isJs(i)
     out.uop(i).bits.isJr := isJrs(i)
     out.uop(i).bits.isMove := (isMop || rawInst === isMove) && instFields.RD =/= 0.U
-    out.uop(i).bits.exceptionII := frmExceptionII || fsOffExceptionII || privExceptionII
+    out.uop(i).bits.exceptionII := frmExceptionII || fsOffExceptionII || privExceptionII || reserveExceptionII
     out.uop(i).bits.exceptionVI := privExceptionVI
   }
   out.uopNumOH := numUopOH
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala
index 2b06628f230..54c30673a9e 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala
@@ -117,7 +117,6 @@ class VectorDecodeChannel(
     IsVecMemContinousField,
     ImmIsSign5b,
     ImmIsUnsign5b,
-    ExceptionIIField,
     IsVecIntInstField,
     IsVecFPField,
     IsVtypeIgnoreField,
@@ -290,7 +289,7 @@ class VectorDecodeChannel(
 
     out.uop(i).bits.exceptionII := Mux(
       instBundle(IsVecIntInstField),
-      instBundle(ExceptionIIField),
+      false.B,
       vecException,
     )
   }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/PrivExceptionCauseField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/PrivExceptionCauseField.scala
index fcf087d8f7e..b464ba89171 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/PrivExceptionCauseField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/PrivExceptionCauseField.scala
@@ -6,7 +6,7 @@ import xiangshan.backend.vector.Decoder.InstPattern._
 import xiangshan.backend.vector.Decoder.util.DecodeField
 
 object PrivExceptionCause extends ChiselEnum {
-  val none, sfenceVMA, sfencePart, hfenceGVMA, hfenceVVMA, mfence, hlsv, wfi, wrsNto, cboZ, cboCF, cboI, aes64ks1i, amocasQ = Value
+  val none, sfenceVMA, sfencePart, hfenceGVMA, hfenceVVMA, mfence, hlsv, wfi, wrsNto, cboZ, cboCF, cboI = Value
 }
 
 object PrivExceptionCauseField extends DecodeField[InstPattern, PrivExceptionCause.Type] {
@@ -30,7 +30,6 @@ object PrivExceptionCauseField extends DecodeField[InstPattern, PrivExceptionCau
       case _: CboZInstPattern             => PrivExceptionCause.cboZ
       case _: CboCFInstPattern            => PrivExceptionCause.cboCF
       case _: CboIInstPattern             => PrivExceptionCause.cboI
-      case _: Aes64ks1iIllInstPattern     => PrivExceptionCause.aes64ks1i
       case _                              => PrivExceptionCause.none
     }
 
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ExceptionIIField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ExceptionIIField.scala
deleted file mode 100644
index b87b036f139..00000000000
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ExceptionIIField.scala
+++ /dev/null
@@ -1,20 +0,0 @@
-package xiangshan.backend.vector.Decoder.DecodeFields.VecDecodeChannel
-
-import chisel3.util.BitPat
-import xiangshan.backend.vector.Decoder.InstPattern._
-import xiangshan.backend.vector.Decoder.util.BoolDecodeField
-
-/**
- * This field is used to specify if an instruction is illegal
- */
-object ExceptionIIField extends BoolDecodeField[VecInstPattern] {
-
-  override def name: String = "exceptionCause"
-
-  override def genTable(op: VecInstPattern): BitPat = {
-    op match {
-      case _: AmocasQIllInstPattern => y
-      case _ => n
-    }
-  }
-}
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/InstPattern/InstPattern.scala b/src/main/scala/xiangshan/backend/vector/Decoder/InstPattern/InstPattern.scala
index a3e36d37be0..0ec9c557c42 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/InstPattern/InstPattern.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/InstPattern/InstPattern.scala
@@ -103,13 +103,7 @@ case class IntUTypePattern()(implicit rawInst: BitPat) extends IntInstPattern
 
 case class IntJTypePattern()(implicit rawInst: BitPat) extends IntInstPattern
 
-sealed class IntImmInstPattern()(implicit rawInst: BitPat) extends IntITypePattern
-
-object IntImmInstPattern {
-  def apply()(implicit rawInst: BitPat): IntImmInstPattern = new IntImmInstPattern
-}
-
-case class Aes64ks1iIllInstPattern()(implicit rawInst: BitPat) extends IntImmInstPattern
+case class IntImmInstPattern()(implicit rawInst: BitPat) extends IntITypePattern
 
 case class IntLoadInstPattern()(implicit rawInst: BitPat) extends IntITypePattern
 
@@ -161,13 +155,7 @@ case class FenceiInstPattern()(implicit rawInst: BitPat) extends IntITypePattern
 
 case class AmoInstPattern()(implicit rawInst: BitPat) extends IntRTypePattern
 
-sealed class AmocasInstPattern()(implicit rawInst: BitPat) extends ScaMultUopInstPattern
-
-object AmocasInstPattern {
-  def apply()(implicit rawInst: BitPat): AmocasInstPattern = new AmocasInstPattern
-}
-
-case class AmocasQIllInstPattern()(implicit rawInst: BitPat) extends AmocasInstPattern
+case class AmocasInstPattern()(implicit rawInst: BitPat) extends ScaMultUopInstPattern
 
 case class IntStoreInstPattern()(implicit rawInst: BitPat) extends IntSTypePattern
 
@@ -396,19 +384,7 @@ object InstPattern {
           }
           case _ => null
         }
-      case OP_IMM =>
-        func7.rawString match {
-          case "0011000" =>
-            rs2(4).rawString match {
-              case "1" =>
-                rs2(3, 0).rawString match {
-                  case "1011" | "1100" | "1101" | "1110" | "1111" => Aes64ks1iIllInstPattern()
-                  case _ => IntImmInstPattern()
-                }
-              case _ => IntImmInstPattern()
-            }
-          case _ => IntImmInstPattern()
-        }
+      case OP_IMM => IntImmInstPattern()
       case AUIPC => IntUTypePattern()
       case OP_IMM_32 => IntImmInstPattern()
       case INST48b_0 => null
@@ -425,15 +401,7 @@ object InstPattern {
       case AMO =>
         funct5.rawString match {
           case "00010" => AmoLrInstPattern()
-          case "00101" =>
-            func3.rawString match {
-              case "100" =>
-                (rs2(0).rawString, rd(0).rawString) match {
-                  case ("1", _) | (_, "1") => AmocasQIllInstPattern()
-                  case _ => AmocasInstPattern()
-                }
-              case _ => AmocasInstPattern()
-            }
+          case "00101" => AmocasInstPattern()
           case _ => AmoInstPattern()
         }
       case OP => IntRTypePattern()
```
