# Commit Log
- Issue: #6556
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6556
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6556
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6556
- Changed files: 21
- Additions: 236
- Deletions: 175

## Files
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/ctrlblock/MemCtrl.scala`
- `src/main/scala/xiangshan/backend/dispatch/Dispatch.scala`
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`
- `src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala`
- `src/main/scala/xiangshan/mem/Bundles.scala`
- `src/main/scala/xiangshan/mem/lsqueue/FreeList.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LSQBundle.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala`
- `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala`
- `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`
- `src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala`
- `src/main/scala/xiangshan/mem/mdp/StoreSet.scala`
- `src/main/scala/xiangshan/mem/pipeline/Bundles.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`
- `src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index f5867168e3a..8f45402d31b 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -98,7 +98,7 @@ class CtrlFlow(implicit p: Parameters) extends XSBundle {
   val predTaken  = Bool()
   val crossPageIPFFix = Bool()
   val storeSetHit = Bool() // inst has been allocated an store set
-  val waitForRobIdx = new RobPtr // store set predicted previous store robIdx
+  val waitSqIdx = new SqPtr // store set predicted previous store sqIdx
   // Load wait is needed
   // load inst will not be executed until former store (predicted by mdp) addr calcuated
   val loadWaitBit = Bool()
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index 34acfadc2e9..31c2d115f3c 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -529,7 +529,7 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
     val enableMdp = Constantin.createRecord("EnableMdp", true)
     sink.bits.pc.foreach(_ := source.bits.data.pc.get + (source.bits.ctrl.ftqOffset.get << instOffsetBits))
     sink.bits.loadWaitBit.foreach(_ := Mux(enableMdp, source.bits.loadWaitBit.get, false.B))
-    sink.bits.waitForRobIdx.foreach(_ := Mux(enableMdp, source.bits.waitForRobIdx.get, 0.U.asTypeOf(new RobPtr)))
+    sink.bits.waitSqIdx.foreach(_ := Mux(enableMdp, source.bits.waitSqIdx.get, 0.U.asTypeOf(new SqPtr)))
     sink.bits.storeSetHit.foreach(_ := Mux(enableMdp, source.bits.storeSetHit.get, false.B))
     sink.bits.loadWaitStrict.foreach(_ := Mux(enableMdp, source.bits.loadWaitStrict.get, false.B))
     sink.bits.ssid.foreach(_ := Mux(enableMdp, source.bits.ssid.get, 0.U(SSIDWidth.W)))
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 1370911b5ed..2c041cf4e2f 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -412,7 +412,7 @@ object Bundles {
     val rasAction = BranchAttribute.RasAction()
     // for mdp
     val storeSetHit = Bool()
-    val waitForRobIdx = new RobPtr
+    val waitSqIdx = new SqPtr
     val loadWaitBit = Bool()
     val loadWaitStrict = Bool()
     val ssid = UInt(SSIDWidth.W)
@@ -478,7 +478,7 @@ object Bundles {
     val rasAction = Option.when(params.needRasAction)(BranchAttribute.RasAction())
     // for mdp
     val storeSetHit       = Option.when(params.isLdAddrIQ || params.isStAddrIQ)(Bool())
-    val waitForRobIdx     = Option.when(params.isLdAddrIQ)(new RobPtr)
+    val waitSqIdx         = Option.when(params.isLdAddrIQ)(new SqPtr)
     val loadWaitBit       = Option.when(params.isLdAddrIQ)(Bool())
     val loadWaitStrict    = Option.when(params.isLdAddrIQ)(Bool())
     val ssid              = Option.when(params.isLdAddrIQ || params.isStAddrIQ)(UInt(SSIDWidth.W))
@@ -518,7 +518,7 @@ object Bundles {
     val rasAction = Option.when(params.needRasAction)(BranchAttribute.RasAction())
     // for mdp
     val storeSetHit    = Option.when(params.isLdAddrIQ || params.isStAddrIQ)(Bool())
-    val waitForRobIdx  = Option.when(params.isLdAddrIQ)(new RobPtr)
+    val waitSqIdx      = Option.when(params.isLdAddrIQ)(new SqPtr)
     val loadWaitBit    = Option.when(params.isLdAddrIQ)(Bool())
     val loadWaitStrict = Option.when(params.isLdAddrIQ)(Bool())
     val ssid           = Option.when(params.isLdAddrIQ || params.isStAddrIQ)(UInt(SSIDWidth.W))
@@ -551,7 +551,7 @@ object Bundles {
     val psrcVl    = Option.when(params.readVlRf)(UInt(VlPhyRegIdxWidth.W))
     // for mdp
     val storeSetHit    = Option.when(params.issueBlockParam.isLdAddrIQ || params.issueBlockParam.isStAddrIQ)(Bool())
-    val waitForRobIdx  = Option.when(params.issueBlockParam.isLdAddrIQ)(new RobPtr)
+    val waitSqIdx      = Option.when(params.issueBlockParam.isLdAddrIQ)(new SqPtr)
     val loadWaitBit    = Option.when(params.issueBlockParam.isLdAddrIQ)(Bool())
     val loadWaitStrict = Option.when(params.issueBlockParam.isLdAddrIQ)(Bool())
     val ssid           = Option.when(params.issueBlockParam.isLdAddrIQ || params.issueBlockParam.isStAddrIQ)(UInt(SSIDWidth.W))
@@ -670,7 +670,7 @@ object Bundles {
     val perfDebugInfo   = new PerfDebugInfo
     val debug_seqNum    = InstSeqNum()
     val storeSetHit     = Bool() // inst has been allocated an store set
-    val waitForRobIdx   = new RobPtr // store set predicted previous store robIdx
+    val waitSqIdx       = new SqPtr // store set predicted previous store sqIdx
     // Load wait is needed
     // load inst will not be executed until former store (predicted by mdp) addr calcuated
     val loadWaitBit     = Bool()
@@ -739,7 +739,7 @@ object Bundles {
   }
 
   class StoreUnitToLFST(implicit p: Parameters) extends XSBundle {
-    val robIdx = new RobPtr
+    val sqIdx = new SqPtr
     val ssid = UInt(SSIDWidth.W)
     val storeSetHit = Bool() // inst has been allocated an store set
   }
@@ -961,7 +961,7 @@ object Bundles {
     val fflagsWen = Option.when(exuParams.writeFflags)(Bool())
     val rasAction = Option.when(exuParams.needRasAction)(BranchAttribute.RasAction())
     val storeSetHit    = Option.when(exuParams.hasLoadExu || exuParams.hasStoreAddrExu)(Bool())
-    val waitForRobIdx  = Option.when(iqParams.isLdAddrIQ)(new RobPtr)
+    val waitSqIdx      = Option.when(iqParams.isLdAddrIQ)(new SqPtr)
     val loadWaitBit    = Option.when(iqParams.isLdAddrIQ)(Bool())
     val loadWaitStrict = Option.when(iqParams.isLdAddrIQ)(Bool())
     val ssid           = Option.when(iqParams.isLdAddrIQ || iqParams.isStAddrIQ)(UInt(SSIDWidth.W))
@@ -1026,7 +1026,7 @@ object Bundles {
       this.fflagsWen.foreach(_ := false.B)
       this.rasAction.foreach(_ := 0.U)
       this.storeSetHit.foreach(_ := false.B)
-      this.waitForRobIdx.foreach(_ := 0.U.asTypeOf(new RobPtr))
+      this.waitSqIdx.foreach(_ := 0.U.asTypeOf(new SqPtr))
       this.loadWaitBit.foreach(_ := false.B)
       this.loadWaitStrict.foreach(_ := false.B)
       this.ssid.foreach(_ := 0.U)
@@ -1058,7 +1058,7 @@ object Bundles {
       this.rasAction.foreach(_ := source.rasAction.get)
 
       this.storeSetHit.foreach(_ := source.storeSetHit.get)
-      this.waitForRobIdx.foreach(_ := source.waitForRobIdx.get)
+      this.waitSqIdx.foreach(_ := source.waitSqIdx.get)
       this.loadWaitBit.foreach(_ := source.loadWaitBit.get)
       this.loadWaitStrict.foreach(_ := source.loadWaitStrict.get)
       this.ssid.foreach(_ := source.ssid.get)
@@ -1181,7 +1181,7 @@ object Bundles {
     val ftqOffset     = if (params.needFtqPtrOffset) Some(UInt(FetchBlockInstOffsetWidth.W))  else None
     val predictInfo   = if (params.needPdInfo)  Some(new PredictInfo) else None
     val loadWaitBit    = OptionWrapper(params.hasLoadExu, Bool())
-    val waitForRobIdx  = OptionWrapper(params.hasLoadExu, new RobPtr) // store set predicted previous store robIdx
+    val waitSqIdx      = OptionWrapper(params.hasLoadExu, new SqPtr) // store set predicted previous store sqIdx
     val storeSetHit    = OptionWrapper(params.hasLoadExu || params.hasStoreAddrExu, Bool()) // inst has been allocated an store set
     val loadWaitStrict = OptionWrapper(params.hasLoadExu, Bool()) // load inst will not be executed until ALL former store addr calcuated
     val ssid           = OptionWrapper(params.hasLoadExu || params.hasStoreAddrExu, UInt(SSIDWidth.W))
@@ -1225,7 +1225,7 @@ object Bundles {
       this.frm           .foreach(_ := source.frm.get)
       this.rasAction     .foreach(_ := source.rasAction.get)
       this.storeSetHit   .foreach(_ := source.storeSetHit.get)
-      this.waitForRobIdx .foreach(_ := source.waitForRobIdx.get)
+      this.waitSqIdx     .foreach(_ := source.waitSqIdx.get)
       this.loadWaitBit   .foreach(_ := source.loadWaitBit.get)
       this.loadWaitStrict.foreach(_ := source.loadWaitStrict.get)
       this.ssid          .foreach(_ := source.ssid.get)
@@ -1252,7 +1252,7 @@ object Bundles {
       uop.flushPipe      := this.flushPipe.getOrElse(false.B)
       uop.pc             := this.pc.getOrElse(0.U)
       uop.loadWaitBit    := this.loadWaitBit.getOrElse(false.B)
-      uop.waitForRobIdx  := this.waitForRobIdx.getOrElse(0.U.asTypeOf(new RobPtr))
+      uop.waitSqIdx      := this.waitSqIdx.getOrElse(0.U.asTypeOf(new SqPtr))
       uop.storeSetHit    := this.storeSetHit.getOrElse(false.B)
       uop.loadWaitStrict := this.loadWaitStrict.getOrElse(false.B)
       uop.ssid           := this.ssid.getOrElse(0.U(SSIDWidth.W))
@@ -1337,7 +1337,7 @@ object Bundles {
     val iqIdx          = UInt(log2Up(params.issueBlockParam.numEntries).W)
     val isFirstIssue   = Bool()
     val loadWaitBit    = Option.when(params.hasLoadExu)(Bool())
-    val waitForRobIdx  = Option.when(params.hasLoadExu)(new RobPtr) // store set predicted previous store robIdx
+    val waitSqIdx      = Option.when(params.hasLoadExu)(new SqPtr) // store set predicted previous store sqIdx
     val storeSetHit    = Option.when(params.hasLoadExu || params.hasStoreAddrExu)(Bool())     // inst has been allocated an store set
     val loadWaitStrict = Option.when(params.hasLoadExu)(Bool())     // load inst will not be executed until ALL former store addr calcuated
     val ssid           = Option.when(params.hasLoadExu || params.hasStoreAddrExu)(UInt(SSIDWidth.W))
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index 29e3f03dbec..64671685331 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -724,7 +724,7 @@ class CtrlBlockImp(
   }
 
   // currently, we only update mdp info when isReplay
-  memCtrl.io.redirect := s1_s3_redirect
+  memCtrl.io.sqRedirectPtr := io.fromMemToLsqEnqCtrl.sqRedirectPtr.get
   memCtrl.io.csrCtrl := io.csrCtrl                          // RegNext in memCtrl
   memCtrl.io.stIn := io.fromMem.stIn                        // RegNext in memCtrl
   memCtrl.io.mdpFoldPcVecVld := mdpFlodPcVecVld
@@ -1004,7 +1004,7 @@ class CtrlBlockIO()(implicit p: Parameters, params: BackendParams) extends XSBun
   }
   val redirect = ValidIO(new Redirect)
   val fromMem = new Bundle {
-    val stIn = Vec(params.StaExuCnt, Flipped(ValidIO(new StoreUnitToLFST))) // use storeSetHit, ssid, robIdx
+    val stIn = Vec(params.StaExuCnt, Flipped(ValidIO(new StoreUnitToLFST))) // use storeSetHit, ssid, sqIdx
     val violation = Flipped(ValidIO(new Redirect))
     val mdpTrain = Flipped(ValidIO(new Redirect))
   }
diff --git a/src/main/scala/xiangshan/backend/ctrlblock/MemCtrl.scala b/src/main/scala/xiangshan/backend/ctrlblock/MemCtrl.scala
index 45f4f9a682d..56a99565ae0 100644
--- a/src/main/scala/xiangshan/backend/ctrlblock/MemCtrl.scala
+++ b/src/main/scala/xiangshan/backend/ctrlblock/MemCtrl.scala
@@ -4,9 +4,10 @@ import org.chipsalliance.cde.config.Parameters
 import chisel3.util.ValidIO
 import chisel3._
 import xiangshan.backend.BackendParams
-import xiangshan.{CustomCSRCtrlIO, MemPredUpdateReq, Redirect, XSBundle, XSModule}
+import xiangshan.{CustomCSRCtrlIO, MemPredUpdateReq, XSBundle, XSModule}
 import xiangshan.mem.mdp.{DispatchLFSTIO, LFST, SSIT, SSITEntry, WaitTable}
 import xiangshan.backend.Bundles._
+import xiangshan.mem.SqPtr
 
 class MemCtrl(params: BackendParams)(implicit p: Parameters) extends XSModule {
   val io = IO(new MemCtrlIO(params))
@@ -20,7 +21,7 @@ class MemCtrl(params: BackendParams)(implicit p: Parameters) extends XSModule {
     ssit.io.ren(i) := io.mdpFoldPcVecVld(i)
     ssit.io.raddr(i) := io.mdpFlodPcVec(i)
   }
-  lfst.io.redirect <> RegNext(io.redirect)
+  lfst.io.sqRedirectPtr <> io.sqRedirectPtr
   lfst.io.storeIssue <> RegNext(io.stIn)
   lfst.io.csrCtrl <> RegNext(io.csrCtrl)
   lfst.io.dispatch <> io.dispatchLFSTio
@@ -31,9 +32,9 @@ class MemCtrl(params: BackendParams)(implicit p: Parameters) extends XSModule {
 }
 
 class MemCtrlIO(params: BackendParams)(implicit p: Parameters) extends XSBundle {
-  val redirect = Flipped(ValidIO(new Redirect))
+  val sqRedirectPtr = Flipped(ValidIO(new SqPtr))
   val csrCtrl = Input(new CustomCSRCtrlIO)
-  val stIn = Vec(params.StaExuCnt, Flipped(ValidIO(new StoreUnitToLFST))) // use storeSetHit, ssid, robIdx
+  val stIn = Vec(params.StaExuCnt, Flipped(ValidIO(new StoreUnitToLFST))) // use storeSetHit, ssid, sqIdx
   val memPredUpdate = Input(new MemPredUpdateReq)
   val mdpFoldPcVecVld = Input(Vec(DecodeWidth, Bool()))
   val mdpFlodPcVec = Input(Vec(DecodeWidth, UInt(MemPredPCWidth.W)))
diff --git a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
index d18613f14c7..783bc059b53 100644
--- a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
+++ b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
@@ -169,7 +169,7 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     fromRenameUpdate(i).bits.srcState := 0.U.asTypeOf(fromRenameUpdate(i).bits.srcState)
     fromRenameUpdate(i).bits.srcStateV0 := 0.U // dontCare this
     fromRenameUpdate(i).bits.srcStateVl := 0.U // dontCare this
-    fromRenameUpdate(i).bits.waitForRobIdx := 0.U.asTypeOf(fromRenameUpdate(i).bits.waitForRobIdx)
+    fromRenameUpdate(i).bits.waitSqIdx := 0.U.asTypeOf(fromRenameUpdate(i).bits.waitSqIdx)
     connectSamePort(fromRenameUpdate(i).bits, fromRename(i).bits)
     fromRenameUpdate(i).bits.debug.foreach(connectSamePort(_, fromRename(i).bits.debug.get))
     fromRenameUpdate(i).bits.ftqOffset := fromRename(i).bits.ftqLastOffset
@@ -765,13 +765,13 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     io.lfst.req(i).valid := fromRename(i).fire && updatedUop(i).storeSetHit
     io.lfst.req(i).bits.isstore := isStore(i)
     io.lfst.req(i).bits.ssid := updatedUop(i).ssid
-    io.lfst.req(i).bits.robIdx := updatedUop(i).robIdx // speculatively assigned in rename
+    io.lfst.req(i).bits.sqIdx := updatedUop(i).lsqIdxStart.sqIdx
     io.lfst.req(i).bits.perfStrictPred := fromRename(i).bits.loadWaitStrict
 
     // override load delay ctrl signal with store set result
     if(StoreSetEnable) {
       fromRenameUpdate(i).bits.loadWaitBit := io.lfst.resp(i).bits.shouldWait
-      fromRenameUpdate(i).bits.waitForRobIdx := io.lfst.resp(i).bits.robIdx
+      fromRenameUpdate(i).bits.waitSqIdx := io.lfst.resp(i).bits.sqIdx
       fromRenameUpdate(i).bits.loadWaitStrict := fromRename(i).bits.loadWaitStrict && // filter strict pprediction
         io.lfst.resp(i).bits.shouldWait && io.lfst.resp(i).bits.strictShouldWait
     } else {
diff --git a/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala b/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala
index d0949dd87b9..3e02d937564 100644
--- a/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala
+++ b/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala
@@ -207,11 +207,7 @@ class PTW()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
 
   l3addr := MakeAddr(satp.ppn, getVpnn(vpn, 3))
   if (EnableSv48) {
-    when (mode === Sv48) {
-      l2addr := MakeAddr(Mux(l3Hit, ppn, pte.getPPN()), getVpnn(vpn, 2))
-    } .otherwise {
-      l2addr := MakeAddr(satp.ppn, getVpnn(vpn, 2))
-    }
+    l2addr := MakeAddr(Mux(l3Hit || !pte_valid, ppn, pte.getPPN()), getVpnn(vpn, 2))
   } else {
     l2addr := MakeAddr(satp.ppn, getVpnn(vpn, 2))
   }
@@ -867,7 +863,7 @@ class LLPTW(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
   }
 
 
-  val bitmap_arb = Option.when(HasBitmapCheck)(Module(new RRArbiterInit(new bitmapReqBundle(), l2tlbParams.llptwsize)))
+  val bitmap_arb = Option.when(HasBitmapCheck)(Module(new TwoLevelRRArbiter(new bitmapReqBundle(), l2tlbParams.llptwsize)))
   val way_info = Option.when(HasBitmapCheck)(Wire(Vec(l2tlbParams.llptwsize, UInt(l2tlbParams.l0nWays.W))))
   if (HasBitmapCheck) {
     for (i <- 0 until l2tlbParams.llptwsize) {
diff --git a/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala b/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala
index 29bfa96fad8..da9a045497b 100644
--- a/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala
@@ -158,7 +158,7 @@ class IBufOutEntry(implicit p: Parameters) extends IBufferBundle {
     cf.predTaken                                     := predTaken
     cf.crossPageIPFFix                               := exceptionCrossPage
     cf.storeSetHit                                   := DontCare
-    cf.waitForRobIdx                                 := DontCare
+    cf.waitSqIdx                                     := DontCare
     cf.loadWaitBit                                   := DontCare
     cf.loadWaitStrict                                := DontCare
     cf.ssid                                          := DontCare
diff --git a/src/main/scala/xiangshan/mem/Bundles.scala b/src/main/scala/xiangshan/mem/Bundles.scala
index 5bc7e30df1b..ca4069b1858 100644
--- a/src/main/scala/xiangshan/mem/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/Bundles.scala
@@ -97,7 +97,7 @@ object Bundles {
     val loadWaitStrict = Bool()
     val ssid = UInt(SSIDWidth.W)
     val storeSetHit = Bool() // inst has been allocated an store set
-    val waitForRobIdx = new RobPtr // store set predicted previous store robIdx
+    val waitSqIdx = new SqPtr // store set predicted previous store sqIdx
 
     val debug_robIdx = OptionWrapper(debugEn, new RobPtr)
   }
@@ -317,6 +317,9 @@ object Bundles {
     //  robIdx: Requestor's (a store instruction) rob index for match logic.
     val robIdx = new RobPtr
 
+    // sqIdx: Requestor's full store queue pointer for precise MDP matching.
+    val sqIdx = new SqPtr
+
     //  paddr: requestor's (a store instruction) physical address for match logic.
     val paddr  = UInt(PAddrBits.W)
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/FreeList.scala b/src/main/scala/xiangshan/mem/lsqueue/FreeList.scala
index 30c00c7ec1c..3d66a464417 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/FreeList.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/FreeList.scala
@@ -108,14 +108,32 @@ class FreeList(size: Int, allocWidth: Int, freeWidth: Int, enablePreAlloc: Boole
   val doAllocate = io.doAllocate.asUInt.orR
   val numAllocate = PopCount(io.doAllocate)
   val freeSlotCnt = RegInit(size.U(log2Up(size + 1).W))
+  val allocateWindow = Reg(Vec(allocWidth * 2, UInt(log2Up(size).W)))
+
+  if (enablePreAlloc) {
+    // use allocWidth * 2 request to align timing of allocate.
+    /*
+    *  initial status: allocateNumReg = 0, headPtr = 0, allocateWindow[0, 2N - 1] = freeList[headPtr, headPtr + 2N - 1].
+    *
+    *  T0: allocate N entries, allocateWindow[0, N - 1] was be allocated, allocateNumReg = 0, headPtr = 0.
+    *  T1: allocate N entries, allocatedWindow[N, 2N - 1] was be allocated,  allocateNumReg = N, headPtr = N.
+    *  T2: allocatedWindow[0, 2N - 1] = freeList[headPtr, headPtr + 2N - 1]
+    * */
+
+    for (i <- 0 until allocWidth * 2) {
+      allocateWindow(i) := freeList((headPtr + i.U).value)
+    }
+  }
 
   for (i <- 0 until allocWidth) {
     val offset = PopCount(io.allocateReq.take(i))
 
     if (enablePreAlloc) {
-      val deqPtr = headPtr + numAllocate + offset
-      io.canAllocate(i) := RegEnable(isBefore(deqPtr, tailPtr), enablePreAlloc.B)
-      io.allocateSlot(i) := RegEnable(freeList(deqPtr.value), enablePreAlloc.B)
+      val preAllocateNum = numAllocate +& offset
+      val preAllocatePtr = headPtr + preAllocateNum
+      val allocateNumReg = RegNext(numAllocate)
+      io.canAllocate(i) := RegEnable(isBefore(preAllocatePtr, tailPtr), enablePreAlloc.B)
+      io.allocateSlot(i) := allocateWindow(allocateNumReg +& i.U)
     } else {
       val deqPtr = headPtr + offset
       io.canAllocate(i) := isBefore(deqPtr, tailPtr)
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LSQBundle.scala b/src/main/scala/xiangshan/mem/lsqueue/LSQBundle.scala
index dc41fa16142..14d3f07d52a 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LSQBundle.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LSQBundle.scala
@@ -280,7 +280,6 @@ class VirtualStoreQueueToPhysicalQueueIO(PhysicalQueuePtr: MultiFlagCircularQueu
   val preCommitPtr       = ValidIO(PhysicalQueuePtr.cloneType) // uop is rob head, which can be set committed in physicalQueue
   val retiredPtr         = PhysicalQueuePtr.cloneType
   val physicalQueueEnqPtr = Output(PhysicalQueuePtr.cloneType)
-  val mdpHitPtr           = Vec(LoadPipelineWidth, ValidIO(PhysicalQueuePtr.cloneType)) // for MDP predict, indicate which entry is hit by load
   val headRobIdx          = Output(new RobPtr) // for writeback of mmio/cbo
 }
 
@@ -303,13 +302,6 @@ class PhysicalQueueToVirtualStoreQueueIO[PhysicalQueuePtrType <: MultiFlagCircul
   val deqCount           = Flipped(ValidIO(UInt(log2Ceil(EnsbufferWidth + 1).W)))
 }
 
-class MDPQueryIO (implicit p: Parameters) extends XSBundle {
-  // MDP
-  // load inst will not be executed until former store (predicted by mdp) addr calcuated
-  val loadWaitBit        = Bool()
-  val waitForRobIdx      = new RobPtr // store set predicted previous store robIdx
-}
-
 class VirtualStoreQueueIO[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[PhysicalQueuePtrType]](PhysicalQueuePtr: PhysicalQueuePtrType)
                          (implicit p: Parameters) extends XSBundle {
   // for mulit Core Difftest
@@ -319,8 +311,6 @@ class VirtualStoreQueueIO[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Phys
   val enq                = new VirtualStoreQueueEnqIO(PhysicalQueuePtr)
   // from ROB
   val fromRob            = new ROBToVirtualStoreQueueIO
-  // mdp query, from forward
-  val mdpQuery           = Vec(LoadPipelineWidth, Flipped(ValidIO(new MDPQueryIO)))
   //to physical queue
   val toPhysicalQueue    = new VirtualStoreQueueToPhysicalQueueIO(PhysicalQueuePtr)
   val fromPhysicalQueue  = new PhysicalQueueToVirtualStoreQueueIO(PhysicalQueuePtr)
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
index dd83fbd9b19..268c350f0c8 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala
@@ -375,8 +375,8 @@ class LsqEnqCtrl(implicit p: Parameters) extends XSModule
     val waitLsqRecover = Value // wait lsq recover pointer
   }
 
-  private val lqDeq = Mux(io.lqDeq.valid, io.lqDeq.bits, 0.U)
-  private val sqDeq = Mux(io.sqDeq.valid, io.sqDeq.bits, 0.U)
+  private val lqDeq = RegNext(Mux(io.lqDeq.valid, io.lqDeq.bits, 0.U), 0.U)
+  private val sqDeq = RegNext(Mux(io.sqDeq.valid, io.sqDeq.bits, 0.U), 0.U)
 
   val lqHeadPtr = RegInit(0.U.asTypeOf(new LqPtr))
   val sqHeadPtr = RegInit(0.U.asTypeOf(new SqPtr))
@@ -458,7 +458,7 @@ class LsqEnqCtrl(implicit p: Parameters) extends XSModule
       lqTailPtr.addWrapCircles(lqAllocNumber)
     )
   )
-  // sqRedirect will arrive after 3 -> (3 + virtual store queue walk cycles) cycle of io.redirect.
+  // sqRedirect will arrive after 4 -> (4 + virtual store queue walk cycles) cycle of io.redirect.
   val sqTailPtrNext = Mux(io.sqRedirectPtr.valid,
     io.sqRedirectPtr.bits,
     Mux(io.redirect.valid,
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
index ee08b5183c8..8784548572f 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala
@@ -917,10 +917,8 @@ class LoadQueueReplay(implicit p: Parameters) extends XSModule
           tlbHintPrevCycleValid &&
           (tlbHintPrevCycleBits.id === replayInfo.tlb_id || tlbHintPrevCycleBits.replay_all)
         blocking(enqIndex) := !replayInfo.tlb_full &&
-          !(tlbHintHitThisCycle || tlbHintHitPrevCycle)
-        when (fastTlbHintResp.valid && fastTlbHintResp.bits.id === replayInfo.tlb_id) {
-          blocking(enqIndex) := false.B
-        }
+          !(tlbHintHitThisCycle || tlbHintHitPrevCycle) &&
+          !(fastTlbHintResp.valid && fastTlbHintResp.bits.id === replayInfo.tlb_id)
         tlbHintId(enqIndex) := replayInfo.tlb_id
       }
 
diff --git a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
index e533eb1d279..19d5b997831 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala
@@ -204,7 +204,7 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
   io.ncOut.bits := DontCare
 
   when(req.nc){
-    io.ncOut.valid := (uncacheState === s_wait) && !needFlush
+    io.ncOut.valid := (uncacheState === s_wait) // we will be flush in loadUnit s1, don't need to flush in s0.
     io.ncOut.bits := DontCare
     io.ncOut.bits.uop := req.uop
     io.ncOut.bits.uop.lqIdx := req.uop.lqIdx
@@ -213,7 +213,7 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
     io.ncOut.bits.data := uncacheData
     io.ncOut.bits.paddr := req.paddr
   }.otherwise{
-    io.mmioOut.valid := (uncacheState === s_wait) && !needFlush
+    io.mmioOut.valid := (uncacheState === s_wait) // we will be flush in loadUnit s1, don't need to flush in s0.
     io.mmioOut.bits := DontCare
     io.mmioOut.bits.uop := req.uop
     io.mmioOut.bits.uop.lqIdx := req.uop.lqIdx
@@ -228,9 +228,9 @@ class UncacheEntry(entryIndex: Int)(implicit p: Parameters) extends XSModule
     io.mmioRawData.uop := req.uop
     io.mmioRawData.addrOffset := req.paddr
   }
-  io.ncWakeup.valid := uncacheState === s_wakeup && req.nc && !needFlush && !needFlushReg
+  io.ncWakeup.valid := uncacheState === s_wakeup && req.nc && !needFlushReg
   io.ncWakeup.bits := req.uop.lqIdx
-  io.mmioWakeup.valid := uncacheState === s_wakeup && req.mmio && !needFlush && !needFlushReg
+  io.mmioWakeup.valid := uncacheState === s_wakeup && req.mmio && !needFlushReg
   io.mmioWakeup.bits := req.uop.lqIdx
 
   io.exception.valid := RegNext(writeback)
diff --git a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
index a77e8aceb4b..5155133cc06 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
@@ -120,6 +120,10 @@ class SQDataEntryBundle(implicit p: Parameters) extends MemBlockBundle {
 
   def byteStart: UInt          = vaddr(log2Ceil(VLEN/8) - 1, 0)
   def byteEnd: UInt            = (byteStart +& MemorySize.ByteOffset(size)).ensuring(_.getWidth == (byteStart.getWidth + 1))
+  // DefaultConfig: virtual address bits [49:12] (VAddrBits=50, pageOffset=12), the virtual page-number tag.
+  def vaddrPageTag: UInt       = vaddr(VAddrBits - 1, pageOffset)
+  // DefaultConfig: virtual address bits [11:4] (pageOffset=12, VLENB=16), the page-local 16B-word offset.
+  def vaddrPageOffset: UInt    = vaddr(pageOffset - 1, log2Up(VLENB))
 
   val memoryType               = MemoryType()
   val cboType                  = CboType()
@@ -166,6 +170,11 @@ class UnalignBufferEntry(implicit p: Parameters) extends MemBlockBundle {
   val debugRobIdx        = new RobPtr
 }
 
+class UnalignQueueForwardEntry(implicit p: Parameters) extends MemBlockBundle {
+  val paddr = UInt(PAddrBits.W)
+  val sqIdx = new SqPtr
+}
+
 class WriteToSbufferReqEntry(implicit p: Parameters) extends MemBlockBundle {
   val addr         = UInt(PAddrBits.W)
   val prefetch     = Bool()
@@ -249,12 +258,12 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       val query           = Flipped(Vec(LoadPipelineWidth, new SQForward))
       val dataEntriesIn   = Vec(StoreQueuePhysicalSize, Input(new SQDataEntryBundle())) // from storeQueue data
       val ctrlEntriesIn   = Vec(StoreQueuePhysicalSize, Input(new SQCtrlEntryBundle())) // from storeQueue ctrl info
+      val unalignEntriesIn = Vec(SQUnalignQueueSize, Input(new UnalignQueueForwardEntry))
+      val unalignValidIn   = Vec(SQUnalignQueueSize, Input(Bool()))
       val ctrlInfo = new Bundle {
         val deqPtr = Input(new SqPtr())
         val physicalQueueUpper = Input(new SqPtr())
       }
-      // for mdp query
-      val mdpQueryResp    = Vec(LoadPipelineWidth, Flipped(ValidIO(new SqPtr)))
     })
 
     /**
@@ -319,6 +328,9 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
      * | (Cycle 0)|     | (Cycle 1)|     | (Cycle 2)|
      * +----------+     +----------+     +----------+
      */
+    val s0DeqMask = UIntToMask(io.ctrlInfo.deqPtr.value, StoreQueuePhysicalSize)
+    val s0PhysicalQueueUpperMask = UIntToMask(io.ctrlInfo.physicalQueueUpper.value, StoreQueuePhysicalSize)
+
     for (i <- 0 until LoadPipelineWidth) {
       // Stage breakdown:
       //   Stage 0:
@@ -375,12 +387,12 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
 
       val s0Req              = io.query(i).s0Req
       val s0Valid            = s0Req.valid
-      val s0DeqMask          = UIntToMask(io.ctrlInfo.deqPtr.value, StoreQueuePhysicalSize)
       val s0DifferentFlag    = io.ctrlInfo.deqPtr.operation_flag =/= s0Req.bits.sqIdx.operation_flag //TODO: out of range load need to replay...?
       // The load's sqIdx out of physicalQueue's range.
       val s0LoadOutOfRange   = s0Req.bits.sqIdx > io.ctrlInfo.physicalQueueUpper
-      val s0ForwardUpperBound = Mux(s0LoadOutOfRange, io.ctrlInfo.physicalQueueUpper, s0Req.bits.sqIdx)
-      val s0ForwardMask      = UIntToMask(s0ForwardUpperBound.value, StoreQueuePhysicalSize)
+      // Decode both bounds in parallel so the range comparison is not in front of UIntToMask.
+      val s0LoadMask          = UIntToMask(s0Req.bits.sqIdx.value, StoreQueuePhysicalSize)
+      val s0ForwardMask       = Mux(s0LoadOutOfRange, s0PhysicalQueueUpperMask, s0LoadMask)
 
       // generate load byte start and end
       val s0LoadStart        = s0Req.bits.vaddr(VWordOffset - 1, 0)
@@ -388,8 +400,10 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       val s0LoadEnd          = (s0LoadStart +& s0ByteOffset).ensuring(_.getWidth == (s0LoadStart.getWidth + 1))
 
       // mdp info
+      val s0LoadWaitBit    = s0Req.bits.loadWaitBit
       val s0LoadWaitStrict = s0Req.bits.loadWaitStrict
       val s0LoadSqIdx      = s0Req.bits.sqIdx
+      val s0WaitSqIdx      = s0Req.bits.waitSqIdx
 
       val s0AgeMaskLow     = s0DeqMask & s0ForwardMask & VecInit(Seq.fill(StoreQueuePhysicalSize)(s0DifferentFlag)).asUInt
       val s0AgeMaskHigh    = (~s0DeqMask).asUInt & (VecInit(Seq.fill(StoreQueuePhysicalSize)(s0DifferentFlag)).asUInt | s0ForwardMask)
@@ -401,6 +415,8 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       val s1LoadEnd      = RegEnable(s0LoadEnd, s0Valid)
       val s1LoadWaitStrict = RegEnable(s0LoadWaitStrict, s0Valid)
       val s1LoadSqIdx      = RegEnable(s0LoadSqIdx, s0Valid)
+      val s1LoadWaitBit    = RegEnable(s0LoadWaitBit, s0Valid)
+      val s1WaitSqIdx      = RegEnable(s0WaitSqIdx, s0Valid)
       val s1LoadOutOfRange = RegEnable(s0LoadOutOfRange, s0Valid)
 
       val s1AgeMaskLow   = RegEnable(s0AgeMaskLow, s0Valid)
@@ -435,10 +451,19 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       val s1Req = io.query(i).s1Req
       val s1QueryPaddr = s1Req.paddr(PAddrBits - 1, VWordOffset)
       val byteRangeWidth = VWordOffset + 2
-      // prevent X-state
-      val s1Same16BMatchVec = WireInit(VecInit(io.dataEntriesIn.map(_.vaddr(VAddrBits - 1, VWordOffset) === s1LoadVaddr)))
+      // Keep the 16B offset comparison within the page. The page number is a tag,
+      // so a cross-page store is handled by UnalignQueue instead of a long carry.
+      val s1LoadVaddrTag    = s1LoadVaddr(s1LoadVaddr.getWidth - 1, pageOffset - VWordOffset)
+      val s1LoadPageOffset  = s1LoadVaddr(pageOffset - VWordOffset - 1, 0)
+      val s1Same16BMatchVec = WireInit(VecInit(io.dataEntriesIn.map { dataEntry =>
+        dataEntry.vaddrPageTag === s1LoadVaddrTag &&
+          dataEntry.vaddrPageOffset === s1LoadPageOffset
+      }))
       val s1Next16BMatchVec = WireInit(VecInit(io.dataEntriesIn.zip(io.ctrlEntriesIn).map { case (dataEntry, ctrlEntry) =>
-        ctrlEntry.cross16Byte && (dataEntry.vaddr(VAddrBits - 1, VWordOffset) + 1.U) === s1LoadVaddr
+        val storePageOffset = dataEntry.vaddrPageOffset
+        ctrlEntry.cross16Byte &&
+          dataEntry.vaddrPageTag === s1LoadVaddrTag &&
+          (storePageOffset +& 1.U) === Cat(0.U(1.W), s1LoadPageOffset)
       }))
       val s1SameLineMatchVec = WireInit(VecInit(io.dataEntriesIn.map(dataEntry =>
         dataEntry.vaddr(VAddrBits - 1, DCacheLineOffset) ===
@@ -451,6 +476,14 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
         (s1Same16BMatchVec(j) || s1Next16BMatchVec(j) || (storeIsCbo && s1SameLineMatchVec(j))) && ctrlEntry.addrValid
       }).asUInt
 
+      // An UnalignQueue hit identifies the second page of an older cross-page store.
+      // Gate the comparison with the allocation bit so uninitialized entries cannot
+      // propagate X states into the forwarding decision.
+      val s1UnalignQueueMatch = VecInit(io.unalignEntriesIn.zip(io.unalignValidIn).map {
+        case (entry, valid) =>
+            valid && entry.sqIdx.isBefore(s1LoadSqIdx) && entry.paddr(PAddrBits - 1, VWordOffset) === s1QueryPaddr
+      }).asUInt.orR && s1Valid
+
       // Byte overlap check in the store-relative 16B coordinate space.
       val s1OverlapMask  = VecInit(io.dataEntriesIn.zip(io.ctrlEntriesIn).zipWithIndex.map { case ((dataEntry, ctrlEntry), j) =>
         val loadInNext16B   = s1Next16BMatchVec(j)
@@ -517,9 +550,6 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
         io.ctrlInfo.deqPtr.operation_flag
       )
 
-      val s2MdpQueryResp      = io.mdpQueryResp(i)
-      val s2MdpQueryRespValid = s2MdpQueryResp.valid
-      val s2AddrInvalidSqIdx  = s2MdpQueryResp.bits
       val s2SelectDataEntry   = RegEnable(s1SelectDataEntry, s1Valid)
       val s2SelectCtrlEntry   = RegEnable(s1SelectCtrlEntry, s1Valid)
       val s2DataInValid       = RegEnable(s1DataInvalid, s1Valid)
@@ -529,18 +559,24 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       val s2LoadMaskEnd      = RegEnable(UIntToMask(MemorySize.CalculateSelectMask(s1LoadStart, s1LoadEnd), VLENB), s1Valid)
       val s2DataInvalidSqIdx = RegEnable(s1DataInvalidSqIdx, s1Valid)
       val s2LoadWaitStrict   = RegEnable(s1LoadWaitStrict, s1Valid)
+      val s2LoadWaitBit      = RegEnable(s1LoadWaitBit, s1Valid)
+      val s2WaitSqIdx        = RegEnable(s1WaitSqIdx, s1Valid)
       val s2OverlapMask      = RegEnable(s1OverlapMask, s1Valid)
       val s2WaitStrictSqIdx  = RegEnable(s1LoadSqIdx - 1.U, s1Valid)
       val s2MultiMatch       = RegEnable(s1MultiMatch, s1Valid)
       val s2LoadPaddr        = RegEnable(s1QueryPaddr, s1Valid)
+      val s2UnalignQueueMatch = RegEnable(s1UnalignQueueMatch, s1Valid)
       val s2LoadStart        = RegEnable(s1LoadStart, s1Valid)
       val s2LoadEnd          = RegEnable(s1LoadEnd, s1Valid)
       val s2ForwardValid     = RegEnable(s1SelectOH.orR, s1Valid) // indicate whether forward is valid.
-      val s2HasAddrInvalidVec  = RegEnable(s1HasAddrInvalidVec, s1Valid)
-      val s2PhysicalQueueUpper = RegEnable(io.ctrlInfo.physicalQueueUpper, s1Valid) // physicalQueueUpper maybe move after s1
+      val s2DeqPtr             = io.ctrlInfo.deqPtr
+      val s2PhysicalQueueUpper = io.ctrlInfo.physicalQueueUpper
       val s2Valid              = RegNext(s1Valid)
-      val s2PreciseMdpWait     = s2MdpQueryRespValid && s2HasAddrInvalidVec(s2AddrInvalidSqIdx.value)
-      val s2MdpHitOutOfRange   = s2MdpQueryRespValid && s2AddrInvalidSqIdx.isNotBefore(s2PhysicalQueueUpper)
+      val s2MdpTargetRetired   = s2LoadWaitBit && s2WaitSqIdx.isBefore(s2DeqPtr)
+      val s2MdpHitOutOfRange   = s2LoadWaitBit && s2WaitSqIdx.isNotBefore(s2PhysicalQueueUpper)
+      val s2MdpHitInPhysical   = s2LoadWaitBit && s2WaitSqIdx.isNotBefore(s2DeqPtr) &&
+        s2WaitSqIdx.isBefore(s2PhysicalQueueUpper)
+      val s2PreciseMdpWait     = s2MdpHitInPhysical && !io.ctrlEntriesIn(s2WaitSqIdx.value).addrValid
       val s2NeedPreciseMdpWait = s2PreciseMdpWait || s2MdpHitOutOfRange
       // debug
       XSError(s1SelectOH.orR && !s1SelectCtrlEntry.addrValid && s1Valid, "forward select a invalid entry!\n")
@@ -597,7 +633,6 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       val s2FullOverlap        = s2SelectDataEntry.byteStart <= s2LoadStart && s2SelectDataEntry.byteEnd >= s2LoadEnd
       // First condition: access extends beyond the lower log2Ceil(VLEN/8) bits.
       // Second condition: higher bits of the virtual address within the page offset are non-zero, indicating a potential cross-page access.
-      val s2Cross4KPage        = s2SelectDataEntry.byteEnd(VWordOffset) && s2SelectDataEntry.vaddr(pageOffset - 1, VWordOffset).andR && s2ForwardValid
       val s2SafeForward        = !s2MultiMatch || s2FullOverlap
 
       //TODO: only use for 128-bit align forward, should revert when other forward source support rotate forward !!!!
@@ -619,18 +654,16 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       s2Resp.bits.dataInvalid.valid := s2DataInValid && s2ForwardValid // select is valid
       s2Resp.bits.dataInvalid.bits  := s2DataInvalidSqIdx
       s2Resp.bits.addrInvalid.valid := Mux(s2LoadWaitStrict, s2StrictMdpWait, s2NeedPreciseMdpWait) // maby can't select a entry
-      s2Resp.bits.addrInvalid.bits := Mux(s2LoadWaitStrict, s2WaitStrictSqIdx, s2AddrInvalidSqIdx)
-      s2Resp.bits.forwardInvalid   := !s2SafeForward || s2CboForwardFail || s2Cross4KPage // do not support cross page forward.
-      s2Resp.bits.matchInvalid     := s2PaddrNoMatch && !s2Cross4KPage && s2SafeForward // if cross Page/multi match, let load replay.
+      s2Resp.bits.addrInvalid.bits := Mux(s2LoadWaitStrict, s2WaitStrictSqIdx, s2WaitSqIdx)
+      s2Resp.bits.forwardInvalid   := !s2SafeForward || s2CboForwardFail || s2UnalignQueueMatch // do not support cross page forward.
+      s2Resp.bits.matchInvalid     := s2PaddrNoMatch && s2SafeForward // if multi match, let load replay.
       s2Resp.valid                 := s2Valid
 
       // Perf-only response fields
-      val perfS1HasWaitStore = RegEnable(s0Req.bits.loadWaitBit, s0Valid)
-      val perfS2HasWaitStore = RegEnable(perfS1HasWaitStore, s1Valid)
       val s2AgeMask = RegEnable(s1AgeMaskLow | s1AgeMaskHigh, s1Valid)
-      val perfS2WaitStoreRetired = perfS2HasWaitStore && !s2MdpQueryRespValid
+      val perfS2WaitStoreRetired = s2MdpTargetRetired
       val perfS2MdpHitVec = VecInit((0 until StoreQueuePhysicalSize).map(j =>
-        s2MdpQueryRespValid && !s2MdpHitOutOfRange && s2AddrInvalidSqIdx.value === j.U)).asUInt
+        s2MdpHitInPhysical && s2WaitSqIdx.value === j.U)).asUInt
       val perfS2MdpCandidate = Mux(s2LoadWaitStrict, s2AgeMask, s2AgeMask & perfS2MdpHitVec)
       val perfS2MdpSelectedAddrMatch = (perfS2MdpCandidate & s2OverlapMask & s2PaddrMatchVec &
         addrValidVec.asUInt & s2SelectOH).orR
@@ -1400,6 +1433,8 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
         val paddr        = UInt(PAddrBits.W)
         val sqIdx        = new SqPtr
       })
+      val forwardEntries = Vec(SQUnalignQueueSize, Output(new UnalignQueueForwardEntry))
+      val forwardValid   = Vec(SQUnalignQueueSize, Output(Bool()))
     })
     private val enqWidth: Int  = io.fromStaS1.length
     private val queueSize: Int = SQUnalignQueueSize
@@ -1463,6 +1498,11 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
     io.toDeqModule.bits.paddr := headEntry.paddr
     io.toDeqModule.bits.sqIdx := headEntry.sqIdx
     io.toDeqModule.valid      := !empty
+    io.forwardEntries.zip(entries).foreach { case (sink, source) =>
+      sink.paddr := source.paddr
+      sink.sqIdx := source.sqIdx
+    }
+    io.forwardValid := allocated
 
     io.fromStaS1.map{case sink =>
       sink.ready := !full && io.fromSQ.addrReadyPtr === sink.bits.sqIdx && !io.redirect.valid
@@ -1534,9 +1574,12 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
 
   // forward connection
   forwardModule.io.query           <> io.forward
-  forwardModule.io.mdpQueryResp    <> io.fromVirtualStoreQueue.mdpHitPtr
   forwardModule.io.ctrlInfo.deqPtr := deqPtrExt.head
   forwardModule.io.ctrlInfo.physicalQueueUpper := physicalQueueUpper
+  forwardModule.io.unalignEntriesIn.zip(unalignQueue.io.forwardEntries).foreach { case (sink, source) =>
+    sink := source
+  }
+  forwardModule.io.unalignValidIn := unalignQueue.io.forwardValid
   dataEntries.zip(forwardModule.io.dataEntriesIn).foreach{ case (source, sink) =>
     sink := source
   }
@@ -2114,12 +2157,6 @@ class StoreQueue(implicit p: Parameters) extends LSQModule with HasPerfEvents {
   virtualStoreQueue.io.redirect   <> io.redirect
   virtualStoreQueue.io.fromRob    <> io.fromRob
   virtualStoreQueue.io.enq        <> io.enq
-  virtualStoreQueue.io.mdpQuery.zip(io.forward).foreach { case (query, forward) =>
-    query.valid := forward.s0Req.valid
-    query.bits.loadWaitBit := forward.s0Req.bits.loadWaitBit
-    query.bits.waitForRobIdx := forward.s0Req.bits.waitForRobIdx
-  }
-
   physicalQueue.io.storeDataIn   <> io.storeDataIn
   physicalQueue.io.fromStoreUnit <> io.fromStoreUnit
   physicalQueue.io.fromVirtualStoreQueue <> virtualStoreQueue.io.toPhysicalQueue
diff --git a/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
index 240bdb2b3f8..497315e5586 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/VirtualStoreQueue.scala
@@ -98,6 +98,7 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   val stateNext     = WireInit(state)
   val needCancel    = WireInit(VecInit(Seq.fill(Size)(false.B)))
   val retireVec     = WireInit(VecInit(Seq.fill(CommitWidth)(false.B)))
+  val retireCarryVec = WireInit(VecInit(Seq.fill(CommitWidth)(false.B)))
   val physicalQueueEnqPtr = RegInit(0.U.asTypeOf(PhysicalQueuePtr.cloneType))
 
   // Reconstruct per-entry end sqIdx from the snapshot group's first-entry end sqIdx.
@@ -119,17 +120,6 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
     snapshotBase + reqNumAfterFirstEntry
   }
 
-  private def getEntryStartSqIdx(entryPtr: VirtualStoreQueuePtr): PhysicalQueuePtrType = {
-    getEntryEndSqIdx(entryPtr) - dataEntries(entryPtr.value).reqNum
-  }
-
-  private def makeEntryPtrFromValue(value: UInt): VirtualStoreQueuePtr = {
-    val ptr = Wire(new VirtualStoreQueuePtr)
-    ptr.flag := false.B // don't care flag
-    ptr.value := value
-    ptr
-  }
-
   private def sumBalanced(inputs: Seq[UInt]): UInt = {
     require(inputs.nonEmpty)
     if (inputs.length == 1) {
@@ -156,6 +146,8 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
 
   val deqPtrHead = deqPtrVec.head
 
+  private val empty = deqPtrVec.head === enqPtrVec.head
+
   // enq
   val allocatedPtrVec     = VecInit((0 until EnqLength).map(i =>
     enqPtrVec(PopCount(io.enq.req.take(i).map(req => req.valid && req.bits.needAlloc)))))
@@ -171,7 +163,7 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
     val enqBits     = Mux1H(enqOH, io.enq.req.map(_.bits))
     val enqSet      = enqOH.reduce(_ || _) && !io.redirect.valid
     val deqCancel   = deqPtrVec.zipWithIndex.map{ case (ptr, j) =>
-      ptr.value === i.U && retireVec(j)}.reduce(_ || _)
+      ptr.value === i.U && retireCarryVec(j)}.reduce(_ || _)
 
     when(enqSet) {
       ctrlEntries(i).allocated := true.B
@@ -204,31 +196,6 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
     }
   }
 
-  // query whether mdp hit when load query forward.
-  //TODO: maybe we need the distance-base mdp.
-  for(i <- 0 until LoadPipelineWidth) {
-    // forward stage 0
-    val s0Req = io.mdpQuery(i)
-    val s0MdpHitVec = WireInit(VecInit((0 until StoreQueueSize).map(j =>
-      s0Req.bits.loadWaitBit && dataEntries(j).robIdx === s0Req.bits.waitForRobIdx && ctrlEntries(j).allocated)))
-
-    // forward stage 1
-    val s1ReqValid  = RegNext(s0Req.valid && s0Req.bits.loadWaitBit)
-    val s1MdpHitVec = RegEnable(s0MdpHitVec, s0Req.valid)
-    //TODO: vector store maybe hit multiple entry, but we only care the first one, need to verify it in the future.
-    val s1MdpHitIdx = ParallelPriorityEncoder(s1MdpHitVec.asUInt)
-
-    val s1VirtualQueueHit = s1MdpHitVec.reduce(_ || _) && s1ReqValid
-
-    val s2HitEntryPtr = RegEnable(makeEntryPtrFromValue(s1MdpHitIdx), s1ReqValid)
-
-    val s2VirtualQueueSqIdx = WireDefault(0.U.asTypeOf(PhysicalQueuePtr.cloneType))
-    s2VirtualQueueSqIdx := getEntryStartSqIdx(s2HitEntryPtr)
-
-    io.toPhysicalQueue.mdpHitPtr(i).valid := RegNext(s1VirtualQueueHit)
-    io.toPhysicalQueue.mdpHitPtr(i).bits  := s2VirtualQueueSqIdx
-  }
-
   /**
    * Update physicalQueueEnqPtr
    * */
@@ -248,10 +215,12 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   allowEnqueue := enqPtrVec.head >= deqPtrVec.head && state === WalkState.idle
 
   // update enter queue pointer
-  val cancelCount = PopCount(needCancel)
+  val needCancelReg = RegNext(needCancel, VecInit(Seq.fill(Size)(false.B)))
+  val cancelCount = PopCount(needCancelReg)
+  val needCancelRegValid = RegNext(redirectReg.valid, false.B)
   val enqPtrVecNext = enqPtrVec.map{ case ptr =>
     val newPtr = WireInit(ptr)
-    when(redirectReg.valid) {
+    when(needCancelRegValid) {
       newPtr := ptr - cancelCount
     }.otherwise {
       newPtr := ptr + enqNumber
@@ -260,7 +229,7 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   }
 
   val redirectLastValidPtrMoveCnt = cancelCount + 1.U
-  val redirectLastValidPtr = RegEnable(enqPtrVec.head - redirectLastValidPtrMoveCnt, redirectReg.valid)
+  val redirectLastValidPtr = RegEnable(enqPtrVec.head - redirectLastValidPtrMoveCnt, needCancelRegValid)
 
   enqPtrVec := enqPtrVecNext
 
@@ -283,13 +252,13 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   }
 
   // retired store, which had retired by rob
-  val deqRobIdxVec = VecInit(deqPtrVec.map(ptr => dataEntries(ptr.value).robIdx))
-  val deqAllocatedVec = VecInit(deqPtrVec.map(ptr => ctrlEntries(ptr.value).allocated))
+  val retireRobIdxVec = VecInit(deqPtrVec.map(ptr => dataEntries(ptr.value).robIdx))
+  val retireAllocatedVec = VecInit(deqPtrVec.map(ptr => ctrlEntries(ptr.value).allocated))
   val deqReqNumVec = VecInit(deqPtrVec.map(ptr => dataEntries(ptr.value).reqNum.asUInt))
-  val retireBaseVec = VecInit((0 until CommitWidth).map(i => isBefore(deqRobIdxVec(i), robHeadPtr) && deqAllocatedVec(i)))
+  val retireBaseVec = VecInit((0 until CommitWidth).map(i => isBefore(retireRobIdxVec(i), robHeadPtr) && retireAllocatedVec(i)))
   val retireCount = PopCount(retireVec)
+  val deqPtrVecNext = deqPtrVec.map(_ + retireCount)
   val preCommitRelease = WireInit(VecInit(Seq.fill(EnsbufferWidth)(false.B)))
-  val retireCarryVec = Wire(Vec(CommitWidth, Bool()))
 
   for (i <- 0 until CommitWidth) {
     val releaseHit = if (i < EnsbufferWidth) preCommitRelease(i) else false.B
@@ -298,7 +267,7 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
     } else {
       retireCarryVec(i) := (retireBaseVec(i) && retireCarryVec(i - 1)) || releaseHit
     }
-    retireVec(i) := retireCarryVec(i)
+    retireVec(i) := RegNext(retireCarryVec(i), false.B)
   }
 
   val retireValid = retireVec.reduce(_ || _)
@@ -308,7 +277,6 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   val retireReqNumReg = RegEnable(sumBalanced(retiredReqNumVec), retireValid)
   val retireValidReg = RegNext(retireValid)
 
-  val deqPtrVecNext = deqPtrVec.map(_ + retireCount)
   deqPtrVec := deqPtrVecNext
 
   // precommit store, it will be write to sbuffer before rob retire.
@@ -337,7 +305,7 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
 
   // io assign
   io.enq.canAccept := allowEnqueue
-  io.empty := deqPtrVec.head === enqPtrVec.head
+  io.empty := empty
 
   io.toPhysicalQueue.physicalQueueEnqPtr := physicalQueueEnqPtr
 
@@ -362,21 +330,51 @@ class VirtualStoreQueue[PhysicalQueuePtrType <: MultiFlagCircularQueuePtr[Physic
   io.toPhysicalQueue.preCommitPtr.valid := preCommitValid
   io.toPhysicalQueue.preCommitPtr.bits  := physicalQueuePreCommitPtr
 
-  // redirect logic, event driver
-  val toPhysicalQueueRedirectValid = DelayN(redirectReg.valid, 2)
+  /**
+    * Redirect recovery pipeline
+    *
+    * Pointer roles:
+    *   enqPtrVec           - virtual SQ tail
+    *   redirectLastValidPtr - last virtual entry kept after recovery
+    *   redirectPtr         - recovered exclusive physical SQ tail
+    *
+    * Timeline (P0 is the redirectReg.valid cycle; releasing retired heads may delay P0):
+    *
+    *   P0  redirectReg.valid
+    *       Generate needCancel for entries younger than the redirect.
+    *
+    *   P1  needCancelRegValid
+    *       PopCount needCancelReg to get cancelCount.
+    *       Form enqPtrVecNext and capture redirectLastValidPtr from the old enqPtrVec.
+    *
+    *   P2  redirectLastValidPtrValid
+    *       enqPtrVec has rolled back, so empty reflects the recovered VSQ.
+    *       Select the last entry's physical end pointer, or retirePtrNext when empty,
+    *       and capture the result in toPhysicalQueueRedirectPtr.
+    *
+    *   P3  toPhysicalQueue.redirectPtr.valid
+    *       Update physicalQueueEnqPtr and LsqEnqCtrl.sqTailPtr.
+    *       PhysicalStoreQueue registers the same redirectPtr.
+    *
+    *   P4  PhysicalStoreQueue recovery
+    *       Remove physical entries at and after redirectPtr.
+    */
+  val redirectLastValidPtrValid = RegNext(needCancelRegValid, false.B)
+  val toPhysicalQueueRedirectValid = RegNext(redirectLastValidPtrValid, false.B)
   val redirectRecoverPtr = WireInit(toPhysicalQueueRetirePtr)
-  when(ctrlEntries(redirectLastValidPtr.value).allocated) {
+  when(!empty) {
     redirectRecoverPtr := getEntryEndSqIdx(redirectLastValidPtr)
   }.otherwise {
     redirectRecoverPtr := toPhysicalQueueRetirePtrNext
   }
-  val toPhysicalQueueRedirectPtr = RegEnable(redirectRecoverPtr, RegNext(redirectReg.valid))
+  val toPhysicalQueueRedirectPtr = RegEnable(redirectRecoverPtr, redirectLastValidPtrValid)
   io.toPhysicalQueue.redirectPtr.valid := toPhysicalQueueRedirectValid
   io.toPhysicalQueue.redirectPtr.bits := toPhysicalQueueRedirectPtr
 
   io.toPhysicalQueue.headRobIdx := RegEnable(dataEntries(preCommitPtr.value).robIdx, preCommitMoveValid)
 
-  val sqRecoverStall = state =/= WalkState.idle || RegNext(redirectReg.valid) || DelayN(redirectReg.valid, 2)
+  val sqRecoverStall = state =/= WalkState.idle || needCancelRegValid ||
+    redirectLastValidPtrValid || toPhysicalQueueRedirectValid
   io.sqRecoverStall := sqRecoverStall
 
   // preCommit entries release
diff --git a/src/main/scala/xiangshan/mem/mdp/StoreSet.scala b/src/main/scala/xiangshan/mem/mdp/StoreSet.scala
index 4b2e5a933fb..7247faf0dfc 100644
--- a/src/main/scala/xiangshan/mem/mdp/StoreSet.scala
+++ b/src/main/scala/xiangshan/mem/mdp/StoreSet.scala
@@ -30,8 +30,8 @@ import chisel3.util._
 import xiangshan._
 import utils._
 import utility._
-import xiangshan.backend.rob.RobPtr
 import xiangshan.backend.Bundles._
+import xiangshan.mem.SqPtr
 
 // store set load violation predictor
 // See "Memory Dependence Prediction using Store Sets" for details
@@ -423,20 +423,20 @@ class SSIT(implicit p: Parameters) extends XSModule {
 // Last Fetched Store Table Entry
 class LFSTEntry(implicit p: Parameters) extends XSBundle  {
   val valid = Bool()
-  val robIdx = new RobPtr
+  val sqIdx = new SqPtr
 }
 
 class LFSTReq(implicit p: Parameters) extends XSBundle {
   val isstore = Bool()
   val ssid = UInt(SSIDWidth.W) // use ssid to lookup LFST
-  val robIdx = new RobPtr
+  val sqIdx = new SqPtr
   val perfStrictPred = Bool()
 }
 
 class LFSTResp(implicit p: Parameters) extends XSBundle {
   val shouldWait = Bool()
   val strictShouldWait = Bool()
-  val robIdx = new RobPtr
+  val sqIdx = new SqPtr
   val perfNotIssuedStoreGt1 = Bool()
 }
 
@@ -448,8 +448,8 @@ class DispatchLFSTIO(implicit p: Parameters) extends XSBundle {
 // Last Fetched Store Table
 class LFST(implicit p: Parameters) extends XSModule {
   val io = IO(new Bundle {
-    // when redirect, mark canceled store as invalid
-    val redirect = Input(Valid(new Redirect))
+    // The pointer is the first free SQ entry after redirect recovery.
+    val sqRedirectPtr = Input(Valid(new SqPtr))
     val dispatch = Flipped(new DispatchLFSTIO)
     // when store issued, mark store as invalid
     val storeIssue = Vec(backendParams.StaExuCnt, Flipped(Valid(new StoreUnitToLFST)))
@@ -457,7 +457,7 @@ class LFST(implicit p: Parameters) extends XSModule {
   })
 
   val validVec = RegInit(VecInit(Seq.fill(LFSTSize)(VecInit(Seq.fill(LFSTWidth)(false.B)))))
-  val robIdxVec = Reg(Vec(LFSTSize, Vec(LFSTWidth, new RobPtr)))
+  val sqIdxVec = Reg(Vec(LFSTSize, Vec(LFSTWidth, new SqPtr)))
   val allocPtr = RegInit(VecInit(Seq.fill(LFSTSize)(0.U(log2Up(LFSTWidth).W))))
   val valid = Wire(Vec(LFSTSize, Bool()))
   (0 until LFSTSize).map(i => {
@@ -485,11 +485,19 @@ class LFST(implicit p: Parameters) extends XSModule {
         io.dispatch.req(i).valid &&
         (!io.dispatch.req(i).bits.isstore || io.csrCtrl.storeset_wait_store)
       ) && !io.csrCtrl.lvpred_disable || io.csrCtrl.no_spec_load
-    io.dispatch.resp(i).bits.robIdx := robIdxVec(io.dispatch.req(i).bits.ssid)(allocPtr(io.dispatch.req(i).bits.ssid)-1.U)
+    val respSsid = io.dispatch.req(i).bits.ssid
+    io.dispatch.resp(i).bits.sqIdx := sqIdxVec(respSsid)(allocPtr(respSsid) - 1.U)
+    // A younger store may issue before an older one. Select the newest slot that is still valid.
+    (0 until LFSTWidth).reverse.foreach { j =>
+      val candidate = (allocPtr(respSsid) - (j + 1).U)(log2Up(LFSTWidth) - 1, 0)
+      when(validVec(respSsid)(candidate)) {
+        io.dispatch.resp(i).bits.sqIdx := sqIdxVec(respSsid)(candidate)
+      }
+    }
     if(i > 0){
       (0 until i).map(j =>
         when(hitInDispatchBundleVec(j)){
-          io.dispatch.resp(i).bits.robIdx := io.dispatch.req(j).bits.robIdx
+          io.dispatch.resp(i).bits.sqIdx := io.dispatch.req(j).bits.sqIdx
         }
       )
     }
@@ -506,7 +514,8 @@ class LFST(implicit p: Parameters) extends XSModule {
   (0 until backendParams.StaExuCnt).map(i => {
     // TODO: opt timing
     (0 until LFSTWidth).map(j => {
-      when(io.storeIssue(i).valid && io.storeIssue(i).bits.storeSetHit && io.storeIssue(i).bits.robIdx.value === robIdxVec(io.storeIssue(i).bits.ssid)(j).value){
+      when(io.storeIssue(i).valid && io.storeIssue(i).bits.storeSetHit &&
+        io.storeIssue(i).bits.sqIdx === sqIdxVec(io.storeIssue(i).bits.ssid)(j)) {
         validVec(io.storeIssue(i).bits.ssid)(j) := false.B
       }
     })
@@ -517,28 +526,32 @@ class LFST(implicit p: Parameters) extends XSModule {
   (0 until RenameWidth).map(i => {
     when(io.dispatch.req(i).valid && io.dispatch.req(i).bits.isstore){
       val waddr = io.dispatch.req(i).bits.ssid
-      val wptr = allocPtr(waddr)
-      allocPtr(waddr) := allocPtr(waddr) + 1.U
+      val olderSameSsidStores = if (i == 0) 0.U else PopCount((0 until i).map { j =>
+        io.dispatch.req(j).valid && io.dispatch.req(j).bits.isstore &&
+          io.dispatch.req(j).bits.ssid === waddr
+      })
+      val wptr = (allocPtr(waddr) + olderSameSsidStores)(log2Up(LFSTWidth) - 1, 0)
+      allocPtr(waddr) := wptr + 1.U
       validVec(waddr)(wptr) := true.B
-      robIdxVec(waddr)(wptr) := io.dispatch.req(i).bits.robIdx
+      sqIdxVec(waddr)(wptr) := io.dispatch.req(i).bits.sqIdx
       when(validVec(waddr)(wptr)) {
         overflowVec(i) := true.B
       }
     }
   })
 
-  // when redirect, cancel store influenced
+  // Cancel stores at or after the recovered SQ tail.
   (0 until LFSTSize).map(i => {
     (0 until LFSTWidth).map(j => {
-      when(validVec(i)(j) && robIdxVec(i)(j).needFlush(io.redirect)){
+      when(validVec(i)(j) && sqIdxVec(i)(j).needFlush(io.sqRedirectPtr)) {
         validVec(i)(j) := false.B
       }
     })
   })
 
-  // recover robIdx after squash
+  // Repair allocation pointers after squash entries have been cleared.
   // behavior model, to be refactored later
-  when(RegNext(io.redirect.fire)) {
+  when(RegNext(io.sqRedirectPtr.fire)) {
     (0 until LFSTSize).map(i => {
       (0 until LFSTWidth).map(j => {
         val check_position = WireInit(allocPtr(i) + (j+1).U)
diff --git a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
index bb22d8e08c4..c4697a29227 100644
--- a/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/Bundles.scala
@@ -138,6 +138,7 @@ class LoadPipeBundle(
   // S1 -> S2
   val shouldFastReplay = Option.when(param.hasS2PreProcess)(Bool())
   // S2 -> S3
+  val causeOrR = Option.when(param.hasS3PreProcess)(Bool())
   val troubleMaker = Option.when(param.hasS3PreProcess)(Bool())
   val rrBankConflictFastReplay = Option.when(param.hasS3PreProcess)(Bool())
   val rrBankConflictFastReplayGrant = Option.when(param.hasS3PreProcess)(Bool())
@@ -268,6 +269,7 @@ class StorePipeBundle(
   val size = UInt(MemorySize.Size.width.W)
   val mask = UInt((VLEN/8).W)
   val isFirstIssue = Bool()
+  val illegalIssue = Bool()
 
   // StoreSet
   val ssid = Option.when(param.hasStoreSet)(UInt(SSIDWidth.W))
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index 303d110eb76..026bb9ad573 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -345,7 +345,7 @@ class LoadUnitS0(param: ExeUnitParams)(
   storeForwardReq.loadWaitStrict := uop.loadWaitStrict
   storeForwardReq.ssid := uop.ssid
   storeForwardReq.storeSetHit := uop.storeSetHit
-  storeForwardReq.waitForRobIdx := uop.waitForRobIdx
+  storeForwardReq.waitSqIdx := uop.waitSqIdx
 
   if(debugEn) {
     storeForwardReq.debug_robIdx.get := uop.robIdx
@@ -574,7 +574,7 @@ class LoadUnitS1(param: ExeUnitParams)(
 
   // storeset
   val isStoreSetHit = uop.storeSetHit
-  val waitRobIdx = uop.waitForRobIdx
+  val waitSqIdx = uop.waitSqIdx
 
   /**
     * Redirect
@@ -678,7 +678,7 @@ class LoadUnitS1(param: ExeUnitParams)(
   }).orR && paddrEffective
   // if nuke is storeSetHit store, let load fast replay
   val fastReplayNukeFirst = isStoreSetHit && nukeQueryReqs.zip(nukeQueryValids).map{case (req, v) =>
-    req.robIdx === waitRobIdx && v}.reduce(_ || _)
+    req.sqIdx === waitSqIdx && v}.reduce(_ || _)
 
   /**
     * Pipeline connect
@@ -886,7 +886,7 @@ class LoadUnitS2(param: ExeUnitParams)(
   val isUnalignTail = LoadEntrance.isUnalignTail(entrance)
   val isUnalign = isUnalignHead || isUnalignTail
   val isStoreSetHit = uop.storeSetHit
-  val waitRobIdx = uop.waitForRobIdx
+  val waitSqIdx = uop.waitSqIdx
 
   /**
     * Redirect
@@ -1025,7 +1025,7 @@ class LoadUnitS2(param: ExeUnitParams)(
   // if nuke is storeSetHit store, let load fast replay
   val prevStageFastReplayNukeFirst = in.fastReplayNukeFirst.get
   val fastReplayNukeFirst = isStoreSetHit && nukeQueryReqs.zip(nukeQueryValids).map{case (req, v) =>
-    req.robIdx === waitRobIdx && v}.reduce(_ || _) || prevStageFastReplayNukeFirst
+    req.sqIdx === waitSqIdx && v}.reduce(_ || _) || prevStageFastReplayNukeFirst
 
   /**
     * Preliminary assessment of the load exit
@@ -1101,7 +1101,6 @@ class LoadUnitS2(param: ExeUnitParams)(
   /**
     * Load replay
     */
-  val shouldReplay = cause.asUInt.orR || in.shouldFastReplay.get // including fast replay
   cause(C_UNCACHE) := troubleMaker && Mux(
     isUncacheReplay,
     isNCReplay && (sqDataInvalid || rarNack || rawNack || nuke || forwardInvalid),
@@ -1119,6 +1118,8 @@ class LoadUnitS2(param: ExeUnitParams)(
   cause(C_NK) := troubleMaker && nuke
   cause(C_MF) := false.B
   cause(C_SMF) := troubleMaker && forwardInvalid
+  val causeOrR = cause.asUInt.orR
+  val shouldReplay = causeOrR || in.shouldFastReplay.get // including fast replay
 
   def hasHigherPriorityCauses(cause: Vec[Bool], index: Int): Bool = {
     if (index == 0) false.B
@@ -1178,6 +1179,7 @@ class LoadUnitS2(param: ExeUnitParams)(
     io.rrBankConflictFastReplayGrant && !rrBankConflictFastReplayCandidate,
     "rr bank conflict fast replay grant without candidate in s2"
   )
+  stageInfo.causeOrR.get := causeOrR
   stageInfo.troubleMaker.get := troubleMaker
   stageInfo.rrBankConflictFastReplay.get := rrBankConflictFastReplay
   stageInfo.rrBankConflictFastReplayGrant.get := io.rrBankConflictFastReplayGrant
@@ -1359,7 +1361,8 @@ class LoadUnitS3(param: ExeUnitParams)(
   val isUnalignTail = LoadEntrance.isUnalignTail(entrance)
   val troubleMaker = in.troubleMaker.get
   val cause = in.cause.get
-  val shouldReplay = cause.asUInt.orR || in.shouldFastReplay.get
+  val causeOrR = in.causeOrR.get
+  val shouldReplay = causeOrR || in.shouldFastReplay.get
 
   assert(!pipeIn.valid || !accessType.isHwPrefetch(), "HwPrefetch should be killed in S2")
 
@@ -1392,7 +1395,7 @@ class LoadUnitS3(param: ExeUnitParams)(
   val s4HeadAlwaysWriteback = s4Head.headAlwaysWriteback.get
   val s4HeadWritebackDependOnTail = s4Head.writebackDependOnTail.get
   val s4HeadHasException = s4Head.hasException.get
-  val s4HeadShouldReplay = s4HeadReplayCause.asUInt.orR
+  val s4HeadShouldReplay = s4Head.causeOrR.get
   val s4HeadShouldRARViolation = s4Head.shouldRarViolation.get
   val s4HeadIsReplay = LoadEntrance.isReplay(s4Head.entrance)
   val s4HeadCacheMiss = s4Head.cause.get(C_DM)
@@ -1469,7 +1472,7 @@ class LoadUnitS3(param: ExeUnitParams)(
     * RAR / RAW revoke
     */
   val s3RevokeException = s3Exception
-  val s3RevokeReplay = cause.asUInt.orR
+  val s3RevokeReplay = causeOrR
   val s3Revoke = s3RevokeException || s3RevokeReplay
   val s4HeadRevoke = s4HeadHasException || s4HeadShouldReplay
   val revokeLastCycle = s3Revoke || s4HeadValid && s4HeadRevoke
@@ -1550,7 +1553,7 @@ class LoadUnitS3(param: ExeUnitParams)(
   val lqWriteTlbId = Mux(useS4HeadReplay, s4Head.tlbId.get, in.tlbId.get)
   val lqWriteTlbFull = Mux(useS4HeadReplay, s4Head.tlbFull.get, in.tlbFull.get)
   
-  val lqWriteNeedReplay = lqWriteCause.asUInt.orR
+  val lqWriteNeedReplay = useS4HeadReplay || causeOrR
   val lqWriteCauseOH = PriorityEncoderOH(lqWriteCause)
   val lqWrite = Wire(new LqWriteBundle)
   val lqWriteMshrId = Mux(s4HeadCacheMiss && s4HeadValid, s4HeadMshrId, in.mshrId.get)
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index f6221ca8f2d..452b91ab80d 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -55,6 +55,7 @@ class StoreUnitS0(param: ExeUnitParams)(
     // DCache request
     val dcacheReq = DecoupledIO(new DcacheStoreRequestIO)
 
+    val sqDeqPtr = Input(new SqPtr)
     val sqAddrReadyPtr = Input(new SqPtr)
   })
 
@@ -102,6 +103,7 @@ class StoreUnitS0(param: ExeUnitParams)(
   scalarIssue.bits.isFirstIssue := stin.isFirstIssue
   scalarIssue.bits.ssid.get := stinUop.ssid
   scalarIssue.bits.storeSetHit.get := stinUop.storeSetHit
+  scalarIssue.bits.illegalIssue := DontCare
   scalarIssue.bits.DontCareUnalign()
 
   // 2. hardware prefetch requests
@@ -118,6 +120,7 @@ class StoreUnitS0(param: ExeUnitParams)(
   prefetchReq.bits.size := MemorySize.QB.U
   prefetchReq.bits.mask := Fill(VLEN/8, 1.U(1.W))
   prefetchReq.bits.isFirstIssue := true.B
+  prefetchReq.bits.illegalIssue := DontCare
 
   // sources arbitration
   arbiter(sources, sink, Some("RequestSources"))
@@ -133,6 +136,7 @@ class StoreUnitS0(param: ExeUnitParams)(
   val isHwPrefetch = accessType.isPrefetch()
   val isCbo = accessType.isCbo
   val isCboNoZero = accessType.isCboNoZero
+  sink.bits.illegalIssue := !sink.bits.uop.sqIdx.withInPhysicalQueue(io.sqDeqPtr)
 
   /**
     * Pipeline connect
@@ -285,9 +289,6 @@ class StoreUnitS1(param: ExeUnitParams)(
     // prefetch train hint
     val prefetchTrainHint = Output(Bool())
 
-    // physical storeQueue deqPtr
-    val sqDeqPtr = Input(new SqPtr)
-
     val debugInfo = Output(new DebugLsInfoBundle)
   })
 
@@ -317,7 +318,7 @@ class StoreUnitS1(param: ExeUnitParams)(
   val isUnalignHead = in.unalignHead.get
   val cross4KPage = in.cross4KPage.get
   val cross16Byte = isUnalignTail || isUnalignHead
-  val illegalIssue = pipeIn.valid && !in.uop.sqIdx.withInPhysicalQueue(io.sqDeqPtr)
+  val illegalIssue = pipeIn.valid && in.illegalIssue
   // Younger cross-page unalign head need to be killed
   val youngCrossHead = pipeIn.valid && isScalar && isUnalignHead && cross4KPage && !in.isAddrReadyHead.get
 
@@ -382,6 +383,7 @@ class StoreUnitS1(param: ExeUnitParams)(
   val nukeQueryReqValid = fire && tlbHit && !isHwPrefetch
   val nukeQueryReq = Wire(new StoreNukeQueryReq)
   nukeQueryReq.robIdx := robIdx
+  nukeQueryReq.sqIdx := uop.sqIdx
   nukeQueryReq.paddr := paddr
   nukeQueryReq.mask := mask
   nukeQueryReq.matchType := Mux(isCbo, StLdNukeMatchType.CacheLine, StLdNukeMatchType.Normal)
@@ -494,7 +496,7 @@ class StoreUnitS1(param: ExeUnitParams)(
   io.dcacheKill := killDCache
 
   io.updateLFST.valid := updateLFSTValid
-  io.updateLFST.bits.robIdx := robIdx
+  io.updateLFST.bits.sqIdx := uop.sqIdx
   io.updateLFST.bits.ssid := ssid
   io.updateLFST.bits.storeSetHit := storeSetHit
 
@@ -903,6 +905,7 @@ class NewStoreUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSM
   s0.io.redirect := io.redirect
   s0.io.stin <> io.stin
   s0.io.prefetchReq <> io.prefetchReq
+  s0.io.sqDeqPtr := io.sqDeqPtr
   s0.io.sqAddrReadyPtr := io.sqAddrReadyPtr
   io.tlb.req <> s0.io.tlbReq
   io.tlb.req_kill := s0.io.tlbReqKill
@@ -911,7 +914,6 @@ class NewStoreUnit(val param: ExeUnitParams)(implicit p: Parameters) extends XSM
   s1.io.redirect := io.redirect
   s1.io.csrTrigger := io.csrTrigger
   s1.io.tlbResp <> io.tlb.resp
-  s1.io.sqDeqPtr := io.sqDeqPtr
   io.dcache.s1_paddr := s1.io.dcachePAddr
   io.dcache.s1_kill := s1.io.dcacheKill
   io.updateLFST := s1.io.updateLFST
diff --git a/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala b/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
index f192d395772..bf0ae22c87a 100644
--- a/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
+++ b/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
@@ -364,9 +364,9 @@ class MutiLevelPrefetchFilter(implicit p: Parameters) extends XSModule with HasL
   val l1_replacement = new ValidPseudoLRU(MLP_L1_SIZE)
   val l2_replacement = new ValidPseudoLRU(MLP_L2_SIZE)
   val l3_replacement = new ValidPseudoLRU(MLP_L3_SIZE)
-  val l1_tlb_req_arb = Module(new RRArbiterInit(new TlbReq, MLP_L1_SIZE))
-  val l2_tlb_req_arb = Module(new RRArbiterInit(new TlbReq, MLP_L2_SIZE))
-  val l3_tlb_req_arb = Module(new RRArbiterInit(new TlbReq, MLP_L3_SIZE))
+  val l1_tlb_req_arb = Module(new TwoLevelRRArbiter(new TlbReq, MLP_L1_SIZE))
+  val l2_tlb_req_arb = Module(new TwoLevelRRArbiter(new TlbReq, MLP_L2_SIZE))
+  val l3_tlb_req_arb = Module(new TwoLevelRRArbiter(new TlbReq, MLP_L3_SIZE))
   val l1_pf_req_arb = Module(new TwoLevelRRArbiter(new Bundle {
     val req = new L1PrefetchReq
     val debug_vaddr = UInt(VAddrBits.W)
@@ -375,7 +375,7 @@ class MutiLevelPrefetchFilter(implicit p: Parameters) extends XSModule with HasL
     val req = new L2PrefetchReq
     val debug_vaddr = UInt(VAddrBits.W)
   }, MLP_L2_SIZE))
-  val l3_pf_req_arb = Module(new RRArbiterInit(new L3PrefetchReq, MLP_L3_SIZE))
+  val l3_pf_req_arb = Module(new TwoLevelRRArbiter(new L3PrefetchReq, MLP_L3_SIZE))
 
   val l1_opt_replace_vec = VecInit(l1_array.zip(l1_valids).map{case (e, v) => e.may_be_replace(v)})
   val l2_opt_replace_vec = VecInit(l2_array.zip(l2_valids).map{case (e, v) => e.may_be_replace(v)})
```
