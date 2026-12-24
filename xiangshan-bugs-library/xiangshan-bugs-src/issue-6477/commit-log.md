# Commit Log
- Issue: #6477
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6477
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6477
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6477
- Changed files: 7
- Additions: 42
- Deletions: 525

## Files
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/decode/DecodeUnit.scala`
- `src/main/scala/xiangshan/backend/decode/FusionDecoder.scala`
- `src/main/scala/xiangshan/backend/decode/Instructions.scala`
- `src/main/scala/xiangshan/backend/decode/isa/CustomInstructions.scala`
- `src/main/scala/xiangshan/backend/rename/Rename.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index 9aedeb7786d..38658940acb 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -19,8 +19,6 @@ package xiangshan
 import chisel3._
 import chisel3.experimental.BundleLiterals._
 import chisel3.util._
-import chisel3.util.BitPat.bitPatToUInt
-import chisel3.util.experimental.decode.EspressoMinimizer
 import utility._
 import utils._
 import _root_.utils.{OptionWrapper, NamedUInt}
@@ -36,7 +34,6 @@ import xiangshan.frontend.FrontendRedirect
 import xiangshan.backend.Bundles.DynInst
 import xiangshan.backend.Bundles.UopIdx
 import xiangshan.backend.{BackendToIBufBundle, CtrlToFtqIO}
-import xiangshan.backend.decode.XDecode
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.NewCSR.Mcontrol6
 import xiangshan.backend.fu.NewCSR.Tdata1Bundle
