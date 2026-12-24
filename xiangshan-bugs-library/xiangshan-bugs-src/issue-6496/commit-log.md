# Commit Log
- Issue: #6496
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6496
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6496
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6496
- Changed files: 42
- Additions: 546
- Deletions: 467

## Files
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/BackendParams.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala`
- `src/main/scala/xiangshan/backend/datapath/DataPath.scala`
- `src/main/scala/xiangshan/backend/decode/isa/PseudoInstructions.scala`
- `src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnit.scala`
- `src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala`
- `src/main/scala/xiangshan/backend/fu/Alu.scala`
- `src/main/scala/xiangshan/backend/fu/FuConfig.scala`
- `src/main/scala/xiangshan/backend/fu/FuType.scala`
- `src/main/scala/xiangshan/backend/fu/FuncUnit.scala`
- `src/main/scala/xiangshan/backend/fu/Jump.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/Alu.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/LinkUnit.scala`
- `src/main/scala/xiangshan/backend/issue/Entries.scala`
- `src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala`
- `src/main/scala/xiangshan/backend/issue/IssueQueue.scala`
- `src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala`
- `src/main/scala/xiangshan/backend/rename/Rename.scala`
- `src/main/scala/xiangshan/backend/rob/Rob.scala`
- `src/main/scala/xiangshan/backend/trace/Interface.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/PseudoDecodeChannel.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/IsJRField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala`
- `src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala`
- `src/main/scala/xiangshan/backend/vector/package.scala`
- `src/main/scala/xiangshan/package.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index 38658940acb..f5867168e3a 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -699,6 +699,8 @@ class AddrTransType(implicit p: Parameters) extends XSBundle {
 
   def shouldBeSext: Bool = sv39 || sv48
   def shouldBeZext: Bool = bare || sv39x4 || sv48x4
+
+  def extend(pc: UInt, len: Int): UInt = Mux(shouldBeSext, SignExt(pc, len), ZeroExt(pc, len))
 }
 
 object AddrTransType {
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index 8274823ae45..c522bceadca 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -342,12 +342,12 @@ case class XSCoreParameters
     implicit val schdType: SchedulerType = IntScheduler()
     SchdBlockParams(Seq(
       IssueBlockParams(Seq(
-        ExeUnitParams("ALU0", Seq(AluCfg, CsrCfg, FenceCfg), Seq(IntWB(port = 0, 0)), Seq(Seq(IntRD(0, 0)), Seq(IntRD(1, 0))), true, 2),
-        ExeUnitParams("BJU0", Seq(BrhCfg, JmpCfg), Seq(), Seq(Seq(IntRD(1, 1)), Seq(IntRD(7, 2))))
+        ExeUnitParams("ALU0", Seq(AluCfg, CsrCfg, FenceCfg, LinkCfg), Seq(IntWB(port = 0, 0)), Seq(Seq(IntRD(0, 0)), Seq(IntRD(1, 0))), true, 2),
+        ExeUnitParams("BJU0", Seq(BrhCfg, NJmpCfg), Seq(), Seq(Seq(IntRD(1, 1)), Seq(IntRD(7, 2))))
       ), numEntries = 18, numEnq = 2, numComp = 10),
       IssueBlockParams(Seq(
         ExeUnitParams("ALU1", Seq(AluCfg, DivCfg), Seq(IntWB(port = 1, 0)), Seq(Seq(IntRD(2, 0)), Seq(IntRD(3, 0))), true, 2),
-        ExeUnitParams("BJU1", Seq(BrhCfg, JmpCfg), Seq(), Seq(Seq(IntRD(3, 1)), Seq(IntRD(9, 2))))
+        ExeUnitParams("BJU1", Seq(BrhCfg, NJmpCfg), Seq(), Seq(Seq(IntRD(3, 1)), Seq(IntRD(9, 2))))
       ), numEntries = 18, numEnq = 2, numComp = 10),
       IssueBlockParams(Seq(
         ExeUnitParams(
@@ -358,7 +358,7 @@ case class XSCoreParameters
           true,
           2,
         ),
-        ExeUnitParams("BJU2", Seq(BrhCfg, JmpCfg), Seq(), Seq(Seq(IntRD(5, 1)), Seq(IntRD(11, 2))))
+        ExeUnitParams("BJU2", Seq(BrhCfg, NJmpCfg), Seq(), Seq(Seq(IntRD(5, 1)), Seq(IntRD(11, 2))))
       ), numEntries = 18, numEnq = 2, numComp = 10),
       IssueBlockParams(Seq(
         ExeUnitParams(
diff --git a/src/main/scala/xiangshan/backend/BackendParams.scala b/src/main/scala/xiangshan/backend/BackendParams.scala
index 702ad0ba789..a1d8bcf633f 100644
--- a/src/main/scala/xiangshan/backend/BackendParams.scala
+++ b/src/main/scala/xiangshan/backend/BackendParams.scala
@@ -121,6 +121,7 @@ case class BackendParams(
   val LdExuCnt = LduCnt + HyuCnt
   val StaExuCnt = StaCnt + HyuCnt
   def JmpCnt = allSchdParams.map(_.JmpCnt).sum
+  def LinkCnt = allSchdParams.map(_.LinkCnt).sum
   def BrhCnt = allSchdParams.map(_.BrhCnt).sum
   def CsrCnt = allSchdParams.map(_.CsrCnt).sum
   def IqCnt = allSchdParams.map(_.issueBlockParams.length).sum
@@ -128,8 +129,9 @@ case class BackendParams(
   def hasLoadSchd = LdExuCnt > 0
   def hasStoreSchd = StaExuCnt > 0
 
-  def numPcMemReadPort = allExuParams.filter(_.needPc).size
-  def numTargetReadPort = allRealExuParams.count(x => x.needTarget)
+  def aluBjuPcPortNum = allExuParams.count(_.aluBjuNeedPc)
+  def numPcMemReadPort = allExuParams.count(_.needPc)
+  def numTargetReadPort = allRealExuParams.count(_.needTarget)
 
   def numPregRd(dataCfg: DataConfig) = this.getRfReadSize(dataCfg)
   def numPregWb(dataCfg: DataConfig) = this.getRfWriteSize(dataCfg)
@@ -655,12 +657,12 @@ object BackendV2SchdParams {
     implicit val schdType: SchedulerType = IntScheduler()
     SchdBlockParams(Seq(
       IssueBlockParams(Seq(
-        ExeUnitParams("ALU0", Seq(AluCfg, CsrCfg, FenceCfg), Seq(IntWB(port = 0, 0)), Seq(Seq(IntRD(0, 0)), Seq(IntRD(4, 0))), true, 2),
-        ExeUnitParams("BJU0", Seq(BrhCfg, JmpCfg), Seq(), Seq(Seq(IntRD(0, 1)), Seq(IntRD(4, 1))))
+        ExeUnitParams("ALU0", Seq(AluCfg, CsrCfg, FenceCfg, LinkCfg), Seq(IntWB(port = 0, 0)), Seq(Seq(IntRD(0, 0)), Seq(IntRD(4, 0))), true, 2),
+        ExeUnitParams("BJU0", Seq(BrhCfg, NJmpCfg), Seq(), Seq(Seq(IntRD(0, 1)), Seq(IntRD(4, 1))))
       ), numEntries = IssueQueueSize, numEnq = 2, numComp = IssueQueueCompEntrySize),
       IssueBlockParams(Seq(
         ExeUnitParams("ALU1", Seq(AluCfg, DivCfg), Seq(IntWB(port = 1, 0)), Seq(Seq(IntRD(1, 0)), Seq(IntRD(5, 0))), true, 2),
-        ExeUnitParams("BJU1", Seq(BrhCfg, JmpCfg), Seq(), Seq(Seq(IntRD(1, 1)), Seq(IntRD(5, 1))))
+        ExeUnitParams("BJU1", Seq(BrhCfg, NJmpCfg), Seq(), Seq(Seq(IntRD(1, 1)), Seq(IntRD(5, 1))))
       ), numEntries = IssueQueueSize, numEnq = 2, numComp = IssueQueueCompEntrySize),
       IssueBlockParams(Seq(
         ExeUnitParams(
@@ -672,7 +674,7 @@ object BackendV2SchdParams {
           2,
           vlWB = VlWB(port = intSchdVlWbPort, 0),
         ),
-        ExeUnitParams("BJU2", Seq(BrhCfg, JmpCfg), Seq(), Seq(Seq(IntRD(2, 1)), Seq(IntRD(6, 1))))
+        ExeUnitParams("BJU2", Seq(BrhCfg, NJmpCfg), Seq(), Seq(Seq(IntRD(2, 1)), Seq(IntRD(6, 1))))
       ), numEntries = IssueQueueSize, numEnq = 2, numComp = IssueQueueCompEntrySize),
       IssueBlockParams(Seq(
         ExeUnitParams("ALU3", Seq(AluCfg, BkuCfg, MulCfg), Seq(IntWB(port = 3, 0)), Seq(Seq(IntRD(3, 0)), Seq(IntRD(7, 0))), true, 2)
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 131bf687683..ef98954c8fe 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -186,6 +186,8 @@ object Bundles {
     val isVset = Bool()
     val firstUop = Bool()
     val lastUop = Bool()
+    val isJ = Bool()
+    val isJr = Bool()
     val numWB = NumWB() // rob need this
     val latency = Latency()
 
@@ -525,7 +527,7 @@ object Bundles {
   class IssueQueueDeqOg1Payload(val params: ExeUnitParams)(implicit p: Parameters) extends XSBundle {
     def numSrc = params.numSrc
     // from frontend
-    val isRVC      = Option.when(params.needIsRVC || params.aluNeedPc)(Bool())
+    val isRVC      = Option.when(params.needIsRVC)(Bool())
     val fixedTaken = Option.when(params.needTaken)(Bool())
     val predTaken  = Option.when(params.needTaken)(Bool())
     // from decode
@@ -1013,7 +1015,7 @@ object Bundles {
     val dataSources    = Vec(exuParams.numRegSrc, DataSource())
     val exuSources     = Option.when(exuParams.isIQWakeUpSink)(Vec(exuParams.numRegSrc, ExuSource(exuParams)))
     val loadDependency = OptionWrapper(exuParams.needLoadDependency, Vec(LoadPipelineWidth, UInt(LoadDependencyWidth.W)))
-    val isRVC          = Option.when(exuParams.needIsRVC || exuParams.aluNeedPc)(Bool())
+    val isRVC          = Option.when(exuParams.needIsRVC)(Bool())
     val fixedTaken     = Option.when(exuParams.needTaken)(Bool())
     val predTaken      = Option.when(exuParams.needTaken)(Bool())
     val fuOpType       = FuOpType()
@@ -1036,7 +1038,7 @@ object Bundles {
     val src = Vec(exuParams.numRegSrc, UInt(exuParams.srcDataBitsMax.W))
     val v0  = Option.when(exuParams.readV0Rf)(V0())
     val vl  = Option.when(exuParams.readVlRf)(Vl())
-    val pc  = Option.when(exuParams.needPc || exuParams.aluNeedPc)(UInt(VAddrData().dataWidth.W))
+    val pc  = Option.when(exuParams.needPc)(UInt(VAddrData().dataWidth.W))
     val predTarget = Option.when(exuParams.needTarget)(UInt(VAddrData().dataWidth.W))
 
     val perfDebugInfo = OptionWrapper(backendParams.debugEn, new PerfDebugInfo())
@@ -1208,7 +1210,7 @@ object Bundles {
     val copySrc       = if(hasCopySrc) Some(Vec(params.numCopySrc, Vec(if(params.numRegSrc < 2) 1 else 2, UInt(params.srcDataBitsMax.W)))) else None
     val imm           = UInt(64.W)
     val selImm        = SelImm()
-    val nextPcOffset  = OptionWrapper(params.hasBrhFu, UInt((FetchBlockInstOffsetWidth + 2).W))
+    val nextPcOffset  = OptionWrapper(params.hasBrhFu || params.hasLinkFu, UInt((FetchBlockInstOffsetWidth + 2).W))
     val robIdx        = new RobPtr
     val iqIdx         = UInt(log2Up(params.issueBlockParam.numEntries).W)
     val isFirstIssue  = Bool()
@@ -1234,8 +1236,8 @@ object Bundles {
     val vtype         = Option.when(params.readVlRf)(VType())
     val flushPipe     = if (params.flushPipe)     Some(Bool())                        else None
     val rasAction     = if (params.hasRasAction)  Some(BranchAttribute.RasAction())   else None
-    val pc            = if (params.needPc || params.aluNeedPc)        Some(UInt(VAddrData().dataWidth.W)) else None
-    val isRVC         = if (params.needIsRVC || params.aluNeedPc)      Some(Bool())                        else None
+    val pc            = if (params.needPc)        Some(UInt(VAddrData().dataWidth.W)) else None
+    val isRVC         = if (params.needIsRVC)      Some(Bool())                        else None
     val ftqIdx        = if (params.needFtqPtr)    Some(new FtqPtr)                    else None
     val ftqOffset     = if (params.needFtqPtrOffset) Some(UInt(FetchBlockInstOffsetWidth.W))  else None
     val predictInfo   = if (params.needPdInfo)  Some(new PredictInfo) else None
@@ -1348,7 +1350,7 @@ object Bundles {
     val vtype          = Option.when(params.readVlRf)(VType())
     val flushPipe      = Option.when(params.flushPipe)(Bool())
     val rasAction      = Option.when(params.hasRasAction)(BranchAttribute.RasAction())
-    val isRVC          = Option.when(params.needIsRVC || params.aluNeedPc)(Bool())
+    val isRVC          = Option.when(params.needIsRVC)(Bool())
     val ftqIdx         = Option.when(params.needFtqPtr)(new FtqPtr)
     val ftqOffset      = Option.when(params.needFtqPtrOffset)(UInt(FetchBlockInstOffsetWidth.W))
     val predictInfo    = Option.when(params.needPdInfo)(new PredictInfo)
@@ -1362,8 +1364,8 @@ object Bundles {
     val v0  = Option.when(params.readV0Rf)(V0())
     val vl  = Option.when(params.readVlRf)(Vl())
     val imm = UInt(64.W)
-    val pc  = Option.when(params.needPc || params.aluNeedPc)(UInt(VAddrData().dataWidth.W))
-    val nextPcOffset = Option.when(params.hasBrhFu)(UInt((FetchBlockInstOffsetWidth + 2).W))
+    val pc  = Option.when(params.needPc)(UInt(VAddrData().dataWidth.W))
+    val nextPcOffset = Option.when(params.hasBrhFu || params.hasLinkFu)(UInt((FetchBlockInstOffsetWidth + 2).W))
   }
 
   class ExuInputToRegFileBundle(val params: ExeUnitParams)(implicit p: Parameters) extends XSBundle {
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index a98eb1ea75e..60169f50b73 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -94,7 +94,7 @@ class CtrlBlockImp(
     "memPredLoad"   -> 1,
     "memPredStore"  -> 1,
     "robFlush"  -> 1,
-    "bjuPc"     -> params.BrhCnt,
+    "aluBjuPc"  -> params.aluBjuPcPortNum,
     "bjuTarget" -> params.BrhCnt,
     "load"      -> params.LduCnt,
     "hybrid"    -> params.HyuCnt,
@@ -128,6 +128,7 @@ class CtrlBlockImp(
   s1_robFlushRedirect.valid := GatedValidRegNext(s0_robFlushRedirect.valid, false.B)
   s1_robFlushRedirect.bits := RegEnable(s0_robFlushRedirect.bits, s0_robFlushRedirect.valid)
 
+  println(s"[CtrlBlock] pcMem read port for \"robFlush\": ${pcMemRdIndexes("robFlush").head}.")
   pcMem.io.ren.get(pcMemRdIndexes("robFlush").head) := s0_robFlushRedirect.valid
   pcMem.io.raddr(pcMemRdIndexes("robFlush").head) := s0_robFlushRedirect.bits.ftqIdx.value
   val robFlushPCOffset = Reg(UInt(GuardedVAddrBits.W))
@@ -230,10 +231,12 @@ class CtrlBlockImp(
   loadReplay.bits.debugIsCtrl := false.B
   loadReplay.bits.debugIsMemVio := true.B
 
+  println(s"[CtrlBlock] pcMem read port for \"redirect\": ${pcMemRdIndexes("redirect").head}.")
   pcMem.io.ren.get(pcMemRdIndexes("redirect").head) := memViolation.valid
   pcMem.io.raddr(pcMemRdIndexes("redirect").head) := memViolation.bits.ftqIdx.value
   val mdpTrainValid = io.fromMem.mdpTrain.valid
   for ((pcMemIdx, i) <- pcMemRdIndexes("memPredLoad").zipWithIndex) {
+    println(s"[CtrlBlock] pcMem read port for \"memPredLoad\" index $i: $pcMemIdx")
     val ren   = mdpTrainValid
     val raddr = io.fromMem.mdpTrain.bits.ftqIdx.value
     val offset = RegEnable(io.fromMem.mdpTrain.bits.getPcOffset(), mdpTrainValid)
@@ -247,6 +250,7 @@ class CtrlBlockImp(
     memCtrl.io.memPredUpdate.wdata := true.B
   }
   for ((pcMemIdx, i) <- pcMemRdIndexes("memPredStore").zipWithIndex) {
+    println(s"[CtrlBlock] pcMem read port for \"memPredStore\" index $i: $pcMemIdx")
     val ren   = mdpTrainValid
     val raddr = io.fromMem.mdpTrain.bits.stFtqIdx.value
     val offset = RegEnable(io.fromMem.mdpTrain.bits.getStPcOffset(), mdpTrainValid)
@@ -271,7 +275,8 @@ class CtrlBlockImp(
     reset = reset
   )
 
-  for ((pcMemIdx, i) <- pcMemRdIndexes("bjuPc").zipWithIndex) {
+  for ((pcMemIdx, i) <- pcMemRdIndexes("aluBjuPc").zipWithIndex) {
+    println(s"[CtrlBlock] pcMem read port for \"aluBjuPc\" index $i: $pcMemIdx. EXU index: $i")
     val ren = io.toDataPath.pcToDataPathIO.fromDataPathValid(i)
     val raddr = io.toDataPath.pcToDataPathIO.fromDataPathFtqPtr(i).value
     val roffset = io.toDataPath.pcToDataPathIO.fromDataPathFtqOffset(i)
@@ -281,17 +286,28 @@ class CtrlBlockImp(
     io.toDataPath.pcToDataPathIO.toDataPathPC(i) := pcMem.io.rdata(pcMemIdx).unGuard.toUInt
   }
 
+  private val pcReadExuParams = params.allExuParams.filter(_.needPc)
+  private val targetReadPcPortIndexes = params.allRealExuParams.filter(_.needTarget).map { targetExu =>
+    val pcPortIdx = pcReadExuParams.indexOf(targetExu)
+    require(pcPortIdx >= 0, s"${targetExu.name} needs target PC but has no matching pcMem read port")
+    pcPortIdx
+  }
+  require(targetReadPcPortIndexes.size == params.numTargetReadPort)
+  println(s"targetReadPcPortIndexes list: $targetReadPcPortIndexes")
+
   for ((pcMemIdx, i) <- pcMemRdIndexes("bjuTarget").zipWithIndex) {
-    val ren = io.toDataPath.pcToDataPathIO.fromDataPathValid(i)
-    val baseAddr = io.toDataPath.pcToDataPathIO.fromDataPathFtqPtr(i).value
-    val raddr = io.toDataPath.pcToDataPathIO.fromDataPathFtqPtr(i).value + 1.U
+    val pcPortIdx = targetReadPcPortIndexes(i)
+    println(s"[CtrlBlock] pcMem read port for \"bjuTarget\" index $i: $pcMemIdx. EXU index: $pcPortIdx")
+    val ren = io.toDataPath.pcToDataPathIO.fromDataPathValid(pcPortIdx)
+    val raddr = io.toDataPath.pcToDataPathIO.fromDataPathFtqPtr(pcPortIdx).value + 1.U
     pcMem.io.ren.get(pcMemIdx) := ren
     pcMem.io.raddr(pcMemIdx) := raddr
     io.toDataPath.pcToDataPathIO.toDataPathTargetPC(i) := pcMem.io.rdata(pcMemIdx).unGuard.toUInt
   }
 
-  val baseIdx = params.BrhCnt
+  val baseIdx = params.aluBjuPcPortNum
   for ((pcMemIdx, i) <- pcMemRdIndexes("load").zipWithIndex) {
+    println(s"[CtrlBlock] pcMem read port for \"load\" index $i: $pcMemIdx. EXU index: ${baseIdx + i}")
     // load read pcMem (s0) -> get rdata (s1) -> reg next in Memblock (s2) -> reg next in Memblock (s3) -> consumed by pf (s3)
     val ren = io.toDataPath.pcToDataPathIO.fromDataPathValid(baseIdx+i)
     val raddr = io.toDataPath.pcToDataPathIO.fromDataPathFtqPtr(baseIdx+i).value
@@ -302,6 +318,7 @@ class CtrlBlockImp(
   }
 
   for ((pcMemIdx, i) <- pcMemRdIndexes("hybrid").zipWithIndex) {
+    println(s"[CtrlBlock] pcMem read port for \"hybrid\" index $i: $pcMemIdx.")
     // load read pcMem (s0) -> get rdata (s1) -> reg next in Memblock (s2) -> reg next in Memblock (s3) -> consumed by pf (s3)
     pcMem.io.ren.get(pcMemIdx) := io.memHyPcRead(i).valid
     pcMem.io.raddr(pcMemIdx) := io.memHyPcRead(i).ptr.value
@@ -310,6 +327,7 @@ class CtrlBlockImp(
 
   if (EnableStorePrefetchSMS) {
     for ((pcMemIdx, i) <- pcMemRdIndexes("store").zipWithIndex) {
+      println(s"[CtrlBlock] pcMem read port for \"store\" index $i: $pcMemIdx.")
       pcMem.io.ren.get(pcMemIdx) := io.memStPcRead(i).valid
       pcMem.io.raddr(pcMemIdx) := io.memStPcRead(i).ptr.value
       // memStPcRead.data is not right bucasue memStPcRead don't have isRVC
@@ -329,6 +347,7 @@ class CtrlBlockImp(
   rob.io.trace.blockCommit       := trace.io.out.blockRobCommit
   val tracePcStart = Wire(Vec(TraceGroupNum, UInt(IaddrWidth.W)))
   for ((pcMemIdx, i) <- pcMemRdIndexes("trace").zipWithIndex) {
+    println(s"[CtrlBlock] pcMem read port for \"trace\" index $i: $pcMemIdx.")
     val traceValid = trace.toPcMem.blocks(i).valid
     pcMem.io.ren.get(pcMemIdx) := traceValid
     pcMem.io.raddr(pcMemIdx) := trace.toPcMem.blocks(i).bits.ftqIdx.get.value
diff --git a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
index 10922820d3c..31ac60e5982 100644
--- a/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
+++ b/src/main/scala/xiangshan/backend/datapath/BypassNetwork.scala
@@ -201,18 +201,6 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
       println(s"[BypassNetWork] ${exuParm.name}")
       println(s"[BypassNetWork] exuIdx = ${exuIdx}")
       println(s"[BypassNetWork] srcIdx = ${srcIdx}")
-      val immALU = Wire(UInt(XLEN.W))
-      immALU := imm
-      if (exuParm.aluNeedPc && srcIdx == 1) {
-        val isJmp = ALUOpType.isJmp(fuOpType)
-        when(isAlu && isJmp) {
-          // jalr's fuOpType(1) == 0
-          val isAuipc = fuOpType(1)
-          val thisPcOffset = exuInput.bits.getPcOffset()
-          val nextPcOffset = exuInput.bits.getNextPcOffset()
-          immALU := Mux(isJmp, Mux(isAuipc, imm + SignExt(thisPcOffset, imm.getWidth), ZeroExt(nextPcOffset, imm.getWidth)), imm)
-        }
-      }
       val originSrc = Mux1H(
         Seq(
           readForward    -> Mux1H(forwardOrBypassValidVec3(exuIdx)(srcIdx), forwardDataVec),
@@ -221,7 +209,7 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
           readZero       -> 0.U,
           readRegOH      -> fromDPs(exuIdx).bits.src(srcIdx),
           readRegCache   -> fromDPsRCData(exuIdx)(srcIdx),
-          readImm        -> (if (exuParm.hasLoadExu && srcIdx == 0) immLoadSrc0.get else if (exuParm.aluNeedPc) immALU else imm)
+          readImm        -> (if (exuParm.hasLoadExu && srcIdx == 0) immLoadSrc0.get  else imm)
         )
       )
       src := originSrc
@@ -232,12 +220,12 @@ class BypassNetwork()(implicit p: Parameters, params: BackendParams) extends XSM
     if (exuParm.hasBrhFu || exuParm.hasCSR || exuParm.hasFence) {
       val thisPcOffset = exuInput.bits.getPcOffset()
       val nextPcOffset = exuInput.bits.getNextPcOffset()
-      val isJALR = FuType.isJump(fuType) && JumpOpType.jumpOpisJalr(fuOpType)
-      val immBJU = imm + Mux(isJALR, 0.U, SignExt(thisPcOffset, imm.getWidth))
+      val isJR = FuType.isJump(fuType) && JumpOpType.jumpUopisjr(fuOpType)
+      val immBJU = imm + Mux(isJR, 0.U, SignExt(thisPcOffset, imm.getWidth))
       val immCsrFence = fromDPs(exuIdx).bits.imm.get
-      exuInput.bits.imm := Mux((FuType.isCsr(fuType) || FuType.isFence(fuType))&& exuParm.hasCSR.B, immCsrFence, immBJU)
+      exuInput.bits.imm := Mux((FuType.isCsr(fuType) || FuType.isFence(fuType)) && exuParm.hasCSR.B, immCsrFence, immBJU)
       exuInput.bits.nextPcOffset.foreach(_ := nextPcOffset)
-      dontTouch(isJALR)
+      dontTouch(isJR)
       dontTouch(immBJU)
       dontTouch(immCsrFence)
     }
diff --git a/src/main/scala/xiangshan/backend/datapath/DataPath.scala b/src/main/scala/xiangshan/backend/datapath/DataPath.scala
index f4dc635204e..21e6dd456d5 100644
--- a/src/main/scala/xiangshan/backend/datapath/DataPath.scala
+++ b/src/main/scala/xiangshan/backend/datapath/DataPath.scala
@@ -727,14 +727,12 @@ class DataPath(implicit p: Parameters, params: BackendParams, param: SchdBlockPa
         x => x := s1_v0PregRData(i)(j)
       }
 
-      if (sinkData.exuParams.hasJmpFu || sinkData.exuParams.hasLoadFu) {
+      if (sinkData.exuParams.hasBrhFu || sinkData.exuParams.hasJmpFu || sinkData.exuParams.hasLinkFu || sinkData.exuParams.hasLoadFu) {
         val index = pcReadFtqPtrFormIQ.map(_.bits.exuParams).indexOf(sinkData.exuParams)
         sinkData.pc.get := pcRdata(index)
-        val aluSinkData = toExu(i)(0).bits
-        aluSinkData.pc.foreach(_ := pcRdata(index))
       }
       if (sinkData.exuParams.needTarget) {
-        val index = pcReadFtqPtrFormIQ.map(_.bits.exuParams).indexOf(sinkData.exuParams)
+        val index = fromIntIQ.flatten.map(_.bits.exuParams).filter(_.needTarget).indexOf(sinkData.exuParams)
         sinkData.predTarget.get := targetPCRdata(index)
       }
       val s1ExuDataWire = s1_toExuDataWire(i)(j)
diff --git a/src/main/scala/xiangshan/backend/decode/isa/PseudoInstructions.scala b/src/main/scala/xiangshan/backend/decode/isa/PseudoInstructions.scala
index 9fc8e4925a8..6ebdb471d2c 100644
--- a/src/main/scala/xiangshan/backend/decode/isa/PseudoInstructions.scala
+++ b/src/main/scala/xiangshan/backend/decode/isa/PseudoInstructions.scala
@@ -70,6 +70,7 @@ object PseudoInstructions {
   def FSRMI              :BitPat = BitPat("b000000000010?????101?????1110011")
   def J                  :BitPat = BitPat("b????????????????????000001101111")
   def JR                 :BitPat = BitPat("b000000000000?????000000001100111")
+  def JALR_RD_ZERO       :BitPat = BitPat("b?????????????????000000001100111")
   def LPAD               :BitPat = BitPat("b????????????????????000000010111")
   def MOP_R_0            :BitPat = BitPat("b100000011100?????100?????1110011")
   def MOP_R_1            :BitPat = BitPat("b100000011101?????100?????1110011")
@@ -217,6 +218,7 @@ object PseudoInstructions {
     FENCE_TSO,
     J,
     JR,
+    JALR_RD_ZERO,
     MV,
     NEG,
     NOP,
diff --git a/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala b/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
index aa931e165d2..13674cd84f3 100644
--- a/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
+++ b/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala
@@ -19,6 +19,7 @@ object Opcode {
     val opcodes = Seq(
       AluOpcodes,
       BruOpcodes,
+      LinkOpcodes,
       JmpOpcodes,
       MulOpcodes,
       DivOpcodes,
@@ -268,7 +269,6 @@ object Opcode {
     def isRorw(func: UInt): Bool    = isWiden(func) && func(3, 2) === "b11".U &&  func(0)
 
     def isZicond(func: UInt): Bool  = func(6, 4).andR && !func(3)
-    def isJmp(func: UInt): Bool     = func(6, 3).andR && !func(2)
   }
 
   object BruOpcodes extends Opcodes {
@@ -284,13 +284,31 @@ object Opcode {
     def isBranchInvert(func: UInt) = func(0)
   }
 
+  // object JmpOpcodes extends Opcodes {
+  //   val jal        = IntUJType(bb"111_1000")
+  //   val jalr       = IntIType(bb"111_1001")
+  //   val auipc      = IntUJType(bb"111_1010")
+
+  //   def jumpUopisJalr(op: UInt) = op(0)
+  //   def jumpUopisAuipc(op: UInt) = op(1)
+  // }
+
+  object LinkOpcodes extends Opcodes {
+    // The link uop does not need Src1Gp, but this flag will be used in rename to get right dest to src bypass pdest.
+    // When uop leaving rename, srcType should set to SrcType.no
+    val link  = Value(bb"001") + GpWen + Src1Gp
+    val auipc = IntUJType(bb"010")
+
+    def linkUopisLink(op: UInt) = op(0)
+    def linkUopisAuipc(op: UInt) = op(1)
+  }
+
   object JmpOpcodes extends Opcodes {
-    val jal        = IntUJType(bb"111_1000")
-    val jalr       = IntIType(bb"111_1001")
-    val auipc      = IntUJType(bb"111_1010")
+    val j  = Value(bb"111_1100")          + Src2Imm(DecodeSelImm.UJ) + CannotRobCompress
+    val jr = Value(bb"111_1101") + Src1Gp + Src2Imm(DecodeSelImm.I)  + CannotRobCompress
 
-    def jumpOpisJalr(op: UInt) = op(0)
-    def jumpOpisAuipc(op: UInt) = op(1)
+    def jumpUopisj(op: UInt) = !op(0)
+    def jumpUopisjr(op: UInt) = op(0)
   }
 
   object MulOpcodes extends Opcodes {
@@ -1025,6 +1043,7 @@ object Opcode {
 
   val ALUOpType = AluOpcodes
   val BRUOpType = BruOpcodes
+  val LinkOpType = LinkOpcodes
   val JumpOpType = JmpOpcodes
   val FenceOpType = FenceOpcodes
   val MULOpType = MulOpcodes
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
index fed9d8e22c3..9ccaed821cf 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnit.scala
@@ -49,7 +49,7 @@ class ExeUnitIO(params: ExeUnitParams)(implicit p: Parameters) extends XSBundle
   val vtype = Option.when(params.writeVlRf)((Valid(new VType)))
   val vlIsZero = Option.when(params.writeVlRf)(Output(Bool()))
   val vlIsVlmax = Option.when(params.writeVlRf)(Output(Bool()))
-  val instrAddrTransType = Option.when(params.hasJmpFu || params.hasBrhFu || params.hasAluFu)(Input(new AddrTransType))
+  val instrAddrTransType = Option.when(params.hasJmpFu || params.hasLinkFu || params.hasBrhFu)(Input(new AddrTransType))
 }
 
 class ExeUnitImp(implicit p: Parameters, val exuParams: ExeUnitParams) extends XSModule with HasXSParameter with HasCriticalErrors {
@@ -59,12 +59,7 @@ class ExeUnitImp(implicit p: Parameters, val exuParams: ExeUnitParams) extends X
 
   val funcUnits = fuCfgs.map(cfg => {
     assert(cfg.fuGen != null, cfg.name + "Cfg'fuGen is null !!!")
-    if (exuParams.aluNeedPc && cfg.isAlu) {
-      AluCfg.aluNeedPc = true
-      println(s"[ExeUnit] ${exuParams.name}'s alu need pc")
-    }
     val module = cfg.fuGen(p, cfg)
-    AluCfg.aluNeedPc = false
     module
   })
 
diff --git a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
index 0ad5d0e7ce8..419b504e0b4 100644
--- a/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
+++ b/src/main/scala/xiangshan/backend/exu/ExeUnitParams.scala
@@ -11,7 +11,7 @@ import xiangshan.backend.datapath.WbConfig._
 import xiangshan.backend.datapath.{DataConfig, WakeUpConfig}
 import xiangshan.backend.decode.Imm
 import xiangshan.backend.fu.{FuConfig, FuType}
-import xiangshan.backend.fu.FuConfig.{BrhCfg, JmpCfg, needUncertainWakeupFuConfigs}
+import xiangshan.backend.fu.FuConfig.needUncertainWakeupFuConfigs
 import xiangshan.backend.issue.{FpScheduler, IntScheduler, IssueBlockParams, SchedulerType, VecScheduler}
 
 import scala.collection.mutable
@@ -76,7 +76,7 @@ case class ExeUnitParams(
   val needVlWen: Boolean = fuConfigs.map(_.needVlWen).reduce(_ || _)
   val needOg2: Boolean = fuConfigs.map(_.needOg2).reduce(_ || _)
   val needTaken: Boolean = fuConfigs.map(x => x.isJmp || x.isBrh).reduce(_ || _)
-  val needRasAction: Boolean = fuConfigs.map(x => x.isJmp).reduce(_ || _)
+  val needRasAction: Boolean = fuConfigs.map(_.isJmp).reduce(_ || _)
   val needImm: Boolean = fuConfigs.map(x => x.immType.nonEmpty).reduce(_ || _)
   def deqImmTypes: Seq[Imm] = fuConfigs.flatMap(_.immType).distinct
   // set load imm to 32-bit for fused_lui_load
@@ -96,9 +96,9 @@ case class ExeUnitParams(
   val trigger: Boolean = fuConfigs.map(_.trigger).reduce(_ || _)
   val needExceptionGen: Boolean = exceptionOut.nonEmpty || flushPipe || replayInst || trigger
   val needPc: Boolean = fuConfigs.map(_.needPc).reduce(_ || _)
-  def aluNeedPc: Boolean = issueBlockParam.aluDeqNeedPickJump
+  val aluBjuNeedPc: Boolean = fuConfigs.map(_.aluBjuNeedPc).reduce(_ || _)
   def needFtqPtr: Boolean = this.needPc || this.replayInst || this.hasStoreAddrFu || this.hasCSR
-  def needFtqPtrOffset: Boolean = needFtqPtr || this.aluNeedPc
+  def needFtqPtrOffset: Boolean = needFtqPtr
   val needTarget: Boolean = fuConfigs.map(_.needTargetPc).reduce(_ || _)
   val needPdInfo: Boolean = fuConfigs.map(_.needPdInfo).reduce(_ || _)
   val needSrcFrm: Boolean = fuConfigs.map(_.needSrcFrm).reduce(_ || _)
@@ -207,16 +207,14 @@ case class ExeUnitParams(
     *
     * @return Map[ [[BigInt]], Latency]
     */
-  def fuLatencyMap(addJump: Boolean = false): Map[FuType.OHType, Int] = {
-    val addBJUFuConfigs = if (addJump) fuConfigs :+ JmpCfg else fuConfigs
+  def fuLatencyMap(): Map[FuType.OHType, Int] = {
     if (latencyCertain)
-      if(needOg2) addBJUFuConfigs.map(x => (x.fuType, x.latency.latencyVal.get + 1)).toMap else addBJUFuConfigs.map(x => (x.fuType, x.latency.latencyVal.get)).toMap
+      if(needOg2) fuConfigs.map(x => (x.fuType, x.latency.latencyVal.get + 1)).toMap else fuConfigs.map(x => (x.fuType, x.latency.latencyVal.get)).toMap
     else if (hasUncertainLatencyVal)
-      addBJUFuConfigs.map(x => (x.fuType, x.latency.uncertainLatencyVal)).toMap.filter(_._2.nonEmpty).map(x => (x._1, x._2.get))
+      fuConfigs.map(x => (x.fuType, x.latency.uncertainLatencyVal)).toMap.filter(_._2.nonEmpty).map(x => (x._1, x._2.get))
     else {
-      val latencyCertainFuConfigsAddJump = if (addJump) latencyCertainFuConfigs :+ JmpCfg else latencyCertainFuConfigs
-      println(s"${this.name}: latencyCertainFuConfigs = $latencyCertainFuConfigsAddJump")
-      latencyCertainFuConfigsAddJump.map(x => (x.fuType, x.latency.latencyVal.get)).toMap
+      println(s"${this.name}: latencyCertainFuConfigs = $latencyCertainFuConfigs")
+      latencyCertainFuConfigs.map(x => (x.fuType, x.latency.latencyVal.get)).toMap
     }
   }
   def wakeUpFuLatencyMap: Map[FuType.OHType, Int] = {
@@ -317,6 +315,8 @@ case class ExeUnitParams(
 
   def hasJmpFu = fuConfigs.map(_.fuType == FuType.jmp).reduce(_ || _)
 
+  def hasLinkFu = fuConfigs.map(_.fuType == FuType.link).reduce(_ || _)
+
   def hasLoadFu = fuConfigs.map(_.name == "ldu").reduce(_ || _)
 
   def hasStoreAddrFu = fuConfigs.map(_.name == "sta").reduce(_ || _)
diff --git a/src/main/scala/xiangshan/backend/fu/Alu.scala b/src/main/scala/xiangshan/backend/fu/Alu.scala
index 1179d14e831..dc827a96d99 100644
--- a/src/main/scala/xiangshan/backend/fu/Alu.scala
+++ b/src/main/scala/xiangshan/backend/fu/Alu.scala
@@ -172,14 +172,13 @@ class ConditionalZeroModule(implicit p: Parameters) extends XSModule {
   io.condRes := Mux(use_zero, 0.U, io.value)
 }
 
-class AluDataModule(val aluNeedPc: Boolean = false)(implicit p: Parameters) extends XSModule {
+class AluDataModule(implicit p: Parameters) extends XSModule {
   val io = IO(new Bundle() {
-    val pc = Input(UInt(XLEN.W))
     val src = Vec(2, Input(UInt(XLEN.W)))
     val func = Input(FuOpType())
     val result = Output(UInt(XLEN.W))
   })
-  val (src1, src2, func, pc) = (io.src(0), io.src(1), io.func, io.pc)
+  val (src1, src2, func) = (io.src(0), io.src(1), io.func)
 
   val isAddw       = ALUOpType.isAddw(func)
   val isOddaddw    = ALUOpType.isOddaddw(func)
@@ -381,11 +380,6 @@ class AluDataModule(val aluNeedPc: Boolean = false)(implicit p: Parameters) exte
   condModule.io.isNez     := func(1)
   val condRes = condModule.io.condRes
 
-  val jmpModule = Module(new AddModule)
-  jmpModule.io.src(0) := pc
-  jmpModule.io.src(1) := src2
-  val jmpRes = jmpModule.io.add
-
   val isAdd     = ALUOpType.isAdd(func)
   val isSradd   = ALUOpType.isSradd(func)
   val isShadd   = ALUOpType.isShadd(func)
@@ -412,7 +406,6 @@ class AluDataModule(val aluNeedPc: Boolean = false)(implicit p: Parameters) exte
   val isRolw = ALUOpType.isRolw(func)
   val isRorw = ALUOpType.isRorw(func)
   val isZicond = ALUOpType.isZicond(func)
-  val isJmp = if (aluNeedPc) ALUOpType.isJmp(func) else false.B
 
   val aluRes = Mux1H(Seq(
     isAdd     -> add,
@@ -441,7 +434,6 @@ class AluDataModule(val aluNeedPc: Boolean = false)(implicit p: Parameters) exte
     isRolw    -> SignExt(rolw, XLEN),
     isRorw    -> SignExt(rorw, XLEN),
     isZicond  -> condRes,
-    isJmp     -> jmpRes,
   ))
 
   io.result := aluRes
diff --git a/src/main/scala/xiangshan/backend/fu/FuConfig.scala b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
index 2ac2747348a..0eaf8ab30ec 100644
--- a/src/main/scala/xiangshan/backend/fu/FuConfig.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
@@ -158,9 +158,9 @@ case class FuConfig (
   // predict info
   def needPdInfo: Boolean = Seq(FuType.jmp, FuType.brh).contains(fuType)
 
-  def needPc: Boolean = Seq(FuType.jmp, FuType.brh, FuType.ldu).contains(fuType)
+  def needPc: Boolean = Seq(FuType.jmp, FuType.link, FuType.brh, FuType.ldu).contains(fuType)
 
-  var aluNeedPc: Boolean = false
+  def aluBjuNeedPc: Boolean = Seq(FuType.jmp, FuType.link, FuType.brh).contains(fuType)
 
   def needVecCtrl: Boolean = {
     import FuType._
@@ -195,6 +195,8 @@ case class FuConfig (
 
   def isJmp: Boolean = fuType == FuType.jmp
 
+  def isLink: Boolean = fuType == FuType.link
+
   def isFence: Boolean = fuType == FuType.fence
 
   def isVecArith: Boolean = FuType.FuTypeOrR(
@@ -232,15 +234,25 @@ case class FuConfig (
 }
 
 object FuConfig {
-  val JmpCfg: FuConfig = FuConfig (
-    name = "jmp",
+  val NJmpCfg: FuConfig = FuConfig (
+    name = "njmp",
     fuType = FuType.jmp,
     fuGen = (p: Parameters, cfg: FuConfig) => Module(new JumpUnit(cfg)(p)).suggestName("jmp"),
     srcData = Seq(
-      Seq(IntData()), // jal
+      Seq(IntData()), // jal -> Seq(ja, link)
     ),
     piped = true,
-    immType = Set(Imm_I(), Imm_J(), Imm_U()),
+    immType = Set(Imm_I(), Imm_J()),
+  )
+
+  val LinkCfg: FuConfig = FuConfig (
+    name = "link",
+    fuType = FuType.link,
+    fuGen = (p: Parameters, cfg: FuConfig) => Module(new LinkUnit(cfg)(p)).suggestName("link"),
+    srcData = Seq(Seq(NoData())), // pc + 4 / pc + imm
+    piped = true,
+    writeIntRf = true,
+    immType = Set(Imm_U()),
   )
 
   val BrhCfg: FuConfig = FuConfig (
@@ -866,7 +878,7 @@ object FuConfig {
   )
 
   def allConfigs = Seq(
-    JmpCfg, BrhCfg, I2fCfg, I2vCfg, F2vCfg, CsrCfg, AluCfg, MulCfg, DivCfg, FenceCfg, BkuCfg, VSetCfg,
+    NJmpCfg, LinkCfg, BrhCfg, I2fCfg, I2vCfg, F2vCfg, CsrCfg, AluCfg, MulCfg, DivCfg, FenceCfg, BkuCfg, VSetCfg,
     LduCfg, StaCfg, StdCfg, MouCfg, MoudCfg,
     FaluCfg, FmacCfg, FcvtCfg, FdivCfg,
     VialuCfg, VimacCfg,
diff --git a/src/main/scala/xiangshan/backend/fu/FuType.scala b/src/main/scala/xiangshan/backend/fu/FuType.scala
index 0ee827ca75f..36979bb2f53 100644
--- a/src/main/scala/xiangshan/backend/fu/FuType.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuType.scala
@@ -13,7 +13,8 @@ object FuType extends ChiselOHEnum {
   val FuTypeOrR: IsOneOf.type = IsOneOf
 
   // int
-  val jmp = addType(name = "jmp")
+  val jmp = addType(name = "njmp")
+  val link = addType(name = "link")
   val brh = addType(name = "brh")
   val i2f = addType(name = "i2f")
   val i2v = addType(name = "i2v")
@@ -56,7 +57,7 @@ object FuType extends ChiselOHEnum {
   val vsha256ms = addType(name = "vsha256ms")
   val vsha256c = addType(name = "vsha256c")
 
-  val intArithAll = Seq(jmp, brh, i2f, i2v, csr, alu, mul, div, fence, bku)
+  val intArithAll = Seq(jmp, link, brh, i2f, i2v, csr, alu, mul, div, fence, bku)
   // dq0 includes int's iq0 and iq1
   // dq1 includes int's iq2 and iq3
   def dq0OHTypeSeq(implicit p: Parameters): Seq[Seq[OHType]] = {
@@ -142,6 +143,8 @@ object FuType extends ChiselOHEnum {
 
   def isBJU(fuType: UInt): Bool = FuTypeOrR(fuType, Seq(brh, jmp))
 
+  def isLink(fuType: UInt): Bool = FuTypeOrR(fuType, Seq(link))
+
   def isFArith(fuType: UInt): Bool = FuTypeOrR(fuType, fpArithAll)
 
   def isMem(fuType: UInt): Bool = FuTypeOrR(fuType, scalaMemAll)
@@ -175,7 +178,6 @@ object FuType extends ChiselOHEnum {
   def isBlockBackCompress(fuType: UInt): Bool = FuTypeOrR(fuType, blockBackCompress)
 
   val functionNameMap = Map(
-    jmp -> "jmp",
     brh -> "brh",
     i2f -> "int_to_float",
     i2v -> "int_to_vector",
diff --git a/src/main/scala/xiangshan/backend/fu/FuncUnit.scala b/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
index 9f439b93a2d..3796f1fe138 100644
--- a/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuncUnit.scala
@@ -96,8 +96,8 @@ class FuncUnitDataInput(cfg: FuConfig)(implicit p: Parameters) extends XSBundle
   val vl        = Option.when(cfg.readVl)(Vl())
   val v0        = Option.when(cfg.readV0)(V0())
   val imm       = UInt(cfg.destDataBits.W)
-  val pc        = OptionWrapper(cfg.needPc || cfg.aluNeedPc, UInt(VAddrData().dataWidth.W))
-  val nextPcOffset = OptionWrapper(cfg.needPc, UInt((FetchBlockInstOffsetWidth + 2).W))
+  val pc        = OptionWrapper(cfg.needPc, UInt(VAddrData().dataWidth.W))
+  val nextPcOffset = OptionWrapper(cfg.isBrh || cfg.isJmp || cfg.isLink, UInt((FetchBlockInstOffsetWidth + 2).W))
 }
 
 class FuncUnitDataOutput(cfg: FuConfig)(implicit p: Parameters) extends XSBundle {
@@ -143,7 +143,7 @@ class FuncUnitIO(cfg: FuConfig)(implicit p: Parameters) extends XSBundle {
   val vtype = OptionWrapper(cfg.writeVlRf, (Valid(new VType)))
   val vlIsZero = OptionWrapper(cfg.writeVlRf, Output(Bool()))
   val vlIsVlmax = OptionWrapper(cfg.writeVlRf, Output(Bool()))
-  val instrAddrTransType = Option.when(cfg.isJmp || cfg.isBrh || cfg.isAlu)(Input(new AddrTransType))
+  val instrAddrTransType = Option.when(cfg.isJmp || cfg.isLink || cfg.isBrh)(Input(new AddrTransType))
 }
 
 abstract class FuncUnit(val cfg: FuConfig)(implicit p: Parameters) extends XSModule with HasCriticalErrors {
diff --git a/src/main/scala/xiangshan/backend/fu/Jump.scala b/src/main/scala/xiangshan/backend/fu/Jump.scala
deleted file mode 100644
index 81be0e66bd3..00000000000
--- a/src/main/scala/xiangshan/backend/fu/Jump.scala
+++ /dev/null
@@ -1,60 +0,0 @@
-/***************************************************************************************
-* Copyright (c) 2020-2021 Institute of Computing Technology, Chinese Academy of Sciences
-* Copyright (c) 2020-2021 Peng Cheng Laboratory
-*
-* XiangShan is licensed under Mulan PSL v2.
-* You can use this software according to the terms and conditions of the Mulan PSL v2.
-* You may obtain a copy of Mulan PSL v2 at:
-*          http://license.coscl.org.cn/MulanPSL2
-*
-* THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
-* EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
-* MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-*
-* See the Mulan PSL v2 for more details.
-***************************************************************************************/
-
-package xiangshan.backend.fu
-
-import org.chipsalliance.cde.config.Parameters
-import chisel3._
-import chisel3.util._
-import utility._
-import utils._
-import xiangshan._
-import xiangshan.backend._
-import xiangshan.backend.decode.ImmUnion
-import xiangshan.backend.decode.isa._
-
-trait HasRedirectOut { this: XSModule =>
-  val redirectOutValid = IO(Output(Bool()))
-  val redirectOut = IO(Output(new Redirect))
-}
-
-class JumpDataModule(implicit p: Parameters) extends XSModule {
-  val io = IO(new Bundle() {
-    val src = Input(UInt(XLEN.W))
-    val pc = Input(UInt(XLEN.W)) // sign-ext to XLEN
-    val imm = Input(UInt(33.W)) // imm-U need 32 bits, highest bit is sign bit
-    val nextPcOffset = Input(UInt((FetchBlockInstOffsetWidth + 2).W))
-    val func = Input(FuOpType())
-    val isRVC = Input(Bool())
-    val result, target = Output(UInt(XLEN.W))
-    val isAuipc = Output(Bool())
-  })
-  val (src1, pc, imm, func, isRVC) = (io.src, io.pc, io.imm, io.func, io.isRVC)
-
-  val isJalr = JumpOpType.jumpOpisJalr(func)
-  val isAuipc = JumpOpType.jumpOpisAuipc(func)
-  val offset = SignExt(imm, XLEN)
-
-  val snpc = pc + io.nextPcOffset
-  val target = Mux(JumpOpType.jumpOpisJalr(func), src1 + offset, pc + offset) // NOTE: src1 is (pc/rf(rs1)), src2 is (offset)
-
-  // RISC-V spec for JALR:
-  // The target address is obtained by adding the sign-extended 12-bit I-immediate to the register rs1,
-  // then setting the least-significant bit of the result to zero.
-  io.target := Cat(target(XLEN - 1, 1), false.B)
-  io.result := Mux(JumpOpType.jumpOpisAuipc(func), target, snpc)
-  io.isAuipc := isAuipc
-}
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/Alu.scala b/src/main/scala/xiangshan/backend/fu/wrapper/Alu.scala
index 81881d1c697..12bf5bf3219 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/Alu.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/Alu.scala
@@ -7,7 +7,7 @@ import xiangshan.backend.fu.FuConfig
 import utility.{SignExt, ZeroExt}
 
 class Alu(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg) {
-  private val aluModule = Module(new AluDataModule(cfg.aluNeedPc))
+  private val aluModule = Module(new AluDataModule)
 
   private val flushed = io.in.bits.ctrl.robIdx.needFlush(io.flush)
 
@@ -20,12 +20,5 @@ class Alu(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg) {
     sink := source
   }
   aluModule.io.func := in.ctrl.fuOpType
-  aluModule.io.pc := (if (cfg.aluNeedPc) {
-    Mux(io.instrAddrTransType.get.shouldBeSext,
-      SignExt(in.data.pc.get, cfg.destDataBits),
-      ZeroExt(in.data.pc.get, cfg.destDataBits))
-  }
-  else 0.U
-  )
   out.res.data := aluModule.io.result
 }
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
index 7c2e1b2a7cf..9d6edfb62a0 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
@@ -37,10 +37,7 @@ class BranchUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg) {
   dataModule.io.func := io.in.bits.ctrl.fuOpType
   dataModule.io.fixedTaken := io.in.bits.ctrl.predictInfo.get.fixedTaken
 
-  val pcExtend = Mux(io.instrAddrTransType.get.shouldBeSext,
-    SignExt(io.in.bits.data.pc.get, VAddrBits + 2),
-    ZeroExt(io.in.bits.data.pc.get, VAddrBits + 2)
-  )
+  val pcExtend = io.instrAddrTransType.get.extend(io.in.bits.data.pc.get, VAddrBits + 2)
   addModule.io.pcExtend := pcExtend
   addModule.io.imm := io.in.bits.data.imm // imm
   addModule.io.taken := dataModule.io.taken
@@ -82,8 +79,6 @@ class BranchUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg) {
   io.toFrontendBJUResolve.get.bits.mispredict := isMisPred
   io.toFrontendBJUResolve.get.bits.attribute.branchType := BranchAttribute.BranchType.Conditional
   io.toFrontendBJUResolve.get.bits.attribute.rasAction := 0.U
-  if (io.toFrontendBJUResolve.get.bits.debug_isRVC.isDefined) {
-    io.toFrontendBJUResolve.get.bits.debug_isRVC.get := io.in.bits.ctrl.isRVC.get
-  }
+  io.toFrontendBJUResolve.get.bits.debug_isRVC.foreach(_ := io.in.bits.ctrl.isRVC.get)
   connect0LatencyCtrlSingal
 }
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
index 6015427997d..5fb25fb2669 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
@@ -1,87 +1,67 @@
 package xiangshan.backend.fu.wrapper
 
-import org.chipsalliance.cde.config.Parameters
 import chisel3._
-import chisel3.util._
-import utility.{SignExt, ZeroExt}
-import xiangshan.RedirectLevel
-import xiangshan.backend.fu.{FuConfig, FuncUnit, JumpDataModule, PipedFuncUnit}
-import xiangshan.JumpOpType
+import org.chipsalliance.cde.config.Parameters
+import utility.SignExt
 import xiangshan.backend.datapath.DataConfig.VAddrData
-import xiangshan.frontend.PcInit
-import xiangshan.frontend.bpu.BranchAttribute
+import xiangshan.backend.fu.{FuConfig, PipedFuncUnit}
+import xiangshan.frontend.{PcInit, PrunedAddrInit}
+import xiangshan.frontend.bpu.BranchAttribute.BranchType
+import xiangshan.{JumpOpType, Redirect, RedirectLevel}
 
 class JumpUnit(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg) {
-  private val jumpDataModule = Module(new JumpDataModule)
-
-  private val flushed = io.in.bits.ctrl.robIdx.needFlush(io.flush)
-
-  // associated with AddrData's position of JmpCfg.srcData
+  // associated with AddrData's position of NJmpCfg.srcData
   private val src = io.in.bits.data.src(0)
-  private val pc = Mux(io.instrAddrTransType.get.shouldBeSext,
-    SignExt(io.in.bits.data.pc.get, cfg.destDataBits),
-    ZeroExt(io.in.bits.data.pc.get, cfg.destDataBits)
-  )
+  private val pc = io.instrAddrTransType.get.extend(io.in.bits.data.pc.get, cfg.destDataBits)
   private val imm = io.in.bits.data.imm
   private val func = io.in.bits.ctrl.fuOpType
-  private val isRVC = io.in.bits.ctrl.isRVC.get
-  private val rasAction = io.in.bits.ctrl.rasAction.get
+  // XSError(func =/= NewJumpOpType.j && func =/= NewJumpOpType.jr, p"func ${Binary(func)} is not new_jump type uop")
 
-  jumpDataModule.io.src := src
-  jumpDataModule.io.pc := pc
-  jumpDataModule.io.imm := imm
-  jumpDataModule.io.nextPcOffset := io.in.bits.data.nextPcOffset.get
-  jumpDataModule.io.func := func
-  jumpDataModule.io.isRVC := isRVC
+  // j:  pc       + imm -> pc
+  // ja: GPR[rs1] + imm -> pc
+  private val isJr = JumpOpType.jumpUopisjr(func)
+  private val jumpTarget = Mux(isJr, src, pc) + SignExt(imm, XLEN)
 
-  val fixedTaken = io.in.bits.ctrl.predictInfo.get.fixedTaken
-  val predTaken  = io.in.bits.ctrl.predictInfo.get.predTaken
-  val jmpPredictTarget = io.in.bits.ctrl.predictInfo.get.target
-  val jumpRealTarget = jumpDataModule.io.target(VAddrData().dataWidth - 1, 0)
+  private val fixedTaken = io.in.bits.ctrl.predictInfo.get.fixedTaken
+  private val predTaken = io.in.bits.ctrl.predictInfo.get.predTaken
+  private val jmpPredictTarget = io.in.bits.ctrl.predictInfo.get.target
+  private val jumpRealTarget = jumpTarget(VAddrData().dataWidth - 1, 0)
 
-  val targetWrong = jumpRealTarget =/= jmpPredictTarget
-  val needRedirect = !fixedTaken || targetWrong
-  val needTrain = !predTaken || targetWrong
+  private val targetWrong = jumpRealTarget =/= jmpPredictTarget
+  private val needRedirect = !fixedTaken || targetWrong
+  private val needTrain = !predTaken || targetWrong
 
-  val redirect = io.out.bits.res.redirect.get.bits
-  val redirectValid = io.out.bits.res.redirect.get.valid
-  redirectValid := io.in.valid && !jumpDataModule.io.isAuipc && (needRedirect || redirect.hasBackendFault)
+  val redirect: Redirect = io.out.bits.res.redirect.get.bits
+  val redirectValid: Bool = io.out.bits.res.redirect.get.valid
+  redirectValid := io.in.valid && (needRedirect || redirect.hasBackendFault)
   redirect := 0.U.asTypeOf(redirect)
   redirect.level := RedirectLevel.flushAfter
   redirect.robIdx := io.in.bits.ctrl.robIdx
   redirect.ftqIdx := io.in.bits.ctrl.ftqIdx.get
   redirect.ftqOffset := io.in.bits.ctrl.ftqOffset.get
-  redirect.fullTarget := jumpDataModule.io.target
+  redirect.fullTarget := jumpTarget
   redirect.taken := true.B
-  redirect.target := jumpDataModule.io.target
+  redirect.target := jumpTarget
   redirect.pc := io.in.bits.data.pc.get
   redirect.isMisPred := needRedirect
-  redirect.backendIAF := io.instrAddrTransType.get.checkAccessFault(jumpDataModule.io.target)
-  redirect.backendIPF := io.instrAddrTransType.get.checkPageFault(jumpDataModule.io.target)
-  redirect.backendIGPF := io.instrAddrTransType.get.checkGuestPageFault(jumpDataModule.io.target)
+  redirect.backendIAF := io.instrAddrTransType.get.checkAccessFault(jumpTarget)
+  redirect.backendIPF := io.instrAddrTransType.get.checkPageFault(jumpTarget)
+  redirect.backendIGPF := io.instrAddrTransType.get.checkGuestPageFault(jumpTarget)
   redirect.attribute := io.toFrontendBJUResolve.get.bits.attribute
-//  redirect.debug_runahead_checkpoint_id := uop.debugInfo.runahead_checkpoint_id // Todo: assign it
+  //  redirect.debug_runahead_checkpoint_id := uop.debugInfo.runahead_checkpoint_id // Todo: assign it
 
   io.in.ready := io.out.ready
   io.out.valid := io.in.valid
-  io.out.bits.res.data := jumpDataModule.io.result
-  io.toFrontendBJUResolve.get.valid := io.out.valid && !JumpOpType.jumpOpisAuipc(func)
+  io.out.bits.res.data := 0.U
+  io.toFrontendBJUResolve.get.valid := io.out.valid
   io.toFrontendBJUResolve.get.bits.ftqIdx := io.in.bits.ctrl.ftqIdx.get
   io.toFrontendBJUResolve.get.bits.ftqOffset := io.in.bits.ctrl.ftqOffset.get
   io.toFrontendBJUResolve.get.bits.pc := PcInit(pc(VAddrBits - 1, 0))
-  io.toFrontendBJUResolve.get.bits.target := PcInit(jumpDataModule.io.target(VAddrBits - 1, 0))
+  io.toFrontendBJUResolve.get.bits.target := PcInit(jumpTarget(VAddrBits - 1, 0))
   io.toFrontendBJUResolve.get.bits.taken := true.B
   io.toFrontendBJUResolve.get.bits.mispredict := needTrain
-  io.toFrontendBJUResolve.get.bits.attribute.branchType := MuxCase(
-    BranchAttribute.BranchType.None,
-    Seq(
-      (func === JumpOpType.jal)  -> BranchAttribute.BranchType.Direct,
-      (func === JumpOpType.jalr) -> BranchAttribute.BranchType.Indirect
-    )
-  )
-  io.toFrontendBJUResolve.get.bits.attribute.rasAction := rasAction
-  if (io.toFrontendBJUResolve.get.bits.debug_isRVC.isDefined) {
-    io.toFrontendBJUResolve.get.bits.debug_isRVC.get := io.in.bits.ctrl.isRVC.get
-  }
+  io.toFrontendBJUResolve.get.bits.attribute.branchType := Mux(isJr, BranchType.Indirect, BranchType.Direct) // jr / j
+  io.toFrontendBJUResolve.get.bits.attribute.rasAction := io.in.bits.ctrl.rasAction.get
+  io.toFrontendBJUResolve.get.bits.debug_isRVC.foreach(_ := io.in.bits.ctrl.isRVC.get)
   connect0LatencyCtrlSingal
 }
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/LinkUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/LinkUnit.scala
new file mode 100644
index 00000000000..456404e1811
--- /dev/null
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/LinkUnit.scala
@@ -0,0 +1,28 @@
+package xiangshan.backend.fu.wrapper
+
+import chisel3._
+import chisel3.util._
+import org.chipsalliance.cde.config.Parameters
+import utility.{SignExt, ZeroExt}
+import xiangshan.{LinkOpType}
+import xiangshan.backend.fu.{FuConfig, PipedFuncUnit}
+
+class LinkUnit(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg) {
+
+  // link:  next pc -> GPR[rd]
+  // auipc: pc + imm -> GPR[rd]
+
+  private val pc = io.instrAddrTransType.get.extend(io.in.bits.data.pc.get, cfg.destDataBits)
+  private val imm = io.in.bits.data.imm
+  private val func = io.in.bits.ctrl.fuOpType
+  val nextPcOffset = io.in.bits.data.nextPcOffset.get
+
+  val isAuipc: Bool = LinkOpType.linkUopisAuipc(func)
+  val isLink: Bool = LinkOpType.linkUopisLink(func)
+
+  io.in.ready := io.out.ready
+  io.out.valid := io.in.valid
+  io.out.bits.res.data := pc + Mux(isAuipc, SignExt(imm, XLEN), nextPcOffset)
+
+  connect0LatencyCtrlSingal
+}
diff --git a/src/main/scala/xiangshan/backend/issue/Entries.scala b/src/main/scala/xiangshan/backend/issue/Entries.scala
index abdcc0d1bc3..8f2e21a60c3 100644
--- a/src/main/scala/xiangshan/backend/issue/Entries.scala
+++ b/src/main/scala/xiangshan/backend/issue/Entries.scala
@@ -364,41 +364,12 @@ class Entries(implicit p: Parameters, params: IssueBlockParams) extends XSModule
                                Mux(simpSel.valid, simpEntryOldestCancel.get(i), enqEntryOldestCancel(i)))
         io.deqEntry(i)     := deqEntry
         io.cancelDeqVec(i) := cancelDeqVec
-        if (params.aluDeqNeedPickJump) {
-          val aluDeqSelectJump = io.deqEntry(0).valid && io.deqEntry(0).bits.payload.rfWen.get && FuType.isJump(io.deqEntry(0).bits.payload.fuType)
-          io.aluDeqSelectJump.get := aluDeqSelectJump
-          if (params.deqFuCfgs(i).contains(AluCfg)) {
-            assert(i == 0, "IQ needPickRfWen ALU must in deq 0")
-            // alu uop fuType change to alu
-            io.deqEntry(i).bits.status.fuType := Mux(aluDeqSelectJump, FuType.alu.U.asTypeOf(deqEntry.bits.status.fuType), deqEntry.bits.status.fuType)
-          }
-          else if (params.deqFuCfgs(i).contains(JmpCfg)) {
-            val deqEntry0 = Mux(io.compEntryOldestSel.get(0).valid,
-                                compEntryOldest.get(0),
-                                Mux(io.simpEntryOldestSel.get(0).valid, simpEntryOldest.get(0), enqEntryOldest(0)))
-            assert(i == 1, "IQ needPickRfWen BJU must in deq 1")
-            // jump uop use alu uop before change
-            io.deqEntry(i) := Mux(aluDeqSelectJump, deqEntry0, deqEntry)
-            dontTouch(io.deqEntry(i))
-            io.cancelDeqVec(i) := Mux(aluDeqSelectJump, io.cancelDeqVec(0), cancelDeqVec)
-          }
-        }
       }
       io.compEntryOldestSelDelay.get.zip(io.simpEntryOldestSelDelay.get).zipWithIndex.foreach { case ((compSel, simpSel), i) =>
         val deqOg1Payload = Mux(compSel.valid,
                            compEntryOldestDelay.get(i),
                            Mux(simpSel.valid, simpEntryOldestDelay.get(i), enqEntryOldestDelay(i))).bits.toDeqOg1Payload(i)
         io.deqOg1Payload(i) := deqOg1Payload
-        if (params.aluDeqNeedPickJump) {
-          val aluDeqSelectJump = RegNext(io.deqEntry(0).valid && io.deqEntry(0).bits.payload.rfWen.get && FuType.isJump(io.deqEntry(0).bits.payload.fuType))
-          if (params.deqFuCfgs(i).contains(JmpCfg)) {
-            val deqOg1Payload0 = Mux(io.compEntryOldestSelDelay.get(0).valid,
-                                compEntryOldestDelay.get(0),
-                                Mux(io.simpEntryOldestSelDelay.get(0).valid, simpEntryOldestDelay.get(0), enqEntryOldestDelay(0))).bits.toDeqOg1Payload(i)
-            // jump uop use alu uop before change
-            io.deqOg1Payload(i) := Mux(aluDeqSelectJump, deqOg1Payload0, deqOg1Payload)
-          }
-        }
       }
     }
   }
@@ -588,7 +559,6 @@ class EntriesIO(implicit p: Parameters, params: IssueBlockParams) extends XSBund
   val deqEntry            = Vec(params.numDeq, ValidIO(new EntryBundle(isDeq = true)))
   val deqOg1Payload       = Output(MixedVec(params.exuBlockParams.map(x => new IssueQueueDeqOg1Payload(x))))
   val cancelDeqVec        = Vec(params.numDeq, Output(Bool()))
-  val aluDeqSelectJump    = Option.when(params.aluDeqNeedPickJump)(Output(Bool()))
 
   // trans
   val simpEntryDeqSelVec = OptionWrapper(params.hasCompAndSimp, Vec(params.numEnq, Input(UInt(params.numSimp.W))))
diff --git a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
index 4cc79f1451c..93453faef22 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
@@ -130,6 +130,8 @@ case class IssueBlockParams(
 
   def needPc: Boolean = exuBlockParams.map(_.needPc).reduce(_ || _)
 
+  def needPcRdPortNum: Int = exuBlockParams.map(_.needPc).count(_ == true)
+
   def needRasAction: Boolean = exuBlockParams.map(_.hasRasAction).reduce(_ || _)
 
   def needIsRVC: Boolean = exuBlockParams.map(_.needIsRVC).reduce(_ || _)
@@ -172,6 +174,8 @@ case class IssueBlockParams(
 
   def JmpCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.jmp)).sum
 
+  def LinkCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.link)).sum
+
   def BrhCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.brh)).sum
 
   def I2fCnt: Int = exuBlockParams.map(_.fuConfigs.count(_.fuType == FuType.i2f)).sum
@@ -343,8 +347,6 @@ case class IssueBlockParams(
 
   def deqFuCfgs: Seq[Seq[FuConfig]] = exuBlockParams.map(_.fuConfigs)
 
-  def aluDeqNeedPickJump = (deqFuCfgs.size == 2) && deqFuCfgs.flatten.contains(AluCfg) && deqFuCfgs.flatten.contains(JmpCfg)
-
   def deqFuInterSect: Seq[FuConfig] = if (numDeq == 2) deqFuCfgs(0).intersect(deqFuCfgs(1)) else Seq()
 
   def deqFuSame: Boolean = (numDeq == 2) && deqFuInterSect.length == deqFuCfgs(0).length && deqFuCfgs(0).length == deqFuCfgs(1).length
diff --git a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
index 5a2cc88fc36..d0d7e33bcfd 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
@@ -99,8 +99,8 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
 
   // Modules
   val entries = Module(new Entries)
-  val fuBusyTableWrite = params.exuBlockParams.map { case x => Option.when(x.latencyValMax > 0)(Module(new FuBusyTableWrite(x.fuLatencyMap(param.aluDeqNeedPickJump)))) }
-  val fuBusyTableRead = params.exuBlockParams.map { case x => Option.when(x.latencyValMax > 0)(Module(new FuBusyTableRead(x.fuLatencyMap(param.aluDeqNeedPickJump)))) }
+  val fuBusyTableWrite = params.exuBlockParams.map { case x => Option.when(x.latencyValMax > 0)(Module(new FuBusyTableWrite(x.fuLatencyMap()))) }
+  val fuBusyTableRead = params.exuBlockParams.map { case x => Option.when(x.latencyValMax > 0)(Module(new FuBusyTableRead(x.fuLatencyMap()))) }
   val intWbBusyTableWrite = params.exuBlockParams.map { case x => Option.when(x.intLatencyCertain)(Module(new FuBusyTableWrite(x.intFuLatencyMap))) }
   val intWbBusyTableRead = params.exuBlockParams.map { case x => Option.when(x.intLatencyCertain)(Module(new FuBusyTableRead(x.intFuLatencyMap))) }
   val fpWbBusyTableWrite = params.exuBlockParams.map { case x => Option.when(x.fpLatencyCertain)(Module(new FuBusyTableWrite(x.fpFuLatencyMap))) }
@@ -362,10 +362,6 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
     for(deqIdx <- 0 until params.numDeq) {
       entriesIO.deqReady(deqIdx)                                := deqBeforeDly(deqIdx).ready
       entriesIO.deqSelOH(deqIdx).valid                          := deqSelValidVec(deqIdx)
-      if (params.aluDeqNeedPickJump && (deqIdx == 1)) {
-        val needCancelDeq1 = deqEntryVec(0).valid && FuType.isJump(deqEntryVec(0).bits.payload.fuType)
-        entriesIO.deqSelOH(deqIdx).valid                        := deqSelValidVec(deqIdx) && !needCancelDeq1
-      }
       entriesIO.deqSelOH(deqIdx).bits                           := deqSelOHVec(deqIdx)
       entriesIO.enqEntryOldestSel(deqIdx)                       := enqEntryOldestSel(deqIdx)
       entriesIO.simpEntryOldestSel.foreach(_(deqIdx)            := simpEntryOldestSel.get(deqIdx))
@@ -416,27 +412,16 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
 
   s0_enqSelValidVec := s0_enqValidVec.zip(io.enq).map{ case (enqValid, enq) => enqValid && enq.ready}
 
-  // if deq port can accept the uop
-  protected val canAcceptVec: Seq[UInt] = deqFuCfgs.map { fuCfgs: Seq[FuConfig] =>
-    Cat(fuTypeVec.map(fuType =>
-      FuType.FuTypeOrR(fuType, fuCfgs.map(_.fuType))
-    ).reverse)
-  }
+  // // if deq port can accept the uop
+  // protected val canAcceptVec: Seq[UInt] = deqFuCfgs.map { fuCfgs: Seq[FuConfig] =>
+  //   Cat(fuTypeVec.map(fuType =>
+  //     FuType.FuTypeOrR(fuType, fuCfgs.map(_.fuType))
+  //   ).reverse)
+  // }
 
-  protected val deqCanAcceptVec: Seq[IndexedSeq[Bool]] = deqFuCfgs.map { fuCfgs: Seq[FuConfig] =>
-    // alu and jmp are not same deq port, alu select intWen uop (include auipc and jalr)
-    val aluDeqNeedPickJump = param.aluDeqNeedPickJump && fuCfgs.contains(AluCfg)
-    val bjuDeqPickCond = param.aluDeqNeedPickJump && fuCfgs.contains(JmpCfg)
-    if (aluDeqNeedPickJump) println(s"${param.getIQName} need select intWen uop")
-    fuTypeVec.zip(rfWenVec).map { case (fuType, rfWen) =>
-      val bjuDeqCanAccept = FuType.isBrh(fuType) || FuType.isJump(fuType) && !rfWen
-      // alu and csr in same exeunit, but csr's rfwen may be false.B
-      // not (branch || jump && !rfWen)
-      val aluDeqCanAccept = !bjuDeqCanAccept
-      val deqCanAccept = if (aluDeqNeedPickJump) aluDeqCanAccept
-                         else if (bjuDeqPickCond) bjuDeqCanAccept
-                         else FuType.FuTypeOrR(fuType, fuCfgs.map(_.fuType))
-      deqCanAccept
+  protected val deqCanAcceptVec: Seq[IndexedSeq[Bool]] = deqFuCfgs.map { fuCfgs =>
+    fuTypeVec.map { fuType =>
+      FuType.FuTypeOrR(fuType, fuCfgs.map(_.fuType))
     }
   }
 
@@ -861,10 +846,6 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
 
   deqBeforeDly.zipWithIndex.foreach { case (deq, i) =>
     deq.valid                := finalDeqSelValidVec(i) && !cancelDeqVec(i)
-    // bju deq valid
-    if (params.aluDeqNeedPickJump && (i ==1)) {
-      deq.valid := finalDeqSelValidVec(i) && !cancelDeqVec(i) || entries.io.aluDeqSelectJump.get && deqBeforeDly(0).valid
-    }
     deq.bits.isFirstIssue := deqFirstIssueVec(i)
     deq.bits.iqIdx    := OHToUInt(finalDeqSelOHVec(i))
     deq.bits.fuType   := IQFuType.readFuType(deqEntryVec(i).bits.status.fuType, params.getFuCfgs.map(_.fuType)).asUInt
@@ -891,21 +872,6 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
     deq.bits.dataSources.zip(deqDataSources(i)).foreach { case (sink, source) => sink := source}
     deq.bits.exuSources.foreach(_.zip(finalExuSources.get(i)).foreach { case (sink, source) => sink := source})
     deq.bits.loadDependency.foreach(_.zip(finalLoadDependency(i)).foreach { case (sink, source) => sink := source})
-    // when alu select jump uop, src0's refren change to false
-    if (params.aluDeqNeedPickJump && (i == 0)) {
-      val src0IsReadReg = deqDataSources(i)(0).readReg
-      when(entries.io.aluDeqSelectJump.get && src0IsReadReg){
-        deq.bits.rfBankRen.get(0) := 0.U.asTypeOf(deq.bits.rfBankRen.get(0))
-      }
-    }
-    else if (params.aluDeqNeedPickJump && (i == 1)) {
-      // assign jump uop form alu deq
-      when(entries.io.aluDeqSelectJump.get) {
-        deq.bits.dataSources := deqDataSources(0)
-        deq.bits.exuSources.foreach(_ := deqBeforeDly(0).bits.exuSources.get)
-        deq.bits.loadDependency.foreach(_ := deqBeforeDly(0).bits.loadDependency.get)
-      }
-    }
 
     deq.bits.rcIdx.foreach(_ := deqEntryVec(i).bits.status.srcStatus.map(_.regCacheIdx.get))
     deq.bits.ftqIdx.foreach(_ := deqEntryVec(i).bits.payload.ftqPtr.get)
@@ -938,12 +904,6 @@ class IssueQueueImp(implicit p: Parameters, params: IssueBlockParams) extends XS
         deqDly.valid := deq.valid && !x.head.valid
       })
     }
-    if (params.aluDeqNeedPickJump && deqFuCfgs(i).contains(JmpCfg)) {
-      io.wakeupFromExu.foreach(x => {
-        deq.ready := !entries.io.aluDeqSelectJump.get
-        deqDly.valid := deq.valid && !(entries.io.aluDeqSelectJump.get && x.head.valid)
-      })
-    }
   }
   io.deqDelay.zip(deqDelay).foreach { case (sink, source) =>
     sink.valid := source.valid
diff --git a/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala b/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala
index 71a7348629d..e0034bc72cd 100644
--- a/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala
+++ b/src/main/scala/xiangshan/backend/issue/SchdBlockParams.scala
@@ -36,6 +36,8 @@ case class SchdBlockParams(
 
   def JmpCnt: Int = issueBlockParams.map(_.JmpCnt).sum
 
+  def LinkCnt: Int = issueBlockParams.map(_.LinkCnt).sum
+
   def BrhCnt: Int = issueBlockParams.map(_.BrhCnt).sum
 
   def I2fCnt: Int = issueBlockParams.map(_.I2fCnt).sum
diff --git a/src/main/scala/xiangshan/backend/rename/Rename.scala b/src/main/scala/xiangshan/backend/rename/Rename.scala
index 5249ce3a678..49e9715d61a 100644
--- a/src/main/scala/xiangshan/backend/rename/Rename.scala
+++ b/src/main/scala/xiangshan/backend/rename/Rename.scala
@@ -412,6 +412,13 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
 
   val instrSize = Wire(Vec(RenameWidth, UInt((log2Ceil(RenameWidth + 1)).W)))
 
+  // Cross-cycle psrc(0) forwarding for JALR/JAL:
+  // When link uop is at RenameWidth-1, capture its lsrc(0) RAT value.
+  // In the next cycle, jr uop at position 0 uses this captured value instead of
+  // reading the RAT (which was speculatively updated by the link uop).
+  val linkPsrc0Reg = RegInit(0.U(PhyRegIdxWidth.W))
+  val linkPsrc0Valid = RegInit(false.B)
+
   // uop calculation
   for (i <- 0 until RenameWidth) {
     (uops(i): Data).waiveAll :<= (io.in(i).bits: Data).waiveAll
@@ -528,9 +535,19 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
 
     io.out(i).valid := io.in(i).valid && intFreeList.io.canAllocate && fpFreeList.io.canAllocate && vecFreeList.io.canAllocate && vlFreeList.io.canAllocate && !io.rabCommits.isWalk && !io.vlCommits.isWalk && io.toLsqEnqCtrl.canAccept
     io.out(i).bits := uops(i)
+
+    // set link uop's src1Type to SrcType.no
+    when ((io.in(i).bits.isJ || io.in(i).bits.isJr) && io.in(i).bits.firstUop && !io.in(i).bits.lastUop) {
+      io.out(i).bits.srcType(0) := SrcType.no
+    }
+
     // dirty code
     if (i == 0) {
-      io.out(i).bits.psrc(0) := Mux(io.out(i).bits.isLUI, 0.U, uops(i).psrc(0))
+      val jrFollowsLink = (io.in(0).bits.isJ || io.in(0).bits.isJr) && io.in(0).bits.lastUop && !io.in(0).bits.firstUop
+      io.out(i).bits.psrc(0) := Mux(jrFollowsLink,
+        linkPsrc0Reg,
+        Mux(io.out(i).bits.isLUI, 0.U, uops(i).psrc(0))
+      )
       io.out(i).bits.psrcIntForMove := Mux(io.out(i).bits.isLUI, 0.U, uops(i).psrcIntForMove)
     }
     // Todo: move these shit in decode stage
@@ -625,7 +642,13 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
       uops(i).traceBlockInPipe.itype := Mux(
         isXret,
         Itype.ExpIntReturn,
-        Itype.jumpTypeGen(inVec(i).fuType, inVec(i).fuOpType, inVec(i).ldest.asTypeOf(new OpRegType), inVec(i).lsrc(0).asTypeOf(new OpRegType))
+        Itype.jumpTypeGen(
+          inVec(i).isJ,
+          inVec(i).isJr,
+          FuType.isBrh(inVec(i).fuType),
+          inVec(i).ldest.asTypeOf(new OpRegType),
+          inVec(i).lsrc(0).asTypeOf(new OpRegType),
+        )
       )
     }
   }
@@ -674,14 +697,18 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
 
     for ((
       intRen, fpRen, vecRen,
-      (lsrc, j)
+      (lsrc, srcIdx)
     ) <- (intCond lazyZip fpCond lazyZip vecCond) lazyZip lsrcVec.zipWithIndex) {
-      val destToSrc = io.in.take(i).zipWithIndex.map { case (in, j) =>
+      val destToSrc = io.in.take(i).zipWithIndex.map { case (in, k) =>
         val indexMatch = in.bits.ldest === lsrc
-        val writeMatch = intRen && needIntDest(j) || fpRen && needFpDest(j) || vecRen && needVecDest(j)
-        indexMatch && writeMatch
+        val writeMatch = intRen && needIntDest(k) || fpRen && needFpDest(k) || vecRen && needVecDest(k)
+        // Break false dependency: link uop's dest should not bypass to jr uop's psrc(0)
+        val linkToJrFalseDep = (srcIdx == 0).B && (k == i - 1).B &&
+          (in.bits.isJ || in.bits.isJr) && in.bits.firstUop && !in.bits.lastUop &&
+          (io.in(i).bits.isJ || io.in(i).bits.isJr) && io.in(i).bits.lastUop && !io.in(i).bits.firstUop
+        indexMatch && writeMatch && !linkToJrFalseDep
       }
-      bypassCond(j)(i - 1) := VecInit(destToSrc).asUInt
+      bypassCond(srcIdx)(i - 1) := VecInit(destToSrc).asUInt
     }
     bypassCondV0(i - 1) := VecInit(io.in.take(i).map(_.bits.v0Wen && io.in(i).bits.v0Ren)).asUInt
     bypassCondVl(i - 1) := VecInit(io.in.take(i).map(_.bits.vlWen && io.in(i).bits.vlRen)).asUInt
@@ -724,6 +751,16 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     }
   }
 
+  // Capture psrc(0) for cross-cycle JALR/JAL forwarding:
+  // Link uop now has Src1Gp (for correct bypass in Rename), cleared to SrcType.no
+  // on output, so uops(i).psrc(0) and the bypass chain are both correct.
+  when (io.in.last.valid && (io.in.last.bits.isJ || io.in.last.bits.isJr) && io.in.last.bits.firstUop && !io.in.last.bits.lastUop && canOut) {
+    linkPsrc0Reg   := io.out.last.bits.psrc(0)
+    linkPsrc0Valid := true.B
+  }.elsewhen (io.in.head.valid && (io.in.head.bits.isJ || io.in.head.bits.isJr) && io.in.head.bits.lastUop && !io.in.head.bits.firstUop && canOut) {
+    linkPsrc0Valid := false.B
+  }
+
   val genSnapshot = Cat(io.out.map(out => out.fire && out.bits.snapshot)).orR
   val lastCycleCreateSnpt = RegInit(false.B)
   lastCycleCreateSnpt := genSnapshot && !io.snptIsFull
@@ -739,6 +776,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     dontTouch(robIdxHeadNext)
     dontTouch(notInSameSnpt)
     dontTouch(genSnapshot)
+    dontTouch(linkPsrc0Valid)
     fusionValidVec.foreach{ fusionValid =>
       dontTouch(fusionValid)
     }
diff --git a/src/main/scala/xiangshan/backend/rob/Rob.scala b/src/main/scala/xiangshan/backend/rob/Rob.scala
index 25a6dc0cc33..26e4a0404de 100644
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -1064,6 +1064,8 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     val enqWriteStd = PriorityMux(instCanEnqSeq, enqWriteStdVec)
 
     val canWbSeq = exuWBs.map(writeback => writeback.valid && writeback.bits.robIdx.value === i.U)
+    // [[wbCnt]] is the number of writebacks that can update this entry. [[canWbSeq]] is 1-hot writeback valid signal
+    // with corresponding robIdx value. all exuWBs must have distinct robIdx value
     val wbCnt = Mux1H(canWbSeq, io.writebackNums.map(_.bits))
 
     val canWbExceptionSeq = exceptionWBs.map(writeback => writeback.valid && writeback.bits.robIdx.value === i.U)
@@ -1387,6 +1389,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   XSPerfAccumulate("waitDivCycle", deqNotWritebacked && deqHeadInfoFuType === FuType.div.U)
   XSPerfAccumulate("waitBrhCycle", deqNotWritebacked && deqHeadInfoFuType === FuType.brh.U)
   XSPerfAccumulate("waitJmpCycle", deqNotWritebacked && deqHeadInfoFuType === FuType.jmp.U)
+  XSPerfAccumulate("waitLinkCycle", deqNotWritebacked && deqHeadInfoFuType === FuType.link.U)
   XSPerfAccumulate("waitCsrCycle", deqNotWritebacked && deqHeadInfoFuType === FuType.csr.U)
   XSPerfAccumulate("waitFenCycle", deqNotWritebacked && deqHeadInfoFuType === FuType.fence.U)
   XSPerfAccumulate("waitBkuCycle", deqNotWritebacked && deqHeadInfoFuType === FuType.bku.U)
@@ -1776,7 +1779,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
       }
       if (fullBasicDiff) {
         val pcTransType = dt_pcTransType.get(deqPtrVec(i).value)
-        difftest.pc := Mux(pcTransType.shouldBeSext, SignExt(uop.debug_pc.getOrElse(0.U), XLEN), uop.debug_pc.getOrElse(0.U))
+        difftest.pc := pcTransType.extend(uop.debug_pc.getOrElse(0.U), XLEN)
         difftest.instr := uop.debug_instr.getOrElse(0.U)
         difftest.robIdx := ZeroExt(ptr, 10)
         difftest.lqIdx := ZeroExt(uop.debug_lqIdx.getOrElse(0.U.asTypeOf(new LqPtr)).value, 7)
diff --git a/src/main/scala/xiangshan/backend/trace/Interface.scala b/src/main/scala/xiangshan/backend/trace/Interface.scala
index b094309d20b..b3d4bb36c71 100644
--- a/src/main/scala/xiangshan/backend/trace/Interface.scala
+++ b/src/main/scala/xiangshan/backend/trace/Interface.scala
@@ -6,8 +6,6 @@ import org.chipsalliance.cde.config.Parameters
 import utils.NamedUInt
 import xiangshan.HasXSParameter
 import xiangshan.frontend.ftq.FtqPtr
-import xiangshan.backend.fu.FuType
-import xiangshan.JumpOpType
 
 class TraceCSR(implicit val p: Parameters) extends Bundle with HasXSParameter {
   val cause = UInt(CauseWidth.W)
@@ -79,22 +77,19 @@ object Itype extends NamedUInt(4) {
   def OtherUninferableJump = 14.U   //rename
   def OtherInferableJump   = 15.U   //rename
 
-  def jumpTypeGen(fuType: UInt, fuoptype: UInt, rd: OpRegType, rs: OpRegType): UInt = {
+  def jumpTypeGen(isJ: Bool, isJr: Bool, isBranch: Bool, rd: OpRegType, rs: OpRegType): UInt = {
 
     val isEqualRdRs = rd === rs
-    val isJal       = FuType.isJump(fuType) && fuoptype === JumpOpType.jal
-    val isJalr      = FuType.isJump(fuType) && fuoptype === JumpOpType.jalr
-    val isBranch    = FuType.isBrh(fuType)
 
     // push to RAS when rd is link, pop from RAS when rs is link
-    def isUninferableCall      = isJalr && rd.isLink && (!rs.isLink || rs.isLink && isEqualRdRs)  //8   push
-    def isInferableCall        = isJal && rd.isLink                                               //9   push
-    def isUninferableTailCall  = isJalr && rd.isX0 && !rs.isLink                                  //10  no op
-    def isInferableTailCall    = isJal && rd.isX0                                                 //11  no op
-    def isCoRoutineSwap        = isJalr && rd.isLink && rs.isLink && !isEqualRdRs                 //12  pop then push
-    def isFunctionReturn       = isJalr && !rd.isLink && rs.isLink                                //13  pop
-    def isOtherUninferableJump = isJalr && !rd.isLink && !rd.isX0 && !rs.isLink                   //14  no op
-    def isOtherInferableJump   = isJal && !rd.isLink && !rd.isX0                                  //15  no op
+    def isUninferableCall      = isJr && rd.isLink && (!rs.isLink || rs.isLink && isEqualRdRs)  //8   push
+    def isInferableCall        = isJ  && rd.isLink                                              //9   push
+    def isUninferableTailCall  = isJr && rd.isX0 && !rs.isLink                                  //10  no op
+    def isInferableTailCall    = isJ  && rd.isX0                                                //11  no op
+    def isCoRoutineSwap        = isJr && rd.isLink && rs.isLink && !isEqualRdRs                 //12  pop then push
+    def isFunctionReturn       = isJr && !rd.isLink && rs.isLink                                //13  pop
+    def isOtherUninferableJump = isJr && !rd.isLink && !rd.isX0 && !rs.isLink                   //14  no op
+    def isOtherInferableJump   = isJ  && !rd.isLink && !rd.isX0                                 //15  no op
 
     val jumpType = Mux1H(
       Seq(
@@ -121,7 +116,7 @@ object Itype extends NamedUInt(4) {
       )
     )
 
-    Mux(isBranch || isJal || isJalr, jumpType, 0.U)
+    Mux(isBranch || isJ || isJr, jumpType, 0.U)
   }
 
   def isTrap(itype: UInt) = Seq(Exception, Interrupt).map(_ === itype).reduce(_ || _)
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/PseudoDecodeChannel.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/PseudoDecodeChannel.scala
index 53a4a871d7a..b415e5a2da1 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/PseudoDecodeChannel.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/PseudoDecodeChannel.scala
@@ -13,8 +13,7 @@ import xiangshan.CommitType
 import xiangshan.backend.decode.isa.PseudoInstructions
 import xiangshan.backend.decode.isa.bitfield.XSInstBitFields
 import xiangshan.backend.decode.opcode.Opcode
-import xiangshan.backend.decode.opcode.Opcode.Opcode
-import xiangshan.backend.decode.opcode.Opcode.{AluOpcodes, VSetOpcodes}
+import xiangshan.backend.decode.opcode.Opcode.{AluOpcodes, JmpOpcodes, Opcode, VSetOpcodes}
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.wrapper.CSRToDecode
 import xiangshan.backend.vector.Decoder.InstPattern._
@@ -25,6 +24,8 @@ import xiangshan.backend.vector.util.ChiselTypeExt.{BitPatToExt, UIntToUIntField
 import xiangshan.backend.vector.util.ScalaTypeExt.BooleanToExt
 import xiangshan.backend.vector.util.Select.Mux1HLookUp
 import xiangshan.backend.vector.util.Verilog
+import xiangshan.backend.vector.HasVectorSettings
+import xiangshan.backend.decode.ImmUnion
 
 import scala.collection.SeqMap
 import scala.language.implicitConversions
@@ -32,7 +33,7 @@ import scala.language.implicitConversions
 @instantiable
 class PseudoDecodeChannel(
   instSeq: Seq[InstPattern] = PseudoDecodeChannel.uopTable.keys.toSeq
-)(implicit val p: Parameters) extends Module {
+)(implicit val p: Parameters) extends Module with HasVectorSettings {
   import PseudoDecodeChannel._
 
   @public
@@ -59,12 +60,27 @@ class PseudoDecodeChannel(
     needVecEnableField,
     commitTypeField,
     canRobCompressField,
+    isJField,
+    isJrField,
   )
 
   val table = new DecodeTable(patterns, fields)
 
   val bundle = table.decode(in.rawInst)
 
+  val selImm = Wire(ValidIO(DecodeSelImm()))
+  val imm = Wire(UInt(32.W))
+
+  selImm := bundle(selImmField)
+  imm := Mux1HLookUp(
+    selImm.bits,
+    Seq(
+      DecodeSelImm.I         -> ImmUnion.I.minBitsFromInstr(in.rawInst).ensuring(_.getWidth == ImmUnion.I.len),
+      DecodeSelImm.UJ        -> ImmUnion.J.minBitsFromInstr(in.rawInst).ensuring(_.getWidth == ImmUnion.J.len),
+      DecodeSelImm.CSRRVLENB -> (VLEN / 8).U,
+    )
+  )
+
   out.valid := bundle(legalField)
   out.bits.fuType := bundle(fuTypeField)
   out.bits.opcode := bundle(opcodeField)
@@ -78,9 +94,12 @@ class PseudoDecodeChannel(
   out.bits.noSpec := bundle(noSpecField)
   out.bits.blockBack := bundle(blockBackField)
   out.bits.flushPipe := bundle(flushPipeField)
-  out.bits.selImm := bundle(selImmField)
+  out.bits.selImm := selImm
+  out.bits.imm := imm
   out.bits.commitType := bundle(commitTypeField)
   out.bits.canRobCompress := bundle(canRobCompressField)
+  out.bits.isJ := bundle(isJField)
+  out.bits.isJr := bundle(isJrField)
   out.bits.exceptionII := bundle(needVecEnableField) && in.fromCSR.illegalInst.vsIsOff
 }
 
@@ -122,19 +141,25 @@ object PseudoDecodeChannel {
     val blockBack = Bool()
     val flushPipe = Bool()
     val selImm = ValidIO(DecodeSelImm())
+    val imm = UInt(32.W)
     val commitType = CommitType()
     val canRobCompress = Bool()
+    val isJ = Bool()
+    val isJr = Bool()
     val exceptionII = Bool()
   }
 
   object InstPatterns {
-    val CSRRVL     = PseudoInstPattern(makeCSRRBitPat(CSRs.vl))
+    val CSRRVL       = PseudoInstPattern(makeCSRRBitPat(CSRs.vl))
+
+    val CSRRVLENB    = PseudoInstPattern(makeCSRRBitPat(CSRs.vlenb))
 
-    val CSRRVLENB  = PseudoInstPattern(makeCSRRBitPat(CSRs.vlenb))
+    val PREFETCH_I   = PseudoInstPattern(PseudoInstructions.PREFETCH_I)
+    val PREFETCH_R   = PseudoInstPattern(PseudoInstructions.PREFETCH_R)
+    val PREFETCH_W   = PseudoInstPattern(PseudoInstructions.PREFETCH_W)
 
-    val PREFETCH_I = PseudoInstPattern(PseudoInstructions.PREFETCH_I)
-    val PREFETCH_R = PseudoInstPattern(PseudoInstructions.PREFETCH_R)
-    val PREFETCH_W = PseudoInstPattern(PseudoInstructions.PREFETCH_W)
+    val J            = PseudoInstPattern(PseudoInstructions.J)
+    val JALR_RD_ZERO = PseudoInstPattern(PseudoInstructions.JALR_RD_ZERO)
   }
 
   class DecodeFieldGen[-T <: InstPattern, +D <: Data](
@@ -160,8 +185,10 @@ object PseudoDecodeChannel {
   }
 
   val uopTable: SeqMap[InstPattern, Opcode] = SeqMap(
-    CSRRVL    -> (VSetOpcodes.readvl + NeedVecEnable),
-    CSRRVLENB -> (AluOpcodes.add.copy() - Src1Gp - Src2En - Src2Gp + Src2Imm(DecodeSelImm.I) + NeedVecEnable),
+    CSRRVL        -> (VSetOpcodes.readvl + NeedVecEnable),
+    CSRRVLENB     -> (AluOpcodes.add.copy() - Src1Gp - Src2En - Src2Gp + Src2Imm(DecodeSelImm.CSRRVLENB) + NeedVecEnable),
+    J             -> (JmpOpcodes.j),
+    JALR_RD_ZERO  -> (JmpOpcodes.jr),
   )
 
   val legalField = new DecodeFieldGen(
@@ -176,7 +203,8 @@ object PseudoDecodeChannel {
       val fuType = uopTable(op).factory match {
         case _: Opcode.AluOpcodes.type => FuType.alu.U
         case _: Opcode.BruOpcodes.type => ???
-        case _: Opcode.JmpOpcodes.type => ???
+        case _: Opcode.LinkOpcodes.type => ???
+        case _: Opcode.JmpOpcodes.type => FuType.jmp.U
         case _: Opcode.MulOpcodes.type => ???
         case _: Opcode.DivOpcodes.type => ???
         case _: Opcode.LduOpcodes.type => ???
@@ -288,6 +316,16 @@ object PseudoDecodeChannel {
     (op: InstPattern) => (!uopTable(op).getTraits.contains(CannotRobCompress)).toBitPat
   )
 
+  val isJField = new DecodeFieldGen(
+    Bool(),
+    (op: InstPattern) => (op == J).toBitPat
+  )
+
+  val isJrField = new DecodeFieldGen(
+    Bool(),
+    (op: InstPattern) => (op == JALR_RD_ZERO).toBitPat
+  )
+
   def makeCSRRBitPat(csrno: Int): BitPat = {
     new BitPat(csrno, 0xFFF, 12) ## BitPat("b00000_010_?????_1110011")
   }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
index 953e2e67c17..4413828a67b 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/SimpleDecodeChannel.scala
@@ -7,47 +7,39 @@ import org.chipsalliance.cde.config.Parameters
 import top.ArgParser
 import utility.LookupTree
 import xiangshan.CommitType
+import xiangshan.backend.Bundles.UopIdx
 import xiangshan.backend.decode.ImmUnion
 import xiangshan.backend.decode.isa.bitfield.XSInstBitFields
 import xiangshan.backend.decode.isa.Instructions.ZICBOType
 import xiangshan.backend.decode.opcode.Opcode
 import xiangshan.backend.fu.FuType
+import xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel._
 import xiangshan.backend.vector.Decoder.DecodeFields.VecDecodeChannel.Frm
 import xiangshan.backend.vector.Decoder.DecodePatterns.RdZeroPattern
 import xiangshan.backend.vector.Decoder.InstPattern._
 import xiangshan.backend.vector.Decoder.RVVDecodeUtil._
-import xiangshan.backend.vector.Decoder.{DecodeChannelInput, SrcRenType, NumUopOH}
+import xiangshan.backend.vector.Decoder.{DecodeChannelInput, NumUopOH, SrcRenType}
 import xiangshan.backend.vector.Decoder.Types.{DecodeSelImm, NumWB}
 import xiangshan.backend.vector.Decoder.Uop.UopInfoRenameSimple
 import xiangshan.backend.vector.Decoder.util._
 import xiangshan.backend.vector.util.Verilog
+import xiangshan.backend.vector.HasSimpleSettings
 import xiangshan._
 
 @instantiable
-class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters) extends Module with HasXSParameter {
+class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters) extends Module with HasSimpleSettings with HasXSParameter {
   import xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel._
-
-  // For now, we only support 1 uop per instruction, so the maxSplitUopNum is 1. In the future, if we want to support
-  // more uops per instruction, we can increase this number and modify the decode table accordingly.
-  def maxSplitUopNum = 1
+  import SimpleDecodeChannel._
 
   @public val in = IO(Input(new DecodeChannelInput))
-  @public val out = IO(Output(new Bundle {
-    val uop = Vec(maxSplitUopNum, ValidIO(new SimpleDecodeChannelOutput))
-    val uopNumOH = NumUopOH()
-  }))
+  @public val out = IO(Output(new SimpleDecodeChannelOutput(maxSimpleSplitUopNum)))
 
   val isMove = BitPat("b000000000000_?????_000_?????_0010011")
 
   val rawInst = in.rawInst
   val instFields = rawInst.asTypeOf(new XSInstBitFields)
-  val rdZero = instFields.RD === 0.U
 
   val patterns = instSeq
-  val patternsRd: Seq[DecodePatternComb2[InstPattern, RdZeroPattern]] = instSeq.flatMap {
-    case p if p.hasRd => Seq(true, false).map(b => p ## RdZeroPattern(Some(b)))
-    case p if !p.hasRd => Seq(p ## RdZeroPattern(None))
-  }
 
 
   val patternsCboI2f: Seq[DecodePatternComb2[InstPattern, BoolPattern]] = for (
@@ -62,30 +54,33 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters)
   println("[tmp-SimpleDecodeChannel]")
   patternsCboI2f.foreach(println)
 
-  val uopInfoFields = Seq.tabulate(maxSplitUopNum)(i => new UopInfoField(i))
-  val opcodeFields = Seq.tabulate(maxSplitUopNum)(i => new OpcodeField(i))
-  val fuTypeFields = Seq.tabulate(maxSplitUopNum)(i => new FuTypeField(i))
+  val uopInfoFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new UopInfoField(i))
+  val opcodeFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new OpcodeField(i))
+  val fuTypeFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new FuTypeField(i))
 
-  val fields = uopInfoFields ++ opcodeFields ++ fuTypeFields ++ Seq(
+  val isJFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new IsJField(i))
+  val isJrFields = Seq.tabulate(maxSimpleSplitUopNum)(i => new IsJrField(i))
+
+  val fields = uopInfoFields ++ opcodeFields ++ fuTypeFields ++ isJFields ++ isJrFields ++ Seq(
     IsMopField,
     FrmRenField,
     FFlagsWenField,
     SelImmField,
     CommitTypeField,
     CanRobCompressField,
+    NumUopField,
     NumUopOhField,
     NeedFsField,
     PrivExceptionCauseField,
+    NumWbField,
   )
 
   println(s"The length of DecodeTable in SimpleDecodeChannel: ${patterns.length}")
   val table = new DecodeTable(patterns, fields)
-  val instRdTable = new DecodeTable(patternsRd, Seq(NumWbField))
   val instCboI2fTable = new DecodeTable(patternsCboI2f, Seq(CboOpcodeField))
 
   // Get the decode result by generating a decode table by programming logic array (pla)
   val result = table.decode(in.rawInst)
-  val resultInstRd = instRdTable.decode(in.rawInst ## rdZero)
   val resultInstCboI2f = instCboI2fTable.decode(in.rawInst ## in.fromCSR.special.cboI2F)
 
   val uopInfos = uopInfoFields.map(field => result(field))
@@ -97,6 +92,16 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters)
   val isMop  = result(IsMopField)
   val selImm = result(SelImmField)
 
+  val isJs          = isJFields.map(field => result(field))
+  val isJrs         = isJrFields.map(field => result(field))
+  val frmRen         = result(FrmRenField)
+  val fflagsWen      = result(FFlagsWenField)
+  val commitType     = result(CommitTypeField)
+  val canRobCompress = result(CanRobCompressField)
+  val numUop         = result(NumUopField)
+  val numUopOH       = result(NumUopOhField)
+  val numWb          = result(NumWbField)
+
   val imm = LookupTree(selImm.bits, ImmUnion.immSelMap.map {
     case (sel, enum) =>
       sel -> enum.minBitsFromInstr(in.rawInst).ensuring(_.getWidth == enum.len)
@@ -132,7 +137,7 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters)
     case (cause, _, virtual) => (privCause === cause) -> virtual
   })
 
-  for (i <- 0 until maxSplitUopNum) {
+  for (i <- 0 until maxSimpleSplitUopNum) {
     val frmExceptionII = out.uop(i).bits.frmRen && (out.uop(i).bits.frmIll || (out.uop(i).bits.frm === Frm.DYN && in.fromCSR.illegalInst.frm))
 
     out.uop(i).valid := uopInfos(i).valid
@@ -143,43 +148,60 @@ class SimpleDecodeChannel(instSeq: Seq[InstPattern])(implicit val p: Parameters)
     out.uop(i).bits.lsrc1 := instFields.RS1
     out.uop(i).bits.lsrc2 := instFields.RS2
     out.uop(i).bits.lsrc3 := instFields.FS3
-    out.uop(i).bits.frmRen := result(FrmRenField)
-    out.uop(i).bits.fflagsWen := result(FFlagsWenField)
+    out.uop(i).bits.frmRen := frmRen
+    out.uop(i).bits.fflagsWen := fflagsWen
     out.uop(i).bits.ldest := instFields.RD
     out.uop(i).bits.frm := instFields.RM
     out.uop(i).bits.frmIll := instFields.RM === 5.U || instFields.RM === 6.U
     out.uop(i).bits.selImm := selImm
     out.uop(i).bits.imm := imm
-    out.uop(i).bits.commitType := result(CommitTypeField)
-    out.uop(i).bits.canRobCompress := result(CanRobCompressField)
-    out.uop(i).bits.numWb := resultInstRd(NumWbField)
+    out.uop(i).bits.commitType := commitType
+    out.uop(i).bits.canRobCompress := canRobCompress
+    out.uop(i).bits.numWb := numWb
+    out.uop(i).bits.uopIdx := i.U
+    out.uop(i).bits.isFirstUop := (i == 0).B
+    out.uop(i).bits.isLastUop := i.U === numUop
+    out.uop(i).bits.isJ := isJs(i)
+    out.uop(i).bits.isJr := isJrs(i)
     out.uop(i).bits.isMove := (isMop || rawInst === isMove) && instFields.RD =/= 0.U
     out.uop(i).bits.exceptionII := frmExceptionII || fsOffExceptionII || privExceptionII
     out.uop(i).bits.exceptionVI := privExceptionVI
   }
-  out.uopNumOH := result(NumUopOhField)
+  out.uopNumOH := numUopOH
 }
 
-class SimpleDecodeChannelOutput() extends Bundle {
-  val fuType: UInt = FuType()
-  val opcode: UInt = Opcode()
-  val renameInfo = new UopInfoRenameSimple
-  val lsrc1 = UInt(5.W)
-  val lsrc2 = UInt(5.W)
-  val lsrc3 = UInt(5.W)
-  val frmRen = Bool()
-  val fflagsWen = Bool()
-  val ldest = UInt(5.W)
-  val frm = Frm()
-  val frmIll = Bool()
-  val selImm = ValidIO(DecodeSelImm())
-  val imm = UInt(32.W)
-  val commitType = CommitType()
-  val canRobCompress = Bool()
-  val numWb = NumWB()
-  val isMove = Bool()
+object SimpleDecodeChannel {
+  class SimpleDecodeChannelOutputUop() extends Bundle {
+    val fuType: UInt = FuType()
+    val opcode: UInt = Opcode()
+    val renameInfo = new UopInfoRenameSimple
+    val lsrc1 = UInt(5.W)
+    val lsrc2 = UInt(5.W)
+    val lsrc3 = UInt(5.W)
+    val frmRen = Bool()
+    val fflagsWen = Bool()
+    val ldest = UInt(5.W)
+    val frm = Frm()
+    val frmIll = Bool()
+    val selImm = ValidIO(DecodeSelImm())
+    val imm = UInt(32.W)
+    val commitType = CommitType()
+    val canRobCompress = Bool()
+    val numWb = NumWB()
+    val uopIdx = UopIdx()
+    val isFirstUop = Bool()
+    val isLastUop = Bool()
+    val isJ = Bool()
+    val isJr = Bool()
+    val isMove = Bool()
   val exceptionII = Bool()
-  val exceptionVI = Bool()
+    val exceptionVI = Bool()
+  }
+
+  class SimpleDecodeChannelOutput(val uopWidth: Int) extends Bundle {
+    val uop = Vec(uopWidth, ValidIO(new SimpleDecodeChannelOutputUop))
+    val uopNumOH = NumUopOH()
+  }
 }
 
 object SimpleDecodeChannelMain extends App {
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala
index 914a6464aba..2b06628f230 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala
@@ -35,10 +35,7 @@ class VectorDecodeChannel(
   import VectorDecodeChannel._
 
   @public val in = IO(Input(new DecodeChannelInput))
-  @public val out = IO(Output(new Bundle {
-    val uop = Vec(maxSplitUopNum, ValidIO(new VecDecodeChannelOutputUop))
-    val uopNumOH = NumUopOH()
-  }))
+  @public val out = IO(Output(new VecDecodeChannelOutput(maxSplitUopNum)))
 
   val rawInst = in.rawInst
   val sew = in.sew
@@ -362,4 +359,11 @@ object VectorDecodeChannel {
 
     val exceptionII = Bool()
   }
+
+  class VecDecodeChannelOutput(val uopWidth: Int) extends Bundle {
+    val uop = Vec(uopWidth, ValidIO(new VecDecodeChannelOutputUop))
+    val uopNumOH = NumUopOH()
+  }
 }
+
+
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
index d62cf64f3ec..e95d677d4d9 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
@@ -16,6 +16,7 @@ import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.wrapper.CSRToDecode
 import xiangshan.backend.fu.vector.Bundles.{VType, Vstart}
 import xiangshan.backend.vector.Decoder.DecodeChannel.VectorDecodeChannel.VecDecodeChannelOutputUop
+import xiangshan.backend.vector.Decoder.DecodeChannel.SimpleDecodeChannel.SimpleDecodeChannelOutputUop
 import xiangshan.backend.vector.Decoder.DecodeChannel._
 import xiangshan.backend.vector.Decoder.DecodeFields.VecDecodeChannel.Frm
 import xiangshan.backend.vector.Decoder.InstPattern._
@@ -39,7 +40,7 @@ class DecodeChannels(
   postfix: String = "",
 )(
   implicit p: Parameters
-) extends Module with HasVectorSettings {
+) extends Module with HasVectorSettings with HasSimpleSettings {
   val MaxM2UopIdx = numM2M4M8Channel._1
   val MaxM4UopIdx = numM2M4M8Channel._2
   val MaxM8UopIdx = numM2M4M8Channel._3
@@ -90,7 +91,7 @@ class DecodeChannels(
 //  lazy val vecDecodeChannelM2: Definition[VecDecodeChannel] = Definition(new VecDecodeChannel(vecInstPatterns, enableM2M4M8 = (true, false, false)))
 //  lazy val vecDecodeChannelM1: Definition[VecDecodeChannel] = Definition(new VecDecodeChannel(vecInstPatterns, enableM2M4M8 = (false, false, false)))
 
-  val simpleDecodeChannel: Definition[SimpleDecodeChannel] = Definition(new SimpleDecodeChannel(simpleInsts))
+  val simpleDecodeChannelM2: Definition[SimpleDecodeChannel] = Definition(new SimpleDecodeChannel(simpleInsts))
   val pseudoDecodeChannel: Definition[PseudoDecodeChannel] = Definition(new PseudoDecodeChannel())
 
 //  out.bits.imm := Mux1HLookUp(
@@ -112,7 +113,7 @@ class DecodeChannels(
 //        Instance(vecDecodeChannelM8)
   }
   val vsetDecodeChannels = Seq.fill(mopWidth)(Instance(vsetDecodeChannel))
-  val simpleDecodeChannels = Seq.fill(mopWidth)(Instance(simpleDecodeChannel))
+  val simpleDecodeChannels = Seq.fill(mopWidth)(Instance(simpleDecodeChannelM2))
   val pseudoDecodeChannels = Seq.fill(mopWidth)(Instance(pseudoDecodeChannel))
 
   val uopBufferUpdateVec = Wire(Vec(uopBufferLength, Bool()))
@@ -120,24 +121,25 @@ class DecodeChannels(
 
   val vecUopOuts: Seq[Seq[ValidIO[VecDecodeChannelOutputUop]]] = vectorDecodeChannels.map(_.out.uop)
   val vsetUopOuts: Seq[ValidIO[VsetDecoder.Out]] = vsetDecodeChannels.map(_.out)
-  val simUopOuts: Seq[ValidIO[SimpleDecodeChannelOutput]] = simpleDecodeChannels.map(_.out.uop(0))
+  val simUopOuts: Seq[Seq[ValidIO[SimpleDecodeChannelOutputUop]]] = simpleDecodeChannels.map(_.out.uop)
   val psdUopOuts: Seq[ValidIO[PseudoDecodeChannel.Out]] = pseudoDecodeChannels.map(_.out)
 
   val vecUopNumOHs: Seq[NumUopOH.Type] = vectorDecodeChannels.map(_.out.uopNumOH)
+  val simpleUopNumOHs: Seq[NumUopOH.Type] = simpleDecodeChannels.map(_.out.uopNumOH)
 
   val vecChannelOut: Seq[Seq[ValidIO[DecodeChannelOutput]]] =
     vecUopOuts.map(_.map(x => makeValid(x.valid, DecodeChannelOutput.fromVecChannelUop(x.bits))))
   val vsetChannelOut =
     vsetUopOuts.map(x => makeValid(x.valid, DecodeChannelOutput.fromVSetChannelUop(x.bits)))
-  val simChannelOut: Seq[ValidIO[DecodeChannelOutput]] =
-    simUopOuts.map(x => makeValid(x.valid, DecodeChannelOutput.fromSimpleChannelUop(x.bits)))
+  val simChannelOut: Seq[Seq[ValidIO[DecodeChannelOutput]]] =
+    simUopOuts.map(_.map(x => makeValid(x.valid, DecodeChannelOutput.fromSimpleChannelUop(x.bits))))
   val psdChannelOut: Seq[ValidIO[DecodeChannelOutput]] =
     psdUopOuts.map(x => makeValid(x.valid, DecodeChannelOutput.fromPseudoChannelUop(x.bits, VLEN)))
 
   val illegalChannelOut: Seq[ValidIO[DecodeChannelOutput]] = (0 until mopWidth).map { i =>
     val hasDecodedUop = vecChannelOut(i).head.valid ||
                         vsetChannelOut(i).valid ||
-                        simChannelOut(i).valid ||
+                        simChannelOut(i).head.valid ||
                         psdChannelOut(i).valid
     makeValid(instValids(i) && !hasDecodedUop, DecodeChannelOutput.illegalUop())
   }
@@ -232,7 +234,7 @@ class DecodeChannels(
             Mux1H(Seq(
               vecChannelOut(i).head.valid -> vecUopNumOHs(i),
               vsetChannelOut(i).valid -> NumUopOH.N1,
-              simChannelOut(i).valid -> NumUopOH.N1,
+              simChannelOut(i).head.valid -> simpleUopNumOHs(i),
             )),
           ),
         ),
@@ -248,6 +250,7 @@ class DecodeChannels(
    * connection of [[uopSelectMod]]
    */
 
+  require(maxSimpleSplitUopNum <= maxSplitUopNum, "maxSimpleSplitUopNum should be less than or equal to maxSplitUopNum")
   for (i <- 0 until mopWidth) {
     uopSelectMod.in.uopFromChannel(i)(0) :=
       Mux(
@@ -259,11 +262,17 @@ class DecodeChannels(
           Mux1H(Seq(
             vecChannelOut(i)(0).valid -> vecChannelOut(i)(0).bits,
             vsetChannelOut(i).valid -> vsetChannelOut(i).bits,
-            simChannelOut(i).valid -> simChannelOut(i).bits,
+            simChannelOut(i)(0).valid -> simChannelOut(i)(0).bits,
           ))
         )
       )
-    for (j <- 1 until maxSplitUopNum) {
+    for (j <- 1 until maxSimpleSplitUopNum) {
+      uopSelectMod.in.uopFromChannel(i)(j) := Mux1H(Seq(
+        vecChannelOut(i)(j).valid -> vecChannelOut(i)(j).bits,
+        simChannelOut(i)(j).valid -> simChannelOut(i)(j).bits,
+      ))
+    }
+    for (j <- maxSimpleSplitUopNum until maxSplitUopNum) {
       uopSelectMod.in.uopFromChannel(i)(j) := vecChannelOut(i)(j).bits
     }
   }
@@ -362,6 +371,9 @@ class DecodeChannelOutput extends Bundle {
   val src12Rev = Bool()
   val isMove = Bool()
 
+  val isJ = Bool()
+  val isJr = Bool()
+
   val exceptionII = Bool()
   val exceptionVI = Bool()
 }
@@ -433,6 +445,10 @@ object DecodeChannelOutput {
     uop.src12Rev := vuop.src12Rev
 
     uop.isMove := false.B
+
+    uop.isJ := false.B
+    uop.isJr := false.B
+
     uop.exceptionII := vuop.exceptionII
     uop.exceptionVI := false.B
 
@@ -495,13 +511,17 @@ object DecodeChannelOutput {
     uop.src12Rev := false.B
 
     uop.isMove := false.B
+
+    uop.isJ := false.B
+    uop.isJr := false.B
+
     uop.exceptionII := vuop.illegal
     uop.exceptionVI := false.B
 
     uop
   }
 
-  def fromSimpleChannelUop(suop: SimpleDecodeChannelOutput): DecodeChannelOutput = {
+  def fromSimpleChannelUop(suop: SimpleDecodeChannelOutputUop): DecodeChannelOutput = {
     val uop = Wire(new DecodeChannelOutput)
     uop.fuType := suop.fuType
     uop.opcode := suop.opcode
@@ -549,13 +569,16 @@ object DecodeChannelOutput {
     uop.canRobCompress := suop.canRobCompress
 
     uop.numWb := suop.numWb
-    uop.uopIdx := 0.U
-    uop.isFirstUop := true.B
-    uop.isLastUop := true.B
+    uop.uopIdx := suop.uopIdx
+    uop.isFirstUop := suop.isFirstUop
+    uop.isLastUop := suop.isLastUop
     uop.src12Rev := false.B
 
     uop.isMove := suop.isMove
 
+    uop.isJ := suop.isJ
+    uop.isJr := suop.isJr
+
     uop.exceptionII := suop.exceptionII
     uop.exceptionVI := suop.exceptionVI
 
@@ -603,12 +626,7 @@ object DecodeChannelOutput {
     uop.blockBack := puop.blockBack
     uop.flushPipe := puop.flushPipe
     uop.selImm := puop.selImm
-    uop.imm := Mux1HLookUp(
-      puop.selImm.bits,
-      Seq(
-        DecodeSelImm.CSRRVLENB -> (VLEN / 8).U,
-      ),
-    )
+    uop.imm := puop.imm
     uop.commitType := puop.commitType
     uop.vdDepElim := VdDepElim.Always // never used
     uop.isWritePartVd := false.B
@@ -622,6 +640,9 @@ object DecodeChannelOutput {
 
     uop.isMove := false.B
 
+    uop.isJ := puop.isJ
+    uop.isJr := puop.isJr
+
     uop.exceptionII := puop.exceptionII
     uop.exceptionVI := false.B
 
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala
index 04025d8e8e2..aa3b3f4f248 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FuTypeField.scala
@@ -13,7 +13,7 @@ import scala.language.implicitConversions
 
 
 class FuTypeField(uopIdx: Int) extends DecodeField[InstPattern, UInt]{
-  override def name: String = "fuType"
+  override def name: String = s"fuType$uopIdx"
 
   override def chiselType: UInt = FuType()
 
@@ -28,6 +28,7 @@ class FuTypeField(uopIdx: Int) extends DecodeField[InstPattern, UInt]{
         uop.factory match {
           case _: Opcode.AluOpcodes.type => FuType.alu.U
           case _: Opcode.BruOpcodes.type => FuType.brh.U
+          case _: Opcode.LinkOpcodes.type => FuType.link.U
           case _: Opcode.JmpOpcodes.type => FuType.jmp.U
           case _: Opcode.MulOpcodes.type => FuType.mul.U
           case _: Opcode.DivOpcodes.type => FuType.div.U
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/IsJRField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/IsJRField.scala
new file mode 100644
index 00000000000..84a0dfc92b4
--- /dev/null
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/IsJRField.scala
@@ -0,0 +1,27 @@
+package xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel
+
+import chisel3.util.BitPat
+import xiangshan.backend.vector.Decoder.InstPattern.{InstPattern, IntJTypePattern, JalrPattern}
+import xiangshan.backend.vector.Decoder.util.BoolDecodeField
+
+class IsJField(uopIdx: Int) extends BoolDecodeField[InstPattern] {
+  override def name: String = s"isJ$uopIdx"
+
+  override def genTable(op: InstPattern): BitPat = {
+    op match {
+      case IntJTypePattern() => y
+      case _                 => n
+    }
+  }
+}
+
+class IsJrField(uopIdx: Int) extends BoolDecodeField[InstPattern] {
+  override def name: String = s"isJr$uopIdx"
+
+  override def genTable(op: InstPattern): BitPat = {
+    op match {
+      case _: JalrPattern => y
+      case _              => n
+    }
+  }
+}
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala
new file mode 100644
index 00000000000..b4dfdf00b31
--- /dev/null
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumUopField.scala
@@ -0,0 +1,19 @@
+package xiangshan.backend.vector.Decoder.DecodeFields.SimpleDecodeChannel
+
+import chisel3._
+import chisel3.util.BitPat
+import xiangshan.backend.vector.Decoder.InstPattern._
+import xiangshan.backend.vector.Decoder.Types.NumUop
+import xiangshan.backend.vector.Decoder.util.DecodeField
+import xiangshan.backend.vector.util.ChiselTypeExt.UIntToUIntField
+
+object NumUopField extends DecodeField[InstPattern, UInt] {
+  override def name: String = "numUop"
+
+  override def chiselType: UInt = NumUop()
+
+  override def genTable(op: InstPattern): BitPat = {
+    val num = UopInfoFieldSimple.genUopSeq(op).length
+    0.max(num - 1).U(NumUop.width.W).toBitPat
+  }
+}
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala
index d0eb22339f8..db6676dc792 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala
@@ -11,17 +11,13 @@ import xiangshan.backend.vector.Decoder.util.DecodeField
 import xiangshan.backend.vector.util.ChiselTypeExt.UIntToUIntField
 import xiangshan.macros.InstanceNameMacro.getVariableNameSeq
 
-object NumWbField extends DecodeField[
-  DecodePatternComb2[InstPattern, RdZeroPattern],
-  UInt,
-] {
+object NumWbField extends DecodeField[InstPattern, UInt] {
 
-  override def name: String = "numUop"
+  override def name: String = "numWb"
 
   override def chiselType: UInt = NumWB()
 
-  override def genTable(op: DecodePatternComb2[InstPattern, RdZeroPattern]): BitPat = {
-    val DecodePatternComb(instP, rdZeroP) = op
+  override def genTable(instP: InstPattern): BitPat = {
     val numWb = instP match {
       case int: IntInstPattern =>
         int match {
@@ -31,8 +27,8 @@ object NumWbField extends DecodeField[
             // HSV_B, HSV_H, HSV_W, HSV_D,
             case HyperStoreInstPattern() => 2
           }
-          // JAL, JALR, AUIPC if rd not zero
-          case inst if numWbIs2IfRdNotZeroInsts.contains(inst.name) && !rdZeroP.rdZero.get => 2
+          // JAL, JALR, AUIPC if rd not zero (RD==0 is in PseudoDecodeChannel, not here)
+          case inst if numWbIs2IfRdNotZeroInsts.contains(inst.name) => 2
           case _ => 1
         }
       case fp: FpInstPattern =>
@@ -48,6 +44,6 @@ object NumWbField extends DecodeField[
   }
 
   val numWbIs2IfRdNotZeroInsts: Set[String] = getVariableNameSeq(
-    JAL, JALR, AUIPC,
+    JAL, JALR,
   ).toSet
 }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala
index 28520996656..16ded6ea7d7 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/OpcodeField.scala
@@ -12,7 +12,7 @@ import xiangshan.backend.vector.util.ChiselTypeExt.{BitPatToExt, UIntToUIntField
 
 class OpcodeField(uopIdx: Int) extends DecodeField[InstPattern, UInt] {
 
-  override def name: String = "opcode"
+  override def name: String = s"opcode$uopIdx"
 
   override def chiselType: UInt = Opcode()
 
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
index 4a01e95d1ce..b55c3fb1be7 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FuTypeField.scala
@@ -57,6 +57,7 @@ object FuTypeField {
     opcodes match {
       case _: Opcode.AluOpcodes.type => FuType.alu
       case _: Opcode.BruOpcodes.type => FuType.brh
+      case _: Opcode.LinkOpcodes.type => FuType.link
       case _: Opcode.JmpOpcodes.type => FuType.jmp
       case _: Opcode.MulOpcodes.type => FuType.mul
       case _: Opcode.DivOpcodes.type => FuType.div
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
index 54f8f360633..8197c57fbad 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
@@ -207,6 +207,8 @@ class DecodeStageImp(
         bits.isVset := uopInfo.isVset
         bits.firstUop := uopInfo.isFirstUop
         bits.lastUop := uopInfo.isLastUop
+        bits.isJ := uopInfo.isJ
+        bits.isJr := uopInfo.isJr
         bits.numWB := uopInfo.numWb +& 1.U
         bits.latency := LatDecoder(bits.fuType, bits.fuOpType)
         bits.debug.foreach{ x =>
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala b/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala
index 8688b8c67f4..9ab88fa8fec 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/Uop/ScalaUopTable.scala
@@ -13,9 +13,10 @@ import xiangshan.backend.decode.opcode.Opcode.FDivOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.FMacOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.FMiscOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.FenceOpcodes._
-import xiangshan.backend.decode.opcode.Opcode.JmpOpcodes._
+import xiangshan.backend.decode.opcode.Opcode.LinkOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.LduOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.MulOpcodes._
+import xiangshan.backend.decode.opcode.Opcode.JmpOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.StuOpcodes._
 import xiangshan.backend.decode.opcode.Opcode._
 import xiangshan.backend.decode.opcode.OpcodeTraits._
@@ -43,44 +44,44 @@ object ScalaUopTable {
       _.SUBW  -> subw,
     )
 
-    val tableIType = IType.mapUopcode(
-      _.ADD     -> add,
-      _.ADDI    -> add.S2xRemove,
-      _.AND     -> and,
-      _.ANDI    -> and.S2xRemove,
-      _.AUIPC   -> auipc,
-      _.BEQ     -> beq,
-      _.BGE     -> bge,
-      _.BGEU    -> bgeu,
-      _.BLT     -> blt,
-      _.BLTU    -> bltu,
-      _.BNE     -> bne,
-      _.EBREAK  -> jmp, // system i-type
-      _.ECALL   -> jmp, // system i-type
-      _.FENCE   -> fence,
-      _.JAL     -> jal,
-      _.JALR    -> jalr,
-      _.LB      -> lb,
-      _.LBU     -> lbu,
-      _.LH      -> lh,
-      _.LHU     -> lhu,
-      _.LUI     -> add.S1xS2xRemove,
-      _.LW      -> lw,
-      _.OR      -> or,
-      _.ORI     -> or.S2xRemove,
-      _.SB      -> sb,
-      _.SH      -> sh,
-      _.SLL     -> sll,
-      _.SLT     -> slt,
-      _.SLTI    -> slt.S2xRemove,
-      _.SLTIU   -> sltu.S2xRemove,
-      _.SLTU    -> sltu,
-      _.SRA     -> sra,
-      _.SRL     -> srl,
-      _.SUB     -> sub,
-      _.SW      -> sw,
-      _.XOR     -> xor,
-      _.XORI    -> xor.S2xRemove,
+    val tableIType = IType.mapUopcodes(
+      _.ADD     -> Seq(add),
+      _.ADDI    -> Seq(add.S2xRemove),
+      _.AND     -> Seq(and),
+      _.ANDI    -> Seq(and.S2xRemove),
+      _.AUIPC   -> Seq(auipc),
+      _.BEQ     -> Seq(beq),
+      _.BGE     -> Seq(bge),
+      _.BGEU    -> Seq(bgeu),
+      _.BLT     -> Seq(blt),
+      _.BLTU    -> Seq(bltu),
+      _.BNE     -> Seq(bne),
+      _.EBREAK  -> Seq(jmp),
+      _.ECALL   -> Seq(jmp),
+      _.FENCE   -> Seq(fence),
+      _.JAL     -> Seq(link, j),
+      _.JALR    -> Seq(link, jr),
+      _.LB      -> Seq(lb),
+      _.LBU     -> Seq(lbu),
+      _.LH      -> Seq(lh),
+      _.LHU     -> Seq(lhu),
+      _.LUI     -> Seq(add.S1xS2xRemove),
+      _.LW      -> Seq(lw),
+      _.OR      -> Seq(or),
+      _.ORI     -> Seq(or.S2xRemove),
+      _.SB      -> Seq(sb),
+      _.SH      -> Seq(sh),
+      _.SLL     -> Seq(sll),
+      _.SLT     -> Seq(slt),
+      _.SLTI    -> Seq(slt.S2xRemove),
+      _.SLTIU   -> Seq(sltu.S2xRemove),
+      _.SLTU    -> Seq(sltu),
+      _.SRA     -> Seq(sra),
+      _.SRL     -> Seq(srl),
+      _.SUB     -> Seq(sub),
+      _.SW      -> Seq(sw),
+      _.XOR     -> Seq(xor),
+      _.XORI    -> Seq(xor.S2xRemove),
     )
 
     tableI64Type ++ tableIType
diff --git a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
index 7b8654a16cc..98c771996ed 100644
--- a/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
+++ b/src/main/scala/xiangshan/backend/vector/fu/VecFuConfig.scala
@@ -154,9 +154,7 @@ case class VecFuConfig (
   // predict info
   def needPdInfo: Boolean = Seq(FuType.jmp, FuType.brh, FuType.csr).contains(fuType)
 
-  def needPc: Boolean = Seq(FuType.jmp, FuType.brh, FuType.ldu).contains(fuType)
-
-  var aluNeedPc: Boolean = false
+  def needPc: Boolean = Seq(FuType.jmp, FuType.link, FuType.brh, FuType.ldu).contains(fuType)
 
   def needCriticalErrors: Boolean = Seq(FuType.csr).contains(fuType)
 
@@ -174,6 +172,8 @@ case class VecFuConfig (
 
   def isJmp: Boolean = fuType == FuType.jmp
 
+  def isLink: Boolean = fuType == FuType.link
+
   def isFence: Boolean = fuType == FuType.fence
 
   def isVStd: Boolean = name == "vstd"
@@ -253,7 +253,8 @@ object VecFuConfig {
     newCfg
   }
 
-  val JmpCfg = VecFuConfig.fromFuConfig(FuConfig.JmpCfg)
+  val NJmpCfg = VecFuConfig.fromFuConfig(FuConfig.NJmpCfg)
+  val LinkCfg = VecFuConfig.fromFuConfig(FuConfig.LinkCfg)
   val BrhCfg = VecFuConfig.fromFuConfig(FuConfig.BrhCfg)
   val I2fCfg = VecFuConfig.fromFuConfig(FuConfig.I2fCfg)
   val FcmpCfg = VecFuConfig.fromFuConfig(FuConfig.FcmpCfg)
@@ -294,7 +295,8 @@ object VecFuConfig {
   val VStdCfg = VecFuConfig.fromFuConfig(FuConfig.VStdCfg, (p: Parameters, cfg: VecFuConfig) => Module(new VStdWrapper(cfg)(p).suggestName("Vstd")))
 
   def allConfigs = Seq(
-    JmpCfg,
+    NJmpCfg,
+    LinkCfg,
     BrhCfg,
     I2fCfg,
     FcmpCfg,
diff --git a/src/main/scala/xiangshan/backend/vector/package.scala b/src/main/scala/xiangshan/backend/vector/package.scala
index 9fee20f054f..5af68760cc9 100644
--- a/src/main/scala/xiangshan/backend/vector/package.scala
+++ b/src/main/scala/xiangshan/backend/vector/package.scala
@@ -34,6 +34,10 @@ package object vector {
     def uopBufferLength = 7
   }
 
+  trait HasSimpleSettings {
+    def maxSimpleSplitUopNum = 2
+  }
+
   trait HasVectorParam extends HasVectorSettings {
     implicit val p: P
 
diff --git a/src/main/scala/xiangshan/package.scala b/src/main/scala/xiangshan/package.scala
index b4b23d80cd7..b0f52052570 100644
--- a/src/main/scala/xiangshan/package.scala
+++ b/src/main/scala/xiangshan/package.scala
@@ -418,6 +418,8 @@ package object xiangshan {
 
   val JumpOpType = Opcode.JumpOpType
 
+  val LinkOpType = Opcode.LinkOpType
+
   val FenceOpType = Opcode.FenceOpType
   val ALUOpType = Opcode.ALUOpType
```
