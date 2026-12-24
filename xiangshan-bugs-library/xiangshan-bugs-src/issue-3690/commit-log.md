# Commit Log
- Issue: #3690
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/3690
- Issue state: closed
- Tested RTL commit: -
- Related PR: #3690
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/3690
- Changed files: 38
- Additions: 1526
- Deletions: 143

## Files
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/MemBlock.scala`
- `src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala`
- `src/main/scala/xiangshan/backend/datapath/DataPath.scala`
- `src/main/scala/xiangshan/backend/datapath/WbArbiter.scala`
- `src/main/scala/xiangshan/backend/decode/DecodeUnit.scala`
- `src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala`
- `src/main/scala/xiangshan/backend/decode/UopInfoGen.scala`
- `src/main/scala/xiangshan/backend/decode/VecDecoder.scala`
- `src/main/scala/xiangshan/backend/fu/FuConfig.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
- `src/main/scala/xiangshan/backend/fu/vector/Bundles.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala`
- `src/main/scala/xiangshan/backend/issue/Dispatch2Iq.scala`
- `src/main/scala/xiangshan/backend/issue/EntryBundles.scala`
- `src/main/scala/xiangshan/backend/issue/IssueQueue.scala`
- `src/main/scala/xiangshan/backend/rename/Rename.scala`
- `src/main/scala/xiangshan/backend/rob/ExceptionGen.scala`
- `src/main/scala/xiangshan/backend/rob/Rab.scala`
- `src/main/scala/xiangshan/backend/rob/Rob.scala`
- `src/main/scala/xiangshan/backend/rob/RobBundles.scala`
- `src/main/scala/xiangshan/mem/MemCommon.scala`
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`
- `src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala`
- `src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala`
- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala`
- `src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala`
- `src/main/scala/xiangshan/mem/vector/VSplit.scala`
- `src/main/scala/xiangshan/mem/vector/VecBundle.scala`
- `src/main/scala/xiangshan/mem/vector/VecCommon.scala`
- `src/main/scala/xiangshan/mem/vector/VfofBuffer.scala`
- `src/main/scala/xiangshan/package.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index 5822f5fb144..ef4b403f1ea 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -236,6 +236,8 @@ case class XSCoreParameters
   VLUopWritebackWidth: Int = 2,
   VSUopWritebackWidth: Int = 1,
   VSegmentBufferSize: Int = 8,
+  VFOFBufferSize: Int = 8,
+  VLFOFWritebackWidth: Int = 1,
   // ==============================
   UncacheBufferSize: Int = 4,
   EnableLoadToLoadForward: Boolean = false,
@@ -471,10 +473,10 @@ case class XSCoreParameters
         ExeUnitParams("LDU2", Seq(LduCfg), Seq(IntWB(7, 0), FpWB(7, 0)), Seq(Seq(IntRD(10, 0))), true, 2),
       ), numEntries = 16, numEnq = 1, numComp = 15),
       IssueBlockParams(Seq(
-        ExeUnitParams("VLSU0", Seq(VlduCfg, VstuCfg, VseglduSeg, VsegstuCfg), Seq(VfWB(4, 0), V0WB(4, 0)), Seq(Seq(VfRD(6, 0)), Seq(VfRD(7, 0)), Seq(VfRD(8, 0)), Seq(V0RD(2, 0)), Seq(VlRD(2, 0)))),
+        ExeUnitParams("VLSU0", Seq(VlduCfg, VstuCfg, VseglduSeg, VsegstuCfg), Seq(VfWB(4, 0), V0WB(4, 0), VlWB(port = 2, 0)), Seq(Seq(VfRD(6, 0)), Seq(VfRD(7, 0)), Seq(VfRD(8, 0)), Seq(V0RD(2, 0)), Seq(VlRD(2, 0)))),
       ), numEntries = 16, numEnq = 1, numComp = 15),
       IssueBlockParams(Seq(
-        ExeUnitParams("VLSU1", Seq(VlduCfg, VstuCfg), Seq(VfWB(5, 0), V0WB(5, 0)), Seq(Seq(VfRD(9, 0)), Seq(VfRD(10, 0)), Seq(VfRD(11, 0)), Seq(V0RD(3, 0)), Seq(VlRD(3, 0)))),
+        ExeUnitParams("VLSU1", Seq(VlduCfg, VstuCfg), Seq(VfWB(5, 0), V0WB(5, 0), VlWB(port = 3, 0)), Seq(Seq(VfRD(9, 0)), Seq(VfRD(10, 0)), Seq(VfRD(11, 0)), Seq(V0RD(3, 0)), Seq(VlRD(3, 0)))),
       ), numEntries = 16, numEnq = 1, numComp = 15),
       IssueBlockParams(Seq(
         ExeUnitParams("STD0", Seq(StdCfg, MoudCfg), Seq(), Seq(Seq(IntRD(5, 2), FpRD(12, 0)))),
@@ -593,7 +595,7 @@ trait HasXSParameter {
   def GPAddrBits = {
     if (EnableSv48)
       coreParams.GPAddrBitsSv48x4
-    else 
+    else
       coreParams.GPAddrBitsSv39x4
   }
   def VAddrBits = {
@@ -722,8 +724,13 @@ trait HasXSParameter {
   def VfPhyRegs = coreParams.vfPreg.numEntries
   def V0PhyRegs = coreParams.v0Preg.numEntries
   def VlPhyRegs = coreParams.vlPreg.numEntries
-  def MaxPhyPregs = IntPhyRegs max VfPhyRegs
-  def PhyRegIdxWidth = log2Up(IntPhyRegs) max log2Up(FpPhyRegs) max log2Up(VfPhyRegs)
+  def MaxPhyRegs = Seq(IntPhyRegs, FpPhyRegs, VfPhyRegs, V0PhyRegs, VlPhyRegs).max
+  def IntPhyRegIdxWidth = log2Up(IntPhyRegs)
+  def FpPhyRegIdxWidth = log2Up(FpPhyRegs)
+  def VfPhyRegIdxWidth = log2Up(VfPhyRegs)
+  def V0PhyRegIdxWidth = log2Up(V0PhyRegs)
+  def VlPhyRegIdxWidth = log2Up(VlPhyRegs)
+  def PhyRegIdxWidth = Seq(IntPhyRegIdxWidth, FpPhyRegIdxWidth, VfPhyRegIdxWidth, V0PhyRegIdxWidth, VlPhyRegIdxWidth).max
   def RobSize = coreParams.RobSize
   def RabSize = coreParams.RabSize
   def VTypeBufferSize = coreParams.VTypeBufferSize
@@ -786,6 +793,7 @@ trait HasXSParameter {
   def VLUopWritebackWidth = coreParams.VLUopWritebackWidth
   def VSUopWritebackWidth = coreParams.VSUopWritebackWidth
   def VSegmentBufferSize = coreParams.VSegmentBufferSize
+  def VFOFBufferSize = coreParams.VFOFBufferSize
   def UncacheBufferSize = coreParams.UncacheBufferSize
   def EnableLoadToLoadForward = coreParams.EnableLoadToLoadForward
   def EnableFastForward = coreParams.EnableFastForward
@@ -861,6 +869,9 @@ trait HasXSParameter {
   def numCSRPCntHc       = 5
   def printEventCoding   = true
 
+  // Vector load exception
+  def maxMergeNumPerCycle = 4
+
   // Parameters for Sdtrig extension
   protected def TriggerNum = 4
   protected def TriggerChainMaxLength = 2
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index 6c9a322ed09..e9d90e80cd8 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -202,6 +202,7 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   private val bypassNetwork = Module(new BypassNetwork)
   private val wbDataPath = Module(new WbDataPath(params))
   private val wbFuBusyTable = wrapper.wbFuBusyTable.module
+  private val vecExcpMod = Module(new VecExcpDataMergeModule)
 
   private val iqWakeUpMappedBundle: Map[Int, ValidIO[IssueQueueIQWakeUpBundle]] = (
     intScheduler.io.toSchedulers.wakeupVec ++
@@ -252,6 +253,7 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   ctrlBlock.io.debugEnqLsq.req := memScheduler.io.memIO.get.lsqEnqIO.req
   ctrlBlock.io.debugEnqLsq.needAlloc := memScheduler.io.memIO.get.lsqEnqIO.needAlloc
   ctrlBlock.io.debugEnqLsq.iqAccept := memScheduler.io.memIO.get.lsqEnqIO.iqAccept
+  ctrlBlock.io.fromVecExcpMod.busy := vecExcpMod.o.status.busy
 
   intScheduler.io.fromTop.hartId := io.fromTop.hartId
   intScheduler.io.fromCtrlBlock.flush := ctrlBlock.io.toIssueBlock.flush
@@ -375,6 +377,8 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   dataPath.io.diffV0Rat .foreach(_ := ctrlBlock.io.diff_v0_rat.get)
   dataPath.io.diffVlRat .foreach(_ := ctrlBlock.io.diff_vl_rat.get)
   dataPath.io.fromBypassNetwork := bypassNetwork.io.toDataPath
+  dataPath.io.fromVecExcpMod.r := vecExcpMod.o.toVPRF.r
+  dataPath.io.fromVecExcpMod.w := vecExcpMod.o.toVPRF.w
 
   og2ForVector.io.flush := ctrlBlock.io.toDataPath.flush
   og2ForVector.io.ldCancel := io.mem.ldCancel
@@ -447,6 +451,7 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   csrin.clintTime.valid := RegNext(io.fromTop.clintTime.valid)
   csrin.clintTime.bits := RegEnable(io.fromTop.clintTime.bits, io.fromTop.clintTime.valid)
   csrin.trapInstInfo := ctrlBlock.io.toCSR.trapInstInfo
+  csrin.fromVecExcpMod.busy := vecExcpMod.o.status.busy
 
   private val csrio = intExuBlock.io.csrio.get
   csrio.hartId := io.fromTop.hartId
@@ -562,9 +567,19 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
       x.oldVdPsrc := source.bits.uop.psrc(2)
       x.isIndexed := VlduType.isIndexed(source.bits.uop.fuOpType)
       x.isMasked := VlduType.isMasked(source.bits.uop.fuOpType)
+      x.isStrided := VlduType.isStrided(source.bits.uop.fuOpType)
+      x.isWhole := VlduType.isWhole(source.bits.uop.fuOpType)
+      x.isVecLoad := VlduType.isVecLd(source.bits.uop.fuOpType)
+      x.isVlm := VlduType.isMasked(source.bits.uop.fuOpType) && VlduType.isVecLd(source.bits.uop.fuOpType)
     })
     sink.bits.trigger.foreach(_ := source.bits.uop.trigger)
   }
+  wbDataPath.io.fromCSR.vstart := csrio.vpu.vstart
+
+  vecExcpMod.i.fromExceptionGen := ctrlBlock.io.toVecExcpMod.excpInfo
+  vecExcpMod.i.fromRab.logicPhyRegMap := ctrlBlock.io.toVecExcpMod.logicPhyRegMap
+  vecExcpMod.i.fromRat := ctrlBlock.io.toVecExcpMod.ratOldPest
+  vecExcpMod.i.fromVprf := dataPath.io.toVecExcpMod
 
   // to mem
   private val memIssueParams = params.memSchdParams.get.issueBlockParams
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 757d6563410..782bbe2a5af 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -443,6 +443,8 @@ object Bundles {
     val isDependOldvd = Bool() // some instruction's computation depends on oldvd
     val isWritePartVd = Bool() // some instruction's computation writes part of vd, such as vredsum
 
+    val isVleff = Bool() // vleff
+
     def vtype: VType = {
       val res = Wire(VType())
       res.illegal := this.vill
@@ -726,6 +728,10 @@ object Bundles {
       val vdIdxInField = UInt(3.W)
       val isIndexed = Bool()
       val isMasked = Bool()
+      val isStrided = Bool()
+      val isWhole = Bool()
+      val isVecLoad = Bool()
+      val isVlm = Bool()
     })
     val debug = new DebugBundle
     val debugInfo = new PerfDebugInfo
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index 03a649875f0..5dbde77f94c 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -427,9 +427,9 @@ class CtrlBlockImp(
   }
 
   private val decodePipeRename = Wire(Vec(RenameWidth, DecoupledIO(new DecodedInst)))
-
+  private val vecExcpModBusy = io.fromVecExcpMod.busy
   for (i <- 0 until RenameWidth) {
-    PipelineConnect(decode.io.out(i), decodePipeRename(i), rename.io.in(i).ready,
+    PipelineConnect(decode.io.out(i), decodePipeRename(i), rename.io.in(i).ready && !vecExcpModBusy,
       s1_s3_redirect.valid || s2_s4_pendingRedirectValid, moduleName = Some("decodePipeRenameModule"))
 
     decodePipeRename(i).ready := rename.io.in(i).ready
@@ -631,6 +631,30 @@ class CtrlBlockImp(
 
   io.toCSR.trapInstInfo := decode.io.toCSR.trapInstInfo
 
+  io.toVecExcpMod.logicPhyRegMap := rob.io.toVecExcpMod.logicPhyRegMap
+  io.toVecExcpMod.excpInfo       := rob.io.toVecExcpMod.excpInfo
+  // T  : rat receive rabCommit
+  // T+1: rat return oldPdest
+  io.toVecExcpMod.ratOldPest match {
+    case fromRat =>
+      (0 until RabCommitWidth).foreach { idx =>
+        fromRat.v0OldVdPdest(idx).valid := RegNext(
+          rat.io.rabCommits.isCommit &&
+          rat.io.rabCommits.isWalk &&
+          rat.io.rabCommits.commitValid(idx) &&
+          rat.io.rabCommits.info(idx).v0Wen
+        )
+        fromRat.v0OldVdPdest(idx).bits := rat.io.v0_old_pdest(idx)
+        fromRat.vecOldVdPdest(idx).valid := RegNext(
+          rat.io.rabCommits.isCommit &&
+          rat.io.rabCommits.isWalk &&
+          rat.io.rabCommits.commitValid(idx) &&
+          rat.io.rabCommits.info(idx).vecWen
+        )
+        fromRat.vecOldVdPdest(idx).bits := rat.io.vec_old_pdest(idx)
+      }
+  }
+
   io.debugTopDown.fromRob := rob.io.debugTopDown.toCore
   dispatch.io.debugTopDown.fromRob := rob.io.debugTopDown.toDispatch
   dispatch.io.debugTopDown.fromCore := io.debugTopDown.fromCore
@@ -707,6 +731,16 @@ class CtrlBlockIO()(implicit p: Parameters, params: BackendParams) extends XSBun
     val vstart = Input(Vl())
   }
 
+  val fromVecExcpMod = Input(new Bundle {
+    val busy = Bool()
+  })
+
+  val toVecExcpMod = Output(new Bundle {
+    val logicPhyRegMap = Vec(RabCommitWidth, ValidIO(new RegWriteFromRab))
+    val excpInfo = ValidIO(new VecExcpInfo)
+    val ratOldPest = new RatToVecExcpMod
+  })
+
   val perfInfo = Output(new Bundle{
     val ctrlInfo = new Bundle {
       val robFull   = Bool()
diff --git a/src/main/scala/xiangshan/backend/MemBlock.scala b/src/main/scala/xiangshan/backend/MemBlock.scala
index 7b315d25ca1..dd46b5b6712 100644
--- a/src/main/scala/xiangshan/backend/MemBlock.scala
+++ b/src/main/scala/xiangshan/backend/MemBlock.scala
@@ -361,6 +361,7 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   val vlMergeBuffer = Module(new VLMergeBufferImp)
   val vsMergeBuffer = Seq.fill(VstuCnt)(Module(new VSMergeBufferImp))
   val vSegmentUnit  = Module(new VSegmentUnit)
+  val vfofBuffer    = Module(new VfofBuffer)
 
   // misalign Buffer
   val loadMisalignBuffer = Module(new LoadMisalignBuffer)
@@ -1414,6 +1415,9 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     i => vsSplit(i).io.in.ready && vlSplit(i).io.in.ready
   )
   val isSegment     = io.ooo_to_mem.issueVldu.head.valid && isVsegls(io.ooo_to_mem.issueVldu.head.bits.uop.fuType)
+  val isFixVlUop    = io.ooo_to_mem.issueVldu.map{x =>
+    x.bits.uop.vpu.isVleff && x.bits.uop.vpu.lastUop && x.valid
+  }
 
   // init port
   /**
@@ -1451,7 +1455,7 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     vlSplit(i).io.redirect <> redirect
     vlSplit(i).io.in <> io.ooo_to_mem.issueVldu(i)
     vlSplit(i).io.in.valid := io.ooo_to_mem.issueVldu(i).valid && VlduType.isVecLd(io.ooo_to_mem.issueVldu(i).bits.uop.fuOpType) &&
-                              vlsuCanAccept(i) && !isSegment
+                              vlsuCanAccept(i) && !isSegment && !isFixVlUop(i)
     vlSplit(i).io.toMergeBuffer <> vlMergeBuffer.io.fromSplit(i)
     NewPipelineConnect(
       vlSplit(i).io.out, loadUnits(i).io.vecldin, loadUnits(i).io.vecldin.fire,
@@ -1459,6 +1463,9 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
       Option("VlSplitConnectLdu")
     )
 
+    //Subsequent instrction will be blocked
+    vfofBuffer.io.in(i).valid := io.ooo_to_mem.issueVldu(i).valid
+    vfofBuffer.io.in(i).bits  := io.ooo_to_mem.issueVldu(i).bits
   }
   (0 until LduCnt).foreach{i=>
     vlMergeBuffer.io.fromPipeline(i) <> loadUnits(i).io.vecldout
@@ -1514,6 +1521,16 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
       vlMergeBuffer.io.uopWriteback(i).ready := io.mem_to_ooo.writebackVldu(i).ready && !vSegmentUnit.io.uopwriteback.valid
       vsMergeBuffer(i).io.uopWriteback.head.ready := io.mem_to_ooo.writebackVldu(i).ready && !vlMergeBuffer.io.uopWriteback(i).valid && !vSegmentUnit.io.uopwriteback.valid
       vSegmentUnit.io.uopwriteback.ready := io.mem_to_ooo.writebackVldu(i).ready
+    } else if (i == 1) {
+      io.mem_to_ooo.writebackVldu(i).valid := vlMergeBuffer.io.uopWriteback(i).valid || vsMergeBuffer(i).io.uopWriteback.head.valid || vfofBuffer.io.uopWriteback.valid
+      io.mem_to_ooo.writebackVldu(i).bits := PriorityMux(Seq(
+        vfofBuffer.io.uopWriteback.valid            -> vfofBuffer.io.uopWriteback.bits,
+        vlMergeBuffer.io.uopWriteback(i).valid      -> vlMergeBuffer.io.uopWriteback(i).bits,
+        vsMergeBuffer(i).io.uopWriteback.head.valid -> vsMergeBuffer(i).io.uopWriteback.head.bits,
+      ))
+      vlMergeBuffer.io.uopWriteback(i).ready := io.mem_to_ooo.writebackVldu(i).ready && !vfofBuffer.io.uopWriteback.valid
+      vsMergeBuffer(i).io.uopWriteback.head.ready := io.mem_to_ooo.writebackVldu(i).ready && !vlMergeBuffer.io.uopWriteback(i).valid && !vfofBuffer.io.uopWriteback.valid
+      vfofBuffer.io.uopWriteback.ready := io.mem_to_ooo.writebackVldu(i).ready
     } else {
       io.mem_to_ooo.writebackVldu(i).valid := vlMergeBuffer.io.uopWriteback(i).valid || vsMergeBuffer(i).io.uopWriteback.head.valid
       io.mem_to_ooo.writebackVldu(i).bits := PriorityMux(Seq(
@@ -1523,8 +1540,14 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
       vlMergeBuffer.io.uopWriteback(i).ready := io.mem_to_ooo.writebackVldu(i).ready
       vsMergeBuffer(i).io.uopWriteback.head.ready := io.mem_to_ooo.writebackVldu(i).ready && !vlMergeBuffer.io.uopWriteback(i).valid
     }
+
+    vfofBuffer.io.mergeUopWriteback(i).valid := vlMergeBuffer.io.uopWriteback(i).valid
+    vfofBuffer.io.mergeUopWriteback(i).bits  := vlMergeBuffer.io.uopWriteback(i).bits
   }
 
+
+  vfofBuffer.io.redirect <> redirect
+
   // Sbuffer
   sbuffer.io.csrCtrl    <> csrCtrl
   sbuffer.io.dcache     <> dcache.io.lsu.store
@@ -1807,6 +1830,13 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   vSegmentUnit.io.rdcache.resp.bits := dcache.io.lsu.load(0).resp.bits
   vSegmentUnit.io.rdcache.resp.valid := dcache.io.lsu.load(0).resp.valid
   vSegmentUnit.io.rdcache.s2_bank_conflict := dcache.io.lsu.load(0).s2_bank_conflict
+  // -------------------------
+  // Vector Segment Triggers
+  // -------------------------
+  vSegmentUnit.io.fromCsrTrigger.tdataVec := tdata
+  vSegmentUnit.io.fromCsrTrigger.tEnableVec := tEnable
+  vSegmentUnit.io.fromCsrTrigger.triggerCanRaiseBpExp := triggerCanRaiseBpExp
+  vSegmentUnit.io.fromCsrTrigger.debugMode := debugMode
 
   // reset tree of MemBlock
   if (p(DebugOptionsKey).ResetGen) {
diff --git a/src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala b/src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala
new file mode 100644
index 00000000000..740e5cce68f
--- /dev/null
+++ b/src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala
@@ -0,0 +1,653 @@
+package xiangshan.backend
+
+import chisel3.util._
+import chisel3._
+import org.chipsalliance.cde.config.Parameters
+import utility._
+import xiangshan._
+import xiangshan.backend.fu.vector.Bundles._
+
+class VecExcpDataMergeModule(implicit p: Parameters) extends XSModule {
+  private val MaxLMUL = 8
+  private val VdIdxInGroupWidth = log2Ceil(MaxLMUL) // hold 0~7
+  private val minElemLen = 8 // 8 bits
+  private val maxElemNumPerVreg = VLEN / minElemLen
+  private val tailZeroBit = log2Ceil(maxElemNumPerVreg) // 16 -> 4
+
+  val i = IO(Input(new Bundle {
+    val fromExceptionGen = ValidIO(new VecExcpInfo)
+    val fromRab = new RabToVecExcpMod
+    val fromRat = new RatToVecExcpMod
+    val fromVprf = new VprfToExcpMod(maxMergeNumPerCycle * 2)
+  }))
+  val o = IO(Output(new Bundle {
+    val toVPRF = new ExcpModToVprf(maxMergeNumPerCycle * 2, maxMergeNumPerCycle)
+    val status = new Bundle {
+      val busy = Bool()
+    }
+  }))
+
+  private val oldPregVecFromRat: Vec[ValidIO[UInt]] = Wire(Vec(RabCommitWidth, ValidIO(UInt(VfPhyRegIdxWidth.W))))
+  oldPregVecFromRat.zipWithIndex.foreach { case (oldPreg: ValidIO[UInt], idx) =>
+    val vecOldVd = i.fromRat.vecOldVdPdest(idx)
+    val v0OldVd  = i.fromRat.v0OldVdPdest(idx)
+    oldPreg.valid := (vecOldVd.valid || v0OldVd.valid)
+    oldPreg.bits := Mux1H(Seq(
+      vecOldVd.valid -> vecOldVd.bits,
+      v0OldVd.valid -> v0OldVd.bits,
+    ))
+  }
+
+  private val lregNewPregVecFromRab = WireInit(i.fromRab.logicPhyRegMap)
+
+  private val preMergedOldVd = WireInit(VecInit(i.fromVprf.rdata.take(maxMergeNumPerCycle).map(_.bits.asTypeOf(new VecElemData(VLEN)))))
+  private val preMergedNewVd = WireInit(VecInit(i.fromVprf.rdata.drop(maxMergeNumPerCycle).map(_.bits.asTypeOf(new VecElemData(VLEN)))))
+  private val preMoveOldVd   = WireInit(VecInit(i.fromVprf.rdata.map(_.bits.asTypeOf(new VecElemData(VLEN)))))
+
+  private val sNoExcp_vecExcpInfo = WireInit(i.fromExceptionGen)
+  private val sNoExcp_vemul = sNoExcp_vecExcpInfo.bits.vlmul + sNoExcp_vecExcpInfo.bits.veew - sNoExcp_vecExcpInfo.bits.vsew
+  // data vemul
+  private val sNoExcp_dvemul = Mux(
+    sNoExcp_vecExcpInfo.bits.isIndexed,
+    sNoExcp_vecExcpInfo.bits.vlmul,
+    sNoExcp_vemul,
+  )
+  // index vemul
+  private val sNoExcp_ivemul = WireInit(VLmul(), sNoExcp_vemul)
+  dontTouch(sNoExcp_vemul)
+  dontTouch(sNoExcp_dvemul)
+  dontTouch(sNoExcp_ivemul)
+  private val sNoExcp_dvemulNoLessThanM1 = VLmul.makeNoLessThanM1(sNoExcp_dvemul).take(2)
+  private val sNoExcp_ivemulNoLessThanM1 = VLmul.makeNoLessThanM1(sNoExcp_ivemul).take(2)
+
+  // if ivemul - dvemul = idx
+  private val sNoExcp_vemul_i_d = VecInit.tabulate(4)(idx =>
+    sNoExcp_ivemulNoLessThanM1 === (sNoExcp_dvemulNoLessThanM1 +& idx.U) ||
+    (idx == 0).B && (sNoExcp_ivemulNoLessThanM1 < sNoExcp_dvemulNoLessThanM1)
+  )
+  private val sNoExcp_nonSegIndexed = sNoExcp_vecExcpInfo.bits.isIndexed && sNoExcp_vecExcpInfo.bits.nf === 0.U
+
+  private val commitNeeded = RegInit(VecInit.fill(MaxLMUL)(false.B))
+  private val rabCommitted = RegInit(VecInit.fill(MaxLMUL)(false.B))
+  private val ratCommitted = RegInit(VecInit.fill(MaxLMUL)(false.B))
+  private val hasReadRf    = RegInit(VecInit.fill(MaxLMUL)(false.B))
+
+  private val regMaps = Reg(Vec(MaxLMUL, new LogicPhyRegMap))
+
+  private val currentIdx = RegInit(0.U(log2Up(8 + 1).W))
+  private val currentIdxVec = (0 until maxMergeNumPerCycle).map(idx => currentIdx + idx.U)
+
+  private val mergedVd = Reg(Vec(maxMergeNumPerCycle, new VecElemData(VLEN)))
+
+  private val sNoExcp_eewOH = SewOH.convertFromVSew(sNoExcp_vecExcpInfo.bits.veew)
+  private val sNoExcp_sewOH = SewOH.convertFromVSew(sNoExcp_vecExcpInfo.bits.vsew)
+  private val sNoExcp_deewOH = Mux(
+    sNoExcp_vecExcpInfo.bits.isIndexed,
+    sNoExcp_sewOH,
+    sNoExcp_eewOH,
+  )
+  private val sNoExcp_voffset = Module(new GetE8OffsetInVreg(VLEN))(sNoExcp_deewOH, sNoExcp_vecExcpInfo.bits.vstart)
+  private val sNoExcp_idxRangeVec: Vec[HWRange] = Module(new NfMappedElemIdx(VLEN))(sNoExcp_vecExcpInfo.bits.nf, sNoExcp_deewOH)
+  private val sNoExcp_vstartIsAligned: Bool = Mux(!sNoExcp_vecExcpInfo.bits.isVlm, sNoExcp_voffset === 0.U, false.B)
+
+  private val sNoExcp_inRangeVec: Vec[Bool] = VecInit((0 until 8).map(idx =>
+    if (idx == 0) {
+      sNoExcp_vecExcpInfo.bits.isVlm ||
+      sNoExcp_idxRangeVec(idx).inRange (sNoExcp_vecExcpInfo.bits.vstart)
+    } else {
+      !sNoExcp_vecExcpInfo.bits.isVlm &&
+      sNoExcp_idxRangeVec(idx).inRange (sNoExcp_vecExcpInfo.bits.vstart)
+    }
+  ))
+  // The last no exception vdIdx, hold 0~7.
+  // No need to hold 8, since if all vd are new, there is no exception occuration.
+  private val sNoExcp_useNewVdUntil: UInt = PriorityEncoder(sNoExcp_inRangeVec)
+  // The last exception vdIdx, hold 0~8.
+  // Need to hold 8.
+  private val sNoExcp_needMergeUntil: UInt = sNoExcp_useNewVdUntil + sNoExcp_vecExcpInfo.bits.nf +& 1.U
+  // the max vd idx need to write
+  private val sNoExcp_maxVdIdx = Mux(
+    sNoExcp_vecExcpInfo.valid,
+    MuxCase(
+      default = ((sNoExcp_vecExcpInfo.bits.nf +& 1.U) << sNoExcp_dvemulNoLessThanM1).asUInt,
+      Seq(
+        sNoExcp_vecExcpInfo.bits.isVlm -> 1.U,
+        sNoExcp_vecExcpInfo.bits.isWhole -> (sNoExcp_vecExcpInfo.bits.nf +& 1.U),
+      )
+    ),
+    0.U
+  )
+
+  private val sNoExcp_handleUntil = sNoExcp_maxVdIdx(3, 0) // [1, 8]
+  // strided vector load need 2 uop to move data, so skip these reg maps
+  private val sNoExcp_writeOffset = Mux(sNoExcp_vecExcpInfo.bits.isStride, 2.U, 1.U)
+
+  private val sWaitRab_vecExcpInfo     = RegNextWithEnable(sNoExcp_vecExcpInfo)
+
+  // At the beginning of waitRab,
+  // when not offset not aligned, currentIdx = useNewVdUntil <= needMergeUntil <= handleUntil
+  // otherwise, currentIdx = needMergeUntil <= handleUntil
+  private val sWaitRab_useNewVdUntil   = RegEnable(sNoExcp_useNewVdUntil, sNoExcp_vecExcpInfo.valid)
+  private val sWaitRab_needMergeUntil  = RegEnable(sNoExcp_needMergeUntil, sNoExcp_vecExcpInfo.valid)
+  private val sWaitRab_e8offset        = RegEnable(
+    Mux1H((0 until 4).map(idx => sNoExcp_deewOH(idx) -> ZeroExt(sNoExcp_voffset(tailZeroBit - 1, 0), tailZeroBit))),
+    sNoExcp_vecExcpInfo.valid
+  )
+  private val sWaitRab_idxRangeVec     = RegEnable(sNoExcp_idxRangeVec, sNoExcp_vecExcpInfo.valid)
+  private val sWaitRab_vstartIsAligned = RegEnable(sNoExcp_vstartIsAligned, sNoExcp_vecExcpInfo.valid)
+  private val sWaitRab_handleUntil     = RegEnable(sNoExcp_handleUntil, sNoExcp_vecExcpInfo.valid)
+
+  private val sWaitRab_nonSegIndexed   = RegEnable(sNoExcp_nonSegIndexed, sNoExcp_vecExcpInfo.valid)
+  private val sWaitRab_vemul_i_d       = RegEnable(sNoExcp_vemul_i_d, sNoExcp_vecExcpInfo.valid)
+  private val sWaitRab_dvemulNoLessThanM1 = RegEnable(sNoExcp_dvemulNoLessThanM1, sNoExcp_vecExcpInfo.valid)
+
+  private val sWaitRab_rabWriteOffset = Reg(UInt(4.W)) // [1,10]
+  private val sWaitRab_ratWriteOffset = Reg(UInt(4.W)) // [1,10]
+
+  // segShuffledRegIdxTable(nf)(dvemul)(vdIdx)
+  private val segShuffledRegIdxTable: Seq[Seq[Seq[Int]]] = Seq.tabulate(8, 4) {
+    case (nf, dvemul) =>
+      val nField = nf + 1     // 1~8
+      val dEMUL = 1 << dvemul // 1, 2, 4, 8
+      if (nField == 2 && dEMUL == 2) {
+        Seq(0, 2, 1, 3, 0, 0, 0, 0)
+      }
+      else if (nField == 2 && dEMUL == 4) {
+        Seq(0, 4, 1, 5, 2, 6, 3, 7)
+      }
+      else if (nField == 3 && dEMUL == 2) {
+        Seq(0, 2, 4, 1, 3, 5, 0, 0)
+      }
+      else if (nField == 4 && dEMUL == 2) {
+        Seq(0, 2, 4, 6, 1, 3, 5, 7)
+      }
+      else {
+        Seq(0, 1, 2, 3, 4, 5, 6, 7)
+      }
+  }
+  private val segRegTableHW: Vec[Vec[Vec[UInt]]] = WireInit(VecInit.tabulate(8, 4) {
+    case (nf, dvemul) => VecInit(segShuffledRegIdxTable(nf)(dvemul).map(_.U(VdIdxInGroupWidth.W)))
+  })
+
+  // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (0, 4, ...)
+  private val oldVdLocVec: Vec[UInt] = VecInit(currentIdxVec.map(idx =>
+    Mux(
+      sWaitRab_nonSegIndexed,
+      Mux1H(sWaitRab_vemul_i_d.zipWithIndex.map { case (i_d_n, ii) => i_d_n -> (idx << ii).asUInt }),
+      Mux(
+        sWaitRab_vecExcpInfo.bits.isWhole,
+        idx,
+        segRegTableHW(sWaitRab_vecExcpInfo.bits.nf)(sWaitRab_dvemulNoLessThanM1)(idx),
+      )
+    ).take(VdIdxInGroupWidth)
+  ))
+
+  // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (3, 7, ...)
+  private val newVdLocVec = VecInit(currentIdxVec.map(idx =>
+    Mux(
+      sWaitRab_nonSegIndexed,
+      Mux1H(sWaitRab_vemul_i_d.zipWithIndex.map { case (i_d_n, ii) => i_d_n -> ((idx << ii).asUInt | ((1 << ii) - 1).U) }),
+      Mux(
+        sWaitRab_vecExcpInfo.bits.isWhole,
+        idx,
+        segRegTableHW(sWaitRab_vecExcpInfo.bits.nf)(sWaitRab_dvemulNoLessThanM1)(idx),
+      )
+    ).take(VdIdxInGroupWidth)
+  ))
+
+  dontTouch(oldVdLocVec)
+  dontTouch(newVdLocVec)
+
+  private object State extends ChiselEnum {
+    val noExcp  = Value
+    val waitRab = Value
+    val mergeVd = Value
+    val mvOldVd = Value
+    val finish  = Value
+  }
+
+  private val state: State.Type = RegInit(State.noExcp)
+  private val stateNext = WireInit(state)
+  state := stateNext
+
+  private val collectedAllRegMap = Wire(Bool())
+  private val mergeFinished = currentIdx >= sWaitRab_needMergeUntil
+  private val mvFinished = currentIdx >= sWaitRab_handleUntil
+
+  // get lreg and new preg, the last mapped newPdest
+  private val filteredRabCommitedVec: Vec[Vec[Bool]] = WireInit(VecInit.tabulate(4, MaxLMUL) { case (i_d_n, vdIdx) =>
+    val vdLoc = ((vdIdx + 1) << i_d_n) - 1
+    rabCommitted(if (vdLoc >= MaxLMUL) 0 else vdLoc)
+  })
+  // get old preg, the first mapped oldPdest
+  private val filteredRatCommitedVec: Vec[Vec[Bool]] = WireInit(VecInit.tabulate(4, MaxLMUL) { case (i_d_n, vdIdx) =>
+    val vdLoc = vdIdx << i_d_n
+    ratCommitted(if (vdLoc >= MaxLMUL) 0 else vdLoc)
+  })
+
+  private val filteredRabCommited = Wire(Vec(MaxLMUL, Bool()))
+  private val filteredRatCommited = Wire(Vec(MaxLMUL, Bool()))
+  when (sWaitRab_nonSegIndexed) {
+    filteredRabCommited := Mux1H(sWaitRab_vemul_i_d, filteredRabCommitedVec)
+    filteredRatCommited := Mux1H(sWaitRab_vemul_i_d, filteredRatCommitedVec)
+  }.otherwise {
+    // No need to shuffle, since the vdIdx always compressed towards zero and left tail unused.
+    filteredRabCommited := rabCommitted
+    filteredRatCommited := ratCommitted
+  }
+
+  // 1. no need commit
+  // 2. need commit and both rab and rat committed
+  collectedAllRegMap := ((~commitNeeded.asUInt).asUInt | (commitNeeded.asUInt & filteredRabCommited.asUInt & filteredRatCommited.asUInt)).andR
+
+  switch(state) {
+    is(State.noExcp) {
+      when (i.fromExceptionGen.valid) {
+        stateNext := State.waitRab
+      }
+    }
+    is(State.waitRab) {
+      when (collectedAllRegMap) {
+        stateNext := State.mergeVd
+        currentIdx := sWaitRab_useNewVdUntil
+      }
+    }
+    is(State.mergeVd) {
+      when (mvFinished) {
+        stateNext := State.finish
+      }.elsewhen (mergeFinished) {
+        stateNext := State.mvOldVd
+      }
+      when(o.toVPRF.w.head.valid) {
+        currentIdx := currentIdx + PopCount(o.toVPRF.w.map(_.valid))
+      }
+    }
+    is(State.mvOldVd) {
+      when (mvFinished) {
+        stateNext := State.finish
+      }
+      when(o.toVPRF.w.head.valid) {
+        currentIdx := currentIdx + PopCount(o.toVPRF.w.map(_.valid))
+      }
+    }
+    is(State.finish) {
+      stateNext := State.noExcp
+      currentIdx := 0.U
+    }
+  }
+
+  private val regWriteFromRabVec: Vec[ValidIO[RegWriteFromRab]] = i.fromRab.logicPhyRegMap
+  private val regWriteFromRatVec: Vec[ValidIO[UInt]] = oldPregVecFromRat
+
+  val mergedVdWData: Vec[VecE8Vec] = Wire(Vec(maxMergeNumPerCycle, new VecE8Vec(VLEN)))
+  mergedVdWData.zipWithIndex.foreach { case (vd, vIdx) =>
+    vd.data.zipWithIndex.foreach { case (vde, eIdx) =>
+      vde := Mux(
+        state === State.mergeVd,
+        Mux(
+          eIdx.U >= sWaitRab_e8offset,
+          preMergedOldVd(vIdx).e8Vec(eIdx),
+          preMergedNewVd(vIdx).e8Vec(eIdx),
+        ),
+        preMoveOldVd(vIdx).e8Vec(eIdx),
+      )
+    }
+  }
+
+  private val hasRabWrite = regWriteFromRabVec.head.valid
+  private val hasRatWrite = regWriteFromRatVec.head.valid
+  require(
+    2 * RabCommitWidth >= (MaxLMUL + 2),
+    "Cannot receive all 10 reg maps from RAB and RAT in two cycles. " +
+      "This module should be rewrited to support more than 2 cycles receiving"
+  )
+
+  switch (state) {
+    is (State.noExcp) {
+      when (stateNext === State.waitRab) {
+        sWaitRab_rabWriteOffset := 0.U
+        sWaitRab_ratWriteOffset := 0.U
+        commitNeeded.zipWithIndex.foreach { case (needed, idx) =>
+          needed := sNoExcp_maxVdIdx > idx.U
+        }
+      }
+    }
+    is (State.waitRab) {
+      when (hasRabWrite) {
+        sWaitRab_rabWriteOffset := sWaitRab_rabWriteOffset +
+          PriorityMux((0 until RabCommitWidth).map(
+            idx => i.fromRab.logicPhyRegMap.reverse(idx).valid -> (6 - idx).U
+          ))
+      }
+      when (hasRatWrite) {
+        sWaitRab_ratWriteOffset := sWaitRab_ratWriteOffset +
+          PriorityMux((0 until RabCommitWidth).map(
+            idx => regWriteFromRatVec.reverse(idx).valid -> (6 - idx).U
+          ))
+      }
+
+      when(sWaitRab_rabWriteOffset === 0.U) {
+        // the first patch of RAB commit consider offset
+        when(sWaitRab_vecExcpInfo.bits.isStride) {
+          (2 until RabCommitWidth).map { idx =>
+            val vdIdx = idx - 2
+            when(regWriteFromRabVec(idx).valid) {
+              regMaps(vdIdx).lreg := regWriteFromRabVec(idx).bits.lreg
+              regMaps(vdIdx).newPreg := regWriteFromRabVec(idx).bits.preg
+              rabCommitted(vdIdx) := true.B
+            }
+          }
+        }.otherwise {
+          (1 until RabCommitWidth).map { idx =>
+            val vdIdx = idx - 1
+            when(regWriteFromRabVec(idx).valid) {
+              regMaps(vdIdx).lreg := regWriteFromRabVec(idx).bits.lreg
+              regMaps(vdIdx).newPreg := regWriteFromRabVec(idx).bits.preg
+              rabCommitted(vdIdx) := true.B
+            }
+          }
+        }
+      }.otherwise {
+        // the second patch of RAB/RAT commit need no offset
+        when(sWaitRab_vecExcpInfo.bits.isStride) {
+          (0 until (MaxLMUL + 2 - RabCommitWidth)).map { idx =>
+            val vdIdx = idx - 2 + RabCommitWidth
+            when(regWriteFromRabVec(idx).valid) {
+              regMaps(vdIdx).lreg := regWriteFromRabVec(idx).bits.lreg
+              regMaps(vdIdx).newPreg := regWriteFromRabVec(idx).bits.preg
+              rabCommitted(vdIdx) := true.B
+            }
+          }
+        }.otherwise {
+          (0 until MaxLMUL + 1 - RabCommitWidth).map { idx =>
+            val vdIdx = idx - 1 + RabCommitWidth
+            when(regWriteFromRabVec(idx).valid) {
+              regMaps(vdIdx).lreg := regWriteFromRabVec(idx).bits.lreg
+              regMaps(vdIdx).newPreg := regWriteFromRabVec(idx).bits.preg
+              rabCommitted(vdIdx) := true.B
+            }
+          }
+        }
+      }
+
+      when (sWaitRab_ratWriteOffset === 0.U) {
+        // the first patch of RAT commit consider offset
+        when(sWaitRab_vecExcpInfo.bits.isStride) {
+          (2 until RabCommitWidth).map { idx =>
+            val vdIdx = idx - 2
+            when(regWriteFromRatVec(idx).valid) {
+              regMaps(vdIdx).oldPreg := regWriteFromRatVec(idx).bits
+              ratCommitted(vdIdx) := true.B
+            }
+          }
+        }.otherwise {
+          (1 until RabCommitWidth).map { idx =>
+            val vdIdx = idx - 1
+            when(regWriteFromRatVec(idx).valid) {
+              regMaps(vdIdx).oldPreg := regWriteFromRatVec(idx).bits
+              ratCommitted(vdIdx) := true.B
+            }
+          }
+        }
+      }.otherwise {
+        // the second patch of RAT commit need no offset
+        when(sWaitRab_vecExcpInfo.bits.isStride) {
+          (0 until (MaxLMUL + 2 - RabCommitWidth)).map { idx =>
+            val vdIdx = idx - 2 + RabCommitWidth
+            when(regWriteFromRatVec(idx).valid) {
+              regMaps(vdIdx).oldPreg := regWriteFromRatVec(idx).bits
+              ratCommitted(vdIdx) := true.B
+            }
+          }
+        }.otherwise {
+          (0 until MaxLMUL + 1 - RabCommitWidth).map { idx =>
+            val vdIdx = idx - 1 + RabCommitWidth
+            when(regWriteFromRatVec(idx).valid) {
+              regMaps(vdIdx).oldPreg := regWriteFromRatVec(idx).bits
+              ratCommitted(vdIdx) := true.B
+            }
+          }
+        }
+      }
+    }
+    is (State.finish) {
+      commitNeeded.foreach(_ := false.B)
+      rabCommitted.foreach(_ := false.B)
+      ratCommitted.foreach(_ := false.B)
+      hasReadRf   .foreach(_ := false.B)
+      sWaitRab_rabWriteOffset := 0.U
+      sWaitRab_ratWriteOffset := 0.U
+      sWaitRab_vecExcpInfo.valid := false.B
+    }
+  }
+
+  switch (state) {
+    is (State.mergeVd, State.mvOldVd) {
+      (0 until maxMergeNumPerCycle).map(vIdx =>
+        when(i.fromVprf.rdata(vIdx).valid) {
+          mergedVd(vIdx) := mergedVdWData(vIdx).asTypeOf(new VecElemData(VLEN))
+        }
+      )
+    }
+  }
+
+  when (state === State.mergeVd) {
+    (0 until maxMergeNumPerCycle).foreach { case (idx) =>
+      val vdIdx = currentIdxVec(idx)
+      // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (0, 4, ...)
+      val oldVdLoc = oldVdLocVec(idx)
+      // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (3, 7, ...)
+      val newVdLoc = newVdLocVec(idx)
+      o.toVPRF.r(idx).valid := commitNeeded(vdIdx) && !hasReadRf(vdIdx) && vdIdx < sWaitRab_needMergeUntil
+      o.toVPRF.r(idx).bits.addr := regMaps(oldVdLoc).oldPreg
+      o.toVPRF.r(idx).bits.isV0 := (regMaps(oldVdLoc).lreg === 0.U) && (idx == 0).B
+      o.toVPRF.r(idx + maxMergeNumPerCycle).valid := commitNeeded(vdIdx) && !hasReadRf(vdIdx) && vdIdx < sWaitRab_needMergeUntil
+      o.toVPRF.r(idx + maxMergeNumPerCycle).bits.addr := regMaps(newVdLoc).newPreg
+      o.toVPRF.r(idx + maxMergeNumPerCycle).bits.isV0 := (regMaps(newVdLoc).lreg === 0.U) && (idx == 0).B
+      hasReadRf(vdIdx) := true.B && vdIdx < sWaitRab_needMergeUntil
+    }
+  }.elsewhen (state === State.mvOldVd) {
+    (0 until maxMergeNumPerCycle).foreach { case (idx) =>
+      val vdIdx = currentIdxVec(idx)
+      // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (0, 4, ...)
+      val oldVdLoc = oldVdLocVec(idx)
+      // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (3, 7, ...)
+      val newVdLoc = newVdLocVec(idx)
+      o.toVPRF.r(idx).valid := commitNeeded(vdIdx) && !hasReadRf(vdIdx) && vdIdx < sWaitRab_handleUntil
+      o.toVPRF.r(idx).bits.addr := regMaps(oldVdLoc).oldPreg
+      o.toVPRF.r(idx).bits.isV0 := (regMaps(oldVdLoc).lreg === 0.U) && (idx == 0).B
+      o.toVPRF.r(idx + maxMergeNumPerCycle).valid := 0.U
+      o.toVPRF.r(idx + maxMergeNumPerCycle).bits.addr := 0.U
+      o.toVPRF.r(idx + maxMergeNumPerCycle).bits.isV0 := false.B
+      hasReadRf(vdIdx) := true.B && vdIdx < sWaitRab_handleUntil
+    }
+  }.otherwise {
+    o.toVPRF.r := 0.U.asTypeOf(chiselTypeOf(o.toVPRF.r))
+  }
+
+  o.toVPRF.w.zipWithIndex.foreach { case (w, idx) =>
+    val vdIdx = currentIdxVec(idx)
+    // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (0, 4, ...)
+    val oldVdLoc = oldVdLocVec(idx)
+    // when nonSegIndexed load, iemul/demul = 1 << 2, vdLoc will be mapped as (0, 1, 2, 3, ...) -> (3, 7, ...)
+    val newVdLoc = newVdLocVec(idx)
+    w.valid          := RegNext(i.fromVprf.rdata(idx).valid)
+    w.bits.isV0      := (regMaps(newVdLoc).lreg === 0.U) && (idx == 0).B
+    w.bits.newVdAddr := regMaps(newVdLoc).newPreg
+    w.bits.newVdData := mergedVd(idx.U).asUInt
+  }
+
+  o.status.busy := DelayN(state.isOneOf(State.waitRab, State.mergeVd, State.mvOldVd), 1)
+}
+
+class LogicPhyRegMap(implicit p: Parameters) extends XSBundle {
+  val lreg = UInt(LogicRegsWidth.W)
+  val newPreg = UInt(VfPhyRegIdxWidth.W)
+  val oldPreg = UInt(VfPhyRegIdxWidth.W)
+}
+
+class RegWriteFromRab(implicit p: Parameters) extends XSBundle {
+  private val maxVregLMUL = 8
+  val lreg = UInt(LogicRegsWidth.W)
+  val preg = UInt(VfPhyRegIdxWidth.W)
+}
+
+class RabToVecExcpMod(implicit p: Parameters) extends XSBundle {
+  val logicPhyRegMap = Vec(RabCommitWidth, ValidIO(new RegWriteFromRab))
+}
+
+class VecExcpInfo(implicit p: Parameters) extends XSBundle {
+  val vstart = Vstart()
+  val vsew = VSew()
+  val veew = VSew()
+  val vlmul = VLmul()
+  val nf = Nf()
+  val isStride = Bool()
+  val isIndexed = Bool()
+  val isWhole = Bool()
+  val isVlm = Bool()
+}
+
+class RatToVecExcpMod(implicit p: Parameters) extends XSBundle {
+  val vecOldVdPdest = Vec(RabCommitWidth, ValidIO(UInt(VfPhyRegIdxWidth.W)))
+  val v0OldVdPdest = Vec(RabCommitWidth, ValidIO(UInt(VfPhyRegIdxWidth.W)))
+}
+
+class VprfToExcpMod(numPort: Int)(implicit p: Parameters) extends XSBundle {
+  val rdata = Vec(numPort, ValidIO(UInt(VLEN.W)))
+}
+
+class ExcpModToVprf(numReadPort: Int, numWritePort: Int)(implicit p: Parameters) extends XSBundle {
+  val r = Vec(numReadPort, ValidIO(new Bundle {
+    val isV0 = Bool()
+    val addr = UInt(VfPhyRegIdxWidth.W)
+  }))
+  val w = Vec(numWritePort, ValidIO(new Bundle {
+    val isV0      = Bool()
+    val newVdAddr = UInt(VfPhyRegIdxWidth.W)
+    val newVdData = UInt(VLEN.W)
+  }))
+}
+
+class NfMappedElemIdx(vlen: Int) extends Module {
+  require(isPow2(vlen))
+  // vlen = 128, idxWidth = 8, hold 0~128
+  val idxWidth = log2Up(vlen + 1)
+
+  val in = IO(Input(new Bundle {
+    val nf = Nf()
+    val eewOH = SewOH()
+  }))
+  val out = IO(Output(new Bundle {
+    val idxRangeVec = Vec(8, new HWRange(idxWidth))
+  }))
+
+  private val minElemLen = 8
+  private val maxElemNumPerVreg = vlen / minElemLen
+
+  private val rangeTable: Vec[Vec[HWRange]] = VecInit.tabulate(8, 8) { case(nf, vdIdx) =>
+    val nFields = nf + 1
+    // vector register group
+    val vrgIdx = vdIdx / nFields
+    HWRange(idxWidth)((maxElemNumPerVreg * vrgIdx).U, (maxElemNumPerVreg * (vrgIdx + 1)).U)
+  }
+
+  out.idxRangeVec := VecInit(rangeTable.map { case rangeVec: Vec[HWRange] =>
+    Mux1H(
+      (0 until 4).map(i =>
+        in.eewOH(i) -> VecInit(rangeVec.map(
+          x => HWRange(idxWidth)(x.from >> i, x.until >> i)
+        ))
+      )
+    )
+  })(in.nf)
+
+  dontTouch(out.idxRangeVec)
+
+  def apply(nf: UInt, eewOH: UInt): Vec[HWRange] = {
+    this.in.nf := nf
+    this.in.eewOH := eewOH
+    this.out.idxRangeVec
+  }
+}
+
+class GetE8OffsetInVreg(vlen: Int) extends Module {
+  require(isPow2(vlen))
+  private val minElemLen = 8
+  private val maxElemNumPerVreg = vlen / minElemLen
+  private val tailZeroBit = log2Ceil(maxElemNumPerVreg) // 16 -> 4
+
+  val in = IO(Input(new Bundle {
+    val eewOH = SewOH()
+    val idx = UInt(log2Up(vlen).W)
+  }))
+  val out = IO(Output(new Bundle {
+    val offset = UInt(tailZeroBit.W)
+  }))
+
+  out.offset := Mux1H(
+    (0 until 4).map(
+      // eew=32(0b0100), idx=1, get offset=4
+      i => in.eewOH(i) -> (in.idx << i)
+    )
+  )
+
+  def apply(eewOH: UInt, idx: UInt): UInt = {
+    this.in.eewOH := eewOH
+    this.in.idx := idx
+    this.out.offset
+  }
+}
+
+class VecElemData(vlen: Int) extends Bundle {
+  val rawData = UInt(vlen.W)
+
+  def e8Vec  = this.rawData.asTypeOf(new VecE8Vec(vlen))
+  def e16Vec = this.rawData.asTypeOf(new VecE16Vec(vlen))
+  def e32Vec = this.rawData.asTypeOf(new VecE32Vec(vlen))
+  def e64Vec = this.rawData.asTypeOf(new VecE64Vec(vlen))
+}
+
+class VecE8Vec(vlen: Int) extends Bundle {
+  val data = Vec(vlen / 8, UInt(8.W))
+
+  def apply(idx: Int): UInt = this.data(idx)
+}
+
+class VecE16Vec(vlen: Int) extends Bundle {
+  val data = Vec(vlen / 16, UInt(16.W))
+
+  def apply(idx: Int): UInt = this.data(idx)
+}
+
+class VecE32Vec(vlen: Int) extends Bundle {
+  val data = Vec(vlen / 32, UInt(32.W))
+
+  def apply(idx: Int): UInt = this.data(idx)
+}
+
+class VecE64Vec(vlen: Int) extends Bundle {
+  val data = Vec(vlen / 64, UInt(64.W))
+
+  def apply(idx: Int): UInt = this.data(idx)
+}
+
+class HWRange(w: Int) extends Bundle {
+  val from  = UInt(w.W)
+  val until = UInt(w.W)
+
+  def inRange(uint: UInt) = {
+    uint >= this.from && uint < this.until
+  }
+
+  def apply(_from: Bits, _until: Bits): this.type = {
+    this.from := _from
+    this.until := _until
+    this
+  }
+}
+
+object HWRange {
+  def apply(w: Int)(_from: Bits, _until: Bits): HWRange = Wire(new HWRange(w)).apply(_from, _until)
+}
+
diff --git a/src/main/scala/xiangshan/backend/datapath/DataPath.scala b/src/main/scala/xiangshan/backend/datapath/DataPath.scala
index fe2d312af0b..3ad5ef5f0ca 100644
--- a/src/main/scala/xiangshan/backend/datapath/DataPath.scala
+++ b/src/main/scala/xiangshan/backend/datapath/DataPath.scala
@@ -9,7 +9,7 @@ import utility._
 import utils.SeqUtils._
 import utils._
 import xiangshan._
-import xiangshan.backend.BackendParams
+import xiangshan.backend.{BackendParams, ExcpModToVprf, PcToDataPathIO, VprfToExcpMod}
 import xiangshan.backend.Bundles._
 import xiangshan.backend.decode.ImmUnion
 import xiangshan.backend.datapath.DataConfig._
@@ -18,9 +18,8 @@ import xiangshan.backend.issue.{FpScheduler, ImmExtractor, IntScheduler, MemSche
 import xiangshan.backend.issue.EntryBundles._
 import xiangshan.backend.regfile._
 import xiangshan.backend.regcache._
-import xiangshan.backend.PcToDataPathIO
 import xiangshan.backend.fu.FuType.is0latency
-import xiangshan.mem.{SqPtr, LqPtr}
+import xiangshan.mem.{LqPtr, SqPtr}
 
 class DataPath(params: BackendParams)(implicit p: Parameters) extends LazyModule {
   override def shouldBeInlined: Boolean = false
@@ -45,6 +44,7 @@ class DataPathImp(override val wrapper: DataPath)(implicit p: Parameters, params
   private val (fromFpIQ,  toFpIQ,  toFpExu)  = (io.fromFpIQ,  io.toFpIQ,  io.toFpExu)
   private val (fromMemIQ, toMemIQ, toMemExu) = (io.fromMemIQ, io.toMemIQ, io.toMemExu)
   private val (fromVfIQ,  toVfIQ,  toVfExu ) = (io.fromVfIQ,  io.toVfIQ,  io.toVecExu)
+  private val (fromVecExcp, toVecExcp)       = (io.fromVecExcpMod, io.toVecExcpMod)
 
   println(s"[DataPath] IntIQ(${fromIntIQ.size}), FpIQ(${fromFpIQ.size}), VecIQ(${fromVfIQ.size}), MemIQ(${fromMemIQ.size})")
   println(s"[DataPath] IntExu(${fromIntIQ.map(_.size).sum}), FpExu(${fromFpIQ.map(_.size).sum}), VecExu(${fromVfIQ.map(_.size).sum}), MemExu(${fromMemIQ.map(_.size).sum})")
@@ -375,6 +375,43 @@ class DataPathImp(override val wrapper: DataPath)(implicit p: Parameters, params
       v0RfRaddr(portIdx) := 0.U
   }
 
+  private val vecExcpUseVecRdPorts = Seq(6, 7, 8, 9, 10, 11, 0, 1)
+  private val vecExcpUseVecWrPorts = Seq(1, 4, 5, 3)
+  private val vecExcpUseV0RdPorts = Seq(2, 3)
+  private val vecExcpUsev0WrPorts = Seq(4)
+
+  private var v0RdPortsIter: Iterator[Int] = vecExcpUseV0RdPorts.iterator
+  private val v0WrPortsIter: Iterator[Int] = vecExcpUsev0WrPorts.iterator
+
+  for (i <- fromVecExcp.r.indices) {
+    when (fromVecExcp.r(i).valid && !fromVecExcp.r(i).bits.isV0) {
+      vfRfRaddr(vecExcpUseVecRdPorts(i)) := fromVecExcp.r(i).bits.addr
+    }
+    if (i % maxMergeNumPerCycle == 0) {
+      val v0RdPort = v0RdPortsIter.next()
+      when (fromVecExcp.r(i).valid && fromVecExcp.r(i).bits.isV0) {
+        v0RfRaddr(v0RdPort) := fromVecExcp.r(i).bits.addr
+      }
+    }
+  }
+
+  for (i <- fromVecExcp.w.indices) {
+    when (fromVecExcp.w(i).valid && !fromVecExcp.w(i).bits.isV0) {
+      val vecWrPort = vecExcpUseVecWrPorts(i)
+      vfRfWen.foreach(_(vecWrPort) := true.B)
+      vfRfWaddr(vecWrPort) := fromVecExcp.w(i).bits.newVdAddr
+      vfRfWdata(vecWrPort) := fromVecExcp.w(i).bits.newVdData
+    }
+    if (i % maxMergeNumPerCycle == 0) {
+      when(fromVecExcp.w(i).valid && fromVecExcp.w(i).bits.isV0) {
+        val v0WrPort = v0WrPortsIter.next()
+        v0RfWen.foreach(_(v0WrPort) := true.B)
+        v0RfWaddr(v0WrPort) := fromVecExcp.w(i).bits.newVdAddr
+        v0RfWdata(v0WrPort) := fromVecExcp.w(i).bits.newVdData
+      }
+    }
+  }
+
   vlRfWaddr := io.fromVlWb.map(x => RegEnable(x.addr, x.wen)).toSeq
   vlRfWdata := io.fromVlWb.map(x => RegEnable(x.data, x.wen)).toSeq
   vlRfWen := io.fromVlWb.map(x => RegNext(x.wen)).toSeq
@@ -725,6 +762,16 @@ class DataPathImp(override val wrapper: DataPath)(implicit p: Parameters, params
     }
   }
 
+  v0RdPortsIter = vecExcpUseV0RdPorts.iterator
+  for (i <- toVecExcp.rdata.indices) {
+    toVecExcp.rdata(i).valid := RegNext(fromVecExcp.r(i).valid)
+    toVecExcp.rdata(i).bits := Mux(
+      RegEnable(!fromVecExcp.r(i).bits.isV0, fromVecExcp.r(i).valid),
+      vfRfRdata(vecExcpUseVecRdPorts(i)),
+      if (i % maxMergeNumPerCycle == 0) v0RfRdata(v0RdPortsIter.next()) else 0.U,
+    )
+  }
+
   XSPerfHistogram(s"IntRegFileRead_hist", PopCount(intRFReadArbiter.io.in.flatten.flatten.map(_.valid)), true.B, 0, 20, 1)
   XSPerfHistogram(s"FpRegFileRead_hist", PopCount(fpRFReadArbiter.io.in.flatten.flatten.map(_.valid)), true.B, 0, 20, 1)
   XSPerfHistogram(s"VfRegFileRead_hist", PopCount(vfRFReadArbiter.io.in.flatten.flatten.map(_.valid)), true.B, 0, 20, 1)
@@ -821,6 +868,8 @@ class DataPathIO()(implicit p: Parameters, params: BackendParams) extends XSBund
 
   val fromVfIQ = Flipped(MixedVec(vfSchdParams.issueBlockParams.map(_.genIssueDecoupledBundle)))
 
+  val fromVecExcpMod = Input(new ExcpModToVprf(maxMergeNumPerCycle * 2, maxMergeNumPerCycle))
+
   val toIntIQ = MixedVec(intSchdParams.issueBlockParams.map(_.genOGRespBundle))
 
   val toFpIQ = MixedVec(fpSchdParams.issueBlockParams.map(_.genOGRespBundle))
@@ -829,6 +878,8 @@ class DataPathIO()(implicit p: Parameters, params: BackendParams) extends XSBund
 
   val toVfIQ = MixedVec(vfSchdParams.issueBlockParams.map(_.genOGRespBundle))
 
+  val toVecExcpMod = Output(new VprfToExcpMod(maxMergeNumPerCycle * 2))
+
   val og0Cancel = Output(ExuVec())
 
   val og1Cancel = Output(ExuVec())
diff --git a/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala b/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala
index d9f8156645a..e6f0394e294 100644
--- a/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala
+++ b/src/main/scala/xiangshan/backend/datapath/WbArbiter.scala
@@ -3,7 +3,7 @@ package xiangshan.backend.datapath
 import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util._
-import difftest.{DiffFpWriteback, DiffIntWriteback, DifftestModule, DiffVecWriteback}
+import difftest.{DiffFpWriteback, DiffIntWriteback, DiffVecWriteback, DifftestModule}
 import utility.XSError
 import xiangshan.backend.BackendParams
 import xiangshan.backend.Bundles.{ExuOutput, WriteBackBundle}
@@ -11,6 +11,7 @@ import xiangshan.backend.datapath.DataConfig._
 import xiangshan.backend.regfile.RfWritePortWithConfig
 import xiangshan.{Redirect, XSBundle, XSModule}
 import xiangshan.SrcType.v0
+import xiangshan.backend.fu.vector.Bundles.Vstart
 
 class WbArbiterDispatcherIO[T <: Data](private val gen: T, n: Int) extends Bundle {
   val in = Flipped(DecoupledIO(gen))
@@ -96,6 +97,10 @@ class WbDataPathIO()(implicit p: Parameters, params: BackendParams) extends XSBu
 
   val fromMemExu: MixedVec[MixedVec[DecoupledIO[ExuOutput]]] = Flipped(params.memSchdParams.get.genExuOutputDecoupledBundle)
 
+  val fromCSR = Input(new Bundle {
+    val vstart = Vstart()
+  })
+
   val toIntPreg = Flipped(MixedVec(Vec(params.numPregWb(IntData()),
     new RfWritePortWithConfig(params.intPregParams.dataCfg, params.intPregParams.addrWidth))))
 
@@ -104,10 +109,10 @@ class WbDataPathIO()(implicit p: Parameters, params: BackendParams) extends XSBu
 
   val toVfPreg = Flipped(MixedVec(Vec(params.numPregWb(VecData()),
     new RfWritePortWithConfig(params.vfPregParams.dataCfg, params.vfPregParams.addrWidth))))
-  
+
   val toV0Preg = Flipped(MixedVec(Vec(params.numPregWb(V0Data()),
     new RfWritePortWithConfig(params.v0PregParams.dataCfg, params.v0PregParams.addrWidth))))
-  
+
   val toVlPreg = Flipped(MixedVec(Vec(params.numPregWb(VlData()),
     new RfWritePortWithConfig(params.vlPregParams.dataCfg, params.vlPregParams.addrWidth))))
 
@@ -126,6 +131,10 @@ class WbDataPath(params: BackendParams)(implicit p: Parameters) extends XSModule
   vldMgu.zip(fromExuVld).foreach{ case (mgu, exu) =>
     mgu.io.flush := io.flush
     mgu.io.writeback <> exu
+    // Since xs will flush pipe, when vstart is not 0 and execute vector mem inst, the value of vstart in CSR is the
+    // first element of this vector instruction. When exception occurs, the vstart in writeback bundle is the new one,
+    // So this vstart should never be used as the beginning of vector mem operation.
+    mgu.io.writeback.bits.vls.get.vpu.vstart := io.fromCSR.vstart
   }
   val wbReplaceVld = fromExuPre
   val vldIdx: Seq[Int] = vldMgu.map(x => fromExuPre.indexWhere(_.bits.params == x.params))
diff --git a/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala b/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala
index 825cfe7a8ca..fc4a6cce5b3 100644
--- a/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala
+++ b/src/main/scala/xiangshan/backend/decode/DecodeUnit.scala
@@ -1035,6 +1035,7 @@ class DecodeUnit(implicit p: Parameters) extends XSModule with DecodeUnitConstan
     decodedInst.vpu.isDependOldvd := isVppu || isVecOPF || isVStore || (isDstMask && !isOpMask) || isNarrow || isVlx || isVma
     decodedInst.vpu.isWritePartVd := isWritePartVd || isVlm || isVle && emulIsFrac
     decodedInst.vpu.vstart := io.enq.vstart
+    decodedInst.vpu.isVleff := decodedInst.fuOpType === VlduType.vleff && inst.NF === 0.U
   }
   decodedInst.vpu.specVill := io.enq.vtype.illegal
   decodedInst.vpu.specVma := io.enq.vtype.vma
diff --git a/src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala b/src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala
index a0e196f7afa..405b51c0976 100644
--- a/src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala
+++ b/src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala
@@ -171,7 +171,7 @@ class DecodeUnitComp()(implicit p : Parameters) extends XSModule with DecodeUnit
   val uopRes = RegInit(0.U(log2Up(maxUopSize).W))
   val uopResNext = WireInit(uopRes)
   val e64 = 3.U(2.W)
-  val isUsSegment = instFields.MOP === 0.U && nf =/= 0.U && (instFields.LUMOP === 0.U || instFields.LUMOP === "b10000".U)
+  val isUsSegment = instFields.MOP === 0.U && ((nf =/= 0.U && instFields.LUMOP === 0.U) || instFields.LUMOP === "b10000".U)
   val isIxSegment = instFields.MOP(0) === 1.U && nf =/= 0.U
   val isSdSegment = instFields.MOP === "b10".U && nf =/= 0.U
 
@@ -1683,6 +1683,40 @@ class DecodeUnitComp()(implicit p : Parameters) extends XSModule with DecodeUnit
       csBundle.head.waitForward := isUsSegment
       csBundle(numOfUop - 1.U).blockBackward := isUsSegment
     }
+    is(UopSplitType.VEC_US_FF_LD) {
+      csBundle(0).srcType(0) := SrcType.reg
+      csBundle(0).srcType(1) := SrcType.imm
+      csBundle(0).lsrc(1) := 0.U
+      csBundle(0).ldest := VECTOR_TMP_REG_LMUL.U
+      csBundle(0).fuType := FuType.i2v.U
+      csBundle(0).fuOpType := Cat(IF2VectorType.i2Vec(2, 0), e64)
+      csBundle(0).rfWen := false.B
+      csBundle(0).fpWen := false.B
+      csBundle(0).vecWen := true.B
+      csBundle(0).vlsInstr := true.B
+      //LMUL
+      for (i <- 0 until MAX_VLMUL) {
+        csBundle(i + 1).srcType(0) := SrcType.vp
+        csBundle(i + 1).lsrc(0) := VECTOR_TMP_REG_LMUL.U
+        csBundle(i + 1).lsrc(2) := dest + i.U // old vd
+        csBundle(i + 1).ldest := dest + i.U
+        csBundle(i + 1).uopIdx := i.U
+        csBundle(i + 1).vlsInstr := true.B
+      }
+      csBundle.head.waitForward := isUsSegment
+      csBundle(numOfUop - 1.U).blockBackward := isUsSegment
+      // last uop read vl and write vl
+      csBundle(numOfUop - 1.U).srcType(0) := SrcType.no
+      csBundle(numOfUop - 1.U).srcType(1) := SrcType.no
+      csBundle(numOfUop - 1.U).srcType(2) := SrcType.no
+      csBundle(numOfUop - 1.U).srcType(3) := SrcType.no
+      csBundle(numOfUop - 1.U).srcType(4) := SrcType.vp
+      csBundle(numOfUop - 1.U).lsrc(4) := Vl_IDX.U
+      // vtype
+      csBundle(numOfUop - 1.U).vecWen := false.B
+      csBundle(numOfUop - 1.U).vlWen := true.B
+      csBundle(numOfUop - 1.U).ldest := Vl_IDX.U
+    }
     is(UopSplitType.VEC_S_LDST) {
       /*
       FMV.D.X
diff --git a/src/main/scala/xiangshan/backend/decode/UopInfoGen.scala b/src/main/scala/xiangshan/backend/decode/UopInfoGen.scala
index 525ea915092..4a5a231dffa 100644
--- a/src/main/scala/xiangshan/backend/decode/UopInfoGen.scala
+++ b/src/main/scala/xiangshan/backend/decode/UopInfoGen.scala
@@ -233,6 +233,7 @@ class UopInfoGen (implicit p: Parameters) extends XSModule {
     UopSplitType.VEC_COMPRESS -> numOfUopVcompress,
     UopSplitType.VEC_MVNR -> (vmvn +& 1.U),
     UopSplitType.VEC_US_LDST -> Mux(isVlsr, nf +& 2.U, Mux(isVlsm, 2.U, (numOfUopVLoadStoreStrided +& 1.U))),   // with one move instruction
+    UopSplitType.VEC_US_FF_LD -> (numOfUopVLoadStoreStrided +& 2.U),
     UopSplitType.VEC_S_LDST -> (numOfUopVLoadStoreStrided +& 2.U),    // with two move instructions
     UopSplitType.VEC_I_LDST -> (numOfUopVLoadStoreIndexed +& 1.U),
   ))
diff --git a/src/main/scala/xiangshan/backend/decode/VecDecoder.scala b/src/main/scala/xiangshan/backend/decode/VecDecoder.scala
index 568c03f2c99..6e5dc22d450 100644
--- a/src/main/scala/xiangshan/backend/decode/VecDecoder.scala
+++ b/src/main/scala/xiangshan/backend/decode/VecDecoder.scala
@@ -763,10 +763,10 @@ object VecDecoder extends DecodeConstants {
     VSOXEI32_V    -> VST(SrcType.vp,  VstuType.vsoxe, uopSplitType = UopSplitType.VEC_I_LDST, indexed = T, ordered = T),
     VSOXEI64_V    -> VST(SrcType.vp,  VstuType.vsoxe, uopSplitType = UopSplitType.VEC_I_LDST, indexed = T, ordered = T),
     // 7.7. Unit-stride Fault-Only-First Loads
-    VLE8FF_V      -> VLD(SrcType.X,   VlduType.vleff, ff = T),
-    VLE16FF_V     -> VLD(SrcType.X,   VlduType.vleff, ff = T),
-    VLE32FF_V     -> VLD(SrcType.X,   VlduType.vleff, ff = T),
-    VLE64FF_V     -> VLD(SrcType.X,   VlduType.vleff, ff = T),
+    VLE8FF_V      -> VLD(SrcType.X,   VlduType.vleff, uopSplitType = UopSplitType.VEC_US_FF_LD, ff = T),
+    VLE16FF_V     -> VLD(SrcType.X,   VlduType.vleff, uopSplitType = UopSplitType.VEC_US_FF_LD, ff = T),
+    VLE32FF_V     -> VLD(SrcType.X,   VlduType.vleff, uopSplitType = UopSplitType.VEC_US_FF_LD, ff = T),
+    VLE64FF_V     -> VLD(SrcType.X,   VlduType.vleff, uopSplitType = UopSplitType.VEC_US_FF_LD, ff = T),
     // 7.8. Vector Load/Store Segment Instructions
     // 7.8.1. Vector Unit-Stride Segment Loads and Stores
     // TODO
diff --git a/src/main/scala/xiangshan/backend/fu/FuConfig.scala b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
index 57f6b85d475..f05aef1d956 100644
--- a/src/main/scala/xiangshan/backend/fu/FuConfig.scala
+++ b/src/main/scala/xiangshan/backend/fu/FuConfig.scala
@@ -760,10 +760,12 @@ object FuConfig {
     piped = false, // Todo: check it
     writeVecRf = true,
     writeV0Rf = true,
+    writeVlRf = true,
     latency = UncertainLatency(),
     exceptionOut = Seq(loadAddrMisaligned, loadAccessFault, loadPageFault, loadGuestPageFault, breakPoint),
     flushPipe = true,
     replayInst = true,
+    trigger = true,
     hasLoadError = true,
     vconfigWakeUp = true,
     maskWakeUp = true,
@@ -782,6 +784,7 @@ object FuConfig {
     exceptionOut = Seq(storeAddrMisaligned, storeAccessFault, storePageFault, storeGuestPageFault, breakPoint),
     flushPipe = true,
     replayInst = true,
+    trigger = true,
     hasLoadError = true,
     vconfigWakeUp = true,
     maskWakeUp = true,
@@ -798,10 +801,12 @@ object FuConfig {
     piped = false, // Todo: check it
     writeVecRf = true,
     writeV0Rf = true,
+    writeVlRf = true,
     latency = UncertainLatency(),
     exceptionOut = Seq(loadAddrMisaligned, loadAccessFault, loadPageFault, breakPoint),
     flushPipe = true,
     replayInst = true,
+    trigger = true,
     hasLoadError = true,
     vconfigWakeUp = true,
     maskWakeUp = true,
@@ -820,6 +825,7 @@ object FuConfig {
     exceptionOut = Seq(storeAddrMisaligned, storeAccessFault, storePageFault, breakPoint),
     flushPipe = true,
     replayInst = true,
+    trigger = true,
     hasLoadError = true,
     vconfigWakeUp = true,
     maskWakeUp = true,
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala
index 1f3434fcc5a..f3b4eb469f7 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala
@@ -186,18 +186,30 @@ object MemType {
   val STORE = false
 }
 
-class MemTrigger(memType: Boolean = MemType.LOAD)(implicit val p: Parameters) extends Module with HasXSParameter with SdtrigExt {
-  val io = IO(new Bundle(){
-    val fromCsrTrigger = Input(new CsrTriggerBundle)
 
-    val fromLoadStore = Input(new Bundle {
-      val vaddr = UInt(VAddrBits.W)
-    })
+class BaseTriggerIO(implicit p: Parameters) extends XSBundle{
+  val fromCsrTrigger = Input(new CsrTriggerBundle)
 
-    val toLoadStore = Output(new Bundle{
-      val triggerAction = TriggerAction()
-    })
+  val fromLoadStore = Input(new Bundle {
+    val vaddr = UInt(VAddrBits.W)
+    val isVectorUnitStride = Bool()
+    val mask = UInt((VLEN/8).W)
   })
+
+  val toLoadStore = Output(new Bundle{
+    val triggerAction = TriggerAction()
+    val triggerVaddr  = UInt(VAddrBits.W)
+    val triggerMask  = UInt((VLEN/8).W)
+  })
+}
+
+
+abstract class BaseTrigger()(implicit val p: Parameters) extends Module with HasXSParameter with SdtrigExt {
+  lazy val io = IO(new BaseTriggerIO)
+
+  def getTriggerHitVec(): Vec[Bool]
+  def highBitsEq(): Vec[Bool]
+
   val tdataVec      = io.fromCsrTrigger.tdataVec
   val tEnableVec    = io.fromCsrTrigger.tEnableVec
   val triggerCanRaiseBpExp = io.fromCsrTrigger.triggerCanRaiseBpExp
@@ -207,23 +219,86 @@ class MemTrigger(memType: Boolean = MemType.LOAD)(implicit val p: Parameters) ex
   val triggerTimingVec = VecInit(tdataVec.map(_.timing))
   val triggerChainVec = VecInit(tdataVec.map(_.chain))
 
-  val triggerHitVec = WireInit(VecInit(Seq.fill(TriggerNum)(false.B)))
+  // Trigger can't hit/fire in debug mode.
+  val triggerHitVec = getTriggerHitVec()
   val triggerCanFireVec = WireInit(VecInit(Seq.fill(TriggerNum)(false.B)))
+  // for vector unit-stride, match Type only support equal
+  val lowBitWidth = log2Up(VLEN/8)
+  val isVectorStride = io.fromLoadStore.isVectorUnitStride
+  val mask = io.fromLoadStore.mask
 
-  // Trigger can't hit/fire in debug mode.
-  for (i <- 0 until TriggerNum) {
-    triggerHitVec(i) := !tdataVec(i).select && !debugMode && TriggerCmp(
+  val highEq = highBitsEq()
+
+  val lowMatch = tdataVec.map(tdata => UIntToOH(tdata.tdata2(lowBitWidth-1, 0)) & mask)
+  val lowEq  = VecInit(lowMatch.map(lm => lm.orR))
+
+  val hitVecVectorStride  = VecInit(highEq.zip(lowEq).map{case(hi, lo) => hi && lo})
+
+  TriggerCheckCanFire(TriggerNum, triggerCanFireVec, Mux(isVectorStride, hitVecVectorStride, triggerHitVec), triggerTimingVec, triggerChainVec)
+  val triggerFireOH = PriorityEncoderOH(triggerCanFireVec)
+  val triggerVaddr  = PriorityMux(triggerFireOH, VecInit(tdataVec.map(_.tdata2))).asUInt
+  val triggerMask   = PriorityMux(triggerFireOH, VecInit(tdataVec.map(x => UIntToOH(x.tdata2(lowBitWidth-1, 0))))).asUInt
+
+  val actionVec = VecInit(tdataVec.map(_.action))
+  val triggerAction = Wire(TriggerAction())
+  TriggerUtil.triggerActionGen(triggerAction, triggerCanFireVec, actionVec, triggerCanRaiseBpExp)
+
+  io.toLoadStore.triggerAction := triggerAction
+  io.toLoadStore.triggerVaddr  := triggerVaddr
+  io.toLoadStore.triggerMask   := triggerMask
+}
+
+
+class MemTrigger(memType: Boolean = MemType.LOAD)(override implicit val p: Parameters) extends BaseTrigger {
+
+  override def getTriggerHitVec(): Vec[Bool] = {
+    val triggerHitVec = WireInit(VecInit(Seq.fill(TriggerNum)(false.B)))
+    for (i <- 0 until TriggerNum) {
+      triggerHitVec(i) := !tdataVec(i).select && !debugMode && TriggerCmp(
       vaddr,
       tdataVec(i).tdata2,
       tdataVec(i).matchType,
       tEnableVec(i) && (if(memType == MemType.LOAD) tdataVec(i).load else tdataVec(i).store)
-    )
+      )
+    }
+    triggerHitVec
   }
-  TriggerCheckCanFire(TriggerNum, triggerCanFireVec, triggerHitVec, triggerTimingVec, triggerChainVec)
 
-  val actionVec = VecInit(tdataVec.map(_.action))
-  val triggerAction = Wire(TriggerAction())
-  TriggerUtil.triggerActionGen(triggerAction, triggerCanFireVec, actionVec, triggerCanRaiseBpExp)
+  override def highBitsEq(): Vec[Bool] = {
+    VecInit(tdataVec.zip(tEnableVec).map{ case(tdata, en) =>
+      !tdata.select && !debugMode && en &&
+        (if(memType == MemType.LOAD) tdata.load else tdata.store) &&
+        (vaddr >> lowBitWidth) === (tdata.tdata2 >> lowBitWidth)
+    })
+  }
+}
 
-  io.toLoadStore.triggerAction := triggerAction
+class VSegmentTrigger(override implicit val p: Parameters) extends BaseTrigger {
+
+  class VSegmentTriggerIO extends BaseTriggerIO{
+    val memType = Input(Bool())
+  }
+
+  override lazy val io = IO(new VSegmentTriggerIO)
+
+  override def getTriggerHitVec(): Vec[Bool] = {
+    val triggerHitVec = WireInit(VecInit(Seq.fill(TriggerNum)(false.B)))
+    for (i <- 0 until TriggerNum) {
+      triggerHitVec(i) := !tdataVec(i).select && !debugMode && TriggerCmp(
+        vaddr,
+        tdataVec(i).tdata2,
+        tdataVec(i).matchType,
+        tEnableVec(i) && Mux(io.memType === MemType.LOAD.asBool, tdataVec(i).load, tdataVec(i).store)
+      )
+    }
+    triggerHitVec
+  }
+
+  override def highBitsEq(): Vec[Bool] = {
+    VecInit(tdataVec.zip(tEnableVec).map{ case(tdata, en) =>
+      !tdata.select && !debugMode && en &&
+        Mux(io.memType === MemType.LOAD.asBool, tdata.load, tdata.store) &&
+        (vaddr >> lowBitWidth) === (tdata.tdata2 >> lowBitWidth)
+    })
+  }
 }
\ No newline at end of file
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index e09586d0767..b84657f3600 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -144,6 +144,10 @@ class NewCSR(implicit val p: Parameters) extends Module
       val robDeqPtr = Input(new RobPtr)
     })
 
+    val fromVecExcpMod = Input(new Bundle {
+      val busy = Bool()
+    })
+
     val perf = Input(new PerfCounterIO)
 
     /** Output should be a DecoupledIO, since now CSR writing to integer register file might be blocked (by arbiter) */
@@ -1236,8 +1240,16 @@ class NewCSR(implicit val p: Parameters) extends Module
 
   // Always instantiate basic difftest modules.
   if (env.AlwaysBasicDiff || env.EnableDifftest) {
+    // Delay trap passed to difftest until VecExcpMod is not busy
+    val pendingTrap = RegInit(false.B)
+    when (hasTrap) {
+      pendingTrap := true.B
+    }.elsewhen (!io.fromVecExcpMod.busy) {
+      pendingTrap := false.B
+    }
+
     val hartId = io.fromTop.hartId
-    val trapValid = io.fromRob.trap.valid
+    val trapValid = pendingTrap && !io.fromVecExcpMod.busy
     val trapNO = Mux(virtualInterruptIsHvictlInject && hasTrap, hvictl.regOut.IID.asUInt, trapHandleMod.io.out.causeNO.ExceptionCode.asUInt)
     val interrupt = trapHandleMod.io.out.causeNO.Interrupt.asBool
     val hasNMI = nmi && hasTrap
@@ -1263,13 +1275,13 @@ class NewCSR(implicit val p: Parameters) extends Module
     val diffArchEvent = DifftestModule(new DiffArchEvent, delay = 3, dontCare = true)
     diffArchEvent.coreid := hartId
     diffArchEvent.valid := trapValid
-    diffArchEvent.interrupt := interruptNO
-    diffArchEvent.exception := exceptionNO
-    diffArchEvent.exceptionPC := exceptionPC
-    diffArchEvent.hasNMI := hasNMI
+    diffArchEvent.interrupt := RegEnable(interruptNO, hasTrap)
+    diffArchEvent.exception := RegEnable(exceptionNO, hasTrap)
+    diffArchEvent.exceptionPC := RegEnable(exceptionPC, hasTrap)
+    diffArchEvent.hasNMI := RegEnable(hasNMI, hasTrap)
     diffArchEvent.virtualInterruptIsHvictlInject := virtualInterruptIsHvictlInject && hasTrap
     if (env.EnableDifftest) {
-      diffArchEvent.exceptionInst := io.fromRob.trap.bits.instr
+      diffArchEvent.exceptionInst := RegEnable(io.fromRob.trap.bits.instr, hasTrap)
     }
 
     val diffCSRState = DifftestModule(new DiffCSRState)
diff --git a/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala b/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala
index 3207555050c..32816c8aa84 100644
--- a/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/fu/vector/Bundles.scala
@@ -8,6 +8,7 @@ import xiangshan.XSCoreParamsKey
 import xiangshan.backend.decode.isa.bitfield.InstVType
 import xiangshan.backend.fu.VtypeStruct
 import _root_.utils.NamedUInt
+import utility.ZeroExt
 
 object Bundles {
 
@@ -146,6 +147,18 @@ object Bundles {
     }
   }
 
+  object SewOH extends NamedUInt(4) {
+    def e8  : UInt = "b0001".U(width.W)
+    def e16 : UInt = "b0010".U(width.W)
+    def e32 : UInt = "b0100".U(width.W)
+    def e64 : UInt = "b1000".U(width.W)
+
+    def convertFromVSew(vsew: UInt): UInt = {
+      require(vsew.getWidth >= 2 && vsew.getWidth <= 3)
+      ZeroExt(UIntToOH(vsew), this.width)
+    }
+  }
+
   object VtypeVSew extends NamedUInt(3)
 
   object VLmul extends NamedUInt(3) {
@@ -163,6 +176,11 @@ object Bundles {
       require(vlmul.getWidth == 3)
       vlmul === reserved
     }
+
+    def makeNoLessThanM1(uint: UInt): UInt = {
+      checkInputWidth(uint)
+      Mux(uint(2), m1, uint)
+    }
   }
 
   object Vl {
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala b/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala
index 756c8181d6a..1f19d9be96f 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala
@@ -144,6 +144,8 @@ class CSR(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg)
 
   csrMod.io.fromRob.robDeqPtr := csrIn.robDeqPtr
 
+  csrMod.io.fromVecExcpMod.busy := io.csrin.get.fromVecExcpMod.busy
+
   csrMod.io.perf  := csrIn.perf
 
   csrMod.platformIRP.MEIP := csrIn.externalInterrupt.meip
@@ -358,6 +360,9 @@ class CSRInput(implicit p: Parameters) extends XSBundle with HasSoCParameter{
   val msiInfo = Input(ValidIO(new MsiInfoBundle))
   val clintTime = Input(ValidIO(UInt(64.W)))
   val trapInstInfo = Input(ValidIO(new TrapInstInfo))
+  val fromVecExcpMod = Input(new Bundle {
+    val busy = Bool()
+  })
 }
 
 class CSRToDecode(implicit p: Parameters) extends XSBundle {
diff --git a/src/main/scala/xiangshan/backend/issue/Dispatch2Iq.scala b/src/main/scala/xiangshan/backend/issue/Dispatch2Iq.scala
index 1c5df3da3ea..d4776524837 100644
--- a/src/main/scala/xiangshan/backend/issue/Dispatch2Iq.scala
+++ b/src/main/scala/xiangshan/backend/issue/Dispatch2Iq.scala
@@ -858,6 +858,7 @@ class Dispatch2IqMemImp(override val wrapper: Dispatch2Iq)(implicit p: Parameter
   private val isVecUnitType   = isVlsType.zip(isUnitStride).map{ case (isVlsTypeItme, isUnitStrideItem) =>
     isVlsTypeItme && isUnitStrideItem
   }
+  private val isfofFixVlUop   = uop.map{x => x.vpu.isVleff && x.lastUop}
   private val instType        = isSegment.zip(mop).map{ case (isSegementItem, mopItem) => Cat(isSegementItem, mopItem) }
   // There is no way to calculate the 'flow' for 'unit-stride' exactly:
   //  Whether 'unit-stride' needs to be split can only be known after obtaining the address.
@@ -917,14 +918,14 @@ class Dispatch2IqMemImp(override val wrapper: Dispatch2Iq)(implicit p: Parameter
   // enqLsq io
   require(enqLsqIO.req.size == enqLsqIO.resp.size)
   for (i <- enqLsqIO.req.indices) {
-    when(!io.in(i).fire/* || io.in(i).bits.uopIdx =/= 0.U*/) {
+    when(!io.in(i).fire /* || io.in(i).bits.uopIdx =/= 0.U*/) {
       enqLsqIO.needAlloc(i) := 0.U
     }.elsewhen(isStoreVec(i) || isVStoreVec(i)) {
       enqLsqIO.needAlloc(i) := 2.U // store | vstore
     }.otherwise {
       enqLsqIO.needAlloc(i) := 1.U // load | vload
     }
-    enqLsqIO.req(i).valid := io.in(i).fire && !isAMOVec(i) && !isSegment(i)
+    enqLsqIO.req(i).valid := io.in(i).fire && !isAMOVec(i) && !isSegment(i) && !isfofFixVlUop(i)
     enqLsqIO.req(i).bits := io.in(i).bits
     enqLsqIO.iqAccept(i) := io.in(i).ready
 
diff --git a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
index 4695ea3fe66..dab06d8b3aa 100644
--- a/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
+++ b/src/main/scala/xiangshan/backend/issue/EntryBundles.scala
@@ -489,8 +489,11 @@ object EntryBundles extends HasCircularQueuePtrHelper {
     val vecMemStatusUpdate                             = entryUpdate.status.vecMem.get
     vecMemStatusUpdate                                := vecMemStatus
 
+    val isFirstLoad = entryReg.status.vecMem.get.lqIdx === fromLsq.lqDeqPtr
+
+    val isVleff                                        = entryReg.payload.vpu.isVleff
     // update blocked
-    entryUpdate.status.blocked                        := false.B
+    entryUpdate.status.blocked                        := !isFirstLoad && isVleff
   }
 
   def ExuOHGen(exuOH: Vec[Bool], wakeupByIQOH: Vec[Bool], regSrcExuOH: Vec[Bool])(implicit p: Parameters, params: IssueBlockParams) = {
diff --git a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
index 179d2b5b76f..10aff9a6d52 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueQueue.scala
@@ -1154,7 +1154,10 @@ class IssueQueueVecMemImp(override val wrapper: IssueQueue)(implicit p: Paramete
       enqData.vecMem.get.lqIdx := s0_enqBits(i).lqIdx
       // MemAddrIQ also handle vector insts
       enqData.vecMem.get.numLsElem := s0_enqBits(i).numLsElem
-      enqData.blocked          := false.B
+    
+      val isFirstLoad           = s0_enqBits(i).lqIdx <= memIO.lqDeqPtr.get
+      val isVleff               = s0_enqBits(i).vpu.isVleff
+      enqData.blocked          := !isFirstLoad && isVleff
     }
   }
 
diff --git a/src/main/scala/xiangshan/backend/rename/Rename.scala b/src/main/scala/xiangshan/backend/rename/Rename.scala
index 198051cb8f3..424e0891d6c 100644
--- a/src/main/scala/xiangshan/backend/rename/Rename.scala
+++ b/src/main/scala/xiangshan/backend/rename/Rename.scala
@@ -227,6 +227,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
   private val isVecUnitType = isVlsType.zip(isUnitStride).map { case (isVlsTypeItme, isUnitStrideItem) =>
     isVlsTypeItme && isUnitStrideItem
   }
+  private val isfofFixVlUop   = uops.map{x => x.vpu.isVleff && x.lastUop}
   private val instType = isSegment.zip(mop).map { case (isSegementItem, mopItem) => Cat(isSegementItem, mopItem) }
   // There is no way to calculate the 'flow' for 'unit-stride' exactly:
   //  Whether 'unit-stride' needs to be split can only be known after obtaining the address.
@@ -239,7 +240,7 @@ class Rename(implicit p: Parameters) extends XSModule with HasCircularQueuePtrHe
     )
   }
   uops.zipWithIndex.map { case(u, i) =>
-    u.numLsElem := Mux(io.in(i).valid & isVlsType(i), numLsElem(i), 0.U)
+    u.numLsElem := Mux(io.in(i).valid & isVlsType(i) && !isfofFixVlUop(i), numLsElem(i), 0.U)
   }
 
   val needVecDest    = Wire(Vec(RenameWidth, Bool()))
diff --git a/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala b/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala
index 065cc1a0492..e220b2bded9 100644
--- a/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala
+++ b/src/main/scala/xiangshan/backend/rob/ExceptionGen.scala
@@ -58,7 +58,11 @@ class ExceptionGen(params: BackendParams)(implicit p: Parameters) extends XSModu
           res(i).valid := valid(i)
           res(i).bits := bits(i)
         }
-        val oldest = Mux(!valid(1) || valid(0) && isAfter(bits(1).robIdx, bits(0).robIdx), res(0), res(1))
+        val oldest = Mux(
+          !valid(1) || (valid(0) && (isAfter(bits(1).robIdx, bits(0).robIdx) || ((bits(1).robIdx === bits(0).robIdx) && bits(1).vuopIdx > bits(0).vuopIdx))),
+          res(0),
+          res(1)
+        )
         (Seq(oldest.valid), Seq(oldest.bits))
       } else {
         val left = getOldest_recursion(valid.take(valid.length / 2), bits.take(valid.length / 2))
@@ -113,6 +117,8 @@ class ExceptionGen(params: BackendParams)(implicit p: Parameters) extends XSModu
   // (3) current is not valid: s1 or enq
   val current_flush = current.robIdx.needFlush(io.redirect) || io.flush
   val s1_flush = s1_out_bits.robIdx.needFlush(io.redirect) || io.flush
+
+  val isVecUpdate = s1_out_bits.vstart < current.vstart || !current.vstartEn
   when (currentValid) {
     when (current_flush) {
       currentValid := Mux(s1_flush, false.B, s1_out_valid)
@@ -121,11 +127,12 @@ class ExceptionGen(params: BackendParams)(implicit p: Parameters) extends XSModu
       when (isAfter(current.robIdx, s1_out_bits.robIdx)) {
         current := s1_out_bits
       }.elsewhen (current.robIdx === s1_out_bits.robIdx) {
-        current.exceptionVec := (s1_out_bits.exceptionVec.asUInt | current.exceptionVec.asUInt).asTypeOf(ExceptionVec())
-        current.flushPipe := s1_out_bits.flushPipe || current.flushPipe
+        current.exceptionVec := Mux(isVecUpdate, s1_out_bits.exceptionVec, current.exceptionVec)
+        current.flushPipe := (s1_out_bits.flushPipe || current.flushPipe) && !s1_out_bits.exceptionVec.asUInt.orR
         current.replayInst := s1_out_bits.replayInst || current.replayInst
         current.singleStep := s1_out_bits.singleStep || current.singleStep
         current.trigger := (s1_out_bits.trigger | current.trigger)
+        current.vstart  := Mux(isVecUpdate, s1_out_bits.vstart, current.vstart)
       }
     }
   }.elsewhen (s1_out_valid && !s1_flush) {
diff --git a/src/main/scala/xiangshan/backend/rob/Rab.scala b/src/main/scala/xiangshan/backend/rob/Rab.scala
index 1d09582abde..d48ec8ec9d0 100644
--- a/src/main/scala/xiangshan/backend/rob/Rab.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rab.scala
@@ -7,8 +7,10 @@ import xiangshan._
 import utils._
 import utility._
 import xiangshan.backend.Bundles.DynInst
+import xiangshan.backend.{RabToVecExcpMod, RegWriteFromRab}
 import xiangshan.backend.decode.VectorConstants
 import xiangshan.backend.rename.SnapshotGenerator
+import chisel3.experimental.BundleLiterals._
 
 class RenameBufferPtr(size: Int) extends CircularQueuePtr[RenameBufferPtr](size) {
   def this()(implicit p: Parameters) = this(p(XSCoreParamsKey).RabSize)
@@ -38,6 +40,10 @@ class RenameBuffer(size: Int)(implicit p: Parameters) extends XSModule with HasC
       val walkSize = Input(UInt(log2Up(size).W))
       val walkEnd = Input(Bool())
       val commitSize = Input(UInt(log2Up(size).W))
+      val vecLoadExcp = Input(ValidIO(new Bundle{
+        val isStrided = Bool()
+        val isVlm = Bool()
+      }))
     }
 
     val snpt = Input(new SnapshotPort)
@@ -51,6 +57,7 @@ class RenameBuffer(size: Int)(implicit p: Parameters) extends XSModule with HasC
     val status = Output(new Bundle {
       val walkEnd = Bool()
     })
+    val toVecExcpMod = Output(new RabToVecExcpMod)
   })
 
   // alias
@@ -91,6 +98,12 @@ class RenameBuffer(size: Int)(implicit p: Parameters) extends XSModule with HasC
   val renameBuffer = Reg(Vec(size, new RenameBufferEntry))
   val renameBufferEntries = VecInit((0 until size) map (i => renameBuffer(i)))
 
+  val vecLoadExcp = Reg(io.fromRob.vecLoadExcp.cloneType)
+
+  private val maxLMUL = 8
+  private val vdIdxWidth = log2Up(maxLMUL + 1)
+  val currentVdIdx = Reg(UInt(vdIdxWidth.W)) // store 0~8
+
   val s_idle :: s_special_walk :: s_walk :: Nil = Enum(3)
   val state = RegInit(s_idle)
   val stateNext = WireInit(state) // otherwise keep state value
@@ -216,6 +229,10 @@ class RenameBuffer(size: Int)(implicit p: Parameters) extends XSModule with HasC
       stateNext := s_walk
     }.otherwise {
       stateNext := s_special_walk
+      vecLoadExcp := io.fromRob.vecLoadExcp
+      when(io.fromRob.vecLoadExcp.valid) {
+        currentVdIdx := 0.U
+      }
     }
   }.otherwise {
     // change stateNext
@@ -225,8 +242,10 @@ class RenameBuffer(size: Int)(implicit p: Parameters) extends XSModule with HasC
         stateNext := s_idle
       }
       is(s_special_walk) {
+        currentVdIdx := currentVdIdx + specialWalkCount
         when(specialWalkEndNext) {
           stateNext := s_walk
+          vecLoadExcp.valid := false.B
         }
       }
       is(s_walk) {
@@ -245,6 +264,16 @@ class RenameBuffer(size: Int)(implicit p: Parameters) extends XSModule with HasC
 
   io.status.walkEnd := walkEndNext
 
+  for (i <- 0 until RabCommitWidth) {
+    io.toVecExcpMod.logicPhyRegMap(i).valid := (state === s_special_walk) && vecLoadExcp.valid &&
+      io.commits.commitValid(i)
+    io.toVecExcpMod.logicPhyRegMap(i).bits match {
+      case x =>
+        x.lreg := io.commits.info(i).ldest
+        x.preg := io.commits.info(i).pdest
+    }
+  }
+
   // for difftest
   io.diffCommits.foreach(_ := 0.U.asTypeOf(new DiffCommitIO))
   io.diffCommits.foreach(_.isCommit := state === s_idle || state === s_special_walk)
diff --git a/src/main/scala/xiangshan/backend/rob/Rob.scala b/src/main/scala/xiangshan/backend/rob/Rob.scala
index 6739278a426..ed9563ddee2 100644
--- a/src/main/scala/xiangshan/backend/rob/Rob.scala
+++ b/src/main/scala/xiangshan/backend/rob/Rob.scala
@@ -19,13 +19,14 @@ package xiangshan.backend.rob
 import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util._
+import chisel3.experimental.BundleLiterals._
 import difftest._
 import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
 import utility._
 import utils._
 import xiangshan._
 import xiangshan.backend.GPAMemEntry
-import xiangshan.backend.BackendParams
+import xiangshan.backend.{BackendParams, RatToVecExcpMod, RegWriteFromRab, VecExcpInfo}
 import xiangshan.backend.Bundles.{DynInst, ExceptionInfo, ExuOutput}
 import xiangshan.backend.fu.{FuConfig, FuType}
 import xiangshan.frontend.FtqPtr
@@ -91,6 +92,10 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     val readGPAMemData = Input(new GPAMemEntry)
     val vstartIsZero = Input(Bool())
 
+    val toVecExcpMod = Output(new Bundle {
+      val logicPhyRegMap = Vec(RabCommitWidth, ValidIO(new RegWriteFromRab))
+      val excpInfo = ValidIO(new VecExcpInfo)
+    })
     val debug_ls = Flipped(new DebugLSIO)
     val debugRobHead = Output(new DynInst)
     val debugEnqLsq = Input(new LsqEnqIO)
@@ -132,6 +137,9 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   val walkPtrTrue = Reg(new RobPtr)
   val lastWalkPtr = Reg(new RobPtr)
   val allowEnqueue = RegInit(true.B)
+  val vecExcpInfo = RegInit(ValidIO(new VecExcpInfo).Lit(
+    _.valid -> false.B,
+  ))
 
   /**
    * Enqueue (from dispatch)
@@ -305,8 +313,14 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   val commitSizeSum = PriorityMuxDefault(commitSizeSumCond.reverse.zip(commitSizeSumSeq.reverse), 0.U)
   val walkSizeSum   = PriorityMuxDefault(walkSizeSumCond.reverse.zip(walkSizeSumSeq.reverse), 0.U)
 
-  rab.io.fromRob.commitSize := commitSizeSum
+  val deqVlsExceptionNeedCommit = RegInit(false.B)
+  val deqVlsExceptionCommitSize = RegInit(0.U(log2Up(MaxUopSize + 1).W))
+  val deqVlsCanCommit= RegInit(false.B)
+  rab.io.fromRob.commitSize := Mux(deqVlsExceptionNeedCommit, deqVlsExceptionCommitSize, commitSizeSum)
   rab.io.fromRob.walkSize := walkSizeSum
+  rab.io.fromRob.vecLoadExcp.valid := RegNext(exceptionDataRead.valid && exceptionDataRead.bits.isVecLoad)
+  rab.io.fromRob.vecLoadExcp.bits.isStrided := RegEnable(exceptionDataRead.bits.isStrided, exceptionDataRead.valid)
+  rab.io.fromRob.vecLoadExcp.bits.isVlm := RegEnable(exceptionDataRead.bits.isVlm, exceptionDataRead.valid)
   rab.io.snpt := io.snpt
   rab.io.snpt.snptEnq := snptEnq
 
@@ -527,8 +541,17 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   val deqNeedFlushAndHitExceptionGenState = deqNeedFlush && deqHitExceptionGenState
   val exceptionGenStateIsException = exceptionDataRead.bits.exceptionVec.asUInt.orR || exceptionDataRead.bits.singleStep || TriggerAction.isDmode(exceptionDataRead.bits.trigger)
   val deqHasException = deqNeedFlushAndHitExceptionGenState && exceptionGenStateIsException
-  val deqHasFlushPipe = deqNeedFlushAndHitExceptionGenState && exceptionDataRead.bits.flushPipe
+  val deqHasFlushPipe = deqNeedFlushAndHitExceptionGenState && exceptionDataRead.bits.flushPipe && !deqHasException && (!deqPtrEntry.isVls || RegNext(RegNext(deqPtrEntry.commit_w)))
   val deqHasReplayInst = deqNeedFlushAndHitExceptionGenState && exceptionDataRead.bits.replayInst
+  val deqIsVlsException = deqHasException && deqPtrEntry.isVls
+  // delay 2 cycle wait exceptionGen out
+  deqVlsCanCommit := RegNext(RegNext(deqIsVlsException && deqPtrEntry.commit_w))
+  when(deqIsVlsException && deqVlsCanCommit){
+    deqVlsExceptionCommitSize := deqPtrEntry.realDestSize
+    deqVlsExceptionNeedCommit := true.B
+  }.elsewhen(state === s_idle) {
+    deqVlsExceptionNeedCommit := false.B
+  }
 
   XSDebug(deqHasException && exceptionDataRead.bits.singleStep, "Debug Mode: Deq has singlestep exception\n")
   XSDebug(deqHasException && TriggerAction.isDmode(exceptionDataRead.bits.trigger), "Debug Mode: Deq has trigger entry debug Mode\n")
@@ -543,7 +566,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   // Block any redirect or commit at the next cycle.
   val lastCycleFlush = RegNext(io.flushOut.valid)
 
-  io.flushOut.valid := (state === s_idle) && deqPtrEntryValid && (intrEnable || deqHasException || isFlushPipe) && !lastCycleFlush
+  io.flushOut.valid := (state === s_idle) && deqPtrEntryValid && (intrEnable || deqHasException && (!deqIsVlsException || deqVlsCanCommit) || isFlushPipe) && !lastCycleFlush
   io.flushOut.bits := DontCare
   io.flushOut.bits.isRVC := deqDispatchData.isRVC
   io.flushOut.bits.robIdx := Mux(needModifyFtqIdxOffset, firstVInstrRobIdx, deqPtr)
@@ -556,7 +579,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   XSPerfAccumulate("flush_pipe_num", io.flushOut.valid && isFlushPipe)
   XSPerfAccumulate("replay_inst_num", io.flushOut.valid && isFlushPipe && deqHasReplayInst)
 
-  val exceptionHappen = (state === s_idle) && deqPtrEntryValid && (intrEnable || deqHasException) && !lastCycleFlush
+  val exceptionHappen = (state === s_idle) && deqPtrEntryValid && (intrEnable || deqHasException && (!deqIsVlsException || deqVlsCanCommit)) && !lastCycleFlush
   io.exception.valid := RegNext(exceptionHappen)
   io.exception.bits.pc := RegEnable(debug_deqUop.pc, exceptionHappen)
   io.exception.bits.gpaddr := io.readGPAMemData.gpaddr
@@ -626,6 +649,19 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
 
   val resetVstart = dirty_vs && !io.vstartIsZero
 
+  vecExcpInfo.valid := exceptionHappen && exceptionDataRead.bits.vstartEn && exceptionDataRead.bits.isVecLoad
+  when (exceptionHappen) {
+    vecExcpInfo.bits.nf := exceptionDataRead.bits.nf
+    vecExcpInfo.bits.vsew := exceptionDataRead.bits.vsew
+    vecExcpInfo.bits.veew := exceptionDataRead.bits.veew
+    vecExcpInfo.bits.vlmul := exceptionDataRead.bits.vlmul
+    vecExcpInfo.bits.isStride := exceptionDataRead.bits.isStrided
+    vecExcpInfo.bits.isIndexed := exceptionDataRead.bits.isIndexed
+    vecExcpInfo.bits.isWhole := exceptionDataRead.bits.isWhole
+    vecExcpInfo.bits.isVlm := exceptionDataRead.bits.isVlm
+    vecExcpInfo.bits.vstart := exceptionDataRead.bits.vstart
+  }
+
   io.csr.vstart.valid := RegNext(Mux(exceptionHappen, exceptionDataRead.bits.vstartEn, resetVstart))
   io.csr.vstart.bits := RegNext(Mux(exceptionHappen, exceptionDataRead.bits.vstart, 0.U))
 
@@ -1098,6 +1134,16 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     exceptionGen.io.enq(i).bits.trigger := io.enq.req(i).bits.trigger
     exceptionGen.io.enq(i).bits.vstartEn := false.B //DontCare
     exceptionGen.io.enq(i).bits.vstart := 0.U //DontCare
+    exceptionGen.io.enq(i).bits.vuopIdx := 0.U
+    exceptionGen.io.enq(i).bits.isVecLoad := false.B
+    exceptionGen.io.enq(i).bits.isVlm := false.B
+    exceptionGen.io.enq(i).bits.isStrided := false.B
+    exceptionGen.io.enq(i).bits.isIndexed := false.B
+    exceptionGen.io.enq(i).bits.isWhole := false.B
+    exceptionGen.io.enq(i).bits.nf := 0.U
+    exceptionGen.io.enq(i).bits.vsew := 0.U
+    exceptionGen.io.enq(i).bits.veew := 0.U
+    exceptionGen.io.enq(i).bits.vlmul := 0.U
   }
 
   println(s"ExceptionGen:")
@@ -1122,11 +1168,18 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
     // TODO: make trigger configurable
     val trigger = wb.bits.trigger.getOrElse(TriggerAction.None).asTypeOf(exc_wb.bits.trigger)
     exc_wb.bits.trigger := trigger
-    exc_wb.bits.vstartEn := false.B //wb.bits.vstartEn.getOrElse(false.B) // todo need add vstart in ExuOutput
-    exc_wb.bits.vstart := 0.U //wb.bits.vstart.getOrElse(0.U)
-    //    println(s"  [$i] ${configs.map(_.name)}: exception ${exceptionCases(i)}, " +
-    //      s"flushPipe ${configs.exists(_.flushPipe)}, " +
-    //      s"replayInst ${configs.exists(_.replayInst)}")
+    exc_wb.bits.vstartEn := (if (wb.bits.vls.nonEmpty) wb.bits.exceptionVec.get.asUInt.orR else 0.U)
+    exc_wb.bits.vstart := (if (wb.bits.vls.nonEmpty) wb.bits.vls.get.vpu.vstart else 0.U)
+    exc_wb.bits.vuopIdx := (if (wb.bits.vls.nonEmpty) wb.bits.vls.get.vpu.vuopIdx else 0.U)
+    exc_wb.bits.isVecLoad := wb.bits.vls.map(_.isVecLoad).getOrElse(false.B)
+    exc_wb.bits.isVlm := wb.bits.vls.map(_.isVlm).getOrElse(false.B)
+    exc_wb.bits.isStrided := wb.bits.vls.map(_.isStrided).getOrElse(false.B) // strided need two mode tmp vreg
+    exc_wb.bits.isIndexed := wb.bits.vls.map(_.isIndexed).getOrElse(false.B) // indexed and nf=0 need non-sequential uopidx -> vdidx
+    exc_wb.bits.isWhole := wb.bits.vls.map(_.isWhole).getOrElse(false.B) // indexed and nf=0 need non-sequential uopidx -> vdidx
+    exc_wb.bits.nf := wb.bits.vls.map(_.vpu.nf).getOrElse(0.U)
+    exc_wb.bits.vsew := wb.bits.vls.map(_.vpu.vsew).getOrElse(0.U)
+    exc_wb.bits.veew := wb.bits.vls.map(_.vpu.veew).getOrElse(0.U)
+    exc_wb.bits.vlmul := wb.bits.vls.map(_.vpu.vlmul).getOrElse(0.U)
   }
 
   fflagsDataRead := (0 until CommitWidth).map(i => robEntries(deqPtrVec(i).value).fflags)
@@ -1146,6 +1199,9 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
   io.robFull := !allowEnqueue
   io.headNotReady := commit_vDeqGroup(deqPtr.value(bankNumWidth-1, 0)) && !commit_wDeqGroup(deqPtr.value(bankNumWidth-1, 0))
 
+  io.toVecExcpMod.logicPhyRegMap := rab.io.toVecExcpMod.logicPhyRegMap
+  io.toVecExcpMod.excpInfo := vecExcpInfo
+
   /**
    * debug info
    */
@@ -1374,7 +1430,7 @@ class RobImp(override val wrapper: Rob)(implicit p: Parameters, params: BackendP
       val eliminatedMove = dt_eliminatedMove(ptr)
       val isRVC = dt_isRVC(ptr)
 
-      val difftest = DifftestModule(new DiffInstrCommit(MaxPhyPregs), delay = 3, dontCare = true)
+      val difftest = DifftestModule(new DiffInstrCommit(MaxPhyRegs), delay = 3, dontCare = true)
       val dt_skip = Mux(eliminatedMove, false.B, exuOut.isMMIO || exuOut.isPerfCnt)
       difftest.coreid := io.hartId
       difftest.index := i.U
diff --git a/src/main/scala/xiangshan/backend/rob/RobBundles.scala b/src/main/scala/xiangshan/backend/rob/RobBundles.scala
index a7147cffa9b..777720e436e 100644
--- a/src/main/scala/xiangshan/backend/rob/RobBundles.scala
+++ b/src/main/scala/xiangshan/backend/rob/RobBundles.scala
@@ -26,14 +26,14 @@ import utility._
 import utils._
 import xiangshan._
 import xiangshan.backend.BackendParams
-import xiangshan.backend.Bundles.{DynInst, ExceptionInfo, ExuOutput}
+import xiangshan.backend.Bundles.{DynInst, ExceptionInfo, ExuOutput, UopIdx}
 import xiangshan.backend.fu.{FuConfig, FuType}
 import xiangshan.frontend.FtqPtr
 import xiangshan.mem.{LqPtr, LsqEnqIO, SqPtr}
 import xiangshan.backend.Bundles.{DynInst, ExceptionInfo, ExuOutput}
 import xiangshan.backend.ctrlblock.{DebugLSIO, DebugLsInfo, LsTopdownInfo}
 import xiangshan.backend.fu.NewCSR.CSREvents.TargetPCBundle
-import xiangshan.backend.fu.vector.Bundles.VType
+import xiangshan.backend.fu.vector.Bundles.{Nf, VLmul, VSew, VType}
 import xiangshan.backend.rename.SnapshotGenerator
 import xiangshan.backend.trace._
 
@@ -105,6 +105,7 @@ object RobBundles extends HasCircularQueuePtrHelper {
     val isRVC = Bool()
     val isVset = Bool()
     val isHls = Bool()
+    val isVls = Bool()
     val commitType = CommitType()
     val ftqIdx = new FtqPtr
     val ftqOffset = UInt(log2Up(PredictWidth).W)
@@ -166,6 +167,7 @@ object RobBundles extends HasCircularQueuePtrHelper {
     robCommitEntry.isRVC := robEntry.isRVC
     robCommitEntry.isVset := robEntry.isVset
     robCommitEntry.isHls := robEntry.isHls
+    robCommitEntry.isVls := robEntry.vls
     robCommitEntry.ftqIdx := robEntry.ftqIdx
     robCommitEntry.ftqOffset := robEntry.ftqOffset
     robCommitEntry.commitType := robEntry.commitType
@@ -289,8 +291,19 @@ class RobExceptionInfo(implicit p: Parameters) extends XSBundle {
   val singleStep = Bool() // TODO add frontend hit beneath
   val crossPageIPFFix = Bool()
   val trigger = TriggerAction()
+  // if vstart is udpated by vector unit
   val vstartEn = Bool()
   val vstart = UInt(XLEN.W)
+  val vuopIdx = UopIdx()
+  val isVecLoad = Bool()
+  val isVlm = Bool()
+  val isStrided = Bool()
+  val isIndexed = Bool()
+  val isWhole = Bool()
+  val nf = Nf()
+  val vsew = VSew()
+  val veew = VSew()
+  val vlmul = VLmul()
 
   def has_exception = hasException || flushPipe || singleStep || replayInst || TriggerAction.isDmode(trigger)
   def not_commit = hasException || singleStep || replayInst || TriggerAction.isDmode(trigger)
diff --git a/src/main/scala/xiangshan/mem/MemCommon.scala b/src/main/scala/xiangshan/mem/MemCommon.scala
index 4fd5ca0b713..556d502290c 100644
--- a/src/main/scala/xiangshan/mem/MemCommon.scala
+++ b/src/main/scala/xiangshan/mem/MemCommon.scala
@@ -128,6 +128,9 @@ class LsPipelineBundle(implicit p: Parameters) extends XSBundle
   // val offset = Vec(2,UInt(4.W))
   val vecActive = Bool() // 1: vector active element or scala mem operation, 0: vector not active element
   val is_first_ele = Bool()
+  val vecBaseVaddr = UInt(VAddrBits.W)
+  val vecVaddrOffset = UInt(VAddrBits.W)
+  val vecTriggerMask = UInt((VLEN/8).W)
   // val flowPtr = new VlflowPtr() // VLFlowQueue ptr
   // val sflowPtr = new VsFlowPtr() // VSFlowQueue ptr
 
@@ -202,6 +205,9 @@ class LdPrefetchTrainBundle(implicit p: Parameters) extends LsPipelineBundle {
     if (latch) alignedType         := RegEnable(input.alignedType, enable)         else alignedType         := input.alignedType
     if (latch) mbIndex             := RegEnable(input.mbIndex, enable)             else mbIndex             := input.mbIndex
     if (latch) elemIdxInsideVd     := RegEnable(input.elemIdxInsideVd, enable)     else elemIdxInsideVd     := input.elemIdxInsideVd
+    if (latch) vecBaseVaddr        := RegEnable(input.vecBaseVaddr, enable)        else vecBaseVaddr        := input.vecBaseVaddr
+    if (latch) vecVaddrOffset      := RegEnable(input.vecVaddrOffset, enable)      else vecVaddrOffset      := input.vecVaddrOffset
+    if (latch) vecTriggerMask      := RegEnable(input.vecTriggerMask, enable)      else vecTriggerMask      := input.vecTriggerMask
     // if (latch) flowPtr             := RegEnable(input.flowPtr, enable)             else flowPtr             := input.flowPtr
     // if (latch) sflowPtr            := RegEnable(input.sflowPtr, enable)            else sflowPtr            := input.sflowPtr
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
index 6265e40fe63..62a069a26d7 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala
@@ -265,7 +265,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
   val atomic = RegInit(VecInit(List.fill(StoreQueueSize)(false.B)))
   val prefetch = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // need prefetch when committing this store to sbuffer?
   val isVec = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // vector store instruction
-  //val vec_lastuop = Reg(Vec(StoreQueueSize, Bool())) // last uop of vector store instruction
+  val vecLastFlow = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // last uop the last flow of vector store instruction
   val vecMbCommit = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // vector store committed from merge buffer to rob
   val vecDataValid = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // vector store need write to sbuffer
   val hasException = RegInit(VecInit(List.fill(StoreQueueSize)(false.B))) // store has exception, should deq but not write sbuffer
@@ -375,6 +375,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
           uop((index + j.U).value) := io.enq.req(i).bits
           // NOTE: the index will be used when replay
           uop((index + j.U).value).sqIdx := sqIdx + j.U
+          vecLastFlow((index + j.U).value) := Mux((j + 1).U === validVStoreOffset(i), io.enq.req(i).bits.lastUop, false.B)
           allocated((index + j.U).value) := true.B
           datavalid((index + j.U).value) := false.B
           addrvalid((index + j.U).value) := false.B
@@ -525,7 +526,8 @@ class StoreQueue(implicit p: Parameters) extends XSModule
       pending(stWbIndexReg) := io.storeAddrInRe(i).mmio
       mmio(stWbIndexReg) := io.storeAddrInRe(i).mmio
       atomic(stWbIndexReg) := io.storeAddrInRe(i).atomic
-      hasException(stWbIndexReg) := ExceptionNO.selectByFu(uop(stWbIndexReg).exceptionVec, StaCfg).asUInt.orR || io.storeAddrInRe(i).af
+      hasException(stWbIndexReg) := ExceptionNO.selectByFu(uop(stWbIndexReg).exceptionVec, StaCfg).asUInt.orR ||
+                                    TriggerAction.isDmode(uop(stWbIndexReg).trigger) || io.storeAddrInRe(i).af
       waitStoreS2(stWbIndexReg) := false.B
     }
     // dcache miss info (one cycle later than storeIn)
@@ -535,7 +537,7 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     }
     // enter exceptionbuffer again
     when (storeAddrInFireReg) {
-      exceptionBuffer.io.storeAddrIn(StorePipelineWidth + i).valid := io.storeAddrInRe(i).af
+      exceptionBuffer.io.storeAddrIn(StorePipelineWidth + i).valid := io.storeAddrInRe(i).af && !io.storeAddrInRe(i).isvec
       exceptionBuffer.io.storeAddrIn(StorePipelineWidth + i).bits := RegEnable(io.storeAddrIn(i).bits, io.storeAddrIn(i).fire && !io.storeAddrIn(i).bits.miss)
       exceptionBuffer.io.storeAddrIn(StorePipelineWidth + i).bits.uop.exceptionVec(storeAccessFault) := io.storeAddrInRe(i).af
     }
@@ -1031,27 +1033,27 @@ class StoreQueue(implicit p: Parameters) extends XSModule
     val ptr                 = rdataPtrExt(i).value
     val mmioStall           = if(i == 0) mmio(rdataPtrExt(0).value) else (mmio(rdataPtrExt(i).value) || mmio(rdataPtrExt(i-1).value))
     val exceptionVliad      = allocated(ptr) && committed(ptr) && vecMbCommit(ptr) && !mmioStall && isVec(ptr) && vecDataValid(ptr) && hasException(ptr)
-    (exceptionVliad, uop(ptr))
+    (exceptionVliad, uop(ptr), vecLastFlow(ptr))
   }
 
   val vecCommitHasExceptionValid      = vecCommitHasException.map(_._1)
   val vecCommitHasExceptionUop        = vecCommitHasException.map(_._2)
+  val vecCommitHasExceptionLastFlow   = vecCommitHasException.map(_._3)
   val vecCommitHasExceptionValidOR    = vecCommitHasExceptionValid.reduce(_ || _)
   // Just select the last Uop tah has an exception.
   val vecCommitHasExceptionSelectUop  = ParallelPosteriorityMux(vecCommitHasExceptionValid, vecCommitHasExceptionUop)
-  // If the last Uop with an exception is the LastUop of this instruction, the flag is not set.
-  val vecCommitLastUop = vecCommitHasExceptionSelectUop.lastUop
+  // If the last flow with an exception is the LastFlow of this instruction, the flag is not set.
+  val vecCommitLastFlow =  ParallelPosteriorityMux(vecCommitHasExceptionValid, vecCommitHasExceptionLastFlow)
 
   val vecExceptionFlagCancel  = (0 until EnsbufferWidth).map{ i =>
     val ptr                   = rdataPtrExt(i).value
     val mmioStall             = if(i == 0) mmio(rdataPtrExt(0).value) else (mmio(rdataPtrExt(i).value) || mmio(rdataPtrExt(i-1).value))
-    val vecLastUopCommit      = uop(ptr).lastUop && (uop(ptr).robIdx === vecExceptionFlag.bits.robIdx) &&
-                                allocated(ptr) && committed(ptr) && vecMbCommit(ptr) && !mmioStall && isVec(ptr) && vecDataValid(ptr)
-    vecLastUopCommit
+    val vecLastFlowCommit      = vecLastFlow(ptr) && (uop(ptr).robIdx === vecExceptionFlag.bits.robIdx) && dataBuffer.io.enq(i).fire
+    vecLastFlowCommit
   }.reduce(_ || _)
 
-  // When a LastUop with an exception instruction is commited, clear the flag.
-  when(!vecExceptionFlag.valid && vecCommitHasExceptionValidOR && !vecCommitLastUop) {
+  // When a LastFlow with an exception instruction is commited, clear the flag.
+  when(!vecExceptionFlag.valid && vecCommitHasExceptionValidOR && !vecCommitLastFlow) {
     vecExceptionFlag.valid  := true.B
     vecExceptionFlag.bits   := vecCommitHasExceptionSelectUop
   }.elsewhen(vecExceptionFlag.valid && vecExceptionFlagCancel) {
diff --git a/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala
index 3078bc23b92..c5c40a09541 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala
@@ -209,7 +209,7 @@ class VirtualLoadQueue(implicit p: Parameters) extends XSModule
   for (i <- 0 until VirtualLoadQueueSize) {
     val cmt = io.vecCommit
     for (j <- 0 until VecLoadPipelineWidth) {
-      vecLdCommittmp(i)(j) := allocated(i) && cmt(j).valid && cmt(j).bits.isCommit && uop(i).robIdx === cmt(j).bits.robidx && uop(i).uopIdx === cmt(j).bits.uopidx
+      vecLdCommittmp(i)(j) := allocated(i) && cmt(j).valid && uop(i).robIdx === cmt(j).bits.robidx && uop(i).uopIdx === cmt(j).bits.uopidx
     }
     vecLdCommit(i) := vecLdCommittmp(i).reduce(_ || _)
 
diff --git a/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala b/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala
index 4095a0ada7c..e696499080f 100644
--- a/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/HybridUnit.scala
@@ -647,6 +647,8 @@ class HybridUnit(implicit p: Parameters) extends XSModule
   storeTrigger.io.fromCsrTrigger.triggerCanRaiseBpExp := io.fromCsrTrigger.triggerCanRaiseBpExp
   storeTrigger.io.fromCsrTrigger.debugMode            := io.fromCsrTrigger.debugMode
   storeTrigger.io.fromLoadStore.vaddr                 := s1_vaddr
+  storeTrigger.io.fromLoadStore.isVectorUnitStride    := s1_in.isvec && s1_in.is128bit
+  storeTrigger.io.fromLoadStore.mask                  := s1_in.mask
 
   when (s1_ld_flow) {
     when (!s1_late_kill) {
@@ -674,6 +676,8 @@ class HybridUnit(implicit p: Parameters) extends XSModule
   loadTrigger.io.fromCsrTrigger.triggerCanRaiseBpExp := io.fromCsrTrigger.triggerCanRaiseBpExp
   loadTrigger.io.fromCsrTrigger.debugMode            := io.fromCsrTrigger.debugMode
   loadTrigger.io.fromLoadStore.vaddr                 := s1_vaddr
+  loadTrigger.io.fromLoadStore.isVectorUnitStride    := s1_in.isvec && s1_in.is128bit
+  loadTrigger.io.fromLoadStore.mask                  := s1_in.mask
 
   when (s1_ld_flow) {
     s1_out.uop.exceptionVec(breakPoint) := TriggerAction.isExp(loadTrigger.io.toLoadStore.triggerAction)
diff --git a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
index b9ba11403f2..08ff13043d3 100644
--- a/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala
@@ -252,6 +252,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
     val elemIdx       = UInt(elemIdxBits.W)
     val elemIdxInsideVd = UInt(elemIdxBits.W)
     val alignedType   = UInt(alignTypeBits.W)
+    val vecBaseVaddr  = UInt(VAddrBits.W)
   }
   val s0_sel_src = Wire(new FlowSource)
 
@@ -554,6 +555,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
     out.mbIndex             := src.mBIndex
     out.elemIdx             := src.elemIdx
     out.elemIdxInsideVd     := src.elemIdxInsideVd
+    out.vecBaseVaddr        := src.basevaddr
     out.alignedType         := src.alignedType
     out
   }
@@ -727,6 +729,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   s0_out.elemIdxInsideVd := s0_sel_src.elemIdxInsideVd
   s0_out.alignedType    := s0_sel_src.alignedType
   s0_out.mbIndex        := s0_sel_src.mbIndex
+  s0_out.vecBaseVaddr   := s0_sel_src.vecBaseVaddr
   // s0_out.flowPtr         := s0_sel_src.flowPtr
   s0_out.uop.exceptionVec(loadAddrMisaligned) := (!s0_addr_aligned || s0_sel_src.uop.exceptionVec(loadAddrMisaligned)) && s0_sel_src.vecActive
   s0_out.forward_tlDchannel := s0_src_select_vec(super_rep_idx)
@@ -1000,12 +1003,20 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   loadTrigger.io.fromCsrTrigger.triggerCanRaiseBpExp := io.fromCsrTrigger.triggerCanRaiseBpExp
   loadTrigger.io.fromCsrTrigger.debugMode            := io.fromCsrTrigger.debugMode
   loadTrigger.io.fromLoadStore.vaddr                 := s1_vaddr
+  loadTrigger.io.fromLoadStore.isVectorUnitStride    := s1_in.isvec && s1_in.is128bit
+  loadTrigger.io.fromLoadStore.mask                  := s1_in.mask
 
   val s1_trigger_action = loadTrigger.io.toLoadStore.triggerAction
   val s1_trigger_debug_mode = TriggerAction.isDmode(s1_trigger_action)
   val s1_trigger_breakpoint = TriggerAction.isExp(s1_trigger_action)
   s1_out.uop.trigger                  := s1_trigger_action
   s1_out.uop.exceptionVec(breakPoint) := s1_trigger_breakpoint
+  s1_out.vecVaddrOffset := Mux(
+    s1_trigger_debug_mode || s1_trigger_breakpoint,
+    loadTrigger.io.toLoadStore.triggerVaddr - s1_in.vecBaseVaddr,
+    s1_in.vaddr + genVFirstUnmask(s1_in.mask).asUInt - s1_in.vecBaseVaddr
+  )
+  s1_out.vecTriggerMask := Mux(s1_trigger_debug_mode || s1_trigger_breakpoint, loadTrigger.io.toLoadStore.triggerMask, 0.U)
 
   XSDebug(s1_valid,
     p"S1: pc ${Hexadecimal(s1_out.uop.pc)}, lId ${Hexadecimal(s1_out.uop.lqIdx.asUInt)}, tlb_miss ${io.tlb.resp.bits.miss}, " +
@@ -1205,6 +1216,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   s2_out.handledByMSHR       := s2_cache_handled
   s2_out.miss                := s2_dcache_miss && s2_troublem
   s2_out.feedbacked          := io.feedback_fast.valid
+  s2_out.uop.vpu.vstart      := Mux(s2_in.isLoadReplay || s2_in.isFastReplay, s2_in.uop.vpu.vstart, s2_in.vecVaddrOffset >> s2_in.uop.vpu.veew)
 
   // Generate replay signal caused by:
   // * st-ld violation check
@@ -1414,6 +1426,9 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   // s3_vecout.flowPtr           := s3_in.flowPtr
   s3_vecout.elemIdx           := s3_in.elemIdx // elemIdx is already saved in flow queue // TODO:
   s3_vecout.elemIdxInsideVd   := s3_in.elemIdxInsideVd
+  s3_vecout.trigger           := s3_in.uop.trigger
+  s3_vecout.vstart            := s3_in.uop.vpu.vstart
+  s3_vecout.vecTriggerMask    := s3_in.vecTriggerMask
   val s3_usSecondInv          = s3_in.usSecondInv
 
   io.rollback.valid := s3_valid && (s3_rep_frm_fetch || s3_flushPipe) && !s3_exception
@@ -1575,6 +1590,7 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   io.vecldout.bits.mBIndex := s3_vec_mBIndex
   io.vecldout.bits.hit := !s3_rep_info.need_rep || io.lsq.ldin.ready
   io.vecldout.bits.sourceType := RSFeedbackType.lrqFull
+  io.vecldout.bits.trigger := s3_vecout.trigger
   io.vecldout.bits.flushState := DontCare
   io.vecldout.bits.exceptionVec := ExceptionNO.selectByFu(s3_out.bits.uop.exceptionVec, VlduCfg)
   io.vecldout.bits.vaddr := s3_in.fullva
@@ -1582,6 +1598,8 @@ class LoadUnit(implicit p: Parameters) extends XSModule
   io.vecldout.bits.gpaddr := s3_in.gpaddr
   io.vecldout.bits.isForVSnonLeafPTE := s3_in.isForVSnonLeafPTE
   io.vecldout.bits.mmio := DontCare
+  io.vecldout.bits.vstart := s3_vecout.vstart
+  io.vecldout.bits.vecTriggerMask := s3_vecout.vecTriggerMask
 
   io.vecldout.valid := s3_out.valid && !s3_out.bits.uop.robIdx.needFlush(io.redirect) && s3_vecout.isvec ||
   // TODO: check this, why !io.lsq.uncache.bits.isVls before?
diff --git a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
index c8a078a3d5d..84458241814 100644
--- a/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala
@@ -123,6 +123,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   val s0_elemIdx      = s0_vecstin.elemIdx
   val s0_alignedType  = s0_vecstin.alignedType
   val s0_mBIndex      = s0_vecstin.mBIndex
+  val s0_vecBaseVaddr = s0_vecstin.basevaddr
 
   // generate addr
   val s0_saddr = s0_stin.src(0) + SignExt(s0_uop.imm(11,0), VAddrBits)
@@ -214,6 +215,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   s0_out.elemIdx      := s0_elemIdx
   s0_out.alignedType  := s0_alignedType
   s0_out.mbIndex      := s0_mBIndex
+  s0_out.vecBaseVaddr := s0_vecBaseVaddr
   when(s0_valid && s0_isFirstIssue) {
     s0_out.uop.debugInfo.tlbFirstReqTime := GTimer()
   }
@@ -337,7 +339,9 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   storeTrigger.io.fromCsrTrigger.triggerCanRaiseBpExp := io.fromCsrTrigger.triggerCanRaiseBpExp
   storeTrigger.io.fromCsrTrigger.debugMode            := io.fromCsrTrigger.debugMode
   storeTrigger.io.fromLoadStore.vaddr                 := s1_in.vaddr
-
+  storeTrigger.io.fromLoadStore.isVectorUnitStride    := s1_in.isvec && s1_in.is128bit
+  storeTrigger.io.fromLoadStore.mask                  := s1_in.mask
+    
   val s1_trigger_action = storeTrigger.io.toLoadStore.triggerAction
   val s1_trigger_debug_mode = TriggerAction.isDmode(s1_trigger_action)
   val s1_trigger_breakpoint = TriggerAction.isExp(s1_trigger_action)
@@ -345,6 +349,12 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   s1_out.uop.flushPipe                := false.B
   s1_out.uop.trigger                  := s1_trigger_action
   s1_out.uop.exceptionVec(breakPoint) := s1_trigger_breakpoint
+  s1_out.vecVaddrOffset := Mux(
+    s1_trigger_debug_mode || s1_trigger_breakpoint,
+    storeTrigger.io.toLoadStore.triggerVaddr - s1_in.vecBaseVaddr,
+    s1_in.vaddr + genVFirstUnmask(s1_in.mask).asUInt - s1_in.vecBaseVaddr ,
+  )
+  s1_out.vecTriggerMask := Mux(s1_trigger_debug_mode || s1_trigger_breakpoint, storeTrigger.io.toLoadStore.triggerMask, 0.U)
 
   // scalar store and scalar load nuke check, and also other purposes
   io.lsq.valid     := s1_valid && !s1_in.isHWPrefetch && !s1_frm_mabuf
@@ -397,13 +407,14 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   s2_kill := ((s2_mmio && !s2_exception) && !s2_in.isvec) || s2_in.uop.robIdx.needFlush(io.redirect)
 
   s2_out        := s2_in
-  s2_out.af     := s2_pmp.st && !s2_in.isvec
+  s2_out.af     := s2_out.uop.exceptionVec(storeAccessFault)
   s2_out.mmio   := s2_mmio && !s2_exception
   s2_out.atomic := s2_in.atomic || s2_pmp.atomic
   s2_out.uop.exceptionVec(storeAccessFault) := (s2_in.uop.exceptionVec(storeAccessFault) ||
                                                 s2_pmp.st ||
                                                 (s2_in.isvec && s2_pmp.mmio && RegNext(s1_feedback.bits.hit))
                                                 ) && s2_vecActive
+    s2_out.uop.vpu.vstart     := s2_in.vecVaddrOffset >> s2_in.uop.vpu.veew
 
   // kill dcache write intent request when mmio or exception
   io.dcache.s2_kill := (s2_mmio || s2_exception || s2_in.uop.robIdx.needFlush(io.redirect))
@@ -417,7 +428,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   io.feedback_slow.valid := GatedValidRegNext(feedback_slow_valid)
   io.feedback_slow.bits  := RegEnable(s1_feedback.bits, feedback_slow_valid)
 
-  val s2_vecFeedback = RegNext(!s1_out.uop.robIdx.needFlush(io.redirect) && s1_feedback.bits.hit) && s2_in.isvec
+  val s2_vecFeedback = RegNext(!s1_out.uop.robIdx.needFlush(io.redirect) && s1_feedback.bits.hit && s1_feedback.valid) && s2_in.isvec
 
   val s2_misalign_stout = WireInit(0.U.asTypeOf(io.misalign_stout))
   s2_misalign_stout.valid := s2_valid && s2_can_go && s2_frm_mabuf
@@ -517,6 +528,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
       sx_in(i).vaNeedExt   := s3_in.vaNeedExt
       sx_in(i).gpaddr      := s3_in.gpaddr
       sx_in(i).isForVSnonLeafPTE     := s3_in.isForVSnonLeafPTE
+      sx_in(i).vecTriggerMask := s3_in.vecTriggerMask
       sx_ready(i) := !s3_valid(i) || sx_in(i).output.uop.robIdx.needFlush(io.redirect) || (if (TotalDelayCycles == 0) io.stout.ready else sx_ready(i+1))
     } else {
       val cur_kill   = sx_in(i).output.uop.robIdx.needFlush(io.redirect)
@@ -546,6 +558,7 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   io.vecstout.bits.isvec := true.B
   io.vecstout.bits.sourceType := RSFeedbackType.tlbMiss
   io.vecstout.bits.flushState := DontCare
+  io.vecstout.bits.trigger    := sx_last_in.output.uop.trigger
   io.vecstout.bits.mmio := sx_last_in.mmio
   io.vecstout.bits.exceptionVec := ExceptionNO.selectByFu(sx_last_in.output.uop.exceptionVec, VstuCfg)
   io.vecstout.bits.usSecondInv := sx_last_in.usSecondInv
@@ -557,6 +570,8 @@ class StoreUnit(implicit p: Parameters) extends XSModule
   io.vecstout.bits.vaNeedExt   := sx_last_in.vaNeedExt
   io.vecstout.bits.gpaddr      := sx_last_in.gpaddr
   io.vecstout.bits.isForVSnonLeafPTE     := sx_last_in.isForVSnonLeafPTE
+  io.vecstout.bits.vstart      := sx_last_in.output.uop.vpu.vstart
+  io.vecstout.bits.vecTriggerMask := sx_last_in.vecTriggerMask
   // io.vecstout.bits.reg_offset.map(_ := DontCare)
   // io.vecstout.bits.elemIdx.map(_ := sx_last_in.elemIdx)
   // io.vecstout.bits.elemIdxInsideVd.map(_ := DontCare)
diff --git a/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala b/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
index f30afeb805e..7ef2ae98e4e 100644
--- a/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
+++ b/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala
@@ -24,6 +24,7 @@ import utility._
 import xiangshan._
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.Bundles._
+import xiangshan.ExceptionNO._
 import xiangshan.mem._
 import xiangshan.backend.fu.FuType
 import xiangshan.backend.fu.FuConfig._
@@ -40,6 +41,7 @@ class MBufferBundle(implicit p: Parameters) extends VLSUBundle{
   val sourceType       = VSFQFeedbackType()
   val flushState       = Bool()
   val vdIdx            = UInt(3.W)
+  val elemIdx          = UInt(elemIdxBits.W) // element index
   // for exception
   val vstart           = UInt(elemIdxBits.W)
   val vl               = UInt(elemIdxBits.W)
@@ -76,9 +78,11 @@ abstract class BaseVMergeBuffer(isVStore: Boolean=false)(implicit p: Parameters)
     sink.sourceType   := 0.U.asTypeOf(VSFQFeedbackType())
     sink.flushState   := false.B
     sink.vdIdx        := source.vdIdx
+    sink.elemIdx      := Fill(elemIdxBits, 1.U)
     sink.fof          := source.fof
     sink.vlmax        := source.vlmax
     sink.vl           := source.uop.vpu.vl
+    sink.vaddr        := source.vaddr
     sink.vstart       := 0.U
   }
   def DeqConnect(source: MBufferBundle): MemExuOutput = {
@@ -168,6 +172,7 @@ abstract class BaseVMergeBuffer(isVStore: Boolean=false)(implicit p: Parameters)
   freeList.io.free := freeMaskVec.asUInt
   //pipelineWriteback
   // handle the situation where multiple ports are going to write the same uop queue entry
+  // select the oldest exception and count the flownum of the pipeline writeback.
   val mergePortMatrix        = Wire(Vec(pipeWidth, Vec(pipeWidth, Bool())))
   val mergedByPrevPortVec    = Wire(Vec(pipeWidth, Bool()))
   (0 until pipeWidth).map{case i => (0 until pipeWidth).map{case j =>
@@ -200,7 +205,12 @@ abstract class BaseVMergeBuffer(isVStore: Boolean=false)(implicit p: Parameters)
         Mux(sel(0) < sel(1),
             res(0), res(1)),
         Mux(valid(0) && !valid(1), res(0), res(1)))
-      (Seq(oldest.valid), Seq(oldest.bits), Seq(0.U))
+
+      val oldidx = Mux(valid(0) && valid(1),
+        Mux(sel(0) < sel(1),
+          sel(0), sel(1)),
+        Mux(valid(0) && !valid(1), sel(0), sel(1)))
+      (Seq(oldest.valid), Seq(oldest.bits), Seq(oldidx))
     } else {
       val left  = selectOldest(valid.take(valid.length / 2), bits.take(bits.length / 2), sel.take(sel.length / 2))
       val right = selectOldest(valid.takeRight(valid.length - (valid.length / 2)), bits.takeRight(bits.length - (bits.length / 2)), sel.takeRight(sel.length - (sel.length / 2)))
@@ -209,15 +219,15 @@ abstract class BaseVMergeBuffer(isVStore: Boolean=false)(implicit p: Parameters)
   }
 
   val pipeValid        = io.fromPipeline.map(_.valid)
-  val pipeBits         = io.fromPipeline.map(x => x.bits)
+  val pipeBits         = io.fromPipeline.map(_.bits)
   val wbElemIdx        = pipeBits.map(_.elemIdx)
   val wbMbIndex        = pipeBits.map(_.mBIndex)
   val wbElemIdxInField = wbElemIdx.zip(wbMbIndex).map(x => x._1 & (entries(x._2).vlmax - 1.U))
 
   val portHasExcp       = pipeBits.zip(mergePortMatrix).map{case (port, v) =>
     (0 until pipeWidth).map{case i =>
-      val pipeHasExcep = ExceptionNO.selectByFu(io.fromPipeline(i).bits.exceptionVec, fuCfg).asUInt.orR
-      (v(i) && pipeHasExcep && io.fromPipeline(i).bits.mask.orR) // this port have exception or merged port have exception
+      val pipeHasExcep = ExceptionNO.selectByFu(port.exceptionVec, fuCfg).asUInt.orR
+      (v(i) && ((pipeHasExcep && io.fromPipeline(i).bits.mask.orR) || TriggerAction.isDmode(port.trigger))) // this port have exception or merged port have exception
     }.reduce(_ || _)
   }
 
@@ -227,31 +237,40 @@ abstract class BaseVMergeBuffer(isVStore: Boolean=false)(implicit p: Parameters)
     val entryIsUS           = LSUOpType.isAllUS(entry.uop.fuOpType)
     val entryHasException   = ExceptionNO.selectByFu(entry.exceptionVec, fuCfg).asUInt.orR
     val entryExcp           = entryHasException && entry.mask.orR
+    val entryVaddr          = entry.vaddr
+    val entryVstart         = entry.vstart
+    val entryElemIdx        = entry.elemIdx
 
     val sel                    = selectOldest(mergePortMatrix(i), pipeBits, wbElemIdxInField)
     val selPort                = sel._2
     val selElemInfield         = selPort(0).elemIdx & (entries(wbMbIndex(i)).vlmax - 1.U)
     val selExceptionVec        = selPort(0).exceptionVec
+    val selVaddr               = selPort(0).vaddr
+    val selElemIdx             = selPort(0).elemIdx
 
     val isUSFirstUop           = !selPort(0).elemIdx.orR
     // Only the first unaligned uop of unit-stride needs to be offset.
     // When unaligned, the lowest bit of mask is 0.
     //  example: 16'b1111_1111_1111_0000
-    val vaddrOffset            = Mux(entryIsUS && isUSFirstUop, genVFirstUnmask(selPort(0).mask).asUInt, 0.U)
-    val vaddr                  = selPort(0).vaddr +  vaddrOffset
+    val firstUnmask            = genVFirstUnmask(selPort(0).mask).asUInt
+    val vaddrOffset            = Mux(entryIsUS, firstUnmask, 0.U)
+    val vaddr                  = selVaddr + vaddrOffset
+    val vstart                 = Mux(entryIsUS, selPort(0).vstart, selElemInfield)
 
     // select oldest port to raise exception
-    when((((entries(wbMbIndex(i)).vstart >= selElemInfield) && entryExcp && portHasExcp(i)) || (!entryExcp && portHasExcp(i))) && pipewb.valid && !mergedByPrevPortVec(i)){
-      when(!entries(wbMbIndex(i)).fof || selElemInfield === 0.U){
+    when((((entryElemIdx >= selElemIdx) && entryExcp && portHasExcp(i)) || (!entryExcp && portHasExcp(i))) && pipewb.valid && !mergedByPrevPortVec(i)) {
+      entry.uop.trigger     := selPort(0).trigger
+      entry.elemIdx         := selElemIdx
+      when(!entry.fof || vstart === 0.U){
         // For fof loads, if element 0 raises an exception, vl is not modified, and the trap is taken.
-        entries(wbMbIndex(i)).vstart       := selElemInfield
-        entries(wbMbIndex(i)).exceptionVec := ExceptionNO.selectByFu(selExceptionVec, fuCfg)
-        entries(wbMbIndex(i)).vaddr        := vaddr
-        entries(wbMbIndex(i)).vaNeedExt    := selPort(0).vaNeedExt
-        entries(wbMbIndex(i)).gpaddr       := selPort(0).gpaddr
-        entries(wbMbIndex(i)).isForVSnonLeafPTE := selPort(0).isForVSnonLeafPTE
+        entry.vstart       := vstart
+        entry.exceptionVec := ExceptionNO.selectByFu(selExceptionVec, fuCfg)
+        entry.vaddr        := vaddr
+        entry.vaNeedExt    := selPort(0).vaNeedExt
+        entry.gpaddr       := selPort(0).gpaddr
+        entry.isForVSnonLeafPTE := selPort(0).isForVSnonLeafPTE
       }.otherwise{
-        entries(wbMbIndex(i)).vl           := selElemInfield
+        entry.vl           := vstart
       }
     }
   }
@@ -363,6 +382,14 @@ class VLMergeBufferImp(implicit p: Parameters) extends BaseVMergeBuffer(isVStore
   val wbIndexReg        = Wire(Vec(pipeWidth, UInt(vlmBindexBits.W)))
   val mergeDataReg      = Wire(Vec(pipeWidth, UInt(VLEN.W)))
 
+  val maskWithexceptionMask = io.fromPipeline.map{ x=>
+    Mux(
+      TriggerAction.isExp(x.bits.trigger) || TriggerAction.isDmode(x.bits.trigger),
+      ~x.bits.vecTriggerMask,
+      Fill(x.bits.mask.getWidth, !ExceptionNO.selectByFuAndUnSelect(x.bits.exceptionVec, fuCfg, Seq(breakPoint)).asUInt.orR)
+    ).asUInt & x.bits.mask
+  }
+
   for((pipewb, i) <- io.fromPipeline.zipWithIndex){
     /** step0 **/
     val wbIndex = pipewb.bits.mBIndex
@@ -390,7 +417,7 @@ class VLMergeBufferImp(implicit p: Parameters) extends BaseVMergeBuffer(isVStore
      */
     val (brodenMergeData, brodenMergeMask)     = mergeDataByIndex(
       data    = io.fromPipeline.map(_.bits.vecdata.get).drop(i),
-      mask    = io.fromPipeline.map(_.bits.mask).drop(i),
+      mask    = maskWithexceptionMask.drop(i),
       index   = io.fromPipeline(i).bits.elemIdxInsideVd.get,
       valids  = mergePortMatrix(i).drop(i)
     )
diff --git a/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala b/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala
index 60a4914c5d5..2cfa0b15c91 100644
--- a/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala
+++ b/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala
@@ -25,7 +25,7 @@ import xiangshan._
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.Bundles._
 import xiangshan.mem._
-import xiangshan.backend.fu.FuType
+import xiangshan.backend.fu.{FuType, PMPRespBundle}
 import freechips.rocketchip.diplomacy.BufferParams
 import xiangshan.cache.mmu._
 import xiangshan.cache._
@@ -34,6 +34,7 @@ import xiangshan.backend.fu.util.SdtrigExt
 import xiangshan.ExceptionNO._
 import xiangshan.backend.fu.vector.Bundles.VConfig
 import xiangshan.backend.datapath.NewPipelineConnect
+import xiangshan.backend.fu.NewCSR._
 import xiangshan.backend.fu.vector.Utils.VecDataToMaskDataVec
 
 class VSegmentBundle(implicit p: Parameters) extends VLSUBundle
@@ -208,6 +209,12 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
   // sbuffer write interface
   val sbufferOut                      = Wire(Decoupled(new DCacheWordReqWithVaddrAndPfFlag))
 
+
+  // segment fof instrction buffer
+  val fofBuffer                       = RegInit(0.U.asTypeOf(new DynInst))
+  val fofBufferValid                  = RegInit(false.B)
+
+
   // Segment instruction's FSM
   /*
   * s_idle: wait request
@@ -222,11 +229,15 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
   * s_send_data: for send write data
   * s_wait_to_sbuffer: Wait for data from the sbufferOut pipelayer to be sent to the sbuffer
   * s_finish:
+  * s_fof_fix_vl: Writeback the uop of the fof instruction to modify vl.
   * */
-  val s_idle :: s_flush_sbuffer_req :: s_wait_flush_sbuffer_resp :: s_tlb_req :: s_wait_tlb_resp :: s_pm ::s_cache_req :: s_cache_resp :: s_latch_and_merge_data :: s_send_data :: s_wait_to_sbuffer :: s_finish :: Nil = Enum(12)
+  val s_idle :: s_flush_sbuffer_req :: s_wait_flush_sbuffer_resp :: s_tlb_req :: s_wait_tlb_resp :: s_pm ::s_cache_req :: s_cache_resp :: s_latch_and_merge_data :: s_send_data :: s_wait_to_sbuffer :: s_finish :: s_fof_fix_vl :: Nil = Enum(13)
   val state             = RegInit(s_idle)
   val stateNext         = WireInit(s_idle)
   val sbufferEmpty      = io.flush_sbuffer.empty
+  val isVSegLoad        = FuType.isVSegLoad(instMicroOp.uop.fuType)
+  val isEnqfof          = io.in.bits.uop.fuOpType === VlduType.vleff && io.in.valid
+  val isEnqFixVlUop     = isEnqfof && io.in.bits.uop.vpu.lastUop
 
   /**
    * state update
@@ -245,7 +256,7 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
     stateNext := Mux(sbufferEmpty, s_tlb_req, s_wait_flush_sbuffer_resp)
 
   }.elsewhen(state === s_tlb_req){
-    stateNext := Mux(segmentActive, s_wait_tlb_resp, Mux(FuType.isVLoad(instMicroOp.uop.fuType), s_latch_and_merge_data, s_send_data))
+    stateNext := Mux(segmentActive, s_wait_tlb_resp, Mux(isVSegLoad, s_latch_and_merge_data, s_send_data))
 
   }.elsewhen(state === s_wait_tlb_resp){
     stateNext := Mux(io.dtlb.resp.fire,
@@ -258,7 +269,7 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
     /* if is vStore, send data to sbuffer, so don't need query dcache */
     stateNext := Mux(exception_pa || exception_va || exception_gpa,
                      s_finish,
-                     Mux(FuType.isVLoad(instMicroOp.uop.fuType), s_cache_req, s_send_data))
+                     Mux(isVSegLoad, s_cache_req, s_send_data))
 
   }.elsewhen(state === s_cache_req){
     stateNext := Mux(io.rdcache.req.fire, s_cache_resp, s_cache_req)
@@ -268,7 +279,7 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
       when(io.rdcache.resp.bits.miss || io.rdcache.s2_bank_conflict) {
         stateNext := s_cache_req
       }.otherwise {
-        stateNext := Mux(FuType.isVLoad(instMicroOp.uop.fuType), s_latch_and_merge_data, s_send_data)
+        stateNext := Mux(isVSegLoad, s_latch_and_merge_data, s_send_data)
       }
     }.otherwise{
       stateNext := s_cache_resp
@@ -298,7 +309,13 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
     stateNext := Mux(io.sbuffer.fire, s_finish, s_wait_to_sbuffer)
 
   }.elsewhen(state === s_finish){ // writeback uop
-    stateNext := Mux(distanceBetween(enqPtr, deqPtr) === 0.U, s_idle, s_finish)
+    stateNext := Mux(
+      distanceBetween(enqPtr, deqPtr) === 0.U,
+      Mux(fofBufferValid, s_fof_fix_vl, s_idle),
+      s_finish
+    )
+  }.elsewhen(state === s_fof_fix_vl){ // writeback uop
+    stateNext := Mux(!fofBufferValid, s_idle, s_fof_fix_vl)
 
   }.otherwise{
     stateNext := s_idle
@@ -322,7 +339,7 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
   val vstart                           = instMicroOp.uop.vpu.vstart
   val srcMask                          = GenFlowMask(Mux(vm, Fill(VLEN, 1.U(1.W)), io.in.bits.src_mask), vstart, vl, true)
   // first uop enqueue, we need to latch microOp of segment instruction
-  when(io.in.fire && !instMicroOpValid){
+  when(io.in.fire && !instMicroOpValid && !isEnqFixVlUop){
     // element number in a vd
     // TODO Rewrite it in a more elegant way.
     val uopFlowNum                    = ZeroExt(GenRealFlowNum(instType, emul, lmul, eew, sew, true), elemIdxBits)
@@ -335,18 +352,19 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
     instMicroOp.uopFlowNum            := uopFlowNum
     instMicroOp.uopFlowNumMask        := GenVlMaxMask(uopFlowNum, elemIdxBits) // for merge data
     instMicroOp.vl                    := io.in.bits.src_vl.asTypeOf(VConfig()).vl
+    instMicroOp.exceptionVl           := io.in.bits.src_vl.asTypeOf(VConfig()).vl
     segmentOffset                     := 0.U
     instMicroOp.isFof                 := (fuOpType === VlduType.vleff) && FuType.isVLoad(fuType)
   }
   // latch data
-  when(io.in.fire){
+  when(io.in.fire && !isEnqFixVlUop){
     data(enqPtr.value)                := io.in.bits.src_vs3
     stride(enqPtr.value)              := io.in.bits.src_stride
     uopq(enqPtr.value).uop            := io.in.bits.uop
   }
 
   // update enqptr, only 1 port
-  when(io.in.fire){
+  when(io.in.fire && !isEnqFixVlUop){
     enqPtr                            := enqPtr + 1.U
   }
 
@@ -390,14 +408,29 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
   io.dtlb.req_kill                    := false.B
 
   val canTriggerException              = segmentIdx === 0.U || !instMicroOp.isFof // only elementIdx = 0 or is not fof can trigger
+
+  val segmentTrigger = Module(new VSegmentTrigger)
+  segmentTrigger.io.fromCsrTrigger.tdataVec             := io.fromCsrTrigger.tdataVec
+  segmentTrigger.io.fromCsrTrigger.tEnableVec           := io.fromCsrTrigger.tEnableVec
+  segmentTrigger.io.fromCsrTrigger.triggerCanRaiseBpExp := io.fromCsrTrigger.triggerCanRaiseBpExp
+  segmentTrigger.io.fromCsrTrigger.debugMode            := io.fromCsrTrigger.debugMode
+  segmentTrigger.io.memType                             := isVSegLoad
+  segmentTrigger.io.fromLoadStore.vaddr                 := latchVaddr
+  segmentTrigger.io.fromLoadStore.isVectorUnitStride    := false.B
+  segmentTrigger.io.fromLoadStore.mask                  := 0.U
+
+  val triggerAction = segmentTrigger.io.toLoadStore.triggerAction
+  val triggerDebugMode = TriggerAction.isDmode(triggerAction)
+  val triggerBreakpoint = TriggerAction.isExp(triggerAction)
+
   // tlb resp
   when(io.dtlb.resp.fire && state === s_wait_tlb_resp){
-      exceptionVec(storePageFault)      := io.dtlb.resp.bits.excp(0).pf.st && canTriggerException
-      exceptionVec(loadPageFault)       := io.dtlb.resp.bits.excp(0).pf.ld && canTriggerException
-      exceptionVec(storeGuestPageFault) := io.dtlb.resp.bits.excp(0).gpf.st && canTriggerException
-      exceptionVec(loadGuestPageFault)  := io.dtlb.resp.bits.excp(0).gpf.ld && canTriggerException
-      exceptionVec(storeAccessFault)    := io.dtlb.resp.bits.excp(0).af.st && canTriggerException
-      exceptionVec(loadAccessFault)     := io.dtlb.resp.bits.excp(0).af.ld && canTriggerException
+      exceptionVec(storePageFault)      := io.dtlb.resp.bits.excp(0).pf.st
+      exceptionVec(loadPageFault)       := io.dtlb.resp.bits.excp(0).pf.ld
+      exceptionVec(storeGuestPageFault) := io.dtlb.resp.bits.excp(0).gpf.st
+      exceptionVec(loadGuestPageFault)  := io.dtlb.resp.bits.excp(0).gpf.ld
+      exceptionVec(storeAccessFault)    := io.dtlb.resp.bits.excp(0).af.st
+      exceptionVec(loadAccessFault)     := io.dtlb.resp.bits.excp(0).af.ld
       when(!io.dtlb.resp.bits.miss){
         instMicroOp.paddr             := io.dtlb.resp.bits.paddr(0)
         instMicroOp.exceptionGpaddr   := io.dtlb.resp.bits.gpaddr(0)
@@ -406,7 +439,8 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
   }
   // pmp
   // NOTE: only handle load/store exception here, if other exception happens, don't send here
-  val pmp = WireInit(io.pmpResp)
+  val exceptionWithPf = exceptionVec(storePageFault) || exceptionVec(loadPageFault) || exceptionVec(storeGuestPageFault) || exceptionVec(loadGuestPageFault)
+  val pmp = (io.pmpResp.asUInt & Fill(io.pmpResp.asUInt.getWidth, !exceptionWithPf)).asTypeOf(new PMPRespBundle())
   when(state === s_pm) {
     val addr_aligned = LookupTree(Mux(isIndexed(issueInstType), issueSew(1, 0), issueEew(1, 0)), List(
       "b00".U   -> true.B,                   //b
@@ -415,30 +449,40 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
       "b11".U   -> (vaddr(2, 0) === 0.U)  //d
     ))
     val missAligned = !addr_aligned
-    exceptionVec(loadAddrMisaligned)  := missAligned && FuType.isVLoad(fuType)  && canTriggerException
-    exceptionVec(storeAddrMisaligned) := missAligned && FuType.isVStore(fuType) && canTriggerException
+    exceptionVec(loadAddrMisaligned)  := missAligned && FuType.isVSegLoad(fuType)  && canTriggerException
+    exceptionVec(storeAddrMisaligned) := missAligned && FuType.isVSegStore(fuType) && canTriggerException
 
     exception_va  := exceptionVec(storePageFault) || exceptionVec(loadPageFault) ||
-      exceptionVec(storeAccessFault) || exceptionVec(loadAccessFault) || (missAligned && canTriggerException)
+                     exceptionVec(storeAccessFault) || exceptionVec(loadAccessFault) ||
+                     exceptionVec(breakPoint) || triggerDebugMode || missAligned
     exception_gpa := exceptionVec(storeGuestPageFault) || exceptionVec(loadGuestPageFault)
-    exception_pa  := (pmp.st || pmp.ld || pmp.mmio) && canTriggerException
+    exception_pa  := pmp.st || pmp.ld || pmp.mmio
 
     instMicroOp.exception_pa  := exception_pa
     instMicroOp.exception_va  := exception_va
     instMicroOp.exception_gpa := exception_gpa
     // update storeAccessFault bit. Currently, we don't support vector MMIO
-    exceptionVec(loadAccessFault)  := (exceptionVec(loadAccessFault) || pmp.ld || pmp.mmio) && canTriggerException
-    exceptionVec(storeAccessFault) := (exceptionVec(storeAccessFault) || pmp.st || pmp.mmio) && canTriggerException
+    exceptionVec(loadAccessFault)  := (exceptionVec(loadAccessFault) || pmp.ld || pmp.mmio)   && FuType.isVSegLoad(fuType)  && canTriggerException
+    exceptionVec(storeAccessFault) := (exceptionVec(storeAccessFault) || pmp.st || pmp.mmio)  && FuType.isVSegStore(fuType) && canTriggerException
+    exceptionVec(breakPoint)       := triggerBreakpoint && canTriggerException
+
+    exceptionVec(storePageFault)      := exceptionVec(storePageFault)      && FuType.isVSegStore(fuType) && canTriggerException
+    exceptionVec(loadPageFault)       := exceptionVec(loadPageFault)       && FuType.isVSegLoad(fuType)  && canTriggerException
+    exceptionVec(storeGuestPageFault) := exceptionVec(storeGuestPageFault) && FuType.isVSegStore(fuType) && canTriggerException
+    exceptionVec(loadGuestPageFault)  := exceptionVec(loadGuestPageFault)  && FuType.isVSegLoad(fuType)  && canTriggerException
 
     when(exception_va || exception_gpa || exception_pa) {
       when(canTriggerException) {
         instMicroOp.exceptionVaddr  := vaddr
-        instMicroOp.exceptionVl     := segmentIdx // for exception
         instMicroOp.exceptionVstart := segmentIdx // for exception
       }.otherwise {
         instMicroOp.exceptionVl     := segmentIdx
       }
     }
+
+    when(exceptionVec(breakPoint) || triggerDebugMode) {
+      instMicroOp.uop.trigger := triggerAction
+    }
   }
 
   /**
@@ -615,6 +659,22 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
     deqPtr := deqPtr + 1.U
   }
 
+
+  /*************************************************************************
+   *                            fof logic
+   *************************************************************************/
+
+  //Enq
+  when(isEnqFixVlUop && !fofBufferValid) { fofBuffer := io.in.bits.uop }
+  when(isEnqFixVlUop && !fofBufferValid) { fofBufferValid := true.B }
+
+  //Deq
+  val fofFixVlValid                    = state === s_fof_fix_vl && fofBufferValid
+
+  when(fofFixVlValid) { fofBuffer      := 0.U.asTypeOf(new DynInst) }
+  when(fofFixVlValid) { fofBufferValid := false.B }
+
+
   /*************************************************************************
    *                            dequeue logic
    *************************************************************************/
@@ -629,21 +689,30 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
   }
   // writeback to backend
   val writebackOut                     = WireInit(io.uopwriteback.bits)
-  val writebackValid                   = (state === s_finish) && !isEmpty(enqPtr, deqPtr)
-  writebackOut.uop                    := uopq(deqPtr.value).uop
-  writebackOut.uop.vpu                := instMicroOp.uop.vpu
-  writebackOut.uop.exceptionVec       := instMicroOp.uop.exceptionVec
-  writebackOut.mask.get               := instMicroOp.mask
-  writebackOut.data                   := data(deqPtr.value)
-  writebackOut.vdIdx.get              := vdIdxInField
-  writebackOut.uop.vpu.vl             := instMicroOp.vl
-  writebackOut.uop.vpu.vstart         := instMicroOp.vstart
-  writebackOut.uop.vpu.vmask          := maskUsed
-  writebackOut.uop.vpu.vuopIdx        := uopq(deqPtr.value).uop.vpu.vuopIdx
-  writebackOut.debug                  := DontCare
-  writebackOut.vdIdxInField.get       := vdIdxInField
-  writebackOut.uop.robIdx             := instMicroOp.uop.robIdx
-  writebackOut.uop.fuOpType           := instMicroOp.uop.fuOpType
+  val writebackValid                   = (state === s_finish) && !isEmpty(enqPtr, deqPtr) || fofFixVlValid
+
+  when(fofFixVlValid) {
+    writebackOut.uop                    := fofBuffer
+    writebackOut.uop.vpu.vl             := instMicroOp.exceptionVl
+    writebackOut.data                   := instMicroOp.exceptionVl
+    writebackOut.mask.get               := Fill(VLEN, 1.U)
+    writebackOut.uop.vpu.vmask          := Fill(VLEN, 1.U)
+  }.otherwise{
+    writebackOut.uop                    := uopq(deqPtr.value).uop
+    writebackOut.uop.vpu                := instMicroOp.uop.vpu
+    writebackOut.uop.exceptionVec       := instMicroOp.uop.exceptionVec
+    writebackOut.mask.get               := instMicroOp.mask
+    writebackOut.data                   := data(deqPtr.value)
+    writebackOut.vdIdx.get              := vdIdxInField
+    writebackOut.uop.vpu.vl             := instMicroOp.vl
+    writebackOut.uop.vpu.vstart         := Mux(instMicroOp.uop.exceptionVec.asUInt.orR, instMicroOp.exceptionVstart, instMicroOp.vstart)
+    writebackOut.uop.vpu.vmask          := maskUsed
+    writebackOut.uop.vpu.vuopIdx        := uopq(deqPtr.value).uop.vpu.vuopIdx
+    writebackOut.debug                  := DontCare
+    writebackOut.vdIdxInField.get       := vdIdxInField
+    writebackOut.uop.robIdx             := instMicroOp.uop.robIdx
+    writebackOut.uop.fuOpType           := instMicroOp.uop.fuOpType
+  }
 
   io.uopwriteback.valid               := RegNext(writebackValid)
   io.uopwriteback.bits                := RegEnable(writebackOut, writebackValid)
diff --git a/src/main/scala/xiangshan/mem/vector/VSplit.scala b/src/main/scala/xiangshan/mem/vector/VSplit.scala
index c33e9d52f36..acc611af1d4 100644
--- a/src/main/scala/xiangshan/mem/vector/VSplit.scala
+++ b/src/main/scala/xiangshan/mem/vector/VSplit.scala
@@ -58,7 +58,7 @@ class VSplitPipeline(isVStore: Boolean = false)(implicit p: Parameters) extends
   val s0_nf = Mux(us_whole_reg(s0_fuOpType), 0.U, s0_uop.vpu.nf)
   val s0_vm = s0_uop.vpu.vm
   val s0_emul = Mux(us_whole_reg(s0_fuOpType) ,GenUSWholeEmul(s0_uop.vpu.nf), Mux(us_mask(s0_fuOpType), 0.U(mulBits.W), EewLog2(s0_eew) - s0_sew + s0_lmul))
-  val s0_preIsSplit = !(isUnitStride(s0_mop) && !us_fof(s0_fuOpType))
+  val s0_preIsSplit = !isUnitStride(s0_mop)
   val s0_nfield        = s0_nf +& 1.U
 
   val s0_valid         = Wire(Bool())
@@ -146,6 +146,7 @@ class VSplitPipeline(isVStore: Boolean = false)(implicit p: Parameters) extends
     x.uop.numUops := numUops
     x.uop.lastUop := (uopIdx +& 1.U) === numUops
     x.uop.vpu.nf  := s0_nf
+    x.rawNf := io.in.bits.uop.vpu.nf
     x.flowMask := flowMask
     x.indexedSrcMask := indexedSrcMask // Only vector indexed instructions uses it
     x.indexedSplitOffset := indexedSplitOffset
@@ -230,8 +231,9 @@ class VSplitPipeline(isVStore: Boolean = false)(implicit p: Parameters) extends
   io.toMergeBuffer.req.bits.flowNum      := activeNum
   io.toMergeBuffer.req.bits.data         := s1_in.data
   io.toMergeBuffer.req.bits.uop          := s1_in.uop
+  io.toMergeBuffer.req.bits.uop.vpu.nf   := s1_in.rawNf
   io.toMergeBuffer.req.bits.mask         := s1_mask
-  io.toMergeBuffer.req.bits.vaddr        := DontCare
+  io.toMergeBuffer.req.bits.vaddr        := s1_in.baseAddr
   io.toMergeBuffer.req.bits.vdIdx        := s1_vdIdx  //TODO vdIdxReg should no longer be useful, don't delete it for now
   io.toMergeBuffer.req.bits.fof          := s1_in.fof
   io.toMergeBuffer.req.bits.vlmax        := s1_in.vlmax
@@ -253,6 +255,7 @@ class VSplitPipeline(isVStore: Boolean = false)(implicit p: Parameters) extends
   io.out.bits.usLowBitsAddr := usLowBitsAddr
   io.out.bits.usAligned128  := usAligned128
   io.out.bits.usMask        := usMask
+  io.out.bits.uop.vpu.nf    := s1_in.rawNf
 
   XSPerfAccumulate("split_out",     io.out.fire)
   XSPerfAccumulate("pipe_block",    io.out.valid && !io.out.ready)
@@ -366,6 +369,7 @@ abstract class VSplitBuffer(isVStore: Boolean = false)(implicit p: Parameters) e
     x.uop                   := issueUop
     x.uop.exceptionVec      := ExceptionNO.selectByFu(issueUop.exceptionVec, fuCfg)
     x.vaddr                 := Mux(!issuePreIsSplit, usSplitVaddr, vaddr)
+    x.basevaddr             := issueBaseAddr
     x.alignedType           := issueAlignedType
     x.isvec                 := true.B
     x.mask                  := Mux(!issuePreIsSplit, usSplitMask, mask)
diff --git a/src/main/scala/xiangshan/mem/vector/VecBundle.scala b/src/main/scala/xiangshan/mem/vector/VecBundle.scala
index 15cb4d0505c..3b24de10265 100644
--- a/src/main/scala/xiangshan/mem/vector/VecBundle.scala
+++ b/src/main/scala/xiangshan/mem/vector/VecBundle.scala
@@ -23,9 +23,10 @@ import utils._
 import utility._
 import xiangshan._
 import xiangshan.backend.Bundles._
+import xiangshan.backend.fu.NewCSR.CsrTriggerBundle
 import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.fu.PMPRespBundle
-import xiangshan.backend.fu.vector.Bundles.VEew
+import xiangshan.backend.fu.vector.Bundles._
 import xiangshan.cache.mmu.{TlbCmd, TlbRequestIO}
 import xiangshan.cache._
 
@@ -56,6 +57,9 @@ class VLSBundle(isVStore: Boolean=false)(implicit p: Parameters) extends VLSUBun
   val vd_last_uop         = Bool()
   val vd_first_uop        = Bool()
 
+  // Because the back-end needs to handle exceptions, it is necessary to retain the original NF.
+  // So we choose to pass the original value in the pipeline and override it when out.
+  val rawNf                = Nf()
   val indexedSrcMask     = UInt(VLENB.W)
   val indexedSplitOffset  = UInt(flowIdxBits.W)
   // Inst's uop
@@ -104,6 +108,7 @@ class VecPipelineFeedbackIO(isVStore: Boolean=false) (implicit p: Parameters) ex
   val isvec                = Bool()
   val flushState           = Bool()
   val sourceType           = VSFQFeedbackType()
+  val trigger              = TriggerAction()
   //val dataInvalidSqIdx = new SqPtr
   //val paddr                = UInt(PAddrBits.W)
   val mmio                 = Bool()
@@ -113,6 +118,9 @@ class VecPipelineFeedbackIO(isVStore: Boolean=false) (implicit p: Parameters) ex
   val vaNeedExt          = Bool()
   val gpaddr               = UInt(XLEN.W)
   val isForVSnonLeafPTE    = Bool()
+  val vstart               = UInt(elemIdxBits.W)
+  val vecTriggerMask       = UInt((VLEN/8).W)
+
   //val vec                  = new OnlyVecExuOutput
    // feedback
   val vecFeedback          = Bool()
@@ -129,6 +137,7 @@ class VecPipelineFeedbackIO(isVStore: Boolean=false) (implicit p: Parameters) ex
 
 class VecPipeBundle(isVStore: Boolean=false)(implicit p: Parameters) extends VLSUBundle {
   val vaddr               = UInt(XLEN.W)
+  val basevaddr           = UInt(VAddrBits.W)
   val mask                = UInt(VLENB.W)
   val isvec               = Bool()
   val uop_unit_stride_fof = Bool()
@@ -252,4 +261,14 @@ class VSegmentUnitIO(implicit p: Parameters) extends VLSUBundle{
   val feedback            = ValidIO(new RSFeedback(isVector = true))
   val redirect            = Flipped(ValidIO(new Redirect))
   val exceptionInfo       = ValidIO(new FeedbackToLsqIO)
+  //trigger
+  val fromCsrTrigger      = Input(new CsrTriggerBundle)
+}
+
+class VfofDataBuffIO(implicit p: Parameters) extends VLSUBundle{
+  val redirect            = Flipped(ValidIO(new Redirect))
+  val in                  = Vec(VecLoadPipelineWidth, Flipped(Decoupled(new MemExuInput(isVector=true))))
+  val mergeUopWriteback   = Vec(VLUopWritebackWidth, Flipped(DecoupledIO(new MemExuOutput(isVector=true))))
+
+  val uopWriteback        = DecoupledIO(new MemExuOutput(isVector = true))
 }
\ No newline at end of file
diff --git a/src/main/scala/xiangshan/mem/vector/VecCommon.scala b/src/main/scala/xiangshan/mem/vector/VecCommon.scala
index 1fd56c5abd3..b6daccea93d 100644
--- a/src/main/scala/xiangshan/mem/vector/VecCommon.scala
+++ b/src/main/scala/xiangshan/mem/vector/VecCommon.scala
@@ -227,6 +227,9 @@ class OnlyVecExuOutput(implicit p: Parameters) extends VLSUBundle {
   val is_first_ele = Bool()
   val elemIdx = UInt(elemIdxBits.W) // element index
   val elemIdxInsideVd = UInt(elemIdxBits.W) // element index in scope of vd
+  val trigger = TriggerAction()
+  val vstart         = UInt(elemIdxBits.W)
+  val vecTriggerMask = UInt((VLEN/8).W)
   // val uopQueuePtr = new VluopPtr
   // val flowPtr = new VlflowPtr
 }
@@ -293,6 +296,7 @@ class VecMemExuOutput(isVector: Boolean = false)(implicit p: Parameters) extends
   val vaNeedExt   = Bool()
   val gpaddr      = UInt(GPAddrBits.W)
   val isForVSnonLeafPTE = Bool()
+  val vecTriggerMask = UInt((VLEN/8).W)
 }
 
 object MulNum {
@@ -806,10 +810,10 @@ object genVUopOffset extends VLSUConstants {
   def apply(instType: UInt, isfof: Bool, uopidx: UInt, nf: UInt, eew: UInt, stride: UInt, alignedType: UInt): UInt = {
     val uopInsidefield = (uopidx >> nf).asUInt // when nf == 0, is uopidx
 
-    val fofVUopOffset = (LookupTree(instType,List(
-      "b000".U -> ( genVStride(uopInsidefield, stride) << (log2Up(VLENB).U - eew)   ) , // unit-stride fof
-      "b100".U -> ( genVStride(uopInsidefield, stride) << (log2Up(VLENB).U - eew)   ) , // segment unit-stride fof
-    ))).asUInt
+//    val fofVUopOffset = (LookupTree(instType,List(
+//      "b000".U -> ( genVStride(uopInsidefield, stride) << (log2Up(VLENB).U - eew)   ) , // unit-stride fof
+//      "b100".U -> ( genVStride(uopInsidefield, stride) << (log2Up(VLENB).U - eew)   ) , // segment unit-stride fof
+//    ))).asUInt
 
     val otherVUopOffset = (LookupTree(instType,List(
       "b000".U -> ( uopInsidefield << alignedType                                   ) , // unit-stride
@@ -822,7 +826,8 @@ object genVUopOffset extends VLSUConstants {
       "b111".U -> ( 0.U                                                             )   // segment indexed-ordered
     ))).asUInt
 
-    Mux(isfof, fofVUopOffset, otherVUopOffset)
+//    Mux(isfof, fofVUopOffset, otherVUopOffset)
+    otherVUopOffset
   }
 }
 
diff --git a/src/main/scala/xiangshan/mem/vector/VfofBuffer.scala b/src/main/scala/xiangshan/mem/vector/VfofBuffer.scala
new file mode 100644
index 00000000000..64eecb07792
--- /dev/null
+++ b/src/main/scala/xiangshan/mem/vector/VfofBuffer.scala
@@ -0,0 +1,131 @@
+/***************************************************************************************
+ * Copyright (c) 2020-2021 Institute of Computing Technology, Chinese Academy of Sciences
+ * Copyright (c) 2020-2021 Peng Cheng Laboratory
+ *
+ * XiangShan is licensed under Mulan PSL v2.
+ * You can use this software according to the terms and conditions of the Mulan PSL v2.
+ * You may obtain a copy of Mulan PSL v2 at:
+ *          http://license.coscl.org.cn/MulanPSL2
+ *
+ * THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
+ * EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
+ * MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
+ *
+ * See the Mulan PSL v2 for more details.
+ ***************************************************************************************/
+
+package xiangshan.mem
+
+import org.chipsalliance.cde.config.Parameters
+import chisel3._
+import chisel3.util._
+import utils._
+import utility._
+import xiangshan._
+import xiangshan.backend.rob.RobPtr
+import xiangshan.backend.Bundles._
+import xiangshan.mem._
+import xiangshan.backend.fu.vector.Bundles._
+
+
+class VfofDataBundle(implicit p: Parameters) extends VLSUBundle{
+  val uop              = new DynInst
+  val vl               = UInt(elemIdxBits.W)
+  val vuopIdx          = UopIdx()
+}
+
+
+class VfofBuffer(implicit p: Parameters) extends VLSUModule{
+  val io = IO(new VfofDataBuffIO())
+  
+  val entries = RegInit(0.U.asTypeOf(new VfofDataBundle()))
+  val valid   = RegInit(false.B)
+
+  val entriesIsFixVl = entries.uop.vpu.lastUop && entries.uop.vpu.isVleff
+
+  //Enq
+  io.in.map(_.ready := true.B)
+  val enqIsfof = io.in.map { x =>
+    x.valid && x.bits.uop.vpu.isVleff
+  }
+
+  val enqValid = enqIsfof.reduce(_ || _)
+  val enqBits  = ParallelPriorityMux(enqIsfof, io.in.map(_.bits))
+  val enqNeedCancel = enqBits.uop.robIdx.needFlush(io.redirect)
+  val enqIsFixVl = enqBits.uop.vpu.isVleff && enqBits.uop.vpu.lastUop
+
+  XSError(entries.uop.robIdx.value =/= enqBits.uop.robIdx.value && valid && enqValid, "There should be no new fof instrction coming in\n")
+  XSError(entriesIsFixVl && valid && enqValid, "There should not new uop enqueue\n")
+
+  when(enqValid && !enqNeedCancel) {
+    when(!valid){
+      entries.uop     := enqBits.uop
+      entries.vl      := 0.U
+      entries.vuopIdx := 0.U
+    }.elsewhen(valid && enqIsFixVl){
+      entries.uop     := enqBits.uop
+    }
+  }
+
+  //Control Signal
+  val needRedirect = entries.uop.robIdx.needFlush(io.redirect)
+
+  when(enqValid && !enqNeedCancel) {
+    valid := true.B  //Enq
+  }.elsewhen(needRedirect) {
+    valid := false.B //Redirect
+  }.elsewhen(io.uopWriteback.fire) {
+    valid := false.B //Deq
+  }
+
+  //Gather writeback information
+  val wbIsfof = io.mergeUopWriteback.map{ x => x.valid && x.bits.uop.robIdx.value === entries.uop.robIdx.value }
+
+  def getOldest(valid: Seq[Bool], bits: Seq[DynInst]): DynInst = {
+    def getOldest_recursion[T <: Data](valid: Seq[Bool], bits: Seq[DynInst]): (Seq[Bool], Seq[DynInst]) = {
+      assert(valid.length == bits.length)
+      if (valid.length == 1) {
+        (valid, bits)
+      } else if (valid.length == 2) {
+        val res = Seq.fill(2)(Wire(ValidIO(chiselTypeOf(bits(0)))))
+        for (i <- res.indices) {
+          res(i).valid := valid(i)
+          res(i).bits := bits(i)
+        }
+        val oldest = Mux(
+          !valid(1) || (bits(1).vpu.vuopIdx > bits(0).vpu.vuopIdx),
+          res(0),
+          res(1)
+        )
+        (Seq(oldest.valid), Seq(oldest.bits))
+      } else {
+        val left = getOldest_recursion(valid.take(valid.length / 2), bits.take(valid.length / 2))
+        val right = getOldest_recursion(valid.drop(valid.length / 2), bits.drop(valid.length / 2))
+        getOldest_recursion(left._1 ++ right._1, left._2 ++ right._2)
+      }
+    }
+    getOldest_recursion(valid, bits)._2.head
+  }
+
+  //Update uop vl
+  io.mergeUopWriteback.map{_.ready := true.B}
+  val wbUpdateBits  = getOldest(wbIsfof, io.mergeUopWriteback.map(_.bits.uop))
+  val wbUpdateValid = wbIsfof.reduce(_ || _) && (wbUpdateBits.vpu.vuopIdx <= entries.vuopIdx) && valid && !needRedirect
+
+  when(wbUpdateValid) {
+    entries.vl       := wbUpdateBits.vpu.vl
+    entries.vuopIdx  := wbUpdateBits.vpu.vuopIdx
+  }
+
+  //Deq
+  io.uopWriteback.bits               := 0.U.asTypeOf(new MemExuOutput(isVector = true))
+  io.uopWriteback.bits.uop           := entries.uop
+  io.uopWriteback.bits.data          := entries.vl
+  io.uopWriteback.bits.uop.vpu.vl    := entries.vl
+  io.uopWriteback.bits.mask.get      := Fill(VLEN, 1.U)
+  io.uopWriteback.bits.uop.vpu.vmask := Fill(VLEN, 1.U)
+  io.uopWriteback.valid              := valid && entries.uop.vpu.lastUop && entries.uop.vpu.isVleff && !needRedirect
+
+  when(io.uopWriteback.fire) { valid   := false.B }
+
+}
diff --git a/src/main/scala/xiangshan/package.scala b/src/main/scala/xiangshan/package.scala
index 843d220eabf..2850c5bee9b 100644
--- a/src/main/scala/xiangshan/package.scala
+++ b/src/main/scala/xiangshan/package.scala
@@ -618,7 +618,7 @@ package object xiangshan {
 
     def getVecLSMop(fuOpType: UInt): UInt = fuOpType(6, 5)
 
-    def isAllUS  (fuOpType: UInt): Bool = fuOpType(6, 5) === "b00".U && !fuOpType(4) && (fuOpType(8) ^ fuOpType(7))// Unit-Stride Whole Masked
+    def isAllUS  (fuOpType: UInt): Bool = fuOpType(6, 5) === "b00".U && (fuOpType(8) ^ fuOpType(7))// Unit-Stride Whole Masked
     def isUStride(fuOpType: UInt): Bool = fuOpType(6, 0) === "b00_00000".U && (fuOpType(8) ^ fuOpType(7))
     def isWhole  (fuOpType: UInt): Bool = fuOpType(6, 5) === "b00".U && fuOpType(4, 0) === "b01000".U && (fuOpType(8) ^ fuOpType(7))
     def isMasked (fuOpType: UInt): Bool = fuOpType(6, 5) === "b00".U && fuOpType(4, 0) === "b01011".U && (fuOpType(8) ^ fuOpType(7))
@@ -778,6 +778,7 @@ package object xiangshan {
     def VEC_US_LDST      = "b110001".U // vector unit-strided load/store
     def VEC_S_LDST       = "b110010".U // vector strided load/store
     def VEC_I_LDST       = "b110011".U // vector indexed load/store
+    def VEC_US_FF_LD     = "b110100".U // vector unit-stride fault-only-first load
     def VEC_VFV          = "b111000".U // VEC_VFV
     def VEC_VFW          = "b111001".U // VEC_VFW
     def VEC_WFW          = "b111010".U // VEC_WVW
@@ -895,10 +896,18 @@ package object xiangshan {
       select.foreach(i => new_vec(i) := vec(i))
       new_vec
     }
+    def partialSelect(vec: Vec[Bool], select: Seq[Int], unSelect: Seq[Int]): Vec[Bool] = {
+      val new_vec = Wire(ExceptionVec())
+      new_vec.foreach(_ := false.B)
+      select.diff(unSelect).foreach(i => new_vec(i) := vec(i))
+      new_vec
+    }
     def selectFrontend(vec: Vec[Bool]): Vec[Bool] = partialSelect(vec, frontendSet)
     def selectAll(vec: Vec[Bool]): Vec[Bool] = partialSelect(vec, ExceptionNO.all)
     def selectByFu(vec:Vec[Bool], fuConfig: FuConfig): Vec[Bool] =
       partialSelect(vec, fuConfig.exceptionOut)
+    def selectByFuAndUnSelect(vec:Vec[Bool], fuConfig: FuConfig, unSelect: Seq[Int]): Vec[Bool] =
+      partialSelect(vec, fuConfig.exceptionOut, unSelect)
   }
 
   object TopDownCounters extends Enumeration {
```