@@ -153,21 +150,6 @@ class CtrlSignals(implicit p: Parameters) extends XSBundle {
   val replayInst = Bool()
   val canRobCompress = Bool()
 
-  private def allSignals = srcType.take(3) ++ Seq(fuType, fuOpType, rfWen, fpWen, vecWen,
-    isXSTrap, noSpecExec, blockBackward, flushPipe, canRobCompress, uopSplitType, selImm)
-
-  def decode(inst: UInt, table: Iterable[(BitPat, List[BitPat])]): CtrlSignals = {
-    val decoder = freechips.rocketchip.rocket.DecodeLogic(inst, XDecode.decodeDefault, table, EspressoMinimizer)
-    allSignals zip decoder foreach { case (s, d) => s := d }
-    commitType := DontCare
-    this
-  }
-
-  def decode(bit: List[BitPat]): CtrlSignals = {
-    allSignals.zip(bit.map(bitPatToUInt(_))).foreach{ case (s, d) => s := d }
-    this
-  }
-
   def isWFI: Bool = fuType === FuType.csr.U && fuOpType === CSROpType.wfi
   def isSoftPrefetch: Bool = {
     fuType === FuType.alu.U && fuOpType === ALUOpType.or && selImm === SelImm.IMM_I && ldest === 0.U
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 20013e03c35..a0b89ffc07d 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -2,7 +2,6 @@ package xiangshan.backend
 
 import org.chipsalliance.cde.config.Parameters
 import chisel3._
-import chisel3.util.BitPat.bitPatToUInt
 import chisel3.util._
 import utils.BundleUtils.makeValid
 import utils.{NamedUInt, OptionWrapper}
@@ -10,7 +9,7 @@ import xiangshan._
 import xiangshan.backend.datapath.DataConfig._
 import xiangshan.backend.datapath.{DataSource, WakeUpConfig}
 import xiangshan.backend.datapath.WbConfig.PregWB
-import xiangshan.backend.decode.{ImmUnion, XDecode}
+import xiangshan.backend.decode.ImmUnion
 import xiangshan.backend.exu.ExeUnitParams
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.fpu.Bundles.Frm
@@ -191,18 +190,6 @@ object Bundles {
 
     val debug = OptionWrapper(backendParams.debugEn, new DecodeOutUopDebug())
 
-    private def allSignals = srcType.take(3) ++ Seq(fuType, fuOpType, rfWen, fpWen, vecWen,
-      waitForward, blockBackward, flushPipe, canRobCompress, uopSplitType, selImm)
-
-    def decode(inst: UInt, table: Iterable[(BitPat, List[BitPat])]): DecodeOutUop = {
-      val decoder: Seq[UInt] = ListLookup(
-        inst, XDecode.decodeDefault.map(bitPatToUInt),
-        table.map { case (pat, pats) => (pat, pats.map(bitPatToUInt)) }.toArray
-      )
-      allSignals zip decoder foreach { case (s, d) => s := d }
-      this
-    }
-
     def isSoftPrefetch: Bool = {
       fuType === FuType.alu.U && fuOpType === ALUOpType.or && selImm === SelImm.IMM_I && ldest === 0.U
     }
diff --git a/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala b/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala
index 62863c9ddc4..dc4b67b1c15 100644
--- a/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala
+++ b/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala
@@ -18,373 +18,9 @@ package xiangshan.backend.decode
 
 import chisel3._
 import chisel3.util._
-import freechips.rocketchip.rocket.CustomInstructions._
-import freechips.rocketchip.rocket.Instructions._
-import freechips.rocketchip.util.uintToBitPat
 import utility._
 import xiangshan._
-import xiangshan.backend.decode.Zabha._
-import xiangshan.backend.decode.isa.CSRReadOnlyBlockInstructions._
 import xiangshan.backend.decode.isa.bitfield.{InstVType, XSInstBitFields}
-import xiangshan.backend.fu.FuType
-import yunsuan.MULOpType
-
-/**
- * Abstract trait giving defaults and other relevant values to different Decode constants/
- */
-trait DecodeConstants {
-  // This X should be used only in 1-bit signal. Otherwise, use BitPat("b???") to align with the width of UInt.
-  def X = BitPat("b0")
-  def N = BitPat("b0")
-  def Y = BitPat("b1")
-  def T = true
-  def F = false
-
-  def decodeDefault: List[BitPat] = // illegal instruction
-    //   srcType(0) srcType(1) srcType(2) fuType    fuOpType    rfWen
-    //   |          |          |          |         |           |  fpWen
-    //   |          |          |          |         |           |  |  vecWen
-    //   |          |          |          |         |           |  |  |  noSpecExec
-    //   |          |          |          |         |           |  |  |  |  blockBackward
-    //   |          |          |          |         |           |  |  |  |  |  flushPipe
-    //   |          |          |          |         |           |  |  |  |  |  |  canRobCompress
-    //   |          |          |          |         |           |  |  |  |  |  |  |  uopSplitType
-    //   |          |          |          |         |           |  |  |  |  |  |  |  |               selImm
-    //   |          |          |          |         |           |  |  |  |  |  |  |  |               |
-    List(SrcType.X, SrcType.X, SrcType.X, FuType.X, FuOpType.X, N, N, N, N, N, N, N, UopSplitType.X, SelImm.X) // Use SelImm to indicate invalid instr
-
-  val decodeArray: Array[(BitPat, XSDecodeBase)]
-  final def table: Array[(BitPat, List[BitPat])] = decodeArray.map(x => (x._1, x._2.generate()))
-}
-
-
-
-abstract class XSDecodeBase {
-  def X = BitPat("b?")
-  def N = BitPat("b0")
-  def Y = BitPat("b1")
-  def T = true
-  def F = false
-  def generate() : List[BitPat]
-}
-
-case class XSDecode(
-  src1: BitPat, src2: BitPat, src3: BitPat,
-  fu: FuType.OHType, fuOp: BitPat, selImm: BitPat,
-  uopSplitType: BitPat = UopSplitType.X,
-  xWen: Boolean = false,
-  fWen: Boolean = false,
-  vWen: Boolean = false,
-  mWen: Boolean = false,
-  noSpec: Boolean = false,
-  blockBack: Boolean = false,
-  flushPipe: Boolean = false,
-  canRobCompress: Boolean = false,
-) extends XSDecodeBase {
-  def generate() : List[BitPat] = {
-    List (src1, src2, src3, BitPat(fu.U(FuType.num.W)), fuOp, xWen.B, fWen.B, (vWen || mWen).B, noSpec.B, blockBack.B, flushPipe.B, canRobCompress.B, uopSplitType, selImm)
-  }
-}
-
-/**
- * Overall Decode constants
- */
-object XDecode extends DecodeConstants {
-  val decodeArray: Array[(BitPat, XSDecodeBase)] = Array(
-    // RV32I
-    LW      -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.ldu, LSUOpType.lw  , SelImm.IMM_I, xWen = T),
-    LH      -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.ldu, LSUOpType.lh  , SelImm.IMM_I, xWen = T),
-    LHU     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.ldu, LSUOpType.lhu , SelImm.IMM_I, xWen = T),
-    LB      -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.ldu, LSUOpType.lb  , SelImm.IMM_I, xWen = T),
-    LBU     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.ldu, LSUOpType.lbu , SelImm.IMM_I, xWen = T),
-    SW      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.stu, LSUOpType.sw  , SelImm.IMM_S          ),
-    SH      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.stu, LSUOpType.sh  , SelImm.IMM_S          ),
-    SB      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.stu, LSUOpType.sb  , SelImm.IMM_S          ),
-    LUI     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.add , SelImm.IMM_U, xWen = T, canRobCompress = T),
-    ADDI    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.add , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    ANDI    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.and , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    ORI     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.or  , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    XORI    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.xor , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SLTI    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.slt , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SLTIU   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.sltu, SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SLL     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sll , SelImm.X    , xWen = T, canRobCompress = T),
-    ADD     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.add , SelImm.X    , xWen = T, canRobCompress = T),
-    SUB     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sub , SelImm.X    , xWen = T, canRobCompress = T),
-    SLT     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.slt , SelImm.X    , xWen = T, canRobCompress = T),
-    SLTU    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sltu, SelImm.X    , xWen = T, canRobCompress = T),
-    AND     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.and , SelImm.X    , xWen = T, canRobCompress = T),
-    OR      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.or  , SelImm.X    , xWen = T, canRobCompress = T),
-    XOR     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.xor , SelImm.X    , xWen = T, canRobCompress = T),
-    SRA     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sra , SelImm.X    , xWen = T, canRobCompress = T),
-    SRL     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.srl , SelImm.X    , xWen = T, canRobCompress = T),
-
-    // RV64I （extend from RV32I)
-    LD      -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.ldu, LSUOpType.ld  , SelImm.IMM_I, xWen = T),
-    LWU     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.ldu, LSUOpType.lwu , SelImm.IMM_I, xWen = T),
-    SD      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.stu, LSUOpType.sd  , SelImm.IMM_S          ),
-
-    SLLI    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.sll , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SRLI    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.srl , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SRAI    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.sra , SelImm.IMM_I, xWen = T, canRobCompress = T),
-
-    ADDIW   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.addw, SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SLLIW   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.sllw, SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SRAIW   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.sraw, SelImm.IMM_I, xWen = T, canRobCompress = T),
-    SRLIW   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.srlw, SelImm.IMM_I, xWen = T, canRobCompress = T),
-
-    ADDW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.addw, SelImm.X    , xWen = T, canRobCompress = T),
-    SUBW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.subw, SelImm.X    , xWen = T, canRobCompress = T),
-    SLLW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sllw, SelImm.X    , xWen = T, canRobCompress = T),
-    SRAW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sraw, SelImm.X    , xWen = T, canRobCompress = T),
-    SRLW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.srlw, SelImm.X    , xWen = T, canRobCompress = T),
-
-    // RV64M
-    MUL     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mul, MULOpType.mul   , SelImm.X, xWen = T, canRobCompress = T),
-    MULH    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mul, MULOpType.mulh  , SelImm.X, xWen = T, canRobCompress = T),
-    MULHU   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mul, MULOpType.mulhu , SelImm.X, xWen = T, canRobCompress = T),
-    MULHSU  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mul, MULOpType.mulhsu, SelImm.X, xWen = T, canRobCompress = T),
-    MULW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mul, MULOpType.mulw  , SelImm.X, xWen = T, canRobCompress = T),
-
-    DIV     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.div   , SelImm.X, xWen = T, canRobCompress = T),
-    DIVU    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.divu  , SelImm.X, xWen = T, canRobCompress = T),
-    REM     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.rem   , SelImm.X, xWen = T, canRobCompress = T),
-    REMU    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.remu  , SelImm.X, xWen = T, canRobCompress = T),
-    DIVW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.divw  , SelImm.X, xWen = T, canRobCompress = T),
-    DIVUW   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.divuw , SelImm.X, xWen = T, canRobCompress = T),
-    REMW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.remw  , SelImm.X, xWen = T, canRobCompress = T),
-    REMUW   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.div, DIVOpType.remuw , SelImm.X, xWen = T, canRobCompress = T),
-
-    AUIPC   -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.jmp, JumpOpType.auipc, SelImm.IMM_U , xWen = T),
-    JAL     -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.jmp, JumpOpType.jal  , SelImm.IMM_UJ, xWen = T),
-    JALR    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.jmp, JumpOpType.jalr , SelImm.IMM_I , xWen = T),
-    BEQ     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.brh, BRUOpType.beq   , SelImm.IMM_SB          ),
-    BNE     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.brh, BRUOpType.bne   , SelImm.IMM_SB          ),
-    BGE     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.brh, BRUOpType.bge   , SelImm.IMM_SB          ),
-    BGEU    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.brh, BRUOpType.bgeu  , SelImm.IMM_SB          ),
-    BLT     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.brh, BRUOpType.blt   , SelImm.IMM_SB          ),
-    BLTU    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.brh, BRUOpType.bltu  , SelImm.IMM_SB          ),
-
-    // System, the immediate12 holds the CSR register.
-
-    CSRRW   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt , SelImm.IMM_Z, xWen = T, noSpec = T, blockBack = T),
-    CSRRS   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.set , SelImm.IMM_Z, xWen = T, noSpec = T, blockBack = T),
-    CSRRC   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.clr , SelImm.IMM_Z, xWen = T, noSpec = T, blockBack = T),
-
-    CSRRWI  -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrti, SelImm.IMM_Z, xWen = T, noSpec = T, blockBack = T),
-    CSRRSI  -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.seti, SelImm.IMM_Z, xWen = T, noSpec = T, blockBack = T),
-    CSRRCI  -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.clri, SelImm.IMM_Z, xWen = T, noSpec = T, blockBack = T),
-    // CSROpType is useless in read only csrInstr, because Wen is false and wdata is dependent on CSROpType.
-    CSRs_readOnly -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z),
-    CSRs_fflags   -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_fcsr     -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_vxsat    -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_vcsr     -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_vstart   -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_sstatus  -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_vsstatus -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_mstatus  -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_hstatus  -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_mnstatus -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_dcsr     -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_vtype    -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T),
-    CSRs_mireg    -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_sireg    -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_vsireg   -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_mtopi    -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_stopi    -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_vstopi   -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_mtopei   -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_stopei   -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-    CSRs_vstopei  -> XSDecode(SrcType.X, SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrt, SelImm.IMM_Z, noSpec = T, blockBack = T),
-
-    EBREAK  -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.jmp, SelImm.IMM_I, xWen = T, noSpec = T, blockBack = T),
-    ECALL   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.jmp, SelImm.IMM_I, xWen = T, noSpec = T, blockBack = T),
-    SRET    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.jmp, SelImm.IMM_I, xWen = T, noSpec = T, blockBack = T),
-    MRET    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.jmp, SelImm.IMM_I, xWen = T, noSpec = T, blockBack = T),
-    MNRET   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.jmp, SelImm.IMM_I, xWen = T, noSpec = T, blockBack = T),
-    DRET    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.csr, CSROpType.jmp, SelImm.IMM_I, xWen = T, noSpec = T, blockBack = T),
-    WFI     -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.csr, CSROpType.wfi, SelImm.X    , xWen = T, noSpec = T, blockBack = T),
-
-    SFENCE_VMA -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.fence, FenceOpType.sfence, SelImm.X, noSpec = T, blockBack = T, flushPipe = T),
-    FENCE_I    -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.fence, FenceOpType.fencei, SelImm.X, noSpec = T, blockBack = T, flushPipe = T),
-    FENCE      -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.fence, FenceOpType.fence , SelImm.X, noSpec = T, blockBack = T, flushPipe = T),
-    PAUSE      -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.fence, FenceOpType.fence , SelImm.X, noSpec = T, blockBack = T, flushPipe = T),
-
-    // Zawrs
-    WRS_NTO -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrs_nto, SelImm.X , noSpec = T, blockBack = T),
-    WRS_STO -> XSDecode(SrcType.pc , SrcType.imm, SrcType.X, FuType.csr, CSROpType.wrs_sto, SelImm.X , noSpec = T, blockBack = T),
-
-    // RV64A
-    AMOADD_B  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoadd_b , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOXOR_B  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoxor_b , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOSWAP_B -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoswap_b, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOAND_B  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoand_b , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOOR_B   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoor_b  , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMIN_B  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomin_b , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMINU_B -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amominu_b, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAX_B  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomax_b , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAXU_B -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomaxu_b, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-
-    AMOADD_H  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoadd_h , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOXOR_H  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoxor_h , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOSWAP_H -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoswap_h, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOAND_H  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoand_h , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOOR_H   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoor_h  , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMIN_H  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomin_h , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMINU_H -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amominu_h, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAX_H  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomax_h , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAXU_H -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomaxu_h, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-
-    AMOADD_W  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoadd_w , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOXOR_W  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoxor_w , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOSWAP_W -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoswap_w, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOAND_W  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoand_w , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOOR_W   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoor_w  , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMIN_W  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomin_w , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMINU_W -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amominu_w, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAX_W  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomax_w , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAXU_W -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomaxu_w, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-
-    AMOADD_D  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoadd_d , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOXOR_D  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoxor_d , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOSWAP_D -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoswap_d, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOAND_D  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoand_d , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOOR_D   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amoor_d  , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMIN_D  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomin_d , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMINU_D -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amominu_d, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAX_D  -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomax_d , SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    AMOMAXU_D -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.amomaxu_d, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-
-    LR_W    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.mou, LSUOpType.lr_w, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    LR_D    -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.mou, LSUOpType.lr_d, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    SC_W    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.sc_w, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-    SC_D    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.mou, LSUOpType.sc_d, SelImm.X, xWen = T, noSpec = T, blockBack = T),
-  )
-}
-
-object BitmanipDecode extends DecodeConstants{
-  /*
-    Note: Some Bitmanip instruction may have different OP code between rv32 and rv64.
-    Including pseudo instruction like zext.h, and different funct12 like rev8.
-    If some day we need to support change XLEN via CSR, we should care about this.
-   */
-  val decodeArray: Array[(BitPat, XSDecodeBase)] = Array(
-    // Zba
-    ADD_UW    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.adduw   , SelImm.X    , xWen = T, canRobCompress = T),
-    SH1ADD    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sh1add  , SelImm.X    , xWen = T, canRobCompress = T),
-    SH1ADD_UW -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sh1adduw, SelImm.X    , xWen = T, canRobCompress = T),
-    SH2ADD    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sh2add  , SelImm.X    , xWen = T, canRobCompress = T),
-    SH2ADD_UW -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sh2adduw, SelImm.X    , xWen = T, canRobCompress = T),
-    SH3ADD    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sh3add  , SelImm.X    , xWen = T, canRobCompress = T),
-    SH3ADD_UW -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.sh3adduw, SelImm.X    , xWen = T, canRobCompress = T),
-    SLLI_UW   -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.slliuw  , SelImm.IMM_I, xWen = T, canRobCompress = T),
-
-    // Zbb
-    ANDN      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.andn    , SelImm.X    , xWen = T, canRobCompress = T),
-    ORN       -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.orn     , SelImm.X    , xWen = T, canRobCompress = T),
-    XNOR      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.xnor    , SelImm.X    , xWen = T, canRobCompress = T),
-
-    CLZ       -> XSDecode(SrcType.reg, SrcType.DC , SrcType.X, FuType.bku, BKUOpType.clz     , SelImm.X    , xWen = T, canRobCompress = T),
-    CLZW      -> XSDecode(SrcType.reg, SrcType.DC , SrcType.X, FuType.bku, BKUOpType.clzw    , SelImm.X    , xWen = T, canRobCompress = T),
-    CTZ       -> XSDecode(SrcType.reg, SrcType.DC , SrcType.X, FuType.bku, BKUOpType.ctz     , SelImm.X    , xWen = T, canRobCompress = T),
-    CTZW      -> XSDecode(SrcType.reg, SrcType.DC , SrcType.X, FuType.bku, BKUOpType.ctzw    , SelImm.X    , xWen = T, canRobCompress = T),
-
-    CPOP      -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.cpop    , SelImm.X    , xWen = T, canRobCompress = T),
-    CPOPW     -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.cpopw   , SelImm.X    , xWen = T, canRobCompress = T),
-
-    MAX       -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.max     , SelImm.X    , xWen = T, canRobCompress = T),
-    MAXU      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.maxu    , SelImm.X    , xWen = T, canRobCompress = T),
-    MIN       -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.min     , SelImm.X    , xWen = T, canRobCompress = T),
-    MINU      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.minu    , SelImm.X    , xWen = T, canRobCompress = T),
-
-    SEXT_B    -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.alu, ALUOpType.sextb   , SelImm.X    , xWen = T, canRobCompress = T),
-    SEXT_H    -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.alu, ALUOpType.sexth   , SelImm.X    , xWen = T, canRobCompress = T),
-    // zext.h in rv64 is shared with packw in Zbkb with rs2 = $0.
-    // If we configured to have no Zbkb, we should add zext.h here.
-
-    ROL       -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.rol     , SelImm.X    , xWen = T, canRobCompress = T),
-    ROLW      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.rolw    , SelImm.X    , xWen = T, canRobCompress = T),
-    ROR       -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.ror     , SelImm.X    , xWen = T, canRobCompress = T),
-    RORI      -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.ror     , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    RORIW     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.rorw    , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    RORW      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.rorw    , SelImm.X    , xWen = T, canRobCompress = T),
-
-    ORC_B     -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.alu, ALUOpType.orcb    , SelImm.X    , xWen = T, canRobCompress = T),
-
-    REV8      -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.alu, ALUOpType.rev8    , SelImm.X    , xWen = T, canRobCompress = T),
-
-    // Zbc
-    CLMUL     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.clmul   , SelImm.X    , xWen = T, canRobCompress = T),
-    CLMULH    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.clmulh  , SelImm.X    , xWen = T, canRobCompress = T),
-    CLMULR    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.clmulr  , SelImm.X    , xWen = T, canRobCompress = T),
-
-    // Zbs
-    BCLR      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.bclr    , SelImm.X    , xWen = T, canRobCompress = T),
-    BCLRI     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.bclr    , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    BEXT      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.bext    , SelImm.X    , xWen = T, canRobCompress = T),
-    BEXTI     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.bext    , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    BINV      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.binv    , SelImm.X    , xWen = T, canRobCompress = T),
-    BINVI     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.binv    , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    BSET      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.bset    , SelImm.X    , xWen = T, canRobCompress = T),
-    BSETI     -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.bset    , SelImm.IMM_I, xWen = T, canRobCompress = T),
-
-    // Zbkb
-    // rol, rolw, ror,rori, roriw, rorw, andn, orn, xnor, rev8 is in Zbb
-    PACK      -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.pack    , SelImm.X    , xWen = T, canRobCompress = T),
-    PACKH     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.packh   , SelImm.X    , xWen = T, canRobCompress = T),
-    PACKW     -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.alu, ALUOpType.packw   , SelImm.X    , xWen = T, canRobCompress = T),
-    BREV8     -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.alu, ALUOpType.revb    , SelImm.X    , xWen = T, canRobCompress = T),
-    // If configured to RV32, we should add zip and unzip.
-
-    // Zbkc
-    // clmul, clmulh is in Zbc
-
-    // Zbkx
-    XPERM4    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.xpermn  , SelImm.X    , xWen = T, canRobCompress = T),
-    XPERM8    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.xpermb  , SelImm.X    , xWen = T, canRobCompress = T),
-  )
-}
-
-object ScalarCryptoDecode extends DecodeConstants {
-  val decodeArray: Array[(BitPat, XSDecodeBase)] = Array(
-    // Zknd: NIST Suite: AES Decryption
-    AES64DS    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.aes64ds   , SelImm.X    , xWen = T, canRobCompress = T),
-    AES64DSM   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.aes64dsm  , SelImm.X    , xWen = T, canRobCompress = T),
-    AES64IM    -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.aes64im   , SelImm.X    , xWen = T, canRobCompress = T),
-    AES64KS1I  -> XSDecode(SrcType.reg, SrcType.imm, SrcType.X, FuType.bku, BKUOpType.aes64ks1i , SelImm.IMM_I, xWen = T, canRobCompress = T),
-    AES64KS2   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.aes64ks2  , SelImm.X    , xWen = T, canRobCompress = T),
-
-    // Zkne: NIST Suite: AES Encryption
-    // aes64ks1i, aes64ks2 is in Zknd
-    AES64ES    -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.aes64es   , SelImm.X    , xWen = T, canRobCompress = T),
-    AES64ESM   -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.bku, BKUOpType.aes64esm  , SelImm.X    , xWen = T, canRobCompress = T),
-
-    // Zknh: NIST Suite: Hash Function Instructions
-    SHA256SIG0 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha256sig0, SelImm.X    , xWen = T, canRobCompress = T),
-    SHA256SIG1 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha256sig1, SelImm.X    , xWen = T, canRobCompress = T),
-    SHA256SUM0 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha256sum0, SelImm.X    , xWen = T, canRobCompress = T),
-    SHA256SUM1 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha256sum1, SelImm.X    , xWen = T, canRobCompress = T),
-    SHA512SIG0 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha512sig0, SelImm.X    , xWen = T, canRobCompress = T),
-    SHA512SIG1 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha512sig1, SelImm.X    , xWen = T, canRobCompress = T),
-    SHA512SUM0 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha512sum0, SelImm.X    , xWen = T, canRobCompress = T),
-    SHA512SUM1 -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sha512sum1, SelImm.X    , xWen = T, canRobCompress = T),
-
-    // Zksh: ShangMi Suite: SM3 Hash Function Instructions
-    SM3P0      -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sm3p0     , SelImm.X    , xWen = T, canRobCompress = T),
-    SM3P1      -> XSDecode(SrcType.reg, SrcType.DC,  SrcType.X, FuType.bku, BKUOpType.sm3p1     , SelImm.X    , xWen = T, canRobCompress = T),
-  )
-}
-
-/**
- * XiangShan Debug Decode constants
- */
-object XSDebugDecode extends DecodeConstants {
-  def TRAP = BitPat("b000000000000?????000000001101011") // CustomTrapPattern
-  def SIM_TRIG = BitPat("b11011111101010010010000000010011") // HINT, slti x0, x18, -518
-  val decodeArray: Array[(BitPat, XSDecodeBase)] = Array(
-    TRAP    -> XSDecode(SrcType.imm, SrcType.imm, SrcType.X, FuType.alu, ALUOpType.xstrap, SelImm.IMM_I, blockBack = T)
-  )
-}
 
 abstract class Imm(val len: Int, val typEncode: UInt) {
   def toImm32(minBits: UInt): UInt = do_toImm32(minBits(len - 1, 0))
@@ -414,7 +50,7 @@ case class Imm_B() extends Imm(12, SelImm.IMM_SB) {
     Cat(instr(31), instr(7), instr(30, 25), instr(11, 8))
 }
 
-case class Imm_U() extends Imm(20, SelImm.IMM_U){
+case class Imm_U() extends Imm(20, SelImm.IMM_U) {
   override def do_toImm32(minBits: UInt): UInt = Cat(minBits(len - 1, 0), 0.U(12.W))
 
   override def minBitsFromInstr(instr: UInt): UInt = {
@@ -422,7 +58,7 @@ case class Imm_U() extends Imm(20, SelImm.IMM_U){
   }
 }
 
-case class Imm_J() extends Imm(20, SelImm.IMM_UJ){
+case class Imm_J() extends Imm(20, SelImm.IMM_UJ) {
   override def do_toImm32(minBits: UInt): UInt = SignExt(Cat(minBits, 0.U(1.W)), 32)
 
   override def minBitsFromInstr(instr: UInt): UInt = {
@@ -430,7 +66,7 @@ case class Imm_J() extends Imm(20, SelImm.IMM_UJ){
   }
 }
 
-case class Imm_Z() extends Imm(12 + 5 + 5, SelImm.IMM_Z){
+case class Imm_Z() extends Imm(12 + 5 + 5, SelImm.IMM_Z) {
   override def do_toImm32(minBits: UInt): UInt = minBits
 
   override def minBitsFromInstr(instr: UInt): UInt = {
@@ -458,7 +94,7 @@ case class Imm_Z() extends Imm(12 + 5 + 5, SelImm.IMM_Z){
   }
 }
 
-case class Imm_OPIVIS() extends Imm(5, SelImm.IMM_OPIVIS){
+case class Imm_OPIVIS() extends Imm(5, SelImm.IMM_OPIVIS) {
   override def do_toImm32(minBits: UInt): UInt = SignExt(minBits, 32)
 
   override def extract(width: Int)(imm: UInt): UInt = SignExt(imm.take(5), width)
@@ -468,7 +104,7 @@ case class Imm_OPIVIS() extends Imm(5, SelImm.IMM_OPIVIS){
   }
 }
 
-case class Imm_OPIVIU() extends Imm(5, SelImm.IMM_OPIVIU){
+case class Imm_OPIVIU() extends Imm(5, SelImm.IMM_OPIVIU) {
   override def do_toImm32(minBits: UInt): UInt = ZeroExt(minBits, 32)
 
   override def extract(width: Int)(imm: UInt): UInt = ZeroExt(imm.take(5), width)
@@ -478,7 +114,7 @@ case class Imm_OPIVIU() extends Imm(5, SelImm.IMM_OPIVIU){
   }
 }
 
-case class Imm_FI() extends Imm(5, SelImm.IMM_FI){
+case class Imm_FI() extends Imm(5, SelImm.IMM_FI) {
   override def do_toImm32(minBits: UInt): UInt = ZeroExt(minBits, 32)
 
   override def extract(width: Int)(imm: UInt): UInt = ZeroExt(imm.take(5), width)
@@ -488,12 +124,13 @@ case class Imm_FI() extends Imm(5, SelImm.IMM_FI){
   }
 }
 
-case class Imm_VSETVLI() extends Imm(11, SelImm.IMM_VSETVLI){
+case class Imm_VSETVLI() extends Imm(11, SelImm.IMM_VSETVLI) {
   override def do_toImm32(minBits: UInt): UInt = SignExt(minBits, 32)
 
   override def minBitsFromInstr(instr: UInt): UInt = {
     instr(30, 20)
   }
+
   /**
    * get VType from extended imm
    * @param extedImm
@@ -510,7 +147,7 @@ case class Imm_VSETVLI() extends Imm(11, SelImm.IMM_VSETVLI){
   }
 }
 
-case class Imm_VSETIVLI() extends Imm(15, SelImm.IMM_VSETIVLI){
+case class Imm_VSETIVLI() extends Imm(15, SelImm.IMM_VSETIVLI) {
   override def do_toImm32(minBits: UInt): UInt = SignExt(minBits, 32)
 
   override def minBitsFromInstr(instr: UInt): UInt = {
@@ -519,6 +156,7 @@ case class Imm_VSETIVLI() extends Imm(15, SelImm.IMM_VSETIVLI){
     val vtype8 = rvInst.ZIMM_VSETIVLI
     Cat(uimm5, vtype8)
   }
+
   /**
    * get VType from extended imm
    * @param extedImm
@@ -539,7 +177,7 @@ case class Imm_VSETIVLI() extends Imm(15, SelImm.IMM_VSETIVLI){
   }
 }
 
-case class Imm_LUI32() extends Imm(32, SelImm.IMM_LUI32){
+case class Imm_LUI32() extends Imm(32, SelImm.IMM_LUI32) {
   override def do_toImm32(minBits: UInt): UInt = minBits(31, 0)
 
   override def minBitsFromInstr(instr: UInt): UInt = {
@@ -547,7 +185,7 @@ case class Imm_LUI32() extends Imm(32, SelImm.IMM_LUI32){
   }
 }
 
-case class Imm_VRORVI() extends Imm(6, SelImm.IMM_VRORVI){
+case class Imm_VRORVI() extends Imm(6, SelImm.IMM_VRORVI) {
   override def do_toImm32(minBits: UInt): UInt = ZeroExt(minBits, 32)
 
   override def minBitsFromInstr(instr: UInt): UInt = {
@@ -572,7 +210,6 @@ object ImmUnion {
 
   // do not add special type lui32 to this, keep ImmUnion max len being 20.
   val imms = Seq(I, S, B, U, J, Z, OPIVIS, OPIVIU, FI, VSETVLI, VSETIVLI, VRORVI)
-  val maxLen = imms.maxBy(_.len).len
   val immSelMap = Seq(
     SelImm.IMM_I,
     SelImm.IMM_S,
@@ -587,5 +224,4 @@ object ImmUnion {
     SelImm.IMM_VSETIVLI,
     SelImm.IMM_VRORVI,
   ).zip(imms)
-  println(s"ImmUnion max len: $maxLen")
 }
diff --git a/src/main/scala/xiangshan/backend/decode/FusionDecoder.scala b/src/main/scala/xiangshan/backend/decode/FusionDecoder.scala
index 516944f381f..e62353419b9 100644
--- a/src/main/scala/xiangshan/backend/decode/FusionDecoder.scala
+++ b/src/main/scala/xiangshan/backend/decode/FusionDecoder.scala
@@ -35,9 +35,6 @@ abstract class BaseFusionCase(pair: Seq[Valid[UInt]])(implicit p: Parameters) {
   protected val inst2: XSInstBitFields = instr(1).asTypeOf(new XSInstBitFields)
 
   protected def instr: Seq[UInt] = pair.map(_.bits)
-  protected def pairValid: Bool = VecInit(pair.map(_.valid)).asUInt.andR
-  protected def instr1Rs1: UInt = inst1.RS1
-  protected def instr1Rs2: UInt = inst1.RS2
   protected def instr1Rd: UInt = inst1.RD
   def instr2Rs1: UInt = inst2.RS1
   def instr2Rs2: UInt = inst2.RS2
@@ -47,37 +44,12 @@ abstract class BaseFusionCase(pair: Seq[Valid[UInt]])(implicit p: Parameters) {
   protected def destToRs2: Bool = instr1Rd === instr2Rs2
   protected def instr2Rs1ToRs2: Bool = instr2Rs1 === instr2Rs2
 
-  protected def getInstrTable(pat: BitPat): List[BitPat] = {
-    // Only these instructions can be fused now
-    val allDecodeTable = XDecode.table ++ BitmanipDecode.table ++ ScalarCryptoDecode.table
-    allDecodeTable.filter(_._1 == pat).map(_._2).head
-  }
-  // Must sync these indices with MicroOp.decode
-  protected def getInstrFuType(pat: BitPat): BitPat = getInstrTable(pat)(3)
-  protected def getInstrFuOpType(pat: BitPat): BitPat = getInstrTable(pat)(4)
-  protected def getInstrSrc1Type(pat: BitPat): BitPat = getInstrTable(pat)(0)
-  protected def getInstrSrc2Type(pat: BitPat): BitPat = getInstrTable(pat)(1)
-
   def isValid: Bool
   // To optimize the timing, only these control signals can be affected by instruction fusion.
-  def thisInstr: Option[BitPat] = None
-  def fusedInstr: Option[BitPat] = None
   // By default, None means unchanged.
-  private def compareAndGet(func: BitPat => BitPat): Option[Int] = {
-    if (fusedInstr.isDefined) {
-      require(thisInstr.isDefined, "thisInstr must be defined to infer the ctrl signals")
-      val fused = func(fusedInstr.get)
-      // Only when the two instructions have different control field, we make it not None.
-      if (fused != func(thisInstr.get)) Some(fused.value.toInt) else None
-    } else None
-  }
-  // We assume only fuType, fuOpType, lsrc2 may be changed now.
-  def fuType: Option[Int] = compareAndGet(getInstrFuType)
-  def fuOpType: Option[UInt => UInt] = {
-    val t = compareAndGet(getInstrFuOpType)
-    if (t.isDefined) Some((_: UInt) => t.get.U) else None
-  }
-  def src2Type: Option[Int] = compareAndGet(getInstrSrc2Type)
+  def fuType: Option[Int] = None
+  def fuOpType: Option[UInt => UInt] = None
+  def src2Type: Option[Int] = None
   def selImm: Option[UInt] = None
   def getImm: Option[UInt] = None
   def lsrc2NeedZero: Boolean = false
@@ -99,8 +71,8 @@ class FusedAdduw(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFus
   def inst2Cond = instr(1) === Instructions.SRLI && inst2.SHAMT6 === 32.U
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && destToRs1
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD_UW)
+  override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.adduw)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedZero: Boolean = true
 
   def fusionName: String = "slli32_srli32"
@@ -114,8 +86,8 @@ class FusedZexth(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFus
   def inst2Cond = instr(1) === Instructions.SRLI && inst2.SHAMT6 === 48.U
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && destToRs1
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.PACKW)
+  override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.packw)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedZero: Boolean = true
 
   def fusionName: String = "slli48_srli48"
@@ -128,8 +100,6 @@ class FusedZexth1(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends FusedZ
   override def inst1Cond: Bool = instr(0) === Instructions.SLLIW && inst1.SHAMT5 === 16.U
   override def inst2Cond: Bool = instr(1) === Instructions.SRLIW && inst2.SHAMT5 === 16.U
 
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLIW)
-
   override def fusionName: String = "slliw16_srliw16"
 }
 
@@ -141,8 +111,7 @@ class FusedSexth(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFus
   def inst2Cond = instr(1) === Instructions.SRAIW && inst2.SHAMT5 === 16.U
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && destToRs1
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLIW)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.SEXT_H)
+  override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sexth)
   override def lsrc2NeedZero: Boolean = true
 
   def fusionName: String = "slliw16_sraiw16"
@@ -156,8 +125,8 @@ class FusedSh1add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFu
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.SH1ADD)
+  override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sh1add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "slli1_add"
@@ -171,8 +140,8 @@ class FusedSh2add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFu
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.SH2ADD)
+  override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sh2add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "slli2_add"
@@ -186,8 +155,8 @@ class FusedSh3add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFu
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.SH3ADD)
+  override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sh3add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "slli3_add"
@@ -253,9 +222,8 @@ class FusedSh4add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFu
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SLLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sh4add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "slli4_add"
@@ -269,9 +237,8 @@ class FusedSr29add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseF
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SRLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sr29add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "srli29_add"
@@ -285,9 +252,8 @@ class FusedSr30add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseF
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SRLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sr30add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "srli30_add"
@@ -301,9 +267,8 @@ class FusedSr31add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseF
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SRLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sr31add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "srli31_add"
@@ -317,9 +282,8 @@ class FusedSr32add(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseF
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.SRLI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.sr32add)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "srli32_add"
@@ -333,9 +297,8 @@ class FusedOddadd(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFu
   def inst2Cond = instr(1) === Instructions.ADD && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.ANDI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.oddadd)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "andi1_add"
@@ -349,9 +312,8 @@ class FusedOddaddw(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseF
   def inst2Cond = instr(1) === Instructions.ADDW && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.ANDI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.ADD)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.oddaddw)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "andi1_addw"
@@ -360,8 +322,7 @@ class FusedOddaddw(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseF
 // Case: addw and extract its lower 8 bits (fused into addwbyte)
 class FusedAddwbyte(pair: Seq[Valid[UInt]])(implicit p: Parameters)
   extends BaseFusionCase(pair) {
-  // the first instruction is a ALUOpType.addw
-  // According to DecodeUnit.scala, only ADDIW and ADDW are ALUOpType.addw, which are used for inst1Cond.
+  // ADDIW and ADDW are the two supported producers of an ALUOpType.addw result.
   def inst1Cond = instr(0) === Instructions.ADDIW || instr(0) === Instructions.ADDW
   def inst2Cond = instr(1) === Instructions.ANDI && inst2.IMM12 === 0xff.U
 
@@ -443,9 +404,8 @@ class FusedOrh48(pair: Seq[Valid[UInt]])(implicit p: Parameters) extends BaseFus
   def inst2Cond = instr(1) === Instructions.OR && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.ANDI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.OR)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => ALUOpType.orh48)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "andi_f00_or"
@@ -460,9 +420,9 @@ class FusedMulw7(pair: Seq[Valid[UInt]])(implicit p: Parameters)
   def inst2Cond = instr(1) === Instructions.MULW && !instr2Rs1ToRs2
 
   def isValid: Bool = inst1Cond && inst2Cond && withSameDest && (destToRs1 || destToRs2)
-  override def thisInstr: Option[BitPat] = Some(Instructions.ANDI)
-  override def fusedInstr: Option[BitPat] = Some(Instructions.MULW)
+  override def fuType: Option[Int] = Some(FuType.mul.U.litValue.toInt)
   override def fuOpType: Option[UInt => UInt] = Some((_: UInt) => MULOpType.mulw7)
+  override def src2Type: Option[Int] = Some(SrcType.reg.litValue.toInt)
   override def lsrc2NeedMux: Boolean = true
 
   def fusionName: String = "andi127_mulw"
diff --git a/src/main/scala/xiangshan/backend/decode/Instructions.scala b/src/main/scala/xiangshan/backend/decode/Instructions.scala
deleted file mode 100644
index a3ae803919f..00000000000
--- a/src/main/scala/xiangshan/backend/decode/Instructions.scala
+++ /dev/null
@@ -1,50 +0,0 @@
-package xiangshan.backend.decode
-
-import chisel3.util._
-
-object Zvbb {
-  def VANDN_VV = BitPat("b000001???????????000?????1010111")
-  def VANDN_VX = BitPat("b000001???????????100?????1010111")
-  def VBREV_V  = BitPat("b010010??????01010010?????1010111")
-  def VBREV8_V = BitPat("b010010??????01000010?????1010111")
-  def VREV8_V  = BitPat("b010010??????01001010?????1010111")
-  def VCLZ_V   = BitPat("b010010??????01100010?????1010111")
-  def VCTZ_V   = BitPat("b010010??????01101010?????1010111")
-  def VCPOP_V  = BitPat("b010010??????01110010?????1010111")
-  def VROL_VV  = BitPat("b010101???????????000?????1010111")
-  def VROL_VX  = BitPat("b010101???????????100?????1010111")
-  def VROR_VI  = BitPat("b01010????????????011?????1010111")
-  def VROR_VV  = BitPat("b010100???????????000?????1010111")
-  def VROR_VX  = BitPat("b010100???????????100?????1010111")
-  def VWSLL_VI = BitPat("b110101???????????011?????1010111")
-  def VWSLL_VV = BitPat("b110101???????????000?????1010111")
-  def VWSLL_VX = BitPat("b110101???????????100?????1010111")
-}
-object Zimop {
-  def MOP_R  = BitPat("b1?00??0111???????100?????1110011")
-  def MOP_RR = BitPat("b1?00??1??????????100?????1110011")
-}
-
-object Zabha {
-  def AMOADD_B  = BitPat("b00000????????????000?????0101111")
-  def AMOXOR_B  = BitPat("b00100????????????000?????0101111")
-  def AMOSWAP_B = BitPat("b00001????????????000?????0101111")
-  def AMOAND_B  = BitPat("b01100????????????000?????0101111")
-  def AMOOR_B   = BitPat("b01000????????????000?????0101111")
-  def AMOMIN_B  = BitPat("b10000????????????000?????0101111")
-  def AMOMINU_B = BitPat("b11000????????????000?????0101111")
-  def AMOMAX_B  = BitPat("b10100????????????000?????0101111")
-  def AMOMAXU_B = BitPat("b11100????????????000?????0101111")
-  def AMOCAS_B  = BitPat("b00101????????????000?????0101111")
-
-  def AMOADD_H  = BitPat("b00000????????????001?????0101111")
-  def AMOXOR_H  = BitPat("b00100????????????001?????0101111")
-  def AMOSWAP_H = BitPat("b00001????????????001?????0101111")
-  def AMOAND_H  = BitPat("b01100????????????001?????0101111")
-  def AMOOR_H   = BitPat("b01000????????????001?????0101111")
-  def AMOMIN_H  = BitPat("b10000????????????001?????0101111")
-  def AMOMINU_H = BitPat("b11000????????????001?????0101111")
-  def AMOMAX_H  = BitPat("b10100????????????001?????0101111")
-  def AMOMAXU_H = BitPat("b11100????????????001?????0101111")
-  def AMOCAS_H  = BitPat("b00101????????????001?????0101111")
-}
diff --git a/src/main/scala/xiangshan/backend/decode/isa/CustomInstructions.scala b/src/main/scala/xiangshan/backend/decode/isa/CustomInstructions.scala
index a4875bafaaf..6c339daa2ee 100644
--- a/src/main/scala/xiangshan/backend/decode/isa/CustomInstructions.scala
+++ b/src/main/scala/xiangshan/backend/decode/isa/CustomInstructions.scala
@@ -8,6 +8,7 @@ object CustomInstructions {
   outer =>
 
   def TRAP = BitPat("b000000000000?????000000001101011")
+  def SIM_TRIG = BitPat("b11011111101010010010000000010011") // HINT, slti x0, x18, -518
 
   object XSTrapType extends InstType {
     def TRAP = outer.TRAP
diff --git a/src/main/scala/xiangshan/backend/rename/Rename.scala b/src/main/scala/xiangshan/backend/rename/Rename.scala
index ba56a868e93..843a3c4f3fc 100644
--- a/src/main/scala/xiangshan/backend/rename/Rename.scala
+++ b/src/main/scala/xiangshan/backend/rename/Rename.scala
@@ -25,7 +25,8 @@ import utils._
 import xiangshan._
 import xiangshan.TopDownCounters._
 import xiangshan.backend.Bundles.{DecodeOutUop, RenameOutUop, connectSamePort}
-import xiangshan.backend.decode.{FusionDecodeInfo, ImmUnion, Imm_Z, XSDebugDecode}
+import xiangshan.backend.decode.{FusionDecodeInfo, ImmUnion, Imm_Z}
+import xiangshan.backend.decode.isa.CustomInstructions.SIM_TRIG
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.{StoreBubbleReason, PipelineStallReason}
 import xiangshan.backend.rename.freelist._
@@ -355,7 +356,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
       // Only assign performance counters in debugInfo
       uopDbg.perfDebugInfo := 0.U.asTypeOf(uopDbg.perfDebugInfo)
       uopDbg.perfDebugInfo.renameTime := GTimer()
-      uopDbg.debug_sim_trig := (compressMasksVec(i) & Cat(io.in.map(_.bits.instr === XSDebugDecode.SIM_TRIG).reverse)).orR
+      uopDbg.debug_sim_trig := (compressMasksVec(i) & Cat(io.in.map(_.bits.instr === SIM_TRIG).reverse)).orR
     }
   }
   private val fuType       = uops.map(_.fuType)
```
