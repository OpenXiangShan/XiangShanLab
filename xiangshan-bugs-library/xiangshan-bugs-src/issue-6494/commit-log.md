# Commit Log
- Issue: #6494
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6494
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6494
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6494
- Changed files: 11
- Additions: 181
- Deletions: 67

## Files
- `src/main/scala/xiangshan/backend/fu/wrapper/VCVTWrapper.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SrcSelectModule.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/DecodeFields.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/DestSelect.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src1Select.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src2Select.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitType.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/UopNumModule.scala`
- `src/main/scala/xiangshan/backend/vector/fu/Func.scala`
- `src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/VCVTWrapper.scala b/src/main/scala/xiangshan/backend/fu/wrapper/VCVTWrapper.scala
index be90990b99c..6cc55276d5f 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/VCVTWrapper.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/VCVTWrapper.scala
@@ -21,39 +21,77 @@ class VCVTWrapper(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFun
   private val vlenb = VLEN / 8
   private val zeroFflags = 0.U.asTypeOf(Fflags())
   private val zeroFflagsE8 = VecInit(Seq.fill(vlenb)(zeroFflags))
+  private val zeroNarrowFflagsE8 = VecInit(Seq.fill(vlenb / 2)(zeroFflags))
+
   private val resStages = cfg.latency + 1
   require(resStages == 3)
 
   private val ex0NextInWidth = FCvtOpcode.getInputDataWidth(ex0NextOpcode)
   private val ex0NextOutWidth = FCvtOpcode.getOutputDataWidth(ex0NextOpcode)
-  private val exInWidth   = makePipeReg(ex0NextInWidth, pipeRegValids)
-  private val exOutWidth  = makePipeReg(ex0NextOutWidth, pipeRegValids)
+
+  private val ex0NextInSew1H = UIntToOH(ex0NextInWidth, SewOH.width)
+  private val ex0NextOutSew1H = UIntToOH(ex0NextOutWidth, SewOH.width)
+
+  private val is8To16  = ex0NextInSew1H(0) && ex0NextOutSew1H(1)
+  private val is16To32 = ex0NextInSew1H(1) && ex0NextOutSew1H(2)
+  private val is32To64 = ex0NextInSew1H(2) && ex0NextOutSew1H(3)
+
+  private val ex0NextIsWidenCvt16 = is8To16
+  private val ex0NextIsWidenCvt32 = is8To16 || is16To32
+  private val ex0NextIsWidenCvt64 = is8To16 || is16To32 || is32To64
+  private val ex0NextIsWiden = ex0NextIsWidenCvt64
+
+  private val ex0NextIsNarrow = Mux1H(Seq(
+    ex0NextInSew1H(1) -> ex0NextOutSew1H(0), // 16 ->  8
+    ex0NextInSew1H(2) -> ex0NextOutSew1H(1), // 32 -> 16
+    ex0NextInSew1H(3) -> ex0NextOutSew1H(2), // 64 -> 32
+  ))
+
+  private val cvtInSew1H = Seq.fill(numVecModule)(makePipeReg(ex0NextInSew1H, pipeRegValids))
+  private val cvtOutSew1H = Seq.fill(numVecModule)(makePipeReg(ex0NextOutSew1H, pipeRegValids))
+  private val cvt64UseWidenSrc2 = Seq.fill(numVecModule)(makePipeReg(ex0NextIsWidenCvt64, pipeRegValids))
+  private val cvt32UseWidenSrc2 = Seq.fill(numVecModule)(makePipeReg(ex0NextIsWidenCvt32, pipeRegValids))
+  private val cvt16UseWidenSrc2 = Seq.fill(numVecModule)(makePipeReg(ex0NextIsWidenCvt16, pipeRegValids))
+  private val widenSrcUpperSel = Seq.fill(numVecModule)(makePipeReg(ex0Next.bits.ctrl.uopIdx(0), pipeRegValids))
+  private val isWiden     = makePipeReg(ex0NextIsWiden, pipeRegValids)
+  private val isNarrow    = makePipeReg(ex0NextIsNarrow, pipeRegValids)
 
   private val vfcvts = Seq.fill(numVecModule)(Module(new VectorCvt(dataWidthOfDataModule)))
   private val vs2Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
+  private val vs1Split = Module(new VecDataSplitModule(dataWidth, dataWidthOfDataModule))
+
   private val vs2Vec = Wire(Vec(numVecModule, UInt(dataWidthOfDataModule.W)))
-  private val inSew1H = Wire(UInt(4.W))
-  private val outSew1H = Wire(UInt(4.W))
+  private val widenVs2Vec = Wire(Vec(numVecModule, UInt(dataWidthOfDataModule.W)))
+  private val narrowVs2Vec = Wire(Vec(numVecModule, UInt(dataWidthOfDataModule.W)))
+  private val narrowVs1Vec = Wire(Vec(numVecModule, UInt(dataWidthOfDataModule.W)))
+  private val narrowDataWidth = dataWidthOfDataModule / 2
 
   vs2Split.io.inVecData := ex0vs2
-  vs2Vec := vs2Split.io.outVec64b
-  inSew1H := UIntToOH(exInWidth.ex0)
-  outSew1H := UIntToOH(exOutWidth.ex0)
+  vs1Split.io.inVecData := ex0vs1
+  val narrowSrcChunks = vs2Split.io.outVec64b.toSeq ++ vs1Split.io.outVec64b.toSeq
+
+  for (i <- 0 until numVecModule) {
+    val widenVs2Low32 = Mux(widenSrcUpperSel(i).ex0, vs2Split.io.outVec32b(i + numVecModule), vs2Split.io.outVec32b(i))
+    vs2Vec(i) := vs2Split.io.outVec64b(i)
+    widenVs2Vec(i) := Cat(0.U(32.W), widenVs2Low32)
+    narrowVs2Vec(i) := narrowSrcChunks(2 * i)
+    narrowVs1Vec(i) := narrowSrcChunks(2 * i + 1)
+  }
 
   vfcvts.zipWithIndex.foreach {
     case (mod, i) =>
       mod.fire := ex0.valid
       mod.src2 := vs2Vec(i)
-      mod.widenSrc2 := 0.U // Todo: support widen
-      mod.narrowSrc2 := 0.U // Todo: support narrow
-      mod.narrowSrc1 := 0.U // Todo: support narrow
+      mod.widenSrc2 := widenVs2Vec(i)
+      mod.narrowSrc2 := narrowVs2Vec(i)
+      mod.narrowSrc1 := narrowVs1Vec(i)
       mod.opType := ex0opcode
       mod.rm := in.frm.get
-      mod.inSew1H := inSew1H
-      mod.outSew1H := outSew1H
-      mod.cvt64UseWidenSrc2 := false.B // Todo: support widen
-      mod.cvt32UseWidenSrc2 := false.B // Todo: support widen
-      mod.cvt16UseWidenSrc2 := false.B // Todo: support widen
+      mod.inSew1H := cvtInSew1H(i).ex0
+      mod.outSew1H := cvtOutSew1H(i).ex0
+      mod.cvt64UseWidenSrc2 := cvt64UseWidenSrc2(i).ex0
+      mod.cvt32UseWidenSrc2 := cvt32UseWidenSrc2(i).ex0
+      mod.cvt16UseWidenSrc2 := cvt16UseWidenSrc2(i).ex0
   }
 
   out.ex(0).bits.data.vec.foreach {
@@ -64,31 +102,45 @@ class VCVTWrapper(cfg: VecFuConfig)(implicit p: Parameters) extends VecFixLatFun
       vecData.maskE16 := 0.U
       vecData.maskE32 := 0.U
       vecData.maskE64 := 0.U
+      vecData.isWiden.get := isWiden.ex0
+      vecData.isNarrow.get := false.B
       vecData.fflagsE8.get := zeroFflagsE8
-      vecData.narrowFflagsE8.get := zeroFflagsE8
+      vecData.narrowFflagsE8.get := zeroNarrowFflagsE8
   }
 
   out.ex(1).bits.data.vec.foreach {
     case vecData =>
       vecData.normal := Cat(vfcvts.map(_.io.resEx1).reverse)
-      vecData.narrow := 0.U
+      vecData.narrow := Cat(vfcvts.map(_.io.resEx1.take(narrowDataWidth)).reverse)
       vecData.maskE8 := 0.U
       vecData.maskE16 := 0.U
       vecData.maskE32 := 0.U
       vecData.maskE64 := 0.U
-      vecData.fflagsE8.get := vfcvts.flatMap(_.io.fflagsE8Ex1.toSeq)
-      vecData.narrowFflagsE8.get := zeroFflagsE8
+      vecData.isWiden.get := isWiden.ex1
+      vecData.isNarrow.get := false.B
+      vecData.fflagsE8.get := Mux(
+        isNarrow.ex1,
+        VecInit(vfcvts.flatMap(_.io.narrowFflagsE8Ex1.toSeq)),
+        VecInit(vfcvts.flatMap(_.io.fflagsE8Ex1.toSeq))
+      )
+      vecData.narrowFflagsE8.get := zeroNarrowFflagsE8
   }
 
   out.ex(2).bits.data.vec.foreach {
     case vecData =>
       vecData.normal := Cat(vfcvts.map(_.io.resEx2).reverse)
-      vecData.narrow := 0.U
+      vecData.narrow := Cat(vfcvts.map(_.io.resEx2.take(narrowDataWidth)).reverse)
       vecData.maskE8 := 0.U
       vecData.maskE16 := 0.U
       vecData.maskE32 := 0.U
       vecData.maskE64 := 0.U
-      vecData.fflagsE8.get := vfcvts.flatMap(_.io.fflagsE8Ex2.toSeq)
-      vecData.narrowFflagsE8.get := zeroFflagsE8
+      vecData.isWiden.get := isWiden.ex2
+      vecData.isNarrow.get := false.B
+      vecData.fflagsE8.get := Mux(
+        isNarrow.ex2,
+        VecInit(vfcvts.flatMap(_.io.narrowFflagsE8Ex2.toSeq)),
+        VecInit(vfcvts.flatMap(_.io.fflagsE8Ex2.toSeq))
+      )
+      vecData.narrowFflagsE8.get := zeroNarrowFflagsE8
   }
 }
\ No newline at end of file
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SrcSelectModule.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SrcSelectModule.scala
index c8111eb1910..8359d9aa66b 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SrcSelectModule.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SrcSelectModule.scala
@@ -67,7 +67,8 @@ class SrcSelectModule extends Module with HasVectorSettings {
             rs2 | uopNumD2M1
           } else {
             rd
-          })
+          }),
+        Src1SelectEnum.S2INC2P1 -> (rs2 + (2 * i + 1).U),
       ).map { case (k, v) => k.toUInt -> v }
     )
 
@@ -79,6 +80,7 @@ class SrcSelectModule extends Module with HasVectorSettings {
         Src2SelectEnum.INCF2 -> (rs2 + (i / 2).U),
         Src2SelectEnum.INCF4 -> (rs2 + (i / 4).U),
         Src2SelectEnum.CONST -> rs2,
+        Src2SelectEnum.INC2 -> (rs2 + (2 * i).U),
         Src2SelectEnum.INC1x7_S1 -> Mux1H(Seq(
           ((i == 0).B && uopNum(0)) -> rs1,
           ((i == 1).B && uopNum(1)) -> rs1,
@@ -142,4 +144,4 @@ object SrcSelectModule {
       ),
     )
   }
-}
\ No newline at end of file
+}
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/DecodeFields.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/DecodeFields.scala
index 78d32e9391b..a92e3431b05 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/DecodeFields.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/DecodeFields.scala
@@ -226,10 +226,10 @@ object SplitTypeField extends DecodeField[RVVInstWithConfigPattern, SplitType.Ty
     else if (op.name.startsWithThese(prefixesMap(SplitType.VVM))) {
       splitType = SplitType.VVM
     }
-    else if (
-      op.name.startsWithThese("VN") && op.name.endsWithThese("_WX", "_WI", "_WV") ||
-        op.name.startsWithThese("VFNCVT")
-    ) {
+    else if (op.name.startsWithThese("VFNCVT")) {
+      splitType = SplitType.VFNCVT
+    }
+    else if (op.name.startsWithThese("VN") && op.name.endsWithThese("_WX", "_WI", "_WV")) {
       splitType = SplitType.WVV
     }
     else if (
@@ -406,10 +406,10 @@ object SplitTypeOHField extends DecodeField[RVVInstWithConfigPattern, SplitTypeO
     else if (op.name.startsWithThese(prefixesMap(SplitType.VVM))) {
       splitType = SplitType.VVM
     }
-    else if (
-      op.name.startsWithThese("VN") && op.name.endsWithThese("_WX", "_WI", "_WV") ||
-        op.name.startsWithThese("VFNCVT")
-    ) {
+    else if (op.name.startsWithThese("VFNCVT")) {
+      splitType = SplitType.VFNCVT
+    }
+    else if (op.name.startsWithThese("VN") && op.name.endsWithThese("_WX", "_WI", "_WV")) {
       splitType = SplitType.WVV
     }
     else if (
@@ -603,6 +603,14 @@ object SrcSplitSelectField extends DecodeField[UopLmulNfSplitOHPattern, Vec[SrcD
         }
       }
     }
+    else if (splitTypeValue == SplitType.VFNCVT.litValue) {
+      val numUop = (1.0 max lmulValue).toInt
+      if (numUop * 2 <= 8) {
+        for (i <- 0 until numUop) {
+          uops(i) = genBitPat(_.VS2, 2 * i) ## genBitPat(_.VS2, 2 * i + 1) ## genBitPat(_.VD, i)
+        }
+      }
+    }
     else if (splitTypeValue == SplitType.WVW.litValue) {
       if (lmulValue * 2 <= 8) {
         for (i <- 0 until (1.0 max (lmulValue * 2)).toInt) {
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/DestSelect.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/DestSelect.scala
index d23043c8a93..93f699a83be 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/DestSelect.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/DestSelect.scala
@@ -111,8 +111,8 @@ object DestSelectField extends DecodeField[
               case VecFpOp3VVWPattern() => INC1
               case VecFpS2VPattern() => INC1
               case VecFpS2VVWPattern() => INC1
-              case VecFpS2WVIntPattern() => INCF2
-              case VecFpS2WVFpPattern() => INCF2
+              case VecFpS2WVIntPattern() => INC1
+              case VecFpS2WVFpPattern() => INC1
               case VecFpS2APattern() => CONST
               case VecFpS1VPattern() => INC1
             }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src1Select.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src1Select.scala
index c1541506d58..16a2fe7897a 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src1Select.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src1Select.scala
@@ -27,14 +27,15 @@ object Src1SelectEnum extends Enumeration {
   def UInt(): UInt = chisel3.UInt(width.W)
 
   // Todo: if treat CONST and NONE as the same
-  val NONE             = Src1Val("000") // no vs1
-  val INC1             = Src1Val("001") // vs1|0,1,2,3,4,5,6,7
-  val INCF2            = Src1Val("010") // vs1|0,0,1,1,2,2,3,3
-  val INCF4            = Src1Val("011") // vs1|0,0,0,0,1,1,1,1
-  val CONST            = Src1Val("100") // vs1|0
-  val S1MINx1_DCONST   = Src1Val("101") // vs1|0,vd|0,0,0,0,0,0,0
-  val S2MAXx1_DCONST   = Src1Val("110") // vs2|7,vd|0,0,0,0,0,0,0
-  val S2MAXF2x1_DCONST = Src1Val("111") // vs2|3,vd|0,0,0,0,0,0,0
+  val NONE             = Src1Val("0000") // no vs1
+  val INC1             = Src1Val("0001") // vs1|0,1,2,3,4,5,6,7
+  val INCF2            = Src1Val("0010") // vs1|0,0,1,1,2,2,3,3
+  val INCF4            = Src1Val("0011") // vs1|0,0,0,0,1,1,1,1
+  val CONST            = Src1Val("0100") // vs1|0
+  val S1MINx1_DCONST   = Src1Val("0101") // vs1|0,vd|0,0,0,0,0,0,0
+  val S2MAXx1_DCONST   = Src1Val("0110") // vs2|7,vd|0,0,0,0,0,0,0
+  val S2MAXF2x1_DCONST = Src1Val("0111") // vs2|3,vd|0,0,0,0,0,0,0
+  val S2INC2P1         = Src1Val("1000") // vs2|1,3,5,7
 }
 
 object Src1SelectField extends DecodeField[
@@ -135,8 +136,8 @@ object Src1SelectField extends DecodeField[
               case VecFpOp3VVWPattern() => fpWideSrc1Sel(vfi)
               case VecFpS2VPattern() => NONE
               case VecFpS2VVWPattern() => NONE
-              case VecFpS2WVIntPattern() => NONE
-              case VecFpS2WVFpPattern() => NONE
+              case VecFpS2WVIntPattern() => S2INC2P1
+              case VecFpS2WVFpPattern() => S2INC2P1
               case VecFpS2APattern() => NONE
               case VecFpS1VPattern() => CONST
             }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src2Select.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src2Select.scala
index 9a0b01f9934..e5f2e66cd59 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src2Select.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/Src2Select.scala
@@ -27,14 +27,15 @@ object Src2SelectEnum extends Enumeration {
   def UInt(): UInt = chisel3.UInt(width.W)
 
   // Todo: if treat CONST and NONE as the same
-  val NONE       = Src2Val("000") // no vs2
-  val INC1       = Src2Val("001") // vs2|0,1,2,3,4,5,6,7
-  val INCF2      = Src2Val("010") // vs2|0,0,1,1,2,2,3,3
-  val INCF4      = Src2Val("011") // vs2|0,0,0,0,1,1,1,1
-  val CONST      = Src2Val("100") // vs2|0
-  val AMOCASQ    = Src2Val("101") // for amocas instruction
-  val INC1x7_S1  = Src2Val("110") // vs2|0,1,2,3,4,5,6,vs1|0
-  val INCF2x7_S1 = Src2Val("111") // vs2|0,0,1,1,2,2,3,vs1|0
+  val NONE       = Src2Val("0000") // no vs2
+  val INC1       = Src2Val("0001") // vs2|0,1,2,3,4,5,6,7
+  val INCF2      = Src2Val("0010") // vs2|0,0,1,1,2,2,3,3
+  val INCF4      = Src2Val("0011") // vs2|0,0,0,0,1,1,1,1
+  val CONST      = Src2Val("0100") // vs2|0
+  val AMOCASQ    = Src2Val("0101") // for amocas instruction
+  val INC1x7_S1  = Src2Val("0110") // vs2|0,1,2,3,4,5,6,vs1|0
+  val INCF2x7_S1 = Src2Val("0111") // vs2|0,0,1,1,2,2,3,vs1|0
+  val INC2       = Src2Val("1000") // vs2|0,2,4,6
 }
 
 object Src2SelectField extends DecodeField[
@@ -112,9 +113,9 @@ object Src2SelectField extends DecodeField[
               case VecFpOp2WVWPattern() => INC1
               case VecFpOp3VVWPattern() => INCF2
               case VecFpS2VPattern() => INC1
-              case VecFpS2VVWPattern() => INC1
-              case VecFpS2WVIntPattern() => INCF2
-              case VecFpS2WVFpPattern() => INCF2
+              case VecFpS2VVWPattern() => INCF2
+              case VecFpS2WVIntPattern() => INC2
+              case VecFpS2WVFpPattern() => INC2
               case VecFpS2APattern() => CONST
               case VecFpS1VPattern() => NONE
             }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala b/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala
index 62e2c5146c3..70fe2f423ef 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala
@@ -256,6 +256,37 @@ object SplitTable {
       })
   }
 
+  private def dupF2Ncvt(
+    sewFunc: SewPattern.type => SewPattern,
+  )(
+    uop: => Opcode,
+  )(
+    func: Opcode => Opcode,
+  ): SeqMap[SewLmulPattern, Seq[Opcode]] = {
+    val uop1Src = Option(uop).map(_.copy()).map(func).orNull
+    val uop2Src = Option(uop).map(_.copy()).map(func).map(_ + Src1Vp).orNull
+
+    val sew = sewFunc(SewPattern)
+    SeqMap(
+      sew ## m8 -> Seq.empty,
+      sew ## m4 -> Seq.fill(4)(uop2Src),
+      sew ## m2 -> Seq.fill(2)(uop2Src),
+      sew ## m1 -> Seq.fill(1)(uop2Src),
+    ) ++
+      SeqMap(sew.sewValue match {
+        case 8 | 16 | 32 => sew ## mf2 -> Seq.fill(1)(uop1Src)
+        case _ => sew ## mf2 -> Seq.empty
+      }) ++
+      SeqMap(sew.sewValue match {
+        case 8 | 16  => sew ## mf4 -> Seq.fill(1)(uop1Src)
+        case _ => sew ## mf4 -> Seq.empty
+      }) ++
+      SeqMap(sew.sewValue match {
+        case 8 => sew ## mf8 -> Seq.fill(1)(uop1Src)
+        case _ => sew ## mf8 -> Seq.empty
+      })
+  }
+
   private def dupF2N(
     e8uop : => Opcode,
     e16uop: => Opcode,
@@ -270,6 +301,20 @@ object SplitTable {
     e8SeqMap ++ e16SeqMap ++ e32SeqMap
   }
 
+  private def dupF2Ncvt(
+    e8uop : => Opcode,
+    e16uop: => Opcode,
+    e32uop: => Opcode,
+  )(
+    func: Opcode => Opcode,
+  ): SeqMap[SewLmulPattern, Seq[Opcode]] = {
+    val e8SeqMap  = dupF2Ncvt(_.e8)(e8uop)(func)
+    val e16SeqMap = dupF2Ncvt(_.e16)(e16uop)(func)
+    val e32SeqMap = dupF2Ncvt(_.e32)(e32uop)(func)
+
+    e8SeqMap ++ e16SeqMap ++ e32SeqMap
+  }
+
   private def same(
     uops: => Seq[Opcode]
   ): SeqMap[SewLmulPattern, Seq[Opcode]] = {
@@ -983,20 +1028,20 @@ object SplitTable {
 
       VFWCVT_XU_F_V     -> dupF2W(null, vfcvt_ui32_fp16, vfcvt_ui64_fp32)(_ + Src2Vp),
       VFWCVT_X_F_V      -> dupF2W(null, vfcvt_si32_fp16, vfcvt_si64_fp32)(_ + Src2Vp),
-      VFWCVT_F_XU_V     -> dupF2W(null, vfcvt_fp32_ui16, vfcvt_fp64_ui32)(_ + Src2Vp),
-      VFWCVT_F_X_V      -> dupF2W(null, vfcvt_fp32_si16, vfcvt_fp64_si32)(_ + Src2Vp),
+      VFWCVT_F_XU_V     -> dupF2W(vfcvt_fp16_ui8, vfcvt_fp32_ui16, vfcvt_fp64_ui32)(_ + Src2Vp),
+      VFWCVT_F_X_V      -> dupF2W(vfcvt_fp16_si8, vfcvt_fp32_si16, vfcvt_fp64_si32)(_ + Src2Vp),
       VFWCVT_F_F_V      -> dupF2W(null, vfcvt_fp32_fp16, vfcvt_fp64_fp32)(_ + Src2Vp),
       VFWCVT_RTZ_XU_F_V -> dupF2W(null, vfcvt_ui32_fp16, vfcvt_ui64_fp32)(_ + Src2Vp),
       VFWCVT_RTZ_X_F_V  -> dupF2W(null, vfcvt_si32_fp16, vfcvt_si64_fp32)(_ + Src2Vp),
 
-      VFNCVT_XU_F_W     -> dupF2N(vfcvt_ui8_fp16, vfcvt_ui16_fp32, vfcvt_ui32_fp64)(_ + Src2Vp),
-      VFNCVT_X_F_W      -> dupF2N(vfcvt_si8_fp16, vfcvt_si16_fp32, vfcvt_si32_fp64)(_ + Src2Vp),
-      VFNCVT_F_XU_W     -> dupF2N(null, vfcvt_fp16_ui32, vfcvt_fp32_ui64)(_ + Src2Vp),
-      VFNCVT_F_X_W      -> dupF2N(null, vfcvt_fp16_si32, vfcvt_fp32_si64)(_ + Src2Vp),
-      VFNCVT_F_F_W      -> dupF2N(null, vfcvt_fp16_fp32, vfcvt_fp32_fp64)(_ + Src2Vp),
-      VFNCVT_ROD_F_F_W  -> dupF2N(null, vfcvt_fp16_fp32, vfcvt_fp32_fp64)(_ + Src2Vp),
-      VFNCVT_RTZ_XU_F_W -> dupF2N(vfcvt_ui8_fp16, vfcvt_ui16_fp32, vfcvt_ui32_fp64)(_ + Src2Vp),
-      VFNCVT_RTZ_X_F_W  -> dupF2N(vfcvt_si8_fp16, vfcvt_si16_fp32, vfcvt_si32_fp64)(_ + Src2Vp),
+      VFNCVT_XU_F_W     -> dupF2Ncvt(vfcvt_ui8_fp16, vfcvt_ui16_fp32, vfcvt_ui32_fp64)(_ + Src2Vp),
+      VFNCVT_X_F_W      -> dupF2Ncvt(vfcvt_si8_fp16, vfcvt_si16_fp32, vfcvt_si32_fp64)(_ + Src2Vp),
+      VFNCVT_F_XU_W     -> dupF2Ncvt(null, vfcvt_fp16_ui32, vfcvt_fp32_ui64)(_ + Src2Vp),
+      VFNCVT_F_X_W      -> dupF2Ncvt(null, vfcvt_fp16_si32, vfcvt_fp32_si64)(_ + Src2Vp),
+      VFNCVT_F_F_W      -> dupF2Ncvt(null, vfcvt_fp16_fp32, vfcvt_fp32_fp64)(_ + Src2Vp),
+      VFNCVT_ROD_F_F_W  -> dupF2Ncvt(null, vfcvt_fp16_fp32, vfcvt_fp32_fp64)(_ + Src2Vp),
+      VFNCVT_RTZ_XU_F_W -> dupF2Ncvt(vfcvt_ui8_fp16, vfcvt_ui16_fp32, vfcvt_ui32_fp64)(_ + Src2Vp),
+      VFNCVT_RTZ_X_F_W  -> dupF2Ncvt(vfcvt_si8_fp16, vfcvt_si16_fp32, vfcvt_si32_fp64)(_ + Src2Vp),
 
       // VFUNARY1
       VFSQRT_V          -> dup(null, vfsqrt_fp16, vfsqrt_fp32, vfsqrt_fp64)(_ + Src2Vp),
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitType.scala b/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitType.scala
index 3d5c279850e..aff018995f3 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitType.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitType.scala
@@ -34,6 +34,7 @@ object SplitType extends ChiselEnum {
 
   val VLSNONIDX            = Value(b"11000")
   val VLSNONIDXFF          = Value(b"11001")
+  val VFNCVT               = Value(b"11010")
 
   lazy val maxValue = this.all.map(_.litValue.toInt).max
 
@@ -70,4 +71,3 @@ object SplitTypeOH extends OHEnumeration {
   lazy val all: Seq[Type] = SplitType.all.map(x => this.apply(x))
   lazy val allBitPat: Seq[BitPat] = all.map(x => BitPat("b" + BitPat(x).rawString.replace('0', '?')))
 }
-
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/UopNumModule.scala b/src/main/scala/xiangshan/backend/vector/Decoder/UopNumModule.scala
index ef3430d6ef7..b00ebbd5a5b 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/UopNumModule.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/UopNumModule.scala
@@ -177,6 +177,9 @@ class UopNumDecoder(val splitTypeOneHot: Boolean = false) extends Module with Ha
 
   if (splitTypeOneHot) {
     out.uopNumOH := Mux1H(Seq(
+      Cat(Seq(
+        VFNCVT,
+      ).map(_.litValue).map(i => in.splitTypeOH(i))).orR -> lmulOH,
       Cat(Seq(
         WVV,
         WVW,
diff --git a/src/main/scala/xiangshan/backend/vector/fu/Func.scala b/src/main/scala/xiangshan/backend/vector/fu/Func.scala
index fbad68b9f77..97e702f98cf 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/Func.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/Func.scala
@@ -158,7 +158,7 @@ object Func {
     val vxsatE8: Option[Vec[UInt]] = Option.when(cfg.writeVxsat)(Vec(vlenb, Vxsat()))
     val narrowVxsatE8: Option[Vec[UInt]] = Option.when(cfg.writeVxsat)(Vec(vlenb / 2, Vxsat()))
     val fflagsE8: Option[Vec[UInt]] = Option.when(cfg.writeFflags)(Vec(vlenb, Fflags()))
-    val narrowFflagsE8: Option[Vec[UInt]] = Option.when(cfg.writeFflags)(Vec(vlenb, Fflags()))
+    val narrowFflagsE8: Option[Vec[UInt]] = Option.when(cfg.writeFflags)(Vec(vlenb / 2, Fflags()))
 
     // Todo: floatpoint data before normalizing
   }
diff --git a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
index 2fcb8af79ce..8a99315dfa5 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
@@ -195,11 +195,13 @@ case class VecFuConfig (
   def needWidenOut: Boolean = FuType.FuTypeOrR(
     this.fuType,
     FuType.vialu,
+    FuType.vfcvt,
   )
 
   def needNarrowOut: Boolean = FuType.FuTypeOrR(
     this.fuType,
     FuType.vialu,
+    FuType.vfcvt,
   )
 
   def isSta: Boolean = name.contains("sta")
```
