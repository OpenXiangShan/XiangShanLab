# Commit Log
- Issue: #3406
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/3406
- Issue state: closed
- Tested RTL commit: -
- Related PR: #3406
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/3406
- Changed files: 19
- Additions: 1063
- Deletions: 820

## Files
- `coupledL2`
- `difftest`
- `openLLC`
- `ready-to-run`
- `src/main/scala/system/SoC.scala`
- `src/main/scala/top/Configs.scala`
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/datapath/DataConfig.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/CSRDefines.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
- `src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala`
- `src/main/scala/xiangshan/cache/mmu/L2TLB.scala`
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
- `src/main/scala/xiangshan/cache/mmu/MMUConst.scala`
- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`
- `src/main/scala/xiangshan/cache/mmu/TLB.scala`

## Diff
```diff
diff --git a/coupledL2 b/coupledL2
index 2fc440bc737..2a48e6f200b 160000
--- a/coupledL2
+++ b/coupledL2
@@ -1 +1 @@
-Subproject commit 2fc440bc73730e41b57c3f9079dd3d62b1055d41
+Subproject commit 2a48e6f200bcbf82884836f90f3beb9dc76a01e6
diff --git a/difftest b/difftest
index 790756c4017..e7946f87fa4 160000
--- a/difftest
+++ b/difftest
@@ -1 +1 @@
-Subproject commit 790756c4017eae996ee3ecc8fa1d66eb2fb97a94
+Subproject commit e7946f87fa490cba1af7e4bcbada03ebfd974f0f
diff --git a/openLLC b/openLLC
index 7ff91e2c5c2..0bf04483092 160000
--- a/openLLC
+++ b/openLLC
@@ -1 +1 @@
-Subproject commit 7ff91e2c5c29b0f79c8da58ea76942198e9987e1
+Subproject commit 0bf044830921ab3aa9c55152e247f0ea14f827ab
diff --git a/ready-to-run b/ready-to-run
index 6958d1ecd4d..3b2f905ef56 160000
--- a/ready-to-run
+++ b/ready-to-run
@@ -1 +1 @@
-Subproject commit 6958d1ecd4d15d0a088fb617cf107231100edb2b
+Subproject commit 3b2f905ef56c59fe67cf6183853f61e2e7889578
diff --git a/src/main/scala/system/SoC.scala b/src/main/scala/system/SoC.scala
index f6d701d2628..4d4b5add5aa 100644
--- a/src/main/scala/system/SoC.scala
+++ b/src/main/scala/system/SoC.scala
@@ -38,7 +38,7 @@ case object SoCParamsKey extends Field[SoCParameters]
 case class SoCParameters
 (
   EnableILA: Boolean = false,
-  PAddrBits: Int = 36,
+  PAddrBits: Int = 48,
   extIntrs: Int = 64,
   L3NBanks: Int = 4,
   L3CacheParamsOpt: Option[HCCacheParameters] = Some(HCCacheParameters(
@@ -143,8 +143,8 @@ trait HaveSlaveAXI4Port {
 trait HaveAXI4MemPort {
   this: BaseSoC =>
   val device = new MemoryDevice
-  // 36-bit physical address
-  val memRange = AddressSet(0x00000000L, 0xfffffffffL).subtract(AddressSet(0x0L, 0x7fffffffL))
+  // 48-bit physical address
+  val memRange = AddressSet(0x00000000L, 0xffffffffffffL).subtract(AddressSet(0x0L, 0x7fffffffL))
   val memAXI4SlaveNode = AXI4SlaveNode(Seq(
     AXI4SlavePortParameters(
       slaves = Seq(
@@ -249,7 +249,7 @@ trait HaveAXI4PeripheralPort { this: BaseSoC =>
   if (enableCHI) {
     val error = LazyModule(new TLError(
       params = DevNullParams(
-        address = Seq(AddressSet(0x1000000000L, 0xfffffffffL)),
+        address = Seq(AddressSet(0x1000000000000L, 0xffffffffffffL)),
         maxAtomic = 8,
         maxTransfer = 64),
       beatBytes = 8
diff --git a/src/main/scala/top/Configs.scala b/src/main/scala/top/Configs.scala
index be90af65313..4545f467ec6 100644
--- a/src/main/scala/top/Configs.scala
+++ b/src/main/scala/top/Configs.scala
@@ -190,12 +190,13 @@ class MinimalConfig(n: Int = 1) extends Config(
           NWays = 4,
         ),
         l2tlbParameters = L2TLBParameters(
-          l1Size = 4,
-          l2nSets = 4,
-          l2nWays = 4,
-          l3nSets = 4,
-          l3nWays = 8,
-          spSize = 2,
+          l3Size = 4,
+          l2Size = 4,
+          l1nSets = 4,
+          l1nWays = 4,
+          l0nSets = 4,
+          l0nWays = 8,
+          spSize = 4,
         ),
         L2CacheParamsOpt = Some(L2Param(
           name = "L2",
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index 6c830a8f08f..153ea1f507e 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -476,7 +476,7 @@ class TlbSatpBundle(implicit p: Parameters) extends SatpStruct {
     val sa = satp_value.asTypeOf(new SatpStruct)
     mode := sa.mode
     asid := sa.asid
-    ppn := Cat(0.U((44-PAddrBits).W), sa.ppn(PAddrBits-1, 0)).asUInt
+    ppn := Cat(0.U((44-PAddrBits+12).W), sa.ppn(PAddrBits-12-1, 0)).asUInt
     changed := DataChanged(sa.asid) // when ppn is changed, software need do the flush
   }
 }
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index 830118c2a0e..0dcd77bc23e 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -67,8 +67,8 @@ case class XSCoreParameters
   HasICache: Boolean = true,
   HasDCache: Boolean = true,
   AddrBits: Int = 64,
-  VAddrBits: Int = 39,
-  GPAddrBits: Int = 41,
+  VAddrBits: Int = 48,
+  GPAddrBits: Int = 50,
   HasFPU: Boolean = true,
   HasVPU: Boolean = true,
   HasCustomCSRCacheOp: Boolean = true,
@@ -85,6 +85,7 @@ case class XSCoreParameters
   EnableClockGate: Boolean = true,
   EnableJal: Boolean = false,
   EnableFauFTB: Boolean = true,
+  EnableSv48: Boolean = true,
   UbtbGHRLength: Int = 4,
   // HistoryLength: Int = 512,
   EnableGHistDiff: Boolean = true,
@@ -274,7 +275,7 @@ case class XSCoreParameters
     outReplace = false,
     partialStaticPMP = true,
     outsideRecvFlush = true,
-    saveLevel = true,
+    saveLevel = false,
     lgMaxSize = 4
   ),
   sttlbParameters: TLBParameters = TLBParameters(
@@ -283,7 +284,7 @@ case class XSCoreParameters
     outReplace = false,
     partialStaticPMP = true,
     outsideRecvFlush = true,
-    saveLevel = true,
+    saveLevel = false,
     lgMaxSize = 4
   ),
   hytlbParameters: TLBParameters = TLBParameters(
@@ -292,7 +293,7 @@ case class XSCoreParameters
     outReplace = false,
     partialStaticPMP = true,
     outsideRecvFlush = true,
-    saveLevel = true,
+    saveLevel = false,
     lgMaxSize = 4
   ),
   pftlbParameters: TLBParameters = TLBParameters(
@@ -301,7 +302,7 @@ case class XSCoreParameters
     outReplace = false,
     partialStaticPMP = true,
     outsideRecvFlush = true,
-    saveLevel = true,
+    saveLevel = false,
     lgMaxSize = 4
   ),
   l2ToL1tlbParameters: TLBParameters = TLBParameters(
@@ -310,7 +311,7 @@ case class XSCoreParameters
     outReplace = false,
     partialStaticPMP = true,
     outsideRecvFlush = true,
-    saveLevel = true
+    saveLevel = false
   ),
   refillBothTlb: Boolean = false,
   btlbParameters: TLBParameters = TLBParameters(
@@ -569,18 +570,20 @@ trait HasXSParameter {
   def HasMExtension = coreParams.HasMExtension
   def HasCExtension = coreParams.HasCExtension
   def HasHExtension = coreParams.HasHExtension
+  def EnableSv48 = coreParams.EnableSv48
   def HasDiv = coreParams.HasDiv
   def HasIcache = coreParams.HasICache
   def HasDcache = coreParams.HasDCache
   def AddrBits = coreParams.AddrBits // AddrBits is used in some cases
   def GPAddrBits = coreParams.GPAddrBits
   def VAddrBits = {
-    if(HasHExtension){
+    if (HasHExtension) {
       coreParams.GPAddrBits
-    }else{
+    } else {
       coreParams.VAddrBits
     }
   } // VAddrBits is Virtual Memory addr bits
+  require(PAddrBits == 48 || !EnableSv48) // Paddr bits should be 48 when Sv48 enable
 
   def VAddrMaxBits = coreParams.VAddrBits max coreParams.GPAddrBits
 
diff --git a/src/main/scala/xiangshan/backend/datapath/DataConfig.scala b/src/main/scala/xiangshan/backend/datapath/DataConfig.scala
index 83d8cd44e9a..86272695b03 100644
--- a/src/main/scala/xiangshan/backend/datapath/DataConfig.scala
+++ b/src/main/scala/xiangshan/backend/datapath/DataConfig.scala
@@ -16,7 +16,7 @@ object DataConfig {
   case class FpData() extends DataConfig("fp", 64)
   case class VecData() extends DataConfig("vec", 128)
   case class ImmData(len: Int) extends DataConfig("int", len)
-  case class VAddrData()(implicit p: Parameters) extends DataConfig("vaddr", VAddrBits)
+  case class VAddrData()(implicit p: Parameters) extends DataConfig("vaddr", 48 + 2) // Todo: associate it with the width of vaddr
   case class V0Data() extends DataConfig("v0", 128)
   case class VlData() extends DataConfig("vl", log2Up(VecData().dataWidth) + 1 ) // 8
   case class FakeIntData() extends DataConfig("fakeint", 64)
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSRDefines.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSRDefines.scala
index 399cc6a84dc..816dd7ca445 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSRDefines.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSRDefines.scala
@@ -164,8 +164,8 @@ object CSRDefines {
     val Sv57 = Value(10.U)
     val Sv64 = Value(11.U) // Reserved for page-based 64-bit virtual addressing
 
-    // XiangShan only support Sv39 Page
-    override def isLegal(enumeration: CSREnumType): Bool = enumeration.isOneOf(Bare, Sv39)
+    // XiangShan only support Sv39 & Sv48 Page
+    override def isLegal(enumeration: CSREnumType): Bool = enumeration.isOneOf(Bare, Sv39, Sv48)
   }
 
   object HgatpMode extends CSREnum with WARLApply {
@@ -174,8 +174,8 @@ object CSRDefines {
     val Sv48x4 = Value(9.U)
     val Sv57x4 = Value(10.U)
 
-    // XiangShan only support Sv39 Page
-    override def isLegal(enumeration: CSREnumType): Bool = enumeration.isOneOf(Bare, Sv39x4)
+    // XiangShan only support Sv39 & Sv48 Page
+    override def isLegal(enumeration: CSREnumType): Bool = enumeration.isOneOf(Bare, Sv39x4, Sv48x4)
   }
 
   object ReflectHelper {
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala
index 61926bb0b5c..4505f82664a 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala
@@ -65,7 +65,7 @@ trait CSREventBase {
     hgatp: HgatpBundle,
     addr: UInt,
   ) = {
-    require(addr.getWidth >= 41)
+    require(addr.getWidth >= 50)
 
     val isBare =
       transMode.isModeM ||
@@ -84,13 +84,17 @@ trait CSREventBase {
 
     val bareAddr   = ZeroExt(addr(PAddrWidth - 1, 0), XLEN)
     // When enable virtual memory, the higher bit should fill with the msb of address of Sv39/Sv48/Sv57
-    val sv39Addr   = SignExt(addr(38, 0), XLEN)
-    val sv39x4Addr = SignExt(addr(40, 0), XLEN)
+    val sv39Addr   = SignExt(addr.take(39), XLEN)
+    val sv39x4Addr = ZeroExt(addr.take(39 + 2), XLEN)
+    val sv48Addr   = SignExt(addr.take(48), XLEN)
+    val sv48x4Addr = ZeroExt(addr.take(48 + 2), XLEN)
 
     val trapAddr = Mux1H(Seq(
-      isBare -> bareAddr,
-      isSv39 -> sv39Addr,
+      isBare   -> bareAddr,
+      isSv39   -> sv39Addr,
       isSv39x4 -> sv39x4Addr,
+      isSv48   -> sv48Addr,
+      isSv48x4 -> sv48x4Addr,
     ))
 
     trapAddr
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index 3c3be6797e4..e6752c19526 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -37,7 +37,7 @@ object CSRConfig {
   // the width of VGEIN
   final val VGEINWidth = 6
 
-  final val VaddrMaxWidth = 41 // only Sv39 and Sv39x4
+  final val VaddrMaxWidth = 48 + 2 // support Sv39/Sv48/Sv39x4/Sv48x4
 
   final val XLEN = 64 // Todo: use XSParams
 
@@ -48,11 +48,11 @@ object CSRConfig {
   // log2Up(128 + 1), hold 0~128
   final val VlWidth = 8
 
-  final val PAddrWidth = 36
+  final val PAddrWidth = 48
 
   final val AddrWidthInPage = 12
 
-  final val PMPAddrWidth = 36
+  final val PMPAddrWidth = 48
 
   final val PMPOffBits = 2
 
@@ -1097,10 +1097,22 @@ class NewCSR(implicit val p: Parameters) extends Module
     val interrupt = trapHandleMod.io.out.causeNO.Interrupt.asBool
     val interruptNO = Mux(interrupt, trapNO, 0.U)
     val exceptionNO = Mux(!interrupt, trapNO, 0.U)
-    val ivmHS = isModeHS &&  satp.regOut.MODE =/= SatpMode.Bare
-    val ivmVS = isModeVS && vsatp.regOut.MODE =/= SatpMode.Bare
+    val isSv39: Bool =
+      (isModeHS || isModeHU) &&  satp.regOut.MODE === SatpMode.Sv39 ||
+      (isModeVS || isModeVU) && vsatp.regOut.MODE === SatpMode.Sv39
+    val isSv48: Bool =
+      (isModeHS || isModeHU) &&  satp.regOut.MODE === SatpMode.Sv48 ||
+      (isModeVS || isModeVU) && vsatp.regOut.MODE === SatpMode.Sv48
+    val isBare = !isSv39 && !isSv48
+    val sv39PC = SignExt(trapPC.take(39), XLEN)
+    val sv48PC = SignExt(trapPC.take(48), XLEN)
+    val barePC = ZeroExt(trapPC.take(PAddrBits), XLEN)
     // When enable virtual memory, the higher bit should fill with the msb of address of Sv39/Sv48/Sv57
-    val exceptionPC = Mux(ivmHS || ivmVS, SignExt(trapPC, XLEN), ZeroExt(trapPC, XLEN))
+    val exceptionPC = Mux1H(Seq(
+      isSv39 -> sv39PC,
+      isSv48 -> sv48PC,
+      isBare -> barePC,
+    ))
 
     val diffArchEvent = DifftestModule(new DiffArchEvent, delay = 3, dontCare = true)
     diffArchEvent.coreid := hartId
diff --git a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
index 14c945ae00b..a89ed6e8528 100644
--- a/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
+++ b/src/main/scala/xiangshan/backend/issue/IssueBlockParams.scala
@@ -24,7 +24,6 @@ case class IssueBlockParams(
   numWakeupFromOthers  : Int = 0,
   XLEN                 : Int = 64,
   VLEN                 : Int = 128,
-  vaddrBits            : Int = 39,
   // calculate in scheduler
   var idxInSchBlk      : Int = 0,
 )(
diff --git a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala b/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
index 8deb4855c4c..960dfaf3a20 100644
--- a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
@@ -145,12 +145,12 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   val InArbPrefetchPort = 4
   // NOTE: when cache out but miss and ptw doesnt accept,
   arb1.io.in <> VecInit(io.tlb.map(_.req(0)))
- 
+
 
   arb2.io.in(InArbPTWPort).valid := ptw.io.llptw.valid
   arb2.io.in(InArbPTWPort).bits.req_info := ptw.io.llptw.bits.req_info
-  arb2.io.in(InArbPTWPort).bits.isHptwReq := false.B 
-  arb2.io.in(InArbPTWPort).bits.isLLptw := false.B 
+  arb2.io.in(InArbPTWPort).bits.isHptwReq := false.B
+  arb2.io.in(InArbPTWPort).bits.isLLptw := false.B
   arb2.io.in(InArbPTWPort).bits.hptwId := DontCare
   ptw.io.llptw.ready := arb2.io.in(InArbPTWPort).ready
   block_decoupled(missQueue.io.out, arb2.io.in(InArbMissQueuePort), Mux(missQueue.io.out.bits.isLLptw, !llptw.io.in.ready, !ptw.io.req.ready))
@@ -159,8 +159,8 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   arb2.io.in(InArbTlbPort).bits.req_info.vpn := arb1.io.out.bits.vpn
   arb2.io.in(InArbTlbPort).bits.req_info.s2xlate := arb1.io.out.bits.s2xlate
   arb2.io.in(InArbTlbPort).bits.req_info.source := arb1.io.chosen
-  arb2.io.in(InArbTlbPort).bits.isHptwReq := false.B 
-  arb2.io.in(InArbTlbPort).bits.isLLptw := false.B 
+  arb2.io.in(InArbTlbPort).bits.isHptwReq := false.B
+  arb2.io.in(InArbTlbPort).bits.isLLptw := false.B
   arb2.io.in(InArbTlbPort).bits.hptwId := DontCare
   arb1.io.out.ready := arb2.io.in(InArbTlbPort).ready
 
@@ -168,8 +168,8 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   arb2.io.in(InArbHPTWPort).bits.req_info.vpn := hptw_req_arb.io.out.bits.gvpn
   arb2.io.in(InArbHPTWPort).bits.req_info.s2xlate := onlyStage2
   arb2.io.in(InArbHPTWPort).bits.req_info.source := hptw_req_arb.io.out.bits.source
-  arb2.io.in(InArbHPTWPort).bits.isHptwReq := true.B 
-  arb2.io.in(InArbHPTWPort).bits.isLLptw := false.B 
+  arb2.io.in(InArbHPTWPort).bits.isHptwReq := true.B
+  arb2.io.in(InArbHPTWPort).bits.isLLptw := false.B
   arb2.io.in(InArbHPTWPort).bits.hptwId := hptw_req_arb.io.out.bits.id
   hptw_req_arb.io.out.ready := arb2.io.in(InArbHPTWPort).ready
   val hartId = p(XSCoreParamsKey).HartId
@@ -198,14 +198,14 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   mq_arb.io.in(0).valid := cache.io.resp.valid && !cache.io.resp.bits.hit &&
     !from_pre(cache.io.resp.bits.req_info.source) && !cache.io.resp.bits.isHptwReq && // hptw reqs are not sent to missqueue
     (cache.io.resp.bits.bypassed || (
-      ((!cache.io.resp.bits.toFsm.l2Hit || cache.io.resp.bits.toFsm.stage1Hit) && !cache.io.resp.bits.isHptwReq && (cache.io.resp.bits.isFirst || !ptw.io.req.ready)) // send to ptw, is first or ptw is busy;
-      || (cache.io.resp.bits.toFsm.l2Hit && !llptw.io.in.ready) // send to llptw, llptw is full
+      ((!cache.io.resp.bits.toFsm.l1Hit || cache.io.resp.bits.toFsm.stage1Hit) && !cache.io.resp.bits.isHptwReq && (cache.io.resp.bits.isFirst || !ptw.io.req.ready)) // send to ptw, is first or ptw is busy;
+      || (cache.io.resp.bits.toFsm.l1Hit && !llptw.io.in.ready) // send to llptw, llptw is full
     ))
 
   mq_arb.io.in(0).bits.req_info :=  cache.io.resp.bits.req_info
   mq_arb.io.in(0).bits.isHptwReq := false.B
   mq_arb.io.in(0).bits.hptwId :=  DontCare
-  mq_arb.io.in(0).bits.isLLptw := cache.io.resp.bits.toFsm.l2Hit
+  mq_arb.io.in(0).bits.isLLptw := cache.io.resp.bits.toFsm.l1Hit
   mq_arb.io.in(1).bits.req_info := llptw.io.cache.bits
   mq_arb.io.in(1).bits.isHptwReq := false.B
   mq_arb.io.in(1).bits.hptwId := DontCare
@@ -221,7 +221,7 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
 
   llptw.io.in.valid := cache.io.resp.valid &&
     !cache.io.resp.bits.hit &&
-    cache.io.resp.bits.toFsm.l2Hit &&
+    cache.io.resp.bits.toFsm.l1Hit &&
     !cache.io.resp.bits.bypassed &&
     !cache.io.resp.bits.isHptwReq
   llptw.io.in.bits.req_info := cache.io.resp.bits.req_info
@@ -247,17 +247,20 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
     (!cache.io.resp.bits.hit && cache.io.resp.bits.isHptwReq) -> hptw.io.req.ready,
     (cache.io.resp.bits.hit && cache.io.resp.bits.isHptwReq) -> hptw_resp_arb.io.in(HptwRespArbCachePort).ready,
     cache.io.resp.bits.hit -> outReady(cache.io.resp.bits.req_info.source, outArbCachePort),
-    (cache.io.resp.bits.toFsm.l2Hit && !cache.io.resp.bits.bypassed && llptw.io.in.ready) -> llptw.io.in.ready,
+    (cache.io.resp.bits.toFsm.l1Hit && !cache.io.resp.bits.bypassed && llptw.io.in.ready) -> llptw.io.in.ready,
     (cache.io.resp.bits.bypassed || cache.io.resp.bits.isFirst) -> mq_arb.io.in(0).ready
   ))
 
   // NOTE: missQueue req has higher priority
-  ptw.io.req.valid := cache.io.resp.valid && !cache.io.resp.bits.hit && !cache.io.resp.bits.toFsm.l2Hit &&
+  ptw.io.req.valid := cache.io.resp.valid && !cache.io.resp.bits.hit && !cache.io.resp.bits.toFsm.l1Hit &&
     !cache.io.resp.bits.bypassed &&
     !cache.io.resp.bits.isFirst &&
     !cache.io.resp.bits.isHptwReq
   ptw.io.req.bits.req_info := cache.io.resp.bits.req_info
-  ptw.io.req.bits.l1Hit := cache.io.resp.bits.toFsm.l1Hit
+  if (EnableSv48) {
+    ptw.io.req.bits.l3Hit.get := cache.io.resp.bits.toFsm.l3Hit.get
+  }
+  ptw.io.req.bits.l2Hit := cache.io.resp.bits.toFsm.l2Hit
   ptw.io.req.bits.ppn := cache.io.resp.bits.toFsm.ppn
   ptw.io.req.bits.stage1Hit := cache.io.resp.bits.toFsm.stage1Hit
   ptw.io.req.bits.stage1 := cache.io.resp.bits.stage1
@@ -269,8 +272,11 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   hptw.io.req.bits.gvpn := cache.io.resp.bits.req_info.vpn
   hptw.io.req.bits.id := cache.io.resp.bits.toHptw.id
   hptw.io.req.bits.source := cache.io.resp.bits.req_info.source
-  hptw.io.req.bits.l1Hit := cache.io.resp.bits.toHptw.l1Hit
+  if (EnableSv48) {
+    hptw.io.req.bits.l3Hit.get := cache.io.resp.bits.toHptw.l3Hit.get
+  }
   hptw.io.req.bits.l2Hit := cache.io.resp.bits.toHptw.l2Hit
+  hptw.io.req.bits.l1Hit := cache.io.resp.bits.toHptw.l1Hit
   hptw.io.req.bits.ppn := cache.io.resp.bits.toHptw.ppn
   hptw.io.req.bits.bypassed := cache.io.resp.bits.toHptw.bypassed
   hptw.io.sfence := sfence_dup(8)
@@ -399,7 +405,7 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   val refill_from_llptw = mem_resp_from_llptw
   val refill_from_ptw = mem_resp_from_ptw
   val refill_from_hptw = mem_resp_from_hptw
-  val refill_level = Mux(refill_from_llptw, 2.U, Mux(refill_from_ptw, RegEnable(ptw.io.refill.level, 0.U, ptw.io.mem.req.fire), RegEnable(hptw.io.refill.level, 0.U, hptw.io.mem.req.fire)))
+  val refill_level = Mux(refill_from_llptw, 0.U, Mux(refill_from_ptw, RegEnable(ptw.io.refill.level, 0.U, ptw.io.mem.req.fire), RegEnable(hptw.io.refill.level, 0.U, hptw.io.mem.req.fire)))
   val refill_valid = mem_resp_done && !flush && !flush_latch(mem.d.bits.source) && !hptw_bypassed
 
   cache.io.refill.valid := GatedValidRegNext(refill_valid, false.B)
@@ -481,7 +487,7 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
 
   // Timing: Maybe need to do some optimization or even add one more cycle
   for (i <- 0 until PtwWidth) {
-    mergeArb(i).in(outArbCachePort).valid := cache.io.resp.valid && cache.io.resp.bits.hit && cache.io.resp.bits.req_info.source===i.U && !cache.io.resp.bits.isHptwReq 
+    mergeArb(i).in(outArbCachePort).valid := cache.io.resp.valid && cache.io.resp.bits.hit && cache.io.resp.bits.req_info.source===i.U && !cache.io.resp.bits.isHptwReq
     mergeArb(i).in(outArbCachePort).bits.s2xlate := cache.io.resp.bits.req_info.s2xlate
     mergeArb(i).in(outArbCachePort).bits.s1 := cache.io.resp.bits.stage1
     mergeArb(i).in(outArbCachePort).bits.s2 := cache.io.resp.bits.toHptw.resp
@@ -545,15 +551,15 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
       val ptw_resp = Wire(new PtwMergeEntry(tagLen = sectorvpnLen, hasPerm = true, hasLevel = true))
       ptw_resp.ppn := pte_in.ppn(ppnLen - 1, sectortlbwidth)
       ptw_resp.ppn_low := pte_in.ppn(sectortlbwidth - 1, 0)
-      ptw_resp.level.map(_ := 2.U)
+      ptw_resp.level.map(_ := 0.U)
       ptw_resp.perm.map(_ := pte_in.getPerm())
       ptw_resp.tag := vpn(vpnLen - 1, sectortlbwidth)
-      ptw_resp.pf := (if (af_first) !af else true.B) && (pte_in.isPf(2.U) || !pte_in.isLeaf())
-      ptw_resp.af := (if (!af_first) pte_in.isPf(2.U) else true.B) && (af || Mux(s2xlate === allStage, false.B, pte_in.isAf()))
+      ptw_resp.pf := (if (af_first) !af else true.B) && (pte_in.isPf(0.U) || !pte_in.isLeaf())
+      ptw_resp.af := (if (!af_first) pte_in.isPf(0.U) else true.B) && (af || Mux(s2xlate === allStage, false.B, pte_in.isAf()))
       ptw_resp.v := !ptw_resp.pf
       ptw_resp.prefetch := DontCare
       ptw_resp.asid := Mux(hasS2xlate, vsatp.asid, satp.asid)
-      ptw_resp.vmid.map(_ := hgatp.asid) 
+      ptw_resp.vmid.map(_ := hgatp.asid)
       ptw_merge_resp.entry(i) := ptw_resp
     }
     ptw_merge_resp.pteidx := UIntToOH(vpn(sectortlbwidth - 1, 0)).asBools
@@ -566,10 +572,10 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
     val ptw_sector_resp = Wire(new PtwSectorResp)
     ptw_sector_resp.entry.tag := pte.entry(OHToUInt(pte.pteidx)).tag
     ptw_sector_resp.entry.asid := pte.entry(OHToUInt(pte.pteidx)).asid
-    ptw_sector_resp.entry.vmid.map(_ := pte.entry(OHToUInt(pte.pteidx)).vmid.getOrElse(0.U)) 
+    ptw_sector_resp.entry.vmid.map(_ := pte.entry(OHToUInt(pte.pteidx)).vmid.getOrElse(0.U))
     ptw_sector_resp.entry.ppn := pte.entry(OHToUInt(pte.pteidx)).ppn
     ptw_sector_resp.entry.perm.map(_ := pte.entry(OHToUInt(pte.pteidx)).perm.getOrElse(0.U.asTypeOf(new PtePermBundle)))
-    ptw_sector_resp.entry.level.map(_ := pte.entry(OHToUInt(pte.pteidx)).level.getOrElse(0.U(2.W)))
+    ptw_sector_resp.entry.level.map(_ := pte.entry(OHToUInt(pte.pteidx)).level.getOrElse(0.U(log2Up(Level + 1).W)))
     ptw_sector_resp.entry.prefetch := pte.entry(OHToUInt(pte.pteidx)).prefetch
     ptw_sector_resp.entry.v := pte.entry(OHToUInt(pte.pteidx)).v
     ptw_sector_resp.af := pte.entry(OHToUInt(pte.pteidx)).af
@@ -616,7 +622,7 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
   }
 
   // print configs
-  println(s"${l2tlbParams.name}: a ptw, a llptw with size ${l2tlbParams.llptwsize}, miss queue size ${MissQueueSize} l1:${l2tlbParams.l1Size} fa l2: nSets ${l2tlbParams.l2nSets} nWays ${l2tlbParams.l2nWays} l3: ${l2tlbParams.l3nSets} nWays ${l2tlbParams.l3nWays} blockBytes:${l2tlbParams.blockBytes}")
+  println(s"${l2tlbParams.name}: a ptw, a llptw with size ${l2tlbParams.llptwsize}, miss queue size ${MissQueueSize} l2:${l2tlbParams.l2Size} fa l1: nSets ${l2tlbParams.l1nSets} nWays ${l2tlbParams.l1nWays} l0: ${l2tlbParams.l0nSets} nWays ${l2tlbParams.l0nWays} blockBytes:${l2tlbParams.blockBytes}")
 
   // time out assert
   for (i <- 0 until MemReqWidth) {
diff --git a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
index c74739c514d..8785ed3991b 100644
--- a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
+++ b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
@@ -173,127 +173,19 @@ class CAMTemplate[T <: Data](val gen: T, val set: Int, val readWidth: Int)(impli
   }
 }
 
-class TlbEntry(pageNormal: Boolean, pageSuper: Boolean)(implicit p: Parameters) extends TlbBundle {
-  require(pageNormal || pageSuper)
-
-  val tag = if (!pageNormal) UInt((vpnLen - vpnnLen).W)
-  else UInt(vpnLen.W)
-  val asid = UInt(asidLen.W)
-  val level = if (!pageNormal) Some(UInt(1.W))
-  else if (!pageSuper) None
-  else Some(UInt(2.W))
-  val ppn = if (!pageNormal) UInt((ppnLen - vpnnLen).W)
-  else UInt(ppnLen.W)
-  val perm = new TlbPermBundle
-
-  val g_perm = new TlbPermBundle
-  val vmid = UInt(vmidLen.W)
-  val s2xlate = UInt(2.W)
-
-
-  /** level usage:
-    *  !PageSuper: page is only normal, level is None, match all the tag
-    *  !PageNormal: page is only super, level is a Bool(), match high 9*2 parts
-    *  bits0  0: need mid 9bits
-    *         1: no need mid 9bits
-    *  PageSuper && PageNormal: page hold all the three type,
-    *  bits0  0: need low 9bits
-    *  bits1  0: need mid 9bits
-    */
-
-
-  def hit(vpn: UInt, asid: UInt, nSets: Int = 1, ignoreAsid: Boolean = false, vmid: UInt, hasS2xlate: Bool, onlyS2: Bool): Bool = {
-    val asid_hit = Mux(hasS2xlate && onlyS2, true.B, if (ignoreAsid) true.B else (this.asid === asid))
-    val vmid_hit = Mux(hasS2xlate, this.vmid === vmid, true.B)
-
-    // NOTE: for timing, dont care low set index bits at hit check
-    //       do not need store the low bits actually
-    if (!pageSuper) asid_hit && drop_set_equal(vpn, tag, nSets) && vmid_hit
-    else if (!pageNormal) {
-      val tag_match_hi = tag(vpnnLen*2-1, vpnnLen) === vpn(vpnnLen*3-1, vpnnLen*2)
-      val tag_match_mi = tag(vpnnLen-1, 0) === vpn(vpnnLen*2-1, vpnnLen)
-      val tag_match = tag_match_hi && (level.get.asBool || tag_match_mi)
-      asid_hit && tag_match && vmid_hit
-    }
-    else {
-      val tmp_level = level.get
-      val tag_match_hi = tag(vpnnLen*3-1, vpnnLen*2) === vpn(vpnnLen*3-1, vpnnLen*2)
-      val tag_match_mi = tag(vpnnLen*2-1, vpnnLen) === vpn(vpnnLen*2-1, vpnnLen)
-      val tag_match_lo = tag(vpnnLen-1, 0) === vpn(vpnnLen-1, 0) // if pageNormal is false, this will always be false
-      val tag_match = tag_match_hi && (tmp_level(1) || tag_match_mi) && (tmp_level(0) || tag_match_lo)
-      asid_hit && tag_match && vmid_hit
-    }
-  }
-
-  def apply(item: PtwRespS2, pm: PMPConfig): TlbEntry = {
-    this.asid := item.s1.entry.asid
-    val inner_level = item.s1.entry.level.getOrElse(0.U) max item.s2.entry.level.getOrElse(0.U)
-    this.level.map(_ := { if (pageNormal && pageSuper) MuxLookup(inner_level, 0.U)(Seq(
-      0.U -> 3.U,
-      1.U -> 1.U,
-      2.U -> 0.U ))
-    else if (pageSuper) ~inner_level(0)
-    else 0.U })
-    val s1tag = {if (pageNormal) Cat(item.s1.entry.tag, OHToUInt(item.s1.pteidx)) else item.s1.entry.tag(sectorvpnLen - 1, vpnnLen - sectortlbwidth)}
-    val s2tag = {if (pageNormal) item.s2.entry.tag else item.s2.entry.tag(vpnLen - 1, vpnnLen)}
-    this.tag := Mux(item.s2xlate === onlyStage2, s2tag, s1tag)
-
-    val s1ppn = {
-      if (!pageNormal) item.s1.entry.ppn(sectorgvpnLen - 1, vpnnLen - sectortlbwidth)
-      else Cat(item.s1.entry.ppn, item.s1.ppn_low(OHToUInt(item.s1.pteidx)))
-    }
-    val s2ppn = {
-      if (!pageNormal) item.s2.entry.ppn(ppnLen - 1, vpnnLen)
-      else item.s2.entry.ppn
-    }
-    this.ppn := Mux(item.s2xlate === noS2xlate || item.s2xlate === onlyStage1, s1ppn, s2ppn)
-    this.perm.apply(item.s1)
-    this.vmid := item.s1.entry.vmid.getOrElse(0.U)
-    this.g_perm.applyS2(item.s2)
-    this.s2xlate := item.s2xlate
-    this
-  }
-
-  // 4KB is normal entry, 2MB/1GB is considered as super entry
-  def is_normalentry(): Bool = {
-    if (!pageSuper) { true.B }
-    else if (!pageNormal) { false.B }
-    else { level.get === 0.U }
-  }
-
-
-  def genPPN(saveLevel: Boolean = false, valid: Bool = false.B)(vpn: UInt) : UInt = {
-    val inner_level = level.getOrElse(0.U)
-    val ppn_res = if (!pageSuper) ppn
-    else if (!pageNormal) Cat(ppn(ppnLen-vpnnLen-1, vpnnLen),
-      Mux(inner_level(0), vpn(vpnnLen*2-1, vpnnLen), ppn(vpnnLen-1,0)),
-      vpn(vpnnLen-1, 0))
-    else Cat(ppn(ppnLen-1, vpnnLen*2),
-      Mux(inner_level(1), vpn(vpnnLen*2-1, vpnnLen), ppn(vpnnLen*2-1, vpnnLen)),
-      Mux(inner_level(0), vpn(vpnnLen-1, 0), ppn(vpnnLen-1, 0)))
-
-    if (saveLevel) Cat(ppn(ppn.getWidth-1, vpnnLen*2), RegEnable(ppn_res(vpnnLen*2-1, 0), valid))
-    else ppn_res
-  }
-
-  override def toPrintable: Printable = {
-    val inner_level = level.getOrElse(2.U)
-    p"asid: ${asid} level:${inner_level} vpn:${Hexadecimal(tag)} ppn:${Hexadecimal(ppn)} perm:${perm}"
-  }
-
-}
-
 class TlbSectorEntry(pageNormal: Boolean, pageSuper: Boolean)(implicit p: Parameters) extends TlbBundle {
-  require(pageNormal || pageSuper)
+  require(pageNormal && pageSuper)
 
-  val tag = if (!pageNormal) UInt((vpnLen - vpnnLen).W)
-            else UInt(sectorvpnLen.W)
+  val tag = UInt(sectorvpnLen.W)
   val asid = UInt(asidLen.W)
-  val level = if (!pageNormal) Some(UInt(1.W))
-              else if (!pageSuper) None
-              else Some(UInt(2.W))
-  val ppn = if (!pageNormal) UInt((ppnLen - vpnnLen).W)
-            else UInt(sectorppnLen.W) //only used when disable s2xlate
+  /* level, 11: 512GB size page(only for sv48)
+            10: 1GB size page
+            01: 2MB size page
+            00: 4KB size page
+     future sv57 extension should change level width
+  */
+  val level = Some(UInt(2.W))
+  val ppn = UInt(sectorppnLen.W)
   val perm = new TlbSectorPermBundle
   val valididx = Vec(tlbcontiguous, Bool())
   val pteidx = Vec(tlbcontiguous, Bool())
@@ -320,23 +212,21 @@ class TlbSectorEntry(pageNormal: Boolean, pageSuper: Boolean)(implicit p: Parame
     val vmid_hit = Mux(hasS2xlate, this.vmid === vmid, true.B)
     val isPageSuper = !(level.getOrElse(0.U) === 0.U)
     val pteidx_hit = Mux(hasS2xlate && !isPageSuper && !onlyS1, pteidx(vpn(2, 0)), true.B)
-    // NOTE: for timing, dont care low set index bits at hit check
-    //       do not need store the low bits actually
-    if (!pageSuper) asid_hit && drop_set_equal(vpn(vpn.getWidth - 1, sectortlbwidth), tag, nSets) && addr_low_hit && vmid_hit && pteidx_hit
-    else if (!pageNormal) {
-      val tag_match_hi = tag(vpnnLen * 2 - 1, vpnnLen) === vpn(vpnnLen * 3 - 1, vpnnLen * 2)
-      val tag_match_mi = tag(vpnnLen - 1, 0) === vpn(vpnnLen * 2 - 1, vpnnLen)
-      val tag_match = tag_match_hi && (level.get.asBool || tag_match_mi)
-      asid_hit && tag_match && addr_low_hit && vmid_hit && pteidx_hit
+
+    val tmp_level = level.get
+    val tag_matchs = Wire(Vec(Level + 1, Bool()))
+    tag_matchs(0) := tag(vpnnLen - sectortlbwidth - 1, 0) === vpn(vpnnLen - 1, sectortlbwidth)
+    for (i <- 1 until Level + 1) {
+      tag_matchs(i) := tag(vpnnLen * (i + 1) - sectortlbwidth - 1, vpnnLen * i - sectortlbwidth) === vpn(vpnnLen * (i + 1) - 1, vpnnLen * i)
     }
-    else {
-      val tmp_level = level.get
-      val tag_match_hi = tag(vpnnLen * 3 - sectortlbwidth - 1, vpnnLen * 2 - sectortlbwidth) === vpn(vpnnLen * 3 - 1, vpnnLen * 2)
-      val tag_match_mi = tag(vpnnLen * 2 - sectortlbwidth - 1, vpnnLen - sectortlbwidth) === vpn(vpnnLen * 2 - 1, vpnnLen)
-      val tag_match_lo = tag(vpnnLen - sectortlbwidth - 1, 0) === vpn(vpnnLen - 1, sectortlbwidth) // if pageNormal is false, this will always be false
-      val tag_match = tag_match_hi && (tmp_level(1) || tag_match_mi) && (tmp_level(0) || tag_match_lo)
-      asid_hit && tag_match && addr_low_hit && vmid_hit && pteidx_hit
+
+    val level_matchs = Wire(Vec(Level + 1, Bool()))
+    for (i <- 0 until Level) {
+      level_matchs(i) := tag_matchs(i) || tmp_level >= (i + 1).U
     }
+    level_matchs(Level) := tag_matchs(Level)
+
+    asid_hit && level_matchs.asUInt.andR && addr_low_hit && vmid_hit && pteidx_hit
   }
 
   def wbhit(data: PtwRespS2, asid: UInt, nSets: Int = 1, ignoreAsid: Boolean = false, s2xlate: UInt): Bool = {
@@ -357,25 +247,20 @@ class TlbSectorEntry(pageNormal: Boolean, pageSuper: Boolean)(implicit p: Parame
     ))
     wb_valididx := Mux(s2xlate === onlyStage2, VecInit(UIntToOH(data.s2.entry.tag(sectortlbwidth - 1, 0)).asBools), data.s1.valididx)
     val s2xlate_hit = s2xlate === this.s2xlate
-    // NOTE: for timing, dont care low set index bits at hit check
-    //       do not need store the low bits actually
-    if (!pageSuper) {
-      vpn_hit := asid_hit && drop_set_equal(vpn(vpn.getWidth - 1, sectortlbwidth), tag, nSets)
-    }
-    else if (!pageNormal) {
-      val tag_match_hi = tag(vpnnLen * 2 - 1, vpnnLen - sectortlbwidth) === vpn(vpnnLen * 3 - 1, vpnnLen * 2)
-      val tag_match_mi = tag(vpnnLen - 1, 0) === vpn(vpnnLen * 2 - 1, vpnnLen)
-      val tag_match = tag_match_hi && (level.get.asBool || tag_match_mi)
-      vpn_hit := asid_hit && tag_match
+
+    val tmp_level = level.get
+    val tag_matchs = Wire(Vec(Level + 1, Bool()))
+    tag_matchs(0) := tag(vpnnLen - sectortlbwidth - 1, 0) === vpn(vpnnLen - 1, sectortlbwidth)
+    for (i <- 1 until Level + 1) {
+      tag_matchs(i) := tag(vpnnLen * (i + 1) - sectortlbwidth - 1, vpnnLen * i - sectortlbwidth) === vpn(vpnnLen * (i + 1) - 1, vpnnLen * i)
     }
-    else {
-      val tmp_level = level.get
-      val tag_match_hi = tag(vpnnLen * 3 - sectortlbwidth - 1, vpnnLen * 2 - sectortlbwidth) === vpn(vpnnLen * 3 - 1, vpnnLen * 2)
-      val tag_match_mi = tag(vpnnLen * 2 - sectortlbwidth - 1, vpnnLen - sectortlbwidth) === vpn(vpnnLen * 2 - 1, vpnnLen)
-      val tag_match_lo = tag(vpnnLen - sectortlbwidth - 1, 0) === vpn(vpnnLen - 1, sectortlbwidth) // if pageNormal is false, this will always be false
-      val tag_match = tag_match_hi && (tmp_level(1) || tag_match_mi) && (tmp_level(0) || tag_match_lo)
-      vpn_hit := asid_hit && tag_match
+
+    val level_matchs = Wire(Vec(Level + 1, Bool()))
+    for (i <- 0 until Level) {
+      level_matchs(i) := tag_matchs(i) || tmp_level >= (i + 1).U
     }
+    level_matchs(Level) := tag_matchs(Level)
+    vpn_hit := asid_hit && level_matchs.asUInt.andR
 
     for (i <- 0 until tlbcontiguous) {
       index_hit(i) := wb_valididx(i) && valididx(i)
@@ -395,59 +280,41 @@ class TlbSectorEntry(pageNormal: Boolean, pageSuper: Boolean)(implicit p: Parame
     val inner_level = MuxLookup(item.s2xlate, 2.U)(Seq(
       onlyStage1 -> item.s1.entry.level.getOrElse(0.U),
       onlyStage2 -> item.s2.entry.level.getOrElse(0.U),
-      allStage -> (item.s1.entry.level.getOrElse(0.U) max item.s2.entry.level.getOrElse(0.U)),
+      allStage -> (item.s1.entry.level.getOrElse(0.U) min item.s2.entry.level.getOrElse(0.U)),
       noS2xlate -> item.s1.entry.level.getOrElse(0.U)
     ))
-    this.level.map(_ := { if (pageNormal && pageSuper) MuxLookup(inner_level, 0.U)(Seq(
-                                                        0.U -> 3.U,
-                                                        1.U -> 1.U,
-                                                        2.U -> 0.U ))
-                          else if (pageSuper) ~inner_level(0)
-                          else 0.U })
+    this.level.map(_ := inner_level)
     this.perm.apply(item.s1)
 
-    val s1tag = {if (pageNormal) item.s1.entry.tag else item.s1.entry.tag(sectorvpnLen - 1, vpnnLen - sectortlbwidth)}
-    val s2tag = {if (pageNormal) item.s2.entry.tag(vpnLen - 1, sectortlbwidth) else item.s2.entry.tag(vpnLen - 1, vpnnLen)}
+    val s1tag = item.s1.entry.tag
+    val s2tag = item.s2.entry.tag(vpnLen - 1, sectortlbwidth)
     // if stage1 page is larger than stage2 page, need to merge s1tag and s2tag.
-    val s1tagFix = {
-      if (pageNormal){
-        MuxCase(s1tag, Seq(
-          (item.s1.entry.level.getOrElse(0.U) === 0.U && item.s2.entry.level.getOrElse(0.U) === 1.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 2 - 1,  vpnnLen), 0.U((vpnnLen - sectortlbwidth).W)),
-          (item.s1.entry.level.getOrElse(0.U) === 0.U && item.s2.entry.level.getOrElse(0.U) === 2.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 2 - 1,  sectortlbwidth)),
-          (item.s1.entry.level.getOrElse(0.U) === 1.U && item.s2.entry.level.getOrElse(0.U) === 2.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen - sectortlbwidth), item.s2.entry.tag(vpnnLen - 1,  sectortlbwidth))
-        ))
-      } else {
-        MuxCase(s1tag, Seq(
-          (item.s1.entry.level.getOrElse(0.U) === 0.U && item.s2.entry.level.getOrElse(0.U) === 1.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 2 - 1,  vpnnLen))
-        ))
-      }}
+    val s1tagFix = MuxCase(s1tag, Seq(
+      (item.s1.entry.level.getOrElse(0.U) === 3.U && item.s2.entry.level.getOrElse(0.U) === 2.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 3 - 1, vpnnLen * 2), 0.U((vpnnLen * 2 - sectortlbwidth).W)),
+      (item.s1.entry.level.getOrElse(0.U) === 3.U && item.s2.entry.level.getOrElse(0.U) === 1.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 3 - 1, vpnnLen), 0.U((vpnnLen - sectortlbwidth).W)),
+      (item.s1.entry.level.getOrElse(0.U) === 3.U && item.s2.entry.level.getOrElse(0.U) === 0.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 3 - 1, sectortlbwidth)),
+      (item.s1.entry.level.getOrElse(0.U) === 2.U && item.s2.entry.level.getOrElse(0.U) === 1.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 2 - 1, vpnnLen), 0.U((vpnnLen - sectortlbwidth).W)),
+      (item.s1.entry.level.getOrElse(0.U) === 2.U && item.s2.entry.level.getOrElse(0.U) === 0.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), item.s2.entry.tag(vpnnLen * 2 - 1, sectortlbwidth)),
+      (item.s1.entry.level.getOrElse(0.U) === 1.U && item.s2.entry.level.getOrElse(0.U) === 0.U) -> Cat(item.s1.entry.tag(sectorvpnLen - 1, vpnnLen - sectortlbwidth), item.s2.entry.tag(vpnnLen - 1, sectortlbwidth))
+    ))
     this.tag := Mux(item.s2xlate === onlyStage2, s2tag, Mux(item.s2xlate === allStage, s1tagFix, s1tag))
-    val s2page_pageSuper = item.s2.entry.level.getOrElse(0.U) =/= 2.U
+    val s2page_pageSuper = item.s2.entry.level.getOrElse(0.U) =/= 0.U
     this.pteidx := Mux(item.s2xlate === onlyStage2, VecInit(UIntToOH(item.s2.entry.tag(sectortlbwidth - 1, 0)).asBools),  item.s1.pteidx)
     val s2_valid = Mux(s2page_pageSuper, VecInit(Seq.fill(tlbcontiguous)(true.B)), VecInit(UIntToOH(item.s2.entry.tag(sectortlbwidth - 1, 0)).asBools))
     this.valididx := Mux(item.s2xlate === onlyStage2, s2_valid, item.s1.valididx)
     // if stage2 page is larger than stage1 page, need to merge s2tag and s2ppn to get a new s2ppn.
-    val s1ppn = {
-      if (!pageNormal) item.s1.entry.ppn(sectorgvpnLen - 1, vpnnLen - sectortlbwidth) else item.s1.entry.ppn
-    }
+    val s1ppn = item.s1.entry.ppn
     val s1ppn_low = item.s1.ppn_low
-    val s2ppn = {
-      if (!pageNormal)
-        MuxLookup(item.s2.entry.level.getOrElse(0.U), item.s2.entry.ppn(ppnLen - 1, vpnnLen))(Seq(
-          0.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen * 2), item.s2.entry.tag(vpnnLen * 2 - 1, vpnnLen)),
-        ))
-      else
-        MuxLookup(item.s2.entry.level.getOrElse(0.U), item.s2.entry.ppn(ppnLen - 1, sectortlbwidth))(Seq(
-          0.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen * 2), item.s2.entry.tag(vpnnLen * 2 - 1, sectortlbwidth)),
-          1.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen), item.s2.entry.tag(vpnnLen - 1, sectortlbwidth))
-        ))
-    }
-    val s2ppn_tmp = {
-      MuxLookup(item.s2.entry.level.getOrElse(0.U), item.s2.entry.ppn(ppnLen - 1, 0))(Seq(
-        0.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen * 2), item.s2.entry.tag(vpnnLen * 2 - 1, 0)),
-        1.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen), item.s2.entry.tag(vpnnLen - 1, 0))
-      ))
-    }
+    val s2ppn = MuxLookup(item.s2.entry.level.getOrElse(0.U), item.s2.entry.ppn(ppnLen - 1, sectortlbwidth))(Seq(
+      3.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen * 3), item.s2.entry.tag(vpnnLen * 3 - 1, sectortlbwidth)),
+      2.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen * 2), item.s2.entry.tag(vpnnLen * 2 - 1, sectortlbwidth)),
+      1.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen), item.s2.entry.tag(vpnnLen - 1, sectortlbwidth))
+    ))
+    val s2ppn_tmp = MuxLookup(item.s2.entry.level.getOrElse(0.U), item.s2.entry.ppn(ppnLen - 1, 0))(Seq(
+      3.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen * 3), item.s2.entry.tag(vpnnLen * 3 - 1, 0)),
+      2.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen * 2), item.s2.entry.tag(vpnnLen * 2 - 1, 0)),
+      1.U -> Cat(item.s2.entry.ppn(ppnLen - 1, vpnnLen), item.s2.entry.tag(vpnnLen - 1, 0))
+    ))
     val s2ppn_low = VecInit(Seq.fill(tlbcontiguous)(s2ppn_tmp(sectortlbwidth - 1, 0)))
     this.ppn := Mux(item.s2xlate === noS2xlate || item.s2xlate === onlyStage1, s1ppn, s2ppn)
     this.ppn_low := Mux(item.s2xlate === noS2xlate || item.s2xlate === onlyStage1, s1ppn_low, s2ppn_low)
@@ -467,23 +334,15 @@ class TlbSectorEntry(pageNormal: Boolean, pageSuper: Boolean)(implicit p: Parame
 
   def genPPN(saveLevel: Boolean = false, valid: Bool = false.B)(vpn: UInt) : UInt = {
     val inner_level = level.getOrElse(0.U)
-    val ppn_res = if (!pageSuper) Cat(ppn, ppn_low(vpn(sectortlbwidth - 1, 0)))
-      else if (!pageNormal) Cat(ppn(ppnLen - vpnnLen - 1, vpnnLen),
-        Mux(inner_level(0), vpn(vpnnLen * 2 - 1, vpnnLen), ppn(vpnnLen - 1,0)),
-        vpn(vpnnLen - 1, 0))
-      else Cat(ppn(sectorppnLen - 1, vpnnLen * 2 - sectortlbwidth),
-        Mux(inner_level(1), vpn(vpnnLen * 2 - 1, vpnnLen), ppn(vpnnLen * 2 - sectortlbwidth - 1, vpnnLen - sectortlbwidth)),
-        Mux(inner_level(0), vpn(vpnnLen - 1, 0), Cat(ppn(vpnnLen - sectortlbwidth - 1, 0), ppn_low(vpn(sectortlbwidth - 1, 0)))))
-
-    if (saveLevel) {
-      if (ppn.getWidth == ppnLen - vpnnLen) {
-        Cat(ppn(ppn.getWidth - 1, vpnnLen * 2), RegEnable(ppn_res(vpnnLen * 2 - 1, 0), valid))
-      } else {
-        require(ppn.getWidth == sectorppnLen)
-        Cat(ppn(ppn.getWidth - 1, vpnnLen * 2 - sectortlbwidth), RegEnable(ppn_res(vpnnLen * 2 - 1, 0), valid))
-      }
-    }
-    else ppn_res
+    val ppn_res = Cat(ppn(sectorppnLen - 1, vpnnLen * 3 - sectortlbwidth),
+      Mux(inner_level >= "b11".U , vpn(vpnnLen * 3 - 1, vpnnLen * 2), ppn(vpnnLen * 3 - sectortlbwidth - 1, vpnnLen * 2 - sectortlbwidth)),
+      Mux(inner_level >= "b10".U , vpn(vpnnLen * 2 - 1, vpnnLen), ppn(vpnnLen * 2 - sectortlbwidth - 1, vpnnLen - sectortlbwidth)),
+      Mux(inner_level >= "b01".U , vpn(vpnnLen - 1, 0), Cat(ppn(vpnnLen - sectortlbwidth - 1, 0), ppn_low(vpn(sectortlbwidth - 1, 0)))))
+
+    if (saveLevel)
+      RegEnable(ppn_res, valid)
+    else
+      ppn_res
   }
 
   def hasS2xlate(): Bool = {
@@ -795,9 +654,11 @@ class PteBundle(implicit p: Parameters) extends PtwBundle{
   }
 
   def unaligned(level: UInt) = {
-    isLeaf() && !(level === 2.U ||
-                  level === 1.U && ppn(vpnnLen-1,   0) === 0.U ||
-                  level === 0.U && ppn(vpnnLen*2-1, 0) === 0.U)
+    isLeaf() &&
+      !(level === 0.U ||
+        level === 1.U && ppn(vpnnLen-1,   0) === 0.U ||
+        level === 2.U && ppn(vpnnLen*2-1, 0) === 0.U ||
+        level === 3.U && ppn(vpnnLen*3-1, 0) === 0.U)
   }
 
   def isPf(level: UInt) = {
@@ -806,8 +667,18 @@ class PteBundle(implicit p: Parameters) extends PtwBundle{
 
   // paddr of Xiangshan is 36 bits but ppn of sv39 is 44 bits
   // access fault will be raised when ppn >> ppnLen is not zero
-  def isAf() = {
-    !(ppn_high === 0.U)
+  def isAf(mode: UInt = Sv39): Bool = {
+    val af = WireInit(false.B)
+    if (EnableSv48) {
+      when (mode === Sv39) {
+        af := !(ppn_high === 0.U && ppn(ppnLen - 1, vpnnLen * 3) === 0.U)
+      } .otherwise {
+        af := !(ppn_high === 0.U)
+      }
+    } else {
+      af := !(ppn_high === 0.U)
+    }
+    af
   }
 
   def isStage1Af() = {
@@ -843,7 +714,7 @@ class PtwEntry(tagLen: Int, hasPerm: Boolean = false, hasLevel: Boolean = false)
   val vmid = if (HasHExtension) Some(UInt(vmidLen.W)) else None
   val ppn = UInt(ppnLen.W)
   val perm = if (hasPerm) Some(new PtePermBundle) else None
-  val level = if (hasLevel) Some(UInt(log2Up(Level).W)) else None
+  val level = if (hasLevel) Some(UInt(log2Up(Level + 1).W)) else None
   val prefetch = Bool()
   val v = Bool()
 
@@ -853,12 +724,16 @@ class PtwEntry(tagLen: Int, hasPerm: Boolean = false, hasLevel: Boolean = false)
   }
 
   def genPPN(vpn: UInt): UInt = {
-    if (!hasLevel) ppn
-    else MuxLookup(level.get, 0.U)(Seq(
-          0.U -> Cat(ppn(ppn.getWidth-1, vpnnLen*2), vpn(vpnnLen*2-1, 0)),
-          1.U -> Cat(ppn(ppn.getWidth-1, vpnnLen), vpn(vpnnLen-1, 0)),
-          2.U -> ppn)
-    )
+    if (!hasLevel) {
+      ppn
+    } else {
+      MuxLookup(level.get, 0.U)(Seq(
+        3.U -> Cat(ppn(ppn.getWidth-1, vpnnLen*3), vpn(vpnnLen*3-1, 0)),
+        2.U -> Cat(ppn(ppn.getWidth-1, vpnnLen*2), vpn(vpnnLen*2-1, 0)),
+        1.U -> Cat(ppn(ppn.getWidth-1, vpnnLen), vpn(vpnnLen-1, 0)),
+        0.U -> ppn)
+      )
+    }
   }
 
   //s2xlate control whether compare vmid or not
@@ -870,16 +745,34 @@ class PtwEntry(tagLen: Int, hasPerm: Boolean = false, hasLevel: Boolean = false)
     val vmid_hit = Mux(s2xlate, (this.vmid.getOrElse(0.U) === vmid), true.B)
     if (allType) {
       require(hasLevel)
-      val hit0 = tag(tagLen - 1,    vpnnLen*2) === vpn(tagLen - 1, vpnnLen*2)
-      val hit1 = tag(vpnnLen*2 - 1, vpnnLen)   === vpn(vpnnLen*2 - 1,  vpnnLen)
-      val hit2 = tag(vpnnLen - 1,     0)         === vpn(vpnnLen - 1, 0)
+      val tag_match = Wire(Vec(4, Bool())) // 512GB, 1GB, 2MB or 4KB, not parameterized here
+      for (i <- 0 until 3) {
+        tag_match(i) := tag(vpnnLen * (i + 1) - 1, vpnnLen * i) === vpn(vpnnLen * (i + 1) - 1, vpnnLen * i)
+      }
+      tag_match(3) := tag(tagLen - 1, vpnnLen * 3) === vpn(tagLen - 1, vpnnLen * 3)
+
+      val level_match = MuxLookup(level.getOrElse(0.U), false.B)(Seq(
+        3.U -> tag_match(3),
+        2.U -> (tag_match(3) && tag_match(2)),
+        1.U -> (tag_match(3) && tag_match(2) && tag_match(1)),
+        0.U -> (tag_match(3) && tag_match(2) && tag_match(1) && tag_match(0)))
+      )
 
-      asid_hit && vmid_hit && Mux(level.getOrElse(0.U) === 2.U, hit2 && hit1 && hit0, Mux(level.getOrElse(0.U) === 1.U, hit1 && hit0, hit0))
+      asid_hit && vmid_hit && level_match
     } else if (hasLevel) {
-      val hit0 = tag(tagLen - 1, tagLen - vpnnLen - extendVpnnBits) === vpn(vpnLen - 1, vpnLen - vpnnLen - extendVpnnBits)
-      val hit1 = tag(tagLen - vpnnLen - extendVpnnBits - 1, tagLen - vpnnLen * 2 - extendVpnnBits) === vpn(vpnLen - vpnnLen - extendVpnnBits - 1, vpnLen - vpnnLen * 2 - extendVpnnBits)
+      val tag_match = Wire(Vec(3, Bool())) // SuperPage, 512GB, 1GB or 2MB
+      tag_match(0) := tag(tagLen - 1, tagLen - vpnnLen - extendVpnnBits) === vpn(vpnLen - 1, vpnLen - vpnnLen - extendVpnnBits)
+      for (i <- 1 until 3) {
+        tag_match(i) := tag(tagLen - vpnnLen * i - extendVpnnBits - 1, tagLen - vpnnLen * (i + 1) - extendVpnnBits) === vpn(vpnLen - vpnnLen * i - extendVpnnBits - 1, vpnLen - vpnnLen * (i + 1) - extendVpnnBits)
+      }
+
+      val level_match = MuxLookup(level.getOrElse(0.U), false.B)(Seq(
+        3.U -> tag_match(0),
+        2.U -> (tag_match(0) && tag_match(1)),
+        1.U -> (tag_match(0) && tag_match(1) && tag_match(2)))
+      )
 
-      asid_hit && vmid_hit && Mux(level.getOrElse(0.U) === 0.U, hit0, hit0 && hit1)
+      asid_hit && vmid_hit && level_match
     } else {
       asid_hit && vmid_hit && tag === vpn(vpnLen - 1, vpnLen - tagLen)
     }
@@ -1108,51 +1001,32 @@ class HptwResp(implicit p: Parameters) extends PtwBundle {
 
   def genPPNS2(vpn: UInt): UInt = {
     MuxLookup(entry.level.get, 0.U)(Seq(
-      0.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, vpnnLen * 2), vpn(vpnnLen * 2 - 1, 0)),
+      3.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, vpnnLen * 3), vpn(vpnnLen * 3 - 1, 0)),
+      2.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, vpnnLen * 2), vpn(vpnnLen * 2 - 1, 0)),
       1.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, vpnnLen), vpn(vpnnLen - 1, 0)),
-      2.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, 0))
+      0.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, 0))
     ))
   }
 
   def hit(gvpn: UInt, vmid: UInt): Bool = {
     val vmid_hit = this.entry.vmid.getOrElse(0.U) === vmid
-    val hit0 = entry.tag(vpnLen - 1, vpnnLen * 2) === gvpn(vpnLen - 1, vpnnLen * 2)
-    val hit1 = entry.tag(vpnnLen * 2  - 1, vpnnLen) === gvpn(vpnnLen * 2 - 1, vpnnLen)
-    val hit2 = entry.tag(vpnnLen - 1, 0) === gvpn(vpnnLen - 1, 0)
-    vmid_hit && Mux(entry.level.getOrElse(0.U) === 2.U, hit2 && hit1 && hit0, Mux(entry.level.getOrElse(0.U) === 1.U, hit1 && hit0, hit0))
-  }
-}
-
-class PtwResptomerge (implicit p: Parameters) extends PtwBundle {
-  val entry = UInt(blockBits.W)
-  val vpn = UInt(vpnLen.W)
-  val level = UInt(log2Up(Level).W)
-  val pf = Bool()
-  val af = Bool()
-  val asid = UInt(asidLen.W)
+    val tag_match = Wire(Vec(4, Bool())) // 512GB, 1GB, 2MB or 4KB, not parameterized here
+    for (i <- 0 until 3) {
+      tag_match(i) := entry.tag(vpnnLen * (i + 1)  - 1, vpnnLen * i) === gvpn(vpnnLen * (i + 1)  - 1, vpnnLen * i)
+    }
+    tag_match(3) := entry.tag(vpnLen - 1, vpnnLen * 3) === gvpn(vpnLen - 1, vpnnLen * 3)
 
-  def apply(pf: Bool, af: Bool, level: UInt, pte: UInt, vpn: UInt, asid: UInt) = {
-    this.entry := pte
-    this.pf := pf
-    this.af := af
-    this.level := level
-    this.vpn := vpn
-    this.asid := asid
-  }
+    val level_match = MuxLookup(entry.level.getOrElse(0.U), false.B)(Seq(
+      3.U -> tag_match(3),
+      2.U -> (tag_match(3) && tag_match(2)),
+      1.U -> (tag_match(3) && tag_match(2) && tag_match(1)),
+      0.U -> (tag_match(3) && tag_match(2) && tag_match(1) && tag_match(0)))
+    )
 
-  override def toPrintable: Printable = {
-    p"entry:${entry} pf:${pf} af:${af}"
+    vmid_hit && level_match
   }
 }
 
-class PtwRespwithMemIdx(implicit p: Parameters) extends PtwResp {
-  val memidx = new MemBlockidxBundle
-}
-
-class PtwSectorRespwithMemIdx(implicit p: Parameters) extends PtwSectorResp {
-  val memidx = new MemBlockidxBundle
-}
-
 class PtwSectorResp(implicit p: Parameters) extends PtwBundle {
   val entry = new PtwSectorEntry(tagLen = sectorvpnLen, hasPerm = true, hasLevel = true)
   val addr_low = UInt(sectortlbwidth.W)
@@ -1165,9 +1039,10 @@ class PtwSectorResp(implicit p: Parameters) extends PtwBundle {
 
   def genPPN(vpn: UInt): UInt = {
     MuxLookup(entry.level.get, 0.U)(Seq(
-      0.U -> Cat(entry.ppn(entry.ppn.getWidth-1, vpnnLen * 2 - sectortlbwidth), vpn(vpnnLen*2-1, 0)),
-      1.U -> Cat(entry.ppn(entry.ppn.getWidth-1, vpnnLen - sectortlbwidth), vpn(vpnnLen-1, 0)),
-      2.U -> Cat(entry.ppn(entry.ppn.getWidth-1, 0), ppn_low(vpn(sectortlbwidth - 1, 0))))
+      3.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, vpnnLen * 3 - sectortlbwidth), vpn(vpnnLen * 3 - 1, 0)),
+      2.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, vpnnLen * 2 - sectortlbwidth), vpn(vpnnLen * 2 - 1, 0)),
+      1.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, vpnnLen - sectortlbwidth), vpn(vpnnLen - 1, 0)),
+      0.U -> Cat(entry.ppn(entry.ppn.getWidth - 1, 0), ppn_low(vpn(sectortlbwidth - 1, 0))))
     )
   }
 
@@ -1177,18 +1052,36 @@ class PtwSectorResp(implicit p: Parameters) extends PtwBundle {
     val asid_hit = if (ignoreAsid) true.B else (this.entry.asid === asid)
     val vmid_hit = Mux(s2xlate, this.entry.vmid.getOrElse(0.U) === vmid, true.B)
     if (allType) {
-      val hit0 = entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth) === vpn(vpnLen - 1, vpnnLen * 2)
-      val hit1 = entry.tag(vpnnLen * 2 - sectortlbwidth - 1, vpnnLen - sectortlbwidth)   === vpn(vpnnLen * 2 - 1,  vpnnLen)
-      val hit2 = entry.tag(vpnnLen - sectortlbwidth - 1, 0) === vpn(vpnnLen - 1, sectortlbwidth)
       val addr_low_hit = valididx(vpn(sectortlbwidth - 1, 0))
+      val tag_match = Wire(Vec(4, Bool())) // 512GB, 1GB, 2MB or 4KB, not parameterized here
+      tag_match(0) := entry.tag(vpnnLen - sectortlbwidth - 1, 0) === vpn(vpnnLen - 1, sectortlbwidth)
+      for (i <- 1 until 3) {
+        tag_match(i) := entry.tag(vpnnLen * (i + 1) - sectortlbwidth - 1, vpnnLen * i - sectortlbwidth) === vpn(vpnnLen * (i + 1) - 1, vpnnLen * i)
+      }
+      tag_match(3) := entry.tag(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth) === vpn(vpnLen - 1, vpnnLen * 3)
+
+      val level_match = MuxLookup(entry.level.getOrElse(0.U), false.B)(Seq(
+        3.U -> tag_match(3),
+        2.U -> (tag_match(3) && tag_match(2)),
+        1.U -> (tag_match(3) && tag_match(2) && tag_match(1)),
+        0.U -> (tag_match(3) && tag_match(2) && tag_match(1) && tag_match(0)))
+      )
 
-      asid_hit && vmid_hit && Mux(entry.level.getOrElse(0.U) === 2.U, hit2 && hit1 && hit0, Mux(entry.level.getOrElse(0.U) === 1.U, hit1 && hit0, hit0)) && addr_low_hit
+      asid_hit && vmid_hit && level_match && addr_low_hit
     } else {
-      val hit0 = entry.tag(sectorvpnLen - 1, sectorvpnLen - vpnnLen) === vpn(vpnLen - 1, vpnLen - vpnnLen)
-      val hit1 = entry.tag(sectorvpnLen - vpnnLen - 1, sectorvpnLen - vpnnLen * 2) === vpn(vpnLen - vpnnLen - 1, vpnLen - vpnnLen * 2)
       val addr_low_hit = valididx(vpn(sectortlbwidth - 1, 0))
+      val tag_match = Wire(Vec(3, Bool())) // SuperPage, 512GB, 1GB or 2MB
+      for (i <- 0 until 3) {
+        tag_match(i) := entry.tag(sectorvpnLen - vpnnLen * i - 1, sectorvpnLen - vpnnLen * (i + 1)) === vpn(vpnLen - vpnnLen * i - 1, vpnLen - vpnnLen * (i + 1))
+      }
 
-      asid_hit && vmid_hit && Mux(entry.level.getOrElse(0.U) === 0.U, hit0, hit0 && hit1) && addr_low_hit
+      val level_match = MuxLookup(entry.level.getOrElse(0.U), false.B)(Seq(
+        3.U -> tag_match(0),
+        2.U -> (tag_match(0) && tag_match(1)),
+        1.U -> (tag_match(0) && tag_match(1) && tag_match(2)))
+      )
+
+      asid_hit && vmid_hit && level_match && addr_low_hit
     }
   }
 }
@@ -1226,9 +1119,10 @@ class PtwMergeResp(implicit p: Parameters) extends PtwBundle {
     val idx = OHToUInt(pteidx)
     val tag = Cat(entry(idx).tag, idx(sectortlbwidth - 1, 0))
     MuxLookup(entry(idx).level.get, 0.U)(Seq(
-      0.U -> Cat(entry(idx).ppn(entry(idx).ppn.getWidth - 1, vpnnLen * 2 - sectortlbwidth), tag(vpnnLen * 2 - 1, 0)),
+      3.U -> Cat(entry(idx).ppn(entry(idx).ppn.getWidth - 1, vpnnLen * 3 - sectortlbwidth), tag(vpnnLen * 3 - 1, 0)),
+      2.U -> Cat(entry(idx).ppn(entry(idx).ppn.getWidth - 1, vpnnLen * 2 - sectortlbwidth), tag(vpnnLen * 2 - 1, 0)),
       1.U -> Cat(entry(idx).ppn(entry(idx).ppn.getWidth - 1, vpnnLen - sectortlbwidth), tag(vpnnLen - 1, 0)),
-      2.U -> Cat(entry(idx).ppn(entry(idx).ppn.getWidth - 1, 0), entry(idx).ppn_low))
+      0.U -> Cat(entry(idx).ppn(entry(idx).ppn.getWidth - 1, 0), entry(idx).ppn_low))
     )
   }
 }
@@ -1247,15 +1141,19 @@ class PtwRespS2(implicit p: Parameters) extends PtwBundle {
   }
 
   def getVpn(vpn: UInt): UInt = {
-    val level = s1.entry.level.getOrElse(0.U) max s2.entry.level.getOrElse(0.U)
+    val level = s1.entry.level.getOrElse(0.U) min s2.entry.level.getOrElse(0.U)
     val s1tag = Cat(s1.entry.tag, OHToUInt(s1.pteidx))
     val s1tagFix = MuxCase(s1.entry.tag, Seq(
-      (s1.entry.level.getOrElse(0.U) === 0.U && s2.entry.level.getOrElse(0.U) === 1.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), s2.entry.tag(vpnnLen * 2 - 1,  vpnnLen), 0.U((vpnnLen - sectortlbwidth).W)),
-      (s1.entry.level.getOrElse(0.U) === 0.U && s2.entry.level.getOrElse(0.U) === 2.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), s2.entry.tag(vpnnLen * 2 - 1,  sectortlbwidth)),
-      (s1.entry.level.getOrElse(0.U) === 1.U && s2.entry.level.getOrElse(0.U) === 2.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen - sectortlbwidth), s2.entry.tag(vpnnLen - 1,  sectortlbwidth))
+      (s1.entry.level.getOrElse(0.U) === 3.U && s2.entry.level.getOrElse(0.U) === 2.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth), s2.entry.tag(vpnnLen * 3 - 1, vpnnLen * 2), 0.U((vpnnLen * 2 - sectortlbwidth).W)),
+      (s1.entry.level.getOrElse(0.U) === 3.U && s2.entry.level.getOrElse(0.U) === 1.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth), s2.entry.tag(vpnnLen * 3 - 1, vpnnLen), 0.U((vpnnLen - sectortlbwidth).W)),
+      (s1.entry.level.getOrElse(0.U) === 3.U && s2.entry.level.getOrElse(0.U) === 0.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth), s2.entry.tag(vpnnLen * 3 - 1, sectortlbwidth)),
+      (s1.entry.level.getOrElse(0.U) === 2.U && s2.entry.level.getOrElse(0.U) === 1.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), s2.entry.tag(vpnnLen * 2 - 1, vpnnLen), 0.U((vpnnLen - sectortlbwidth).W)),
+      (s1.entry.level.getOrElse(0.U) === 2.U && s2.entry.level.getOrElse(0.U) === 0.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), s2.entry.tag(vpnnLen * 2 - 1, sectortlbwidth)),
+      (s1.entry.level.getOrElse(0.U) === 1.U && s2.entry.level.getOrElse(0.U) === 0.U) -> Cat(s1.entry.tag(sectorvpnLen - 1, vpnnLen - sectortlbwidth), s2.entry.tag(vpnnLen - 1, sectortlbwidth))
     ))
     val s1_vpn = MuxLookup(level, s1tag)(Seq(
-      0.U -> Cat(s1tagFix(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), vpn(vpnnLen * 2 - 1, 0)),
+      3.U -> Cat(s1tagFix(sectorvpnLen - 1, vpnnLen * 3 - sectortlbwidth), vpn(vpnnLen * 3 - 1, 0)),
+      2.U -> Cat(s1tagFix(sectorvpnLen - 1, vpnnLen * 2 - sectortlbwidth), vpn(vpnnLen * 2 - 1, 0)),
       1.U -> Cat(s1tagFix(sectorvpnLen - 1, vpnnLen - sectortlbwidth), vpn(vpnnLen - 1, 0)))
     )
     val s2_vpn = s2.entry.tag
@@ -1267,11 +1165,21 @@ class PtwRespS2(implicit p: Parameters) extends PtwBundle {
     val onlyS2_hit = s2.hit(vpn, vmid)
     // allstage and onlys1 hit
     val s1vpn = Cat(s1.entry.tag, s1.addr_low)
-    val level = s1.entry.level.getOrElse(0.U) max s2.entry.level.getOrElse(0.U)
-    val hit0 = vpn(vpnnLen * 3 - 1, vpnnLen * 2) === s1vpn(vpnnLen * 3 - 1, vpnnLen * 2)
-    val hit1 = vpn(vpnnLen * 2 - 1, vpnnLen) === s1vpn(vpnnLen * 2 - 1, vpnnLen)
-    val hit2 = vpn(vpnnLen - 1, 0) === s1vpn(vpnnLen - 1, 0)
-    val vpn_hit = Mux(level === 2.U, hit2 && hit1 && hit0, Mux(level === 1.U, hit1 && hit0, hit0))
+    val level = s1.entry.level.getOrElse(0.U) min s2.entry.level.getOrElse(0.U)
+
+    val tag_match = Wire(Vec(4, Bool())) // 512GB, 1GB, 2MB or 4KB, not parameterized here
+    for (i <- 0 until 4) {
+      tag_match(i) := vpn(vpnnLen * (i + 1) - 1, vpnnLen * i) === s1vpn(vpnnLen * (i + 1) - 1, vpnnLen * i)
+    }
+
+    val level_match = MuxLookup(level, false.B)(Seq(
+      3.U -> tag_match(3),
+      2.U -> (tag_match(3) && tag_match(2)),
+      1.U -> (tag_match(3) && tag_match(2) && tag_match(1)),
+      0.U -> (tag_match(3) && tag_match(2) && tag_match(1) && tag_match(0)))
+    )
+
+    val vpn_hit = level_match
     val vmid_hit = Mux(this.s2xlate === allStage, s2.entry.vmid.getOrElse(0.U) === vmid, true.B)
     val vasid_hit = if (ignoreAsid) true.B else (s1.entry.asid === vasid)
     val all_onlyS1_hit = vpn_hit && vmid_hit && vasid_hit
diff --git a/src/main/scala/xiangshan/cache/mmu/MMUConst.scala b/src/main/scala/xiangshan/cache/mmu/MMUConst.scala
index 14808b7a8dd..e2c033c9fbb 100644
--- a/src/main/scala/xiangshan/cache/mmu/MMUConst.scala
+++ b/src/main/scala/xiangshan/cache/mmu/MMUConst.scala
@@ -48,18 +48,22 @@ case class TLBParameters
 case class L2TLBParameters
 (
   name: String = "l2tlb",
-  // l1
-  l1Size: Int = 16,
-  l1Associative: String = "fa",
-  l1Replacer: Option[String] = Some("plru"),
-  // l2
-  l2nSets: Int = 8,
-  l2nWays: Int = 4,
-  l2Replacer: Option[String] = Some("setplru"),
   // l3
-  l3nSets: Int = 32,
-  l3nWays: Int = 8,
-  l3Replacer: Option[String] = Some("setplru"),
+  l3Size: Int = 16,
+  l3Associative: String = "fa",
+  l3Replacer: Option[String] = Some("plru"),
+  // l2
+  l2Size: Int = 16,
+  l2Associative: String = "fa",
+  l2Replacer: Option[String] = Some("plru"),
+  // l1
+  l1nSets: Int = 8,
+  l1nWays: Int = 4,
+  l1Replacer: Option[String] = Some("setplru"),
+  // l0
+  l0nSets: Int = 32,
+  l0nWays: Int = 8,
+  l0Replacer: Option[String] = Some("setplru"),
   // sp
   spSize: Int = 16,
   spReplacer: Option[String] = Some("plru"),
@@ -82,7 +86,7 @@ case class L2TLBParameters
 )
 
 trait HasTlbConst extends HasXSParameter {
-  val Level = 3
+  val Level = if (EnableSv48) 3 else 2
 
   val offLen  = 12
   val ppnLen  = PAddrBits - offLen
@@ -113,6 +117,9 @@ trait HasTlbConst extends HasXSParameter {
   def onlyStage1 = "b01".U
   def onlyStage2 = "b10".U
 
+  def Sv39 = "h8".U
+  def Sv48 = "h9".U
+
   def get_pn(addr: UInt) = {
     require(addr.getWidth > offLen)
     addr(addr.getWidth-1, offLen)
@@ -196,31 +203,33 @@ trait HasPtwConst extends HasTlbConst with MemoryOpConstants{
 
   val bPtwWidth = log2Up(PtwWidth)
   val bSourceWidth = log2Up(sourceWidth)
-  // ptwl1: fully-associated
-  val PtwL1TagLen = vpnnLen + extendVpnnBits
+  // ptwl3: fully-associated
+  val PtwL3TagLen = if (EnableSv48) vpnnLen + extendVpnnBits else 0
+  // ptwl2: fully-associated
+  val PtwL2TagLen = if (EnableSv48) vpnnLen * 2 + extendVpnnBits else vpnnLen + extendVpnnBits
 
   /* +-------+----------+-------------+
    * |  Tag  |  SetIdx  |  SectorIdx  |
    * +-------+----------+-------------+
    */
-  // ptwl2: 8-way group-associated
-  val PtwL2SetNum = l2tlbParams.l2nSets
-  val PtwL2SectorSize = blockBits / XLEN
-  val PtwL2IdxLen = log2Up(PtwL2SetNum * PtwL2SectorSize)
-  val PtwL2SectorIdxLen = log2Up(PtwL2SectorSize)
-  val PtwL2SetIdxLen = log2Up(PtwL2SetNum)
-  val PtwL2TagLen = vpnnLen * 2 - PtwL2IdxLen + extendVpnnBits
-
-  // ptwl3: 16-way group-associated
-  val PtwL3SetNum = l2tlbParams.l3nSets
-  val PtwL3SectorSize =  blockBits / XLEN
-  val PtwL3IdxLen = log2Up(PtwL3SetNum * PtwL3SectorSize)
-  val PtwL3SectorIdxLen = log2Up(PtwL3SectorSize)
-  val PtwL3SetIdxLen = log2Up(PtwL3SetNum)
-  val PtwL3TagLen = vpnnLen * 3 - PtwL3IdxLen + extendVpnnBits
+  // ptwl1: 8-way group-associated
+  val PtwL1SetNum = l2tlbParams.l1nSets
+  val PtwL1SectorSize = blockBits / XLEN
+  val PtwL1IdxLen = log2Up(PtwL1SetNum * PtwL1SectorSize)
+  val PtwL1SectorIdxLen = log2Up(PtwL1SectorSize)
+  val PtwL1SetIdxLen = log2Up(PtwL1SetNum)
+  val PtwL1TagLen = if (EnableSv48) vpnnLen * 3 - PtwL1IdxLen + extendVpnnBits else vpnnLen * 2 - PtwL1IdxLen + extendVpnnBits
+
+  // ptwl0: 16-way group-associated
+  val PtwL0SetNum = l2tlbParams.l0nSets
+  val PtwL0SectorSize =  blockBits / XLEN
+  val PtwL0IdxLen = log2Up(PtwL0SetNum * PtwL0SectorSize)
+  val PtwL0SectorIdxLen = log2Up(PtwL0SectorSize)
+  val PtwL0SetIdxLen = log2Up(PtwL0SetNum)
+  val PtwL0TagLen = if (EnableSv48) vpnnLen * 4 - PtwL0IdxLen + extendVpnnBits else vpnnLen * 3 - PtwL0IdxLen + extendVpnnBits
 
   // super page, including 1GB and 2MB page
-  val SPTagLen = vpnnLen * 2 + extendVpnnBits
+  val SPTagLen = if (EnableSv48) vpnnLen * 3 + extendVpnnBits else vpnnLen * 2 + extendVpnnBits
 
   // miss queue
   val MissQueueSize = l2tlbParams.ifilterSize + l2tlbParams.dfilterSize
@@ -229,32 +238,32 @@ trait HasPtwConst extends HasTlbConst with MemoryOpConstants{
   val FsmReqID = l2tlbParams.llptwsize
   val bMemID = log2Up(MemReqWidth)
 
-  def genPtwL2Idx(vpn: UInt) = {
-    (vpn(vpnLen - 1, vpnnLen))(PtwL2IdxLen - 1, 0)
+  def genPtwL1Idx(vpn: UInt) = {
+    (vpn(vpnLen - 1, vpnnLen))(PtwL1IdxLen - 1, 0)
   }
 
-  def genPtwL2SectorIdx(vpn: UInt) = {
-    genPtwL2Idx(vpn)(PtwL2SectorIdxLen - 1, 0)
+  def genPtwL1SectorIdx(vpn: UInt) = {
+    genPtwL1Idx(vpn)(PtwL1SectorIdxLen - 1, 0)
   }
 
-  def genPtwL2SetIdx(vpn: UInt) = {
-    genPtwL2Idx(vpn)(PtwL2SetIdxLen + PtwL2SectorIdxLen - 1, PtwL2SectorIdxLen)
+  def genPtwL1SetIdx(vpn: UInt) = {
+    genPtwL1Idx(vpn)(PtwL1SetIdxLen + PtwL1SectorIdxLen - 1, PtwL1SectorIdxLen)
   }
 
-  def genPtwL3Idx(vpn: UInt) = {
-    vpn(PtwL3IdxLen - 1, 0)
+  def genPtwL0Idx(vpn: UInt) = {
+    vpn(PtwL0IdxLen - 1, 0)
   }
 
-  def genPtwL3SectorIdx(vpn: UInt) = {
-    genPtwL3Idx(vpn)(PtwL3SectorIdxLen - 1, 0)
+  def genPtwL0SectorIdx(vpn: UInt) = {
+    genPtwL0Idx(vpn)(PtwL0SectorIdxLen - 1, 0)
   }
 
-  def dropL3SectorBits(vpn: UInt) = {
-    vpn(vpn.getWidth-1, PtwL3SectorIdxLen)
+  def dropL0SectorBits(vpn: UInt) = {
+    vpn(vpn.getWidth-1, PtwL0SectorIdxLen)
   }
 
-  def genPtwL3SetIdx(vpn: UInt) = {
-    genPtwL3Idx(vpn)(PtwL3SetIdxLen + PtwL3SectorIdxLen - 1, PtwL3SectorIdxLen)
+  def genPtwL0SetIdx(vpn: UInt) = {
+    genPtwL0Idx(vpn)(PtwL0SetIdxLen + PtwL0SectorIdxLen - 1, PtwL0SectorIdxLen)
   }
 
   def MakeAddr(ppn: UInt, off: UInt) = {
@@ -272,25 +281,35 @@ trait HasPtwConst extends HasTlbConst with MemoryOpConstants{
   }
 
   def getVpnn(vpn: UInt, idx: UInt): UInt = {
-    Mux(idx === 0.U, vpn(vpnnLen - 1, 0), Mux(idx === 1.U, vpn(vpnnLen * 2 - 1, vpnnLen), vpn(vpnnLen * 3 - 1, vpnnLen * 2)))
+    MuxLookup(idx, 0.U)(Seq(
+      0.U -> vpn(vpnnLen - 1, 0),
+      1.U -> vpn(vpnnLen * 2 - 1, vpnnLen),
+      2.U -> vpn(vpnnLen * 3 - 1, vpnnLen * 2),
+      3.U -> vpn(vpnnLen * 4 - 1, vpnnLen * 3))
+    )
   }
 
-  def getGVpnn(vpn: UInt, idx: UInt): UInt = {
-    Mux(idx === 0.U, vpn(vpnnLen - 1, 0), Mux(idx === 1.U, vpn(vpnnLen * 2 - 1, vpnnLen), vpn(vpnnLen * 3 + 1, vpnnLen * 2)))
+  def getGVpnn(vpn: UInt, idx: UInt, mode: UInt): UInt = {
+    MuxLookup(idx, 0.U)(Seq(
+      0.U -> vpn(vpnnLen - 1, 0),
+      1.U -> vpn(vpnnLen * 2 - 1, vpnnLen),
+      2.U -> Mux(mode === Sv48, vpn(vpnnLen * 3 - 1, vpnnLen * 2), vpn(vpnnLen * 3 + 1, vpnnLen * 2)),
+      3.U -> vpn(vpnnLen * 4 + 1, vpnnLen * 3))
+    )
   }
 
   def getVpnClip(vpn: UInt, level: Int) = {
-    // level 0  /* vpnn2 */
+    // level 2  /* vpnn2 */
     // level 1  /* vpnn2 * vpnn1 */
-    // level 2  /* vpnn2 * vpnn1 * vpnn0*/
-    vpn(vpnLen - 1, (2 - level) * vpnnLen)
+    // level 0  /* vpnn2 * vpnn1 * vpnn0*/
+    vpn(vpnLen - 1, level * vpnnLen)
   }
 
   def get_next_line(vpn: UInt) = {
-    Cat(dropL3SectorBits(vpn) + 1.U, 0.U(PtwL3SectorIdxLen.W))
+    Cat(dropL0SectorBits(vpn) + 1.U, 0.U(PtwL0SectorIdxLen.W))
   }
 
-  def same_l2entry(vpn1: UInt, vpn2: UInt) = {
+  def same_l1entry(vpn1: UInt, vpn2: UInt) = {
     vpn1(vpnLen-1, vpnnLen) === vpn2(vpnLen-1, vpnnLen)
   }
 
@@ -305,7 +324,7 @@ trait HasPtwConst extends HasTlbConst with MemoryOpConstants{
 
   // vpn1 and vpn2 is at same cacheline
   def dup(vpn1: UInt, vpn2: UInt): Bool = {
-    dropL3SectorBits(vpn1) === dropL3SectorBits(vpn2)
+    dropL0SectorBits(vpn1) === dropL0SectorBits(vpn2)
   }
 
 
diff --git a/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala b/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
index 0fc0070a61a..b1e3f58de12 100644
--- a/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
+++ b/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
@@ -79,16 +79,17 @@ class PageCacheMergePespBundle(implicit p: Parameters) extends PtwBundle {
 }
 
 class PageCacheRespBundle(implicit p: Parameters) extends PtwBundle {
-  val l1 = new PageCachePerPespBundle
+  val l3 = if (EnableSv48) Some(new PageCachePerPespBundle) else None
   val l2 = new PageCachePerPespBundle
-  val l3 = new PageCacheMergePespBundle
+  val l1 = new PageCachePerPespBundle
+  val l0 = new PageCacheMergePespBundle
   val sp = new PageCachePerPespBundle
 }
 
 class PtwCacheReq(implicit p: Parameters) extends PtwBundle {
   val req_info = new L2TlbInnerBundle()
   val isFirst = Bool()
-  val bypassed = Vec(3, Bool())
+  val bypassed = if (EnableSv48) Vec(4, Bool()) else Vec(3, Bool())
   val isHptwReq = Bool()
   val hptwId = UInt(log2Up(l2tlbParams.llptwsize).W)
 }
@@ -102,16 +103,18 @@ class PtwCacheIO()(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwCo
     val prefetch = Bool() // is the entry fetched by prefetch
     val bypassed = Bool()
     val toFsm = new Bundle {
-      val l1Hit = Bool()
+      val l3Hit = if (EnableSv48) Some(Bool()) else None
       val l2Hit = Bool()
+      val l1Hit = Bool()
       val ppn = UInt(gvpnLen.W)
       val stage1Hit = Bool() // find stage 1 pte in cache, but need to search stage 2 pte in cache at PTW
     }
     val stage1 = new PtwMergeResp()
     val isHptwReq = Bool()
     val toHptw = new Bundle {
-      val l1Hit = Bool()
+      val l3Hit = if (EnableSv48) Some(Bool()) else None
       val l2Hit = Bool()
+      val l1Hit = Bool()
       val ppn = UInt(ppnLen.W)
       val id = UInt(log2Up(l2tlbParams.llptwsize).W)
       val resp = new HptwResp() // used if hit
@@ -123,19 +126,21 @@ class PtwCacheIO()(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwCo
     val levelOH = new Bundle {
       // NOTE: levelOH has (Level+1) bits, each stands for page cache entries
       val sp = Bool()
-      val l3 = Bool()
-      val l2 = Bool()
+      val l0 = Bool()
       val l1 = Bool()
+      val l2 = Bool()
+      val l3 = if (EnableSv48) Some(Bool()) else None
       def apply(levelUInt: UInt, valid: Bool) = {
-        sp := GatedValidRegNext((levelUInt === 0.U || levelUInt === 1.U) && valid, false.B)
-        l3 := GatedValidRegNext((levelUInt === 2.U) & valid, false.B)
-        l2 := GatedValidRegNext((levelUInt === 1.U) & valid, false.B)
-        l1 := GatedValidRegNext((levelUInt === 0.U) & valid, false.B)
+        sp := GatedValidRegNext((levelUInt === 1.U || levelUInt === 2.U || levelUInt === 3.U) && valid, false.B)
+        l0 := GatedValidRegNext((levelUInt === 0.U) & valid, false.B)
+        l1 := GatedValidRegNext((levelUInt === 1.U) & valid, false.B)
+        l2 := GatedValidRegNext((levelUInt === 2.U) & valid, false.B)
+        l3.map(_ := GatedValidRegNext((levelUInt === 3.U) & valid, false.B))
       }
     }
     // duplicate level and sel_pte for each page caches, for better fanout
     val req_info_dup = Vec(3, new L2TlbInnerBundle())
-    val level_dup = Vec(3, UInt(log2Up(Level).W))
+    val level_dup = Vec(3, UInt(log2Up(Level + 1).W))
     val sel_pte_dup = Vec(3, UInt(XLEN.W))
   }))
   val sfence_dup = Vec(4, Input(new SfenceBundle()))
@@ -145,8 +150,8 @@ class PtwCacheIO()(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwCo
 class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPerfEvents {
   val io = IO(new PtwCacheIO)
   val ecc = Code.fromString(l2tlbParams.ecc)
-  val l2EntryType = new PTWEntriesWithEcc(ecc, num = PtwL2SectorSize, tagLen = PtwL2TagLen, level = 1, hasPerm = false, hasReservedBitforMbist = true)
-  val l3EntryType = new PTWEntriesWithEcc(ecc, num = PtwL3SectorSize, tagLen = PtwL3TagLen, level = 2, hasPerm = true)
+  val l1EntryType = new PTWEntriesWithEcc(ecc, num = PtwL1SectorSize, tagLen = PtwL1TagLen, level = 1, hasPerm = false)
+  val l0EntryType = new PTWEntriesWithEcc(ecc, num = PtwL0SectorSize, tagLen = PtwL0TagLen, level = 0, hasPerm = true)
 
   // TODO: four caches make the codes dirty, think about how to deal with it
 
@@ -180,65 +185,71 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   PipelineConnect(stageCheck(1), stageResp, io.resp.ready, flush)
   stageResp.ready := !stageResp.valid || io.resp.ready
 
-  // l1: level 0 non-leaf pte
-  val l1 = Reg(Vec(l2tlbParams.l1Size, new PtwEntry(tagLen = PtwL1TagLen)))
-  val l1v = RegInit(0.U(l2tlbParams.l1Size.W))
-  val l1g = Reg(UInt(l2tlbParams.l1Size.W))
-  val l1asids = l1.map(_.asid)
-  val l1vmids = l1.map(_.vmid)
-  val l1h = Reg(Vec(l2tlbParams.l1Size, UInt(2.W)))
-
-  // l2: level 1 non-leaf pte
-  val l2 = Module(new SRAMTemplate(
-    l2EntryType,
-    set = l2tlbParams.l2nSets,
-    way = l2tlbParams.l2nWays,
+  // l3: level 3 non-leaf pte
+  val l3 = if (EnableSv48) Some(Reg(Vec(l2tlbParams.l3Size, new PtwEntry(tagLen = PtwL3TagLen)))) else None
+  val l3v = if (EnableSv48) Some(RegInit(0.U(l2tlbParams.l3Size.W))) else None
+  val l3g = if (EnableSv48) Some(Reg(UInt(l2tlbParams.l3Size.W))) else None
+  val l3asids = if (EnableSv48) Some(l3.get.map(_.asid)) else None
+  val l3vmids = if (EnableSv48) Some(l3.get.map(_.vmid)) else None
+  val l3h = if (EnableSv48) Some(Reg(Vec(l2tlbParams.l3Size, UInt(2.W)))) else None
+
+  // l2: level 2 non-leaf pte
+  val l2 = Reg(Vec(l2tlbParams.l2Size, new PtwEntry(tagLen = PtwL2TagLen)))
+  val l2v = RegInit(0.U(l2tlbParams.l2Size.W))
+  val l2g = Reg(UInt(l2tlbParams.l2Size.W))
+  val l2asids = l2.map(_.asid)
+  val l2vmids = l2.map(_.vmid)
+  val l2h = Reg(Vec(l2tlbParams.l2Size, UInt(2.W)))
+
+  // l1: level 1 non-leaf pte
+  val l1 = Module(new SRAMTemplate(
+    l1EntryType,
+    set = l2tlbParams.l1nSets,
+    way = l2tlbParams.l1nWays,
     singlePort = sramSinglePort
   ))
-  val l2v = RegInit(0.U((l2tlbParams.l2nSets * l2tlbParams.l2nWays).W))
-  val l2g = Reg(UInt((l2tlbParams.l2nSets * l2tlbParams.l2nWays).W))
-  val l2h = Reg(Vec(l2tlbParams.l2nSets, Vec(l2tlbParams.l2nWays, UInt(2.W))))
-  def getl2vSet(vpn: UInt) = {
-    require(log2Up(l2tlbParams.l2nWays) == log2Down(l2tlbParams.l2nWays))
-    val set = genPtwL2SetIdx(vpn)
-    require(set.getWidth == log2Up(l2tlbParams.l2nSets))
-    val l2vVec = l2v.asTypeOf(Vec(l2tlbParams.l2nSets, UInt(l2tlbParams.l2nWays.W)))
-    l2vVec(set)
-  }
-  def getl2hSet(vpn: UInt) = {
-    require(log2Up(l2tlbParams.l2nWays) == log2Down(l2tlbParams.l2nWays))
-    val set = genPtwL2SetIdx(vpn)
-    require(set.getWidth == log2Up(l2tlbParams.l2nSets))
-    l2h(set)
-  }
-
-
-
-  // l3: level 2 leaf pte of 4KB pages
-  val l3 = Module(new SRAMTemplate(
-    l3EntryType,
-    set = l2tlbParams.l3nSets,
-    way = l2tlbParams.l3nWays,
+  val l1v = RegInit(0.U((l2tlbParams.l1nSets * l2tlbParams.l1nWays).W))
+  val l1g = Reg(UInt((l2tlbParams.l1nSets * l2tlbParams.l1nWays).W))
+  val l1h = Reg(Vec(l2tlbParams.l1nSets, Vec(l2tlbParams.l1nWays, UInt(2.W))))
+  def getl1vSet(vpn: UInt) = {
+    require(log2Up(l2tlbParams.l1nWays) == log2Down(l2tlbParams.l1nWays))
+    val set = genPtwL1SetIdx(vpn)
+    require(set.getWidth == log2Up(l2tlbParams.l1nSets))
+    val l1vVec = l1v.asTypeOf(Vec(l2tlbParams.l1nSets, UInt(l2tlbParams.l1nWays.W)))
+    l1vVec(set)
+  }
+  def getl1hSet(vpn: UInt) = {
+    require(log2Up(l2tlbParams.l1nWays) == log2Down(l2tlbParams.l1nWays))
+    val set = genPtwL1SetIdx(vpn)
+    require(set.getWidth == log2Up(l2tlbParams.l1nSets))
+    l1h(set)
+  }
+
+  // l0: level 0 leaf pte of 4KB pages
+  val l0 = Module(new SRAMTemplate(
+    l0EntryType,
+    set = l2tlbParams.l0nSets,
+    way = l2tlbParams.l0nWays,
     singlePort = sramSinglePort
   ))
-  val l3v = RegInit(0.U((l2tlbParams.l3nSets * l2tlbParams.l3nWays).W))
-  val l3g = Reg(UInt((l2tlbParams.l3nSets * l2tlbParams.l3nWays).W))
-  val l3h = Reg(Vec(l2tlbParams.l3nSets, Vec(l2tlbParams.l3nWays, UInt(2.W))))
-  def getl3vSet(vpn: UInt) = {
-    require(log2Up(l2tlbParams.l3nWays) == log2Down(l2tlbParams.l3nWays))
-    val set = genPtwL3SetIdx(vpn)
-    require(set.getWidth == log2Up(l2tlbParams.l3nSets))
-    val l3vVec = l3v.asTypeOf(Vec(l2tlbParams.l3nSets, UInt(l2tlbParams.l3nWays.W)))
-    l3vVec(set)
-  }
-  def getl3hSet(vpn: UInt) = {
-    require(log2Up(l2tlbParams.l3nWays) == log2Down(l2tlbParams.l3nWays))
-    val set = genPtwL3SetIdx(vpn)
-    require(set.getWidth == log2Up(l2tlbParams.l3nSets))
-    l3h(set)
-  }
-
-  // sp: level 0/1 leaf pte of 1GB/2MB super pages
+  val l0v = RegInit(0.U((l2tlbParams.l0nSets * l2tlbParams.l0nWays).W))
+  val l0g = Reg(UInt((l2tlbParams.l0nSets * l2tlbParams.l0nWays).W))
+  val l0h = Reg(Vec(l2tlbParams.l0nSets, Vec(l2tlbParams.l0nWays, UInt(2.W))))
+  def getl0vSet(vpn: UInt) = {
+    require(log2Up(l2tlbParams.l0nWays) == log2Down(l2tlbParams.l0nWays))
+    val set = genPtwL0SetIdx(vpn)
+    require(set.getWidth == log2Up(l2tlbParams.l0nSets))
+    val l0vVec = l0v.asTypeOf(Vec(l2tlbParams.l0nSets, UInt(l2tlbParams.l0nWays.W)))
+    l0vVec(set)
+  }
+  def getl0hSet(vpn: UInt) = {
+    require(log2Up(l2tlbParams.l0nWays) == log2Down(l2tlbParams.l0nWays))
+    val set = genPtwL0SetIdx(vpn)
+    require(set.getWidth == log2Up(l2tlbParams.l0nSets))
+    l0h(set)
+  }
+
+  // sp: level 1/2/3 leaf pte of 512GB/1GB/2MB super pages
   val sp = Reg(Vec(l2tlbParams.spSize, new PtwEntry(tagLen = SPTagLen, hasPerm = true, hasLevel = true)))
   val spv = RegInit(0.U(l2tlbParams.spSize.W))
   val spg = Reg(UInt(l2tlbParams.spSize.W))
@@ -247,19 +258,21 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   val sph = Reg(Vec(l2tlbParams.spSize, UInt(2.W)))
 
   // Access Perf
-  val l1AccessPerf = Wire(Vec(l2tlbParams.l1Size, Bool()))
-  val l2AccessPerf = Wire(Vec(l2tlbParams.l2nWays, Bool()))
-  val l3AccessPerf = Wire(Vec(l2tlbParams.l3nWays, Bool()))
+  val l3AccessPerf = if(EnableSv48) Some(Wire(Vec(l2tlbParams.l3Size, Bool()))) else None
+  val l2AccessPerf = Wire(Vec(l2tlbParams.l2Size, Bool()))
+  val l1AccessPerf = Wire(Vec(l2tlbParams.l1nWays, Bool()))
+  val l0AccessPerf = Wire(Vec(l2tlbParams.l0nWays, Bool()))
   val spAccessPerf = Wire(Vec(l2tlbParams.spSize, Bool()))
-  l1AccessPerf.map(_ := false.B)
+  if (EnableSv48) l3AccessPerf.map(_.map(_ := false.B))
   l2AccessPerf.map(_ := false.B)
-  l3AccessPerf.map(_ := false.B)
+  l1AccessPerf.map(_ := false.B)
+  l0AccessPerf.map(_ := false.B)
   spAccessPerf.map(_ := false.B)
 
 
 
   def vpn_match(vpn1: UInt, vpn2: UInt, level: Int) = {
-    (vpn1(vpnLen-1, vpnnLen*(2-level)+3) === vpn2(vpnLen-1, vpnnLen*(2-level)+3))
+    (vpn1(vpnLen-1, vpnnLen*level+3) === vpn2(vpnLen-1, vpnnLen*level+3))
   }
   // NOTE: not actually bypassed, just check if hit, re-access the page cache
   def refill_bypass(vpn: UInt, level: Int, h_search: UInt) = {
@@ -283,31 +296,67 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
     onlyStage1 -> onlyStage1,
     onlyStage2 -> onlyStage2
   ))
-  // l1
-  val ptwl1replace = ReplacementPolicy.fromString(l2tlbParams.l1Replacer, l2tlbParams.l1Size)
-  val (l1Hit, l1HitPPN, l1Pre) = {
-    val hitVecT = l1.zipWithIndex.map {
-      case (e, i) => (e.hit(vpn_search, io.csr_dup(0).satp.asid, io.csr_dup(0).vsatp.asid, io.csr_dup(0).hgatp.asid, s2xlate = h_search =/= noS2xlate)
-        && l1v(i) && h_search === l1h(i))
+
+  // l3
+  val l3Hit = if(EnableSv48) Some(Wire(Bool())) else None
+  val l3HitPPN = if(EnableSv48) Some(Wire(UInt(ppnLen.W))) else None
+  val l3Pre = if(EnableSv48) Some(Wire(Bool())) else None
+  val ptwl3replace = if(EnableSv48) Some(ReplacementPolicy.fromString(l2tlbParams.l3Replacer, l2tlbParams.l3Size)) else None
+  if (EnableSv48) {
+    val hitVecT = l3.get.zipWithIndex.map {
+        case (e, i) => (e.hit(vpn_search, io.csr_dup(2).satp.asid, io.csr_dup(2).vsatp.asid, io.csr_dup(2).hgatp.asid, s2xlate = h_search =/= noS2xlate)
+          && l3v.get(i) && h_search === l3h.get(i))
     }
     val hitVec = hitVecT.map(RegEnable(_, stageReq.fire))
 
-    // stageDelay, but check for l1
-    val hitPPN = DataHoldBypass(ParallelPriorityMux(hitVec zip l1.map(_.ppn)), stageDelay_valid_1cycle)
-    val hitPre = DataHoldBypass(ParallelPriorityMux(hitVec zip l1.map(_.prefetch)), stageDelay_valid_1cycle)
+    // stageDelay, but check for l3
+    val hitPPN = DataHoldBypass(ParallelPriorityMux(hitVec zip l3.get.map(_.ppn)), stageDelay_valid_1cycle)
+    val hitPre = DataHoldBypass(ParallelPriorityMux(hitVec zip l3.get.map(_.prefetch)), stageDelay_valid_1cycle)
     val hit = DataHoldBypass(ParallelOR(hitVec), stageDelay_valid_1cycle)
 
-    when (hit && stageDelay_valid_1cycle) { ptwl1replace.access(OHToUInt(hitVec)) }
+    when (hit && stageDelay_valid_1cycle) { ptwl3replace.get.access(OHToUInt(hitVec)) }
 
-    l1AccessPerf.zip(hitVec).map{ case (l, h) => l := h && stageDelay_valid_1cycle}
-    for (i <- 0 until l2tlbParams.l1Size) {
-      XSDebug(stageReq.fire, p"[l1] l1(${i.U}) ${l1(i)} hit:${l1(i).hit(vpn_search, io.csr_dup(0).satp.asid, io.csr_dup(0).vsatp.asid, io.csr_dup(0).hgatp.asid, s2xlate = h_search =/= noS2xlate)}\n")
+    l3AccessPerf.get.zip(hitVec).map{ case (l, h) => l := h && stageDelay_valid_1cycle}
+    for (i <- 0 until l2tlbParams.l3Size) {
+      XSDebug(stageReq.fire, p"[l3] l3(${i.U}) ${l3.get(i)} hit:${l3.get(i).hit(vpn_search, io.csr_dup(2).satp.asid, io.csr_dup(2).vsatp.asid, io.csr_dup(2).hgatp.asid, s2xlate = h_search =/= noS2xlate)}\n")
     }
-    XSDebug(stageReq.fire, p"[l1] l1v:${Binary(l1v)} hitVecT:${Binary(VecInit(hitVecT).asUInt)}\n")
-    XSDebug(stageDelay(0).valid, p"[l1] l1Hit:${hit} l1HitPPN:0x${Hexadecimal(hitPPN)} hitVec:${VecInit(hitVec).asUInt}\n")
+    XSDebug(stageReq.fire, p"[l3] l3v:${Binary(l3v.get)} hitVecT:${Binary(VecInit(hitVecT).asUInt)}\n")
+    XSDebug(stageDelay(0).valid, p"[l3] l3Hit:${hit} l3HitPPN:0x${Hexadecimal(hitPPN)} hitVec:${VecInit(hitVec).asUInt}\n")
 
-    VecInit(hitVecT).suggestName(s"l1_hitVecT")
-    VecInit(hitVec).suggestName(s"l1_hitVec")
+    VecInit(hitVecT).suggestName(s"l3_hitVecT")
+    VecInit(hitVec).suggestName(s"l3_hitVec")
+
+    // synchronize with other entries with RegEnable
+    l3Hit.map(_ := RegEnable(hit, stageDelay(1).fire))
+    l3HitPPN.map(_ := RegEnable(hitPPN, stageDelay(1).fire))
+    l3Pre.map(_ := RegEnable(hitPre, stageDelay(1).fire))
+  }
+
+  // l2
+  val ptwl2replace = ReplacementPolicy.fromString(l2tlbParams.l2Replacer, l2tlbParams.l2Size)
+  val (l2Hit, l2HitPPN, l2Pre) = {
+    val hitVecT = l2.zipWithIndex.map {
+      case (e, i) => (e.hit(vpn_search, io.csr_dup(2).satp.asid, io.csr_dup(2).vsatp.asid, io.csr_dup(2).hgatp.asid, s2xlate = h_search =/= noS2xlate)
+        && l2v(i) && h_search === l2h(i))
+    }
+    val hitVec = hitVecT.map(RegEnable(_, stageReq.fire))
+
+    // stageDelay, but check for l2
+    val hitPPN = DataHoldBypass(ParallelPriorityMux(hitVec zip l2.map(_.ppn)), stageDelay_valid_1cycle)
+    val hitPre = DataHoldBypass(ParallelPriorityMux(hitVec zip l2.map(_.prefetch)), stageDelay_valid_1cycle)
+    val hit = DataHoldBypass(ParallelOR(hitVec), stageDelay_valid_1cycle)
+
+    when (hit && stageDelay_valid_1cycle) { ptwl2replace.access(OHToUInt(hitVec)) }
+
+    l2AccessPerf.zip(hitVec).map{ case (l, h) => l := h && stageDelay_valid_1cycle}
+    for (i <- 0 until l2tlbParams.l2Size) {
+      XSDebug(stageReq.fire, p"[l2] l2(${i.U}) ${l2(i)} hit:${l2(i).hit(vpn_search, io.csr_dup(2).satp.asid, io.csr_dup(2).vsatp.asid, io.csr_dup(2).hgatp.asid, s2xlate = h_search =/= noS2xlate)}\n")
+    }
+    XSDebug(stageReq.fire, p"[l2] l2v:${Binary(l2v)} hitVecT:${Binary(VecInit(hitVecT).asUInt)}\n")
+    XSDebug(stageDelay(0).valid, p"[l2] l2Hit:${hit} l2HitPPN:0x${Hexadecimal(hitPPN)} hitVec:${VecInit(hitVec).asUInt}\n")
+
+    VecInit(hitVecT).suggestName(s"l2_hitVecT")
+    VecInit(hitVec).suggestName(s"l2_hitVec")
 
     // synchronize with other entries with RegEnable
     (RegEnable(hit, stageDelay(1).fire),
@@ -315,14 +364,14 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
      RegEnable(hitPre, stageDelay(1).fire))
   }
 
-  // l2
-  val ptwl2replace = ReplacementPolicy.fromString(l2tlbParams.l2Replacer,l2tlbParams.l2nWays,l2tlbParams.l2nSets)
-  val (l2Hit, l2HitPPN, l2Pre, l2eccError) = {
-    val ridx = genPtwL2SetIdx(vpn_search)
-    l2.io.r.req.valid := stageReq.fire
-    l2.io.r.req.bits.apply(setIdx = ridx)
-    val vVec_req = getl2vSet(vpn_search)
-    val hVec_req = getl2hSet(vpn_search)
+  // l1
+  val ptwl1replace = ReplacementPolicy.fromString(l2tlbParams.l1Replacer,l2tlbParams.l1nWays,l2tlbParams.l1nSets)
+  val (l1Hit, l1HitPPN, l1Pre, l1eccError) = {
+    val ridx = genPtwL1SetIdx(vpn_search)
+    l1.io.r.req.valid := stageReq.fire
+    l1.io.r.req.bits.apply(setIdx = ridx)
+    val vVec_req = getl1vSet(vpn_search)
+    val hVec_req = getl1hSet(vpn_search)
 
     // delay one cycle after sram read
     val delay_vpn = stageDelay(0).bits.req_info.vpn
@@ -331,7 +380,7 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
       onlyStage1 -> onlyStage1,
       onlyStage2 -> onlyStage2
     ))
-    val data_resp = DataHoldBypass(l2.io.r.resp.data, stageDelay_valid_1cycle)
+    val data_resp = DataHoldBypass(l1.io.r.resp.data, stageDelay_valid_1cycle)
     val vVec_delay = RegEnable(vVec_req, stageReq.fire)
     val hVec_delay = RegEnable(hVec_req, stageReq.fire)
     val hitVec_delay = VecInit(data_resp.zip(vVec_delay.asBools).zip(hVec_delay).map { case ((wayData, v), h) =>
@@ -346,7 +395,7 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
     val hitWayEntry = ParallelPriorityMux(hitVec zip ramDatas)
     val hitWayData = hitWayEntry.entries
     val hit = ParallelOR(hitVec)
-    val hitWay = ParallelPriorityMux(hitVec zip (0 until l2tlbParams.l2nWays).map(_.U(log2Up(l2tlbParams.l2nWays).W)))
+    val hitWay = ParallelPriorityMux(hitVec zip (0 until l2tlbParams.l1nWays).map(_.U(log2Up(l2tlbParams.l1nWays).W)))
     val eccError = WireInit(false.B)
     if (l2tlbParams.enablePTWECC) {
       eccError := hitWayEntry.decode()
@@ -354,32 +403,32 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
       eccError := false.B
     }
 
-    ridx.suggestName(s"l2_ridx")
-    ramDatas.suggestName(s"l2_ramDatas")
-    hitVec.suggestName(s"l2_hitVec")
-    hitWayData.suggestName(s"l2_hitWayData")
-    hitWay.suggestName(s"l2_hitWay")
+    ridx.suggestName(s"l1_ridx")
+    ramDatas.suggestName(s"l1_ramDatas")
+    hitVec.suggestName(s"l1_hitVec")
+    hitWayData.suggestName(s"l1_hitWayData")
+    hitWay.suggestName(s"l1_hitWay")
 
-    when (hit && stageCheck_valid_1cycle) { ptwl2replace.access(genPtwL2SetIdx(check_vpn), hitWay) }
+    when (hit && stageCheck_valid_1cycle) { ptwl1replace.access(genPtwL1SetIdx(check_vpn), hitWay) }
 
-    l2AccessPerf.zip(hitVec).map{ case (l, h) => l := h && stageCheck_valid_1cycle }
-    XSDebug(stageDelay_valid_1cycle, p"[l2] ridx:0x${Hexadecimal(ridx)}\n")
-    for (i <- 0 until l2tlbParams.l2nWays) {
-      XSDebug(stageCheck_valid_1cycle, p"[l2] ramDatas(${i.U}) ${ramDatas(i)}  l2v:${vVec(i)}  hit:${hit}\n")
+    l1AccessPerf.zip(hitVec).map{ case (l, h) => l := h && stageCheck_valid_1cycle }
+    XSDebug(stageDelay_valid_1cycle, p"[l1] ridx:0x${Hexadecimal(ridx)}\n")
+    for (i <- 0 until l2tlbParams.l1nWays) {
+      XSDebug(stageCheck_valid_1cycle, p"[l1] ramDatas(${i.U}) ${ramDatas(i)}  l1v:${vVec(i)}  hit:${hit}\n")
     }
-    XSDebug(stageCheck_valid_1cycle, p"[l2] l2Hit:${hit} l2HitPPN:0x${Hexadecimal(hitWayData.ppns(genPtwL2SectorIdx(check_vpn)))} hitVec:${Binary(hitVec.asUInt)} hitWay:${hitWay} vidx:${vVec}\n")
+    XSDebug(stageCheck_valid_1cycle, p"[l1] l1Hit:${hit} l1HitPPN:0x${Hexadecimal(hitWayData.ppns(genPtwL1SectorIdx(check_vpn)))} hitVec:${Binary(hitVec.asUInt)} hitWay:${hitWay} vidx:${vVec}\n")
 
-    (hit, hitWayData.ppns(genPtwL2SectorIdx(check_vpn)), hitWayData.prefetch, eccError)
+    (hit, hitWayData.ppns(genPtwL1SectorIdx(check_vpn)), hitWayData.prefetch, eccError)
   }
 
-  // l3
-  val ptwl3replace = ReplacementPolicy.fromString(l2tlbParams.l3Replacer,l2tlbParams.l3nWays,l2tlbParams.l3nSets)
-  val (l3Hit, l3HitData, l3Pre, l3eccError) = {
-    val ridx = genPtwL3SetIdx(vpn_search)
-    l3.io.r.req.valid := stageReq.fire
-    l3.io.r.req.bits.apply(setIdx = ridx)
-    val vVec_req = getl3vSet(vpn_search)
-    val hVec_req = getl3hSet(vpn_search)
+  // l0
+  val ptwl0replace = ReplacementPolicy.fromString(l2tlbParams.l0Replacer,l2tlbParams.l0nWays,l2tlbParams.l0nSets)
+  val (l0Hit, l0HitData, l0Pre, l0eccError) = {
+    val ridx = genPtwL0SetIdx(vpn_search)
+    l0.io.r.req.valid := stageReq.fire
+    l0.io.r.req.bits.apply(setIdx = ridx)
+    val vVec_req = getl0vSet(vpn_search)
+    val hVec_req = getl0hSet(vpn_search)
 
     // delay one cycle after sram read
     val delay_vpn = stageDelay(0).bits.req_info.vpn
@@ -388,11 +437,11 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
       onlyStage1 -> onlyStage1,
       onlyStage2 -> onlyStage2
     ))
-    val data_resp = DataHoldBypass(l3.io.r.resp.data, stageDelay_valid_1cycle)
+    val data_resp = DataHoldBypass(l0.io.r.resp.data, stageDelay_valid_1cycle)
     val vVec_delay = RegEnable(vVec_req, stageReq.fire)
     val hVec_delay = RegEnable(hVec_req, stageReq.fire)
     val hitVec_delay = VecInit(data_resp.zip(vVec_delay.asBools).zip(hVec_delay).map { case ((wayData, v), h) =>
-      wayData.entries.hit(delay_vpn, io.csr_dup(2).satp.asid, io.csr_dup(2).vsatp.asid, io.csr_dup(2).hgatp.asid, s2xlate = delay_h =/= noS2xlate) && v && (delay_h === h)})
+      wayData.entries.hit(delay_vpn, io.csr_dup(0).satp.asid, io.csr_dup(0).vsatp.asid, io.csr_dup(0).hgatp.asid, s2xlate = delay_h =/= noS2xlate) && v && (delay_h === h)})
 
     // check hit and ecc
     val check_vpn = stageCheck(0).bits.req_info.vpn
@@ -404,7 +453,7 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
     val hitWayData = hitWayEntry.entries
     val hitWayEcc = hitWayEntry.ecc
     val hit = ParallelOR(hitVec)
-    val hitWay = ParallelPriorityMux(hitVec zip (0 until l2tlbParams.l3nWays).map(_.U(log2Up(l2tlbParams.l3nWays).W)))
+    val hitWay = ParallelPriorityMux(hitVec zip (0 until l2tlbParams.l0nWays).map(_.U(log2Up(l2tlbParams.l0nWays).W)))
     val eccError = WireInit(false.B)
     if (l2tlbParams.enablePTWECC) {
       eccError := hitWayEntry.decode()
@@ -412,26 +461,26 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
       eccError := false.B
     }
 
-    when (hit && stageCheck_valid_1cycle) { ptwl3replace.access(genPtwL3SetIdx(check_vpn), hitWay) }
+    when (hit && stageCheck_valid_1cycle) { ptwl0replace.access(genPtwL0SetIdx(check_vpn), hitWay) }
 
-    l3AccessPerf.zip(hitVec).map{ case (l, h) => l := h && stageCheck_valid_1cycle }
-    XSDebug(stageReq.fire, p"[l3] ridx:0x${Hexadecimal(ridx)}\n")
-    for (i <- 0 until l2tlbParams.l3nWays) {
-      XSDebug(stageCheck_valid_1cycle, p"[l3] ramDatas(${i.U}) ${ramDatas(i)}  l3v:${vVec(i)}  hit:${hitVec(i)}\n")
+    l0AccessPerf.zip(hitVec).map{ case (l, h) => l := h && stageCheck_valid_1cycle }
+    XSDebug(stageReq.fire, p"[l0] ridx:0x${Hexadecimal(ridx)}\n")
+    for (i <- 0 until l2tlbParams.l0nWays) {
+      XSDebug(stageCheck_valid_1cycle, p"[l0] ramDatas(${i.U}) ${ramDatas(i)}  l0v:${vVec(i)}  hit:${hitVec(i)}\n")
     }
-    XSDebug(stageCheck_valid_1cycle, p"[l3] l3Hit:${hit} l3HitData:${hitWayData} hitVec:${Binary(hitVec.asUInt)} hitWay:${hitWay} v:${vVec}\n")
+    XSDebug(stageCheck_valid_1cycle, p"[l0] l0Hit:${hit} l0HitData:${hitWayData} hitVec:${Binary(hitVec.asUInt)} hitWay:${hitWay} v:${vVec}\n")
 
-    ridx.suggestName(s"l3_ridx")
-    ramDatas.suggestName(s"l3_ramDatas")
-    hitVec.suggestName(s"l3_hitVec")
-    hitWay.suggestName(s"l3_hitWay")
+    ridx.suggestName(s"l0_ridx")
+    ramDatas.suggestName(s"l0_ramDatas")
+    hitVec.suggestName(s"l0_hitVec")
+    hitWay.suggestName(s"l0_hitWay")
 
     (hit, hitWayData, hitWayData.prefetch, eccError)
   }
-  val l3HitPPN = l3HitData.ppns
-  val l3HitPerm = l3HitData.perms.getOrElse(0.U.asTypeOf(Vec(PtwL3SectorSize, new PtePermBundle)))
-  val l3HitValid = l3HitData.vs
-  val l3HitAf = l3HitData.af
+  val l0HitPPN = l0HitData.ppns
+  val l0HitPerm = l0HitData.perms.getOrElse(0.U.asTypeOf(Vec(PtwL0SectorSize, new PtePermBundle)))
+  val l0HitValid = l0HitData.vs
+  val l0HitAf = l0HitData.af
 
   // super page
   val spreplace = ReplacementPolicy.fromString(l2tlbParams.spReplacer, l2tlbParams.spSize)
@@ -461,16 +510,17 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   val spHitLevel = spHitData.level.getOrElse(0.U)
 
   val check_res = Wire(new PageCacheRespBundle)
-  check_res.l1.apply(l1Hit, l1Pre, l1HitPPN)
-  check_res.l2.apply(l2Hit, l2Pre, l2HitPPN, ecc = l2eccError)
-  check_res.l3.apply(l3Hit, l3Pre, l3HitPPN, l3HitPerm, l3eccError, valid = l3HitValid, accessFault = l3HitAf)
+  check_res.l3.map(_.apply(l3Hit.get, l3Pre.get, l3HitPPN.get))
+  check_res.l2.apply(l2Hit, l2Pre, l2HitPPN)
+  check_res.l1.apply(l1Hit, l1Pre, l1HitPPN, ecc = l1eccError)
+  check_res.l0.apply(l0Hit, l0Pre, l0HitPPN, l0HitPerm, l0eccError, valid = l0HitValid, accessFault = l0HitAf)
   check_res.sp.apply(spHit, spPre, spHitData.ppn, spHitPerm, false.B, spHitLevel, spValid)
 
   val resp_res = Reg(new PageCacheRespBundle)
   when (stageCheck(1).fire) { resp_res := check_res }
 
   // stageResp bypass
-  val bypassed = Wire(Vec(3, Bool()))
+  val bypassed = if (EnableSv48) Wire(Vec(4, Bool())) else Wire(Vec(3, Bool()))
   bypassed.indices.foreach(i =>
     bypassed(i) := stageResp.bits.bypassed(i) ||
       ValidHoldBypass(refill_bypass(stageResp.bits.req_info.vpn, i, stageResp.bits.req_info.s2xlate),
@@ -478,7 +528,7 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   )
 
   // stageResp bypass to hptw
-  val hptw_bypassed = Wire(Vec(3, Bool()))
+  val hptw_bypassed = if (EnableSv48) Wire(Vec(4, Bool())) else Wire(Vec(3, Bool()))
   hptw_bypassed.indices.foreach(i =>
     hptw_bypassed(i) := stageResp.bits.bypassed(i) ||
       ValidHoldBypass(refill_bypass(stageResp.bits.req_info.vpn, i, stageResp.bits.req_info.s2xlate),
@@ -487,70 +537,118 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
 
   val isAllStage = stageResp.bits.req_info.s2xlate === allStage
   val isOnlyStage2 = stageResp.bits.req_info.s2xlate === onlyStage2
-  val stage1Hit = (resp_res.l3.hit || resp_res.sp.hit) && isAllStage
+  val stage1Hit = (resp_res.l0.hit || resp_res.sp.hit) && isAllStage
   val idx = stageResp.bits.req_info.vpn(2, 0)
-  val stage1Pf = !Mux(resp_res.l3.hit, resp_res.l3.v(idx), resp_res.sp.v)
+  val stage1Pf = !Mux(resp_res.l0.hit, resp_res.l0.v(idx), resp_res.sp.v)
   io.resp.bits.req_info   := stageResp.bits.req_info
   io.resp.bits.isFirst  := stageResp.bits.isFirst
-  io.resp.bits.hit      := (resp_res.l3.hit || resp_res.sp.hit) && (!isAllStage || isAllStage && stage1Pf)
-  io.resp.bits.bypassed := (bypassed(2) || (bypassed(1) && !resp_res.l2.hit) || (bypassed(0) && !resp_res.l1.hit)) && !isAllStage
-  io.resp.bits.prefetch := resp_res.l3.pre && resp_res.l3.hit || resp_res.sp.pre && resp_res.sp.hit
-  io.resp.bits.toFsm.l1Hit := resp_res.l1.hit && !stage1Hit && !isOnlyStage2 && !stageResp.bits.isHptwReq 
-  io.resp.bits.toFsm.l2Hit := resp_res.l2.hit && !stage1Hit && !isOnlyStage2 && !stageResp.bits.isHptwReq 
-  io.resp.bits.toFsm.ppn   := Mux(resp_res.l2.hit, resp_res.l2.ppn, resp_res.l1.ppn)
+  io.resp.bits.hit      := (resp_res.l0.hit || resp_res.sp.hit) && (!isAllStage || isAllStage && stage1Pf)
+  if (EnableSv48) {
+    io.resp.bits.bypassed := (bypassed(0) || (bypassed(1) && !resp_res.l1.hit) || (bypassed(2) && !resp_res.l2.hit) || (bypassed(3) && !resp_res.l3.get.hit)) && !isAllStage
+  } else {
+    io.resp.bits.bypassed := (bypassed(0) || (bypassed(1) && !resp_res.l1.hit) || (bypassed(2) && !resp_res.l2.hit)) && !isAllStage
+  }
+  io.resp.bits.prefetch := resp_res.l0.pre && resp_res.l0.hit || resp_res.sp.pre && resp_res.sp.hit
+  io.resp.bits.toFsm.l3Hit.map(_ := resp_res.l3.get.hit && !stage1Hit && !isOnlyStage2 && !stageResp.bits.isHptwReq)
+  io.resp.bits.toFsm.l2Hit := resp_res.l2.hit && !stage1Hit && !isOnlyStage2 && !stageResp.bits.isHptwReq
+  io.resp.bits.toFsm.l1Hit := resp_res.l1.hit && !stage1Hit && !isOnlyStage2 && !stageResp.bits.isHptwReq
+  io.resp.bits.toFsm.ppn   := Mux(resp_res.l1.hit, resp_res.l1.ppn, Mux(resp_res.l2.hit, resp_res.l2.ppn, resp_res.l3.getOrElse(0.U.asTypeOf(new PageCachePerPespBundle)).ppn))
   io.resp.bits.toFsm.stage1Hit := stage1Hit
 
-  io.resp.bits.isHptwReq := stageResp.bits.isHptwReq 
-  io.resp.bits.toHptw.bypassed := (hptw_bypassed(2) || (hptw_bypassed(1) && !resp_res.l2.hit) || (hptw_bypassed(0) && !resp_res.l1.hit)) && stageResp.bits.isHptwReq 
+  io.resp.bits.isHptwReq := stageResp.bits.isHptwReq
+  if (EnableSv48) {
+    io.resp.bits.toHptw.bypassed := (hptw_bypassed(0) || (hptw_bypassed(1) && !resp_res.l1.hit) || (hptw_bypassed(2) && !resp_res.l2.hit) || (hptw_bypassed(3) && !resp_res.l3.get.hit)) && stageResp.bits.isHptwReq
+  } else {
+    io.resp.bits.toHptw.bypassed := (hptw_bypassed(0) || (hptw_bypassed(1) && !resp_res.l1.hit) || (hptw_bypassed(2) && !resp_res.l2.hit)) && stageResp.bits.isHptwReq
+  }
   io.resp.bits.toHptw.id := stageResp.bits.hptwId
-  io.resp.bits.toHptw.l1Hit := resp_res.l1.hit && stageResp.bits.isHptwReq 
-  io.resp.bits.toHptw.l2Hit := resp_res.l2.hit && stageResp.bits.isHptwReq 
-  io.resp.bits.toHptw.ppn := Mux(resp_res.l2.hit, resp_res.l2.ppn, resp_res.l1.ppn)(ppnLen - 1, 0)
+  io.resp.bits.toHptw.l3Hit.map(_ := resp_res.l3.get.hit && stageResp.bits.isHptwReq)
+  io.resp.bits.toHptw.l2Hit := resp_res.l2.hit && stageResp.bits.isHptwReq
+  io.resp.bits.toHptw.l1Hit := resp_res.l1.hit && stageResp.bits.isHptwReq
+  io.resp.bits.toHptw.ppn := Mux(resp_res.l1.hit, resp_res.l1.ppn, Mux(resp_res.l2.hit, resp_res.l2.ppn, resp_res.l3.getOrElse(0.U.asTypeOf(new PageCachePerPespBundle)).ppn))(ppnLen - 1, 0)
   io.resp.bits.toHptw.resp.entry.tag := stageResp.bits.req_info.vpn
   io.resp.bits.toHptw.resp.entry.asid := DontCare
   io.resp.bits.toHptw.resp.entry.vmid.map(_ := io.csr_dup(0).hgatp.asid)
-  io.resp.bits.toHptw.resp.entry.level.map(_ := Mux(resp_res.l3.hit, 2.U, resp_res.sp.level))
+  io.resp.bits.toHptw.resp.entry.level.map(_ := Mux(resp_res.l0.hit, 0.U, resp_res.sp.level))
   io.resp.bits.toHptw.resp.entry.prefetch := from_pre(stageResp.bits.req_info.source)
-  io.resp.bits.toHptw.resp.entry.ppn := Mux(resp_res.l3.hit, resp_res.l3.ppn(idx), resp_res.sp.ppn)(ppnLen - 1, 0)
-  io.resp.bits.toHptw.resp.entry.perm.map(_ := Mux(resp_res.l3.hit, resp_res.l3.perm(idx), resp_res.sp.perm))
-  io.resp.bits.toHptw.resp.entry.v := Mux(resp_res.l3.hit, resp_res.l3.v(idx), resp_res.sp.v)
+  io.resp.bits.toHptw.resp.entry.ppn := Mux(resp_res.l0.hit, resp_res.l0.ppn(idx), resp_res.sp.ppn)(ppnLen - 1, 0)
+  io.resp.bits.toHptw.resp.entry.perm.map(_ := Mux(resp_res.l0.hit, resp_res.l0.perm(idx), resp_res.sp.perm))
+  io.resp.bits.toHptw.resp.entry.v := Mux(resp_res.l0.hit, resp_res.l0.v(idx), resp_res.sp.v)
   io.resp.bits.toHptw.resp.gpf := !io.resp.bits.toHptw.resp.entry.v
-  io.resp.bits.toHptw.resp.gaf := Mux(resp_res.l3.hit, resp_res.l3.af(idx), false.B)
+  io.resp.bits.toHptw.resp.gaf := Mux(resp_res.l0.hit, resp_res.l0.af(idx), false.B)
 
   io.resp.bits.stage1.entry.map(_.tag := stageResp.bits.req_info.vpn(vpnLen - 1, 3))
   io.resp.bits.stage1.entry.map(_.asid := Mux(stageResp.bits.req_info.hasS2xlate(), io.csr_dup(0).vsatp.asid, io.csr_dup(0).satp.asid)) // DontCare
   io.resp.bits.stage1.entry.map(_.vmid.map(_ := io.csr_dup(0).hgatp.asid))
-  io.resp.bits.stage1.entry.map(_.level.map(_ := Mux(resp_res.l3.hit, 2.U, Mux(resp_res.sp.hit, resp_res.sp.level, Mux(resp_res.l2.hit, 1.U, 0.U))))) // leaf page is first
+  if (EnableSv48) {
+    io.resp.bits.stage1.entry.map(_.level.map(_ := Mux(resp_res.l0.hit, 0.U,
+      Mux(resp_res.sp.hit, resp_res.sp.level,
+        Mux(resp_res.l1.hit, 1.U,
+          Mux(resp_res.l2.hit, 2.U, 3.U))))))
+  } else {
+    io.resp.bits.stage1.entry.map(_.level.map(_ := Mux(resp_res.l0.hit, 0.U,
+      Mux(resp_res.sp.hit, resp_res.sp.level,
+        Mux(resp_res.l1.hit, 1.U, 2.U)))))
+  }
   io.resp.bits.stage1.entry.map(_.prefetch := from_pre(stageResp.bits.req_info.source))
   for (i <- 0 until tlbcontiguous) {
-    io.resp.bits.stage1.entry(i).ppn := Mux(resp_res.l3.hit, resp_res.l3.ppn(i)(gvpnLen - 1, sectortlbwidth), Mux(resp_res.sp.hit, resp_res.sp.ppn(gvpnLen - 1, sectortlbwidth), Mux(resp_res.l2.hit, resp_res.l2.ppn(gvpnLen - 1, sectortlbwidth), resp_res.l1.ppn(gvpnLen - 1, sectortlbwidth))))
-    io.resp.bits.stage1.entry(i).ppn_low := Mux(resp_res.l3.hit, resp_res.l3.ppn(i)(sectortlbwidth - 1, 0), Mux(resp_res.sp.hit, resp_res.sp.ppn(sectortlbwidth - 1, 0), Mux(resp_res.l2.hit, resp_res.l2.ppn(sectortlbwidth - 1, 0), resp_res.l1.ppn(sectortlbwidth - 1, 0))))
-    io.resp.bits.stage1.entry(i).perm.map(_ := Mux(resp_res.l3.hit, resp_res.l3.perm(i), resp_res.sp.perm))
-    io.resp.bits.stage1.entry(i).v := Mux(resp_res.l3.hit, resp_res.l3.v(i), Mux(resp_res.sp.hit, resp_res.sp.v, Mux(resp_res.l2.hit, resp_res.l2.v, resp_res.l1.v)))
+    if (EnableSv48) {
+      io.resp.bits.stage1.entry(i).ppn := Mux(resp_res.l0.hit, resp_res.l0.ppn(i)(gvpnLen - 1, sectortlbwidth),
+        Mux(resp_res.sp.hit, resp_res.sp.ppn(gvpnLen - 1, sectortlbwidth),
+          Mux(resp_res.l1.hit, resp_res.l1.ppn(gvpnLen - 1, sectortlbwidth),
+            Mux(resp_res.l2.hit, resp_res.l2.ppn(gvpnLen - 1, sectortlbwidth),
+              resp_res.l3.get.ppn(gvpnLen - 1, sectortlbwidth)))))
+      io.resp.bits.stage1.entry(i).ppn_low := Mux(resp_res.l0.hit, resp_res.l0.ppn(i)(sectortlbwidth - 1, 0),
+        Mux(resp_res.sp.hit, resp_res.sp.ppn(sectortlbwidth - 1, 0),
+          Mux(resp_res.l1.hit, resp_res.l1.ppn(sectortlbwidth - 1, 0),
+            Mux(resp_res.l2.hit, resp_res.l2.ppn(sectortlbwidth - 1, 0),
+              resp_res.l3.get.ppn(sectortlbwidth - 1, 0)))))
+      io.resp.bits.stage1.entry(i).v := Mux(resp_res.l0.hit, resp_res.l0.v(i),
+        Mux(resp_res.sp.hit, resp_res.sp.v,
+          Mux(resp_res.l1.hit, resp_res.l1.v,
+            Mux(resp_res.l2.hit, resp_res.l2.v,
+              resp_res.l3.get.v))))
+    } else {
+      io.resp.bits.stage1.entry(i).ppn := Mux(resp_res.l0.hit, resp_res.l0.ppn(i)(gvpnLen - 1, sectortlbwidth),
+        Mux(resp_res.sp.hit, resp_res.sp.ppn(gvpnLen - 1, sectortlbwidth),
+          Mux(resp_res.l1.hit, resp_res.l1.ppn(gvpnLen - 1, sectortlbwidth),
+            resp_res.l2.ppn(gvpnLen - 1, sectortlbwidth))))
+      io.resp.bits.stage1.entry(i).ppn_low := Mux(resp_res.l0.hit, resp_res.l0.ppn(i)(sectortlbwidth - 1, 0),
+        Mux(resp_res.sp.hit, resp_res.sp.ppn(sectortlbwidth - 1, 0),
+          Mux(resp_res.l1.hit, resp_res.l1.ppn(sectortlbwidth - 1, 0),
+            resp_res.l2.ppn(sectortlbwidth - 1, 0))))
+      io.resp.bits.stage1.entry(i).v := Mux(resp_res.l0.hit, resp_res.l0.v(i),
+        Mux(resp_res.sp.hit, resp_res.sp.v,
+          Mux(resp_res.l1.hit, resp_res.l1.v,
+            resp_res.l2.v)))
+    }
+    io.resp.bits.stage1.entry(i).perm.map(_ := Mux(resp_res.l0.hit, resp_res.l0.perm(i), resp_res.sp.perm))
     io.resp.bits.stage1.entry(i).pf := !io.resp.bits.stage1.entry(i).v
-    io.resp.bits.stage1.entry(i).af := Mux(resp_res.l3.hit, resp_res.l3.af(i), false.B)
+    io.resp.bits.stage1.entry(i).af := Mux(resp_res.l0.hit, resp_res.l0.af(i), false.B)
   }
   io.resp.bits.stage1.pteidx := UIntToOH(idx).asBools
-  io.resp.bits.stage1.not_super := Mux(resp_res.l3.hit, true.B, false.B)
+  io.resp.bits.stage1.not_super := Mux(resp_res.l0.hit, true.B, false.B)
   io.resp.valid := stageResp.valid
-  XSError(stageResp.valid && resp_res.l3.hit && resp_res.sp.hit, "normal page and super page both hit")
-  XSError(stageResp.valid && io.resp.bits.hit && bypassed(2), "page cache, bypassed but hit")
+  XSError(stageResp.valid && resp_res.l0.hit && resp_res.sp.hit, "normal page and super page both hit")
+  XSError(stageResp.valid && io.resp.bits.hit && bypassed(0), "page cache, bypassed but hit")
 
   // refill Perf
-  val l1RefillPerf = Wire(Vec(l2tlbParams.l1Size, Bool()))
-  val l2RefillPerf = Wire(Vec(l2tlbParams.l2nWays, Bool()))
-  val l3RefillPerf = Wire(Vec(l2tlbParams.l3nWays, Bool()))
+  val l3RefillPerf = if (EnableSv48) Some(Wire(Vec(l2tlbParams.l3Size, Bool()))) else None
+  val l2RefillPerf = Wire(Vec(l2tlbParams.l2Size, Bool()))
+  val l1RefillPerf = Wire(Vec(l2tlbParams.l1nWays, Bool()))
+  val l0RefillPerf = Wire(Vec(l2tlbParams.l0nWays, Bool()))
   val spRefillPerf = Wire(Vec(l2tlbParams.spSize, Bool()))
-  l1RefillPerf.map(_ := false.B)
+  l3RefillPerf.map(_.map(_ := false.B))
   l2RefillPerf.map(_ := false.B)
-  l3RefillPerf.map(_ := false.B)
+  l1RefillPerf.map(_ := false.B)
+  l0RefillPerf.map(_ := false.B)
   spRefillPerf.map(_ := false.B)
 
   // refill
-  l2.io.w.req <> DontCare
-  l3.io.w.req <> DontCare
-  l2.io.w.req.valid := false.B
-  l3.io.w.req.valid := false.B
+  l1.io.w.req <> DontCare
+  l0.io.w.req <> DontCare
+  l1.io.w.req.valid := false.B
+  l0.io.w.req.valid := false.B
 
   val memRdata = refill.ptes
   val memPtes = (0 until (l2tlbParams.blockBytes/(XLEN/8))).map(i => memRdata((i+1)*XLEN-1, i*XLEN).asTypeOf(new PteBundle))
@@ -558,41 +656,70 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   val memPte = memSelData.map(a => a.asTypeOf(new PteBundle))
 
   // TODO: handle sfenceLatch outsize
-  when (!flush_dup(0) && refill.levelOH.l1 && !memPte(0).isLeaf() && !memPte(0).isPf(refill.level_dup(0)) && Mux(refill.req_info_dup(0).s2xlate === allStage, true.B, !memPte(0).isAf())) {
-    // val refillIdx = LFSR64()(log2Up(l2tlbParams.l1Size)-1,0) // TODO: may be LRU
-    val refillIdx = replaceWrapper(l1v, ptwl1replace.way)
-    refillIdx.suggestName(s"PtwL1RefillIdx")
+  if (EnableSv48) {
+    when (!flush_dup(2) && refill.levelOH.l3.get && !memPte(2).isLeaf() && !memPte(2).isPf(refill.level_dup(2)) && Mux(refill.req_info_dup(2).s2xlate === allStage, true.B, !memPte(2).isAf())) {
+      val refillIdx = replaceWrapper(l3v.get, ptwl3replace.get.way)
+      refillIdx.suggestName(s"Ptwl3RefillIdx")
+      val rfOH = UIntToOH(refillIdx)
+      l3.get(refillIdx).refill(
+        refill.req_info_dup(2).vpn,
+        Mux(refill.req_info_dup(2).s2xlate =/= noS2xlate, io.csr_dup(2).vsatp.asid, io.csr_dup(2).satp.asid),
+        io.csr_dup(2).hgatp.asid,
+        memSelData(2),
+        3.U,
+        refill_prefetch_dup(2)
+      )
+      ptwl2replace.access(refillIdx)
+      l3v.get := l3v.get | rfOH
+      l3g.get := (l3g.get & ~rfOH) | Mux(memPte(2).perm.g, rfOH, 0.U)
+      l3h.get(refillIdx) := refill_h(2)
+
+      for (i <- 0 until l2tlbParams.l3Size) {
+        l3RefillPerf.get(i) := i.U === refillIdx
+      }
+
+      XSDebug(p"[l3 refill] refillIdx:${refillIdx} refillEntry:${l3.get(refillIdx).genPtwEntry(refill.req_info_dup(2).vpn, Mux(refill.req_info_dup(2).s2xlate =/= noS2xlate, io.csr_dup(2).vsatp.asid, io.csr_dup(2).satp.asid), memSelData(2), 0.U, prefetch = refill_prefetch_dup(2))}\n")
+      XSDebug(p"[l3 refill] l3v:${Binary(l3v.get)}->${Binary(l3v.get | rfOH)} l3g:${Binary(l3g.get)}->${Binary((l3g.get & ~rfOH) | Mux(memPte(2).perm.g, rfOH, 0.U))}\n")
+
+      refillIdx.suggestName(s"l3_refillIdx")
+      rfOH.suggestName(s"l3_rfOH")
+    }
+  }
+
+  when (!flush_dup(2) && refill.levelOH.l2 && !memPte(2).isLeaf() && !memPte(2).isPf(refill.level_dup(2)) && Mux(refill.req_info_dup(2).s2xlate === allStage, true.B, !memPte(2).isAf())) {
+    val refillIdx = replaceWrapper(l2v, ptwl2replace.way)
+    refillIdx.suggestName(s"Ptwl2RefillIdx")
     val rfOH = UIntToOH(refillIdx)
-    l1(refillIdx).refill(
-      refill.req_info_dup(0).vpn,
-      Mux(refill.req_info_dup(0).s2xlate =/= noS2xlate, io.csr_dup(0).vsatp.asid, io.csr_dup(0).satp.asid),
-      io.csr_dup(0).hgatp.asid,
-      memSelData(0),
-      0.U,
-      refill_prefetch_dup(0)
+    l2(refillIdx).refill(
+      refill.req_info_dup(2).vpn,
+      Mux(refill.req_info_dup(2).s2xlate =/= noS2xlate, io.csr_dup(2).vsatp.asid, io.csr_dup(2).satp.asid),
+      io.csr_dup(2).hgatp.asid,
+      memSelData(2),
+      2.U,
+      refill_prefetch_dup(2)
     )
-    ptwl1replace.access(refillIdx)
-    l1v := l1v | rfOH
-    l1g := (l1g & ~rfOH) | Mux(memPte(0).perm.g, rfOH, 0.U)
-    l1h(refillIdx) := refill_h(0)
+    ptwl2replace.access(refillIdx)
+    l2v := l2v | rfOH
+    l2g := (l2g & ~rfOH) | Mux(memPte(2).perm.g, rfOH, 0.U)
+    l2h(refillIdx) := refill_h(2)
 
-    for (i <- 0 until l2tlbParams.l1Size) {
-      l1RefillPerf(i) := i.U === refillIdx
+    for (i <- 0 until l2tlbParams.l2Size) {
+      l2RefillPerf(i) := i.U === refillIdx
     }
 
-    XSDebug(p"[l1 refill] refillIdx:${refillIdx} refillEntry:${l1(refillIdx).genPtwEntry(refill.req_info_dup(0).vpn, Mux(refill.req_info_dup(0).s2xlate =/= noS2xlate, io.csr_dup(0).vsatp.asid, io.csr_dup(0).satp.asid), memSelData(0), 0.U, prefetch = refill_prefetch_dup(0))}\n")
-    XSDebug(p"[l1 refill] l1v:${Binary(l1v)}->${Binary(l1v | rfOH)} l1g:${Binary(l1g)}->${Binary((l1g & ~rfOH) | Mux(memPte(0).perm.g, rfOH, 0.U))}\n")
+    XSDebug(p"[l2 refill] refillIdx:${refillIdx} refillEntry:${l2(refillIdx).genPtwEntry(refill.req_info_dup(2).vpn, Mux(refill.req_info_dup(2).s2xlate =/= noS2xlate, io.csr_dup(2).vsatp.asid, io.csr_dup(2).satp.asid), memSelData(2), 0.U, prefetch = refill_prefetch_dup(2))}\n")
+    XSDebug(p"[l2 refill] l2v:${Binary(l2v)}->${Binary(l2v | rfOH)} l2g:${Binary(l2g)}->${Binary((l2g & ~rfOH) | Mux(memPte(2).perm.g, rfOH, 0.U))}\n")
 
-    refillIdx.suggestName(s"l1_refillIdx")
-    rfOH.suggestName(s"l1_rfOH")
+    refillIdx.suggestName(s"l2_refillIdx")
+    rfOH.suggestName(s"l2_rfOH")
   }
 
-  when (!flush_dup(1) && refill.levelOH.l2 && !memPte(1).isLeaf() && !memPte(1).isPf(refill.level_dup(1)) && Mux(refill.req_info_dup(1).s2xlate === allStage, true.B, !memPte(1).isAf())) {
-    val refillIdx = genPtwL2SetIdx(refill.req_info_dup(1).vpn)
-    val victimWay = replaceWrapper(getl2vSet(refill.req_info_dup(1).vpn), ptwl2replace.way(refillIdx))
+  when (!flush_dup(1) && refill.levelOH.l1 && !memPte(1).isLeaf() && !memPte(1).isPf(refill.level_dup(1)) && Mux(refill.req_info_dup(1).s2xlate === allStage, true.B, !memPte(1).isAf())) {
+    val refillIdx = genPtwL1SetIdx(refill.req_info_dup(1).vpn)
+    val victimWay = replaceWrapper(getl1vSet(refill.req_info_dup(1).vpn), ptwl1replace.way(refillIdx))
     val victimWayOH = UIntToOH(victimWay)
     val rfvOH = UIntToOH(Cat(refillIdx, victimWay))
-    val wdata = Wire(l2EntryType)
+    val wdata = Wire(l1EntryType)
     wdata.gen(
       vpn = refill.req_info_dup(1).vpn,
       asid = Mux(refill.req_info_dup(1).s2xlate =/= noS2xlate, io.csr_dup(1).vsatp.asid, io.csr_dup(1).satp.asid),
@@ -602,71 +729,71 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
       refill_prefetch_dup(1),
       refill.req_info_dup(1).s2xlate
     )
-    l2.io.w.apply(
+    l1.io.w.apply(
       valid = true.B,
       setIdx = refillIdx,
       data = wdata,
       waymask = victimWayOH
     )
-    ptwl2replace.access(refillIdx, victimWay)
-    l2v := l2v | rfvOH
-    l2g := l2g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U)
-    l2h(refillIdx)(victimWay) := refill_h(1)
+    ptwl1replace.access(refillIdx, victimWay)
+    l1v := l1v | rfvOH
+    l1g := l1g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U)
+    l1h(refillIdx)(victimWay) := refill_h(1)
 
-    for (i <- 0 until l2tlbParams.l2nWays) {
-      l2RefillPerf(i) := i.U === victimWay
+    for (i <- 0 until l2tlbParams.l1nWays) {
+      l1RefillPerf(i) := i.U === victimWay
     }
 
-    XSDebug(p"[l2 refill] refillIdx:0x${Hexadecimal(refillIdx)} victimWay:${victimWay} victimWayOH:${Binary(victimWayOH)} rfvOH(in UInt):${Cat(refillIdx, victimWay)}\n")
-    XSDebug(p"[l2 refill] refilldata:0x${wdata}\n")
-    XSDebug(p"[l2 refill] l2v:${Binary(l2v)} -> ${Binary(l2v | rfvOH)}\n")
-    XSDebug(p"[l2 refill] l2g:${Binary(l2g)} -> ${Binary(l2g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U))}\n")
+    XSDebug(p"[l1 refill] refillIdx:0x${Hexadecimal(refillIdx)} victimWay:${victimWay} victimWayOH:${Binary(victimWayOH)} rfvOH(in UInt):${Cat(refillIdx, victimWay)}\n")
+    XSDebug(p"[l1 refill] refilldata:0x${wdata}\n")
+    XSDebug(p"[l1 refill] l1v:${Binary(l1v)} -> ${Binary(l1v | rfvOH)}\n")
+    XSDebug(p"[l1 refill] l1g:${Binary(l1g)} -> ${Binary(l1g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U))}\n")
 
-    refillIdx.suggestName(s"l2_refillIdx")
-    victimWay.suggestName(s"l2_victimWay")
-    victimWayOH.suggestName(s"l2_victimWayOH")
-    rfvOH.suggestName(s"l2_rfvOH")
+    refillIdx.suggestName(s"l1_refillIdx")
+    victimWay.suggestName(s"l1_victimWay")
+    victimWayOH.suggestName(s"l1_victimWayOH")
+    rfvOH.suggestName(s"l1_rfvOH")
   }
 
-  when (!flush_dup(2) && refill.levelOH.l3) {
-    val refillIdx = genPtwL3SetIdx(refill.req_info_dup(2).vpn)
-    val victimWay = replaceWrapper(getl3vSet(refill.req_info_dup(2).vpn), ptwl3replace.way(refillIdx))
+  when (!flush_dup(0) && refill.levelOH.l0) {
+    val refillIdx = genPtwL0SetIdx(refill.req_info_dup(0).vpn)
+    val victimWay = replaceWrapper(getl0vSet(refill.req_info_dup(0).vpn), ptwl0replace.way(refillIdx))
     val victimWayOH = UIntToOH(victimWay)
     val rfvOH = UIntToOH(Cat(refillIdx, victimWay))
-    val wdata = Wire(l3EntryType)
+    val wdata = Wire(l0EntryType)
     wdata.gen(
-      vpn =  refill.req_info_dup(2).vpn,
-      asid = Mux(refill.req_info_dup(2).s2xlate =/= noS2xlate, io.csr_dup(2).vsatp.asid, io.csr_dup(2).satp.asid),
-      vmid = io.csr_dup(2).hgatp.asid,
+      vpn =  refill.req_info_dup(0).vpn,
+      asid = Mux(refill.req_info_dup(0).s2xlate =/= noS2xlate, io.csr_dup(0).vsatp.asid, io.csr_dup(0).satp.asid),
+      vmid = io.csr_dup(0).hgatp.asid,
       data = memRdata,
-      levelUInt = 2.U,
-      refill_prefetch_dup(2),
-      refill.req_info_dup(2).s2xlate
+      levelUInt = 0.U,
+      refill_prefetch_dup(0),
+      refill.req_info_dup(0).s2xlate
     )
-    l3.io.w.apply(
+    l0.io.w.apply(
       valid = true.B,
       setIdx = refillIdx,
       data = wdata,
       waymask = victimWayOH
     )
-    ptwl3replace.access(refillIdx, victimWay)
-    l3v := l3v | rfvOH
-    l3g := l3g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U)
-    l3h(refillIdx)(victimWay) := refill_h(2)
+    ptwl0replace.access(refillIdx, victimWay)
+    l0v := l0v | rfvOH
+    l0g := l0g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U)
+    l0h(refillIdx)(victimWay) := refill_h(0)
 
-    for (i <- 0 until l2tlbParams.l3nWays) {
-      l3RefillPerf(i) := i.U === victimWay
+    for (i <- 0 until l2tlbParams.l0nWays) {
+      l0RefillPerf(i) := i.U === victimWay
     }
 
-    XSDebug(p"[l3 refill] refillIdx:0x${Hexadecimal(refillIdx)} victimWay:${victimWay} victimWayOH:${Binary(victimWayOH)} rfvOH(in UInt):${Cat(refillIdx, victimWay)}\n")
-    XSDebug(p"[l3 refill] refilldata:0x${wdata}\n")
-    XSDebug(p"[l3 refill] l3v:${Binary(l3v)} -> ${Binary(l3v | rfvOH)}\n")
-    XSDebug(p"[l3 refill] l3g:${Binary(l3g)} -> ${Binary(l3g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U))}\n")
+    XSDebug(p"[l0 refill] refillIdx:0x${Hexadecimal(refillIdx)} victimWay:${victimWay} victimWayOH:${Binary(victimWayOH)} rfvOH(in UInt):${Cat(refillIdx, victimWay)}\n")
+    XSDebug(p"[l0 refill] refilldata:0x${wdata}\n")
+    XSDebug(p"[l0 refill] l0v:${Binary(l0v)} -> ${Binary(l0v | rfvOH)}\n")
+    XSDebug(p"[l0 refill] l0g:${Binary(l0g)} -> ${Binary(l0g & ~rfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, rfvOH, 0.U))}\n")
 
-    refillIdx.suggestName(s"l3_refillIdx")
-    victimWay.suggestName(s"l3_victimWay")
-    victimWayOH.suggestName(s"l3_victimWayOH")
-    rfvOH.suggestName(s"l3_rfvOH")
+    refillIdx.suggestName(s"l0_refillIdx")
+    victimWay.suggestName(s"l0_victimWay")
+    victimWayOH.suggestName(s"l0_victimWayOH")
+    rfvOH.suggestName(s"l0_rfvOH")
   }
 
 
@@ -679,7 +806,7 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
       Mux(refill.req_info_dup(0).s2xlate =/= noS2xlate, io.csr_dup(0).vsatp.asid, io.csr_dup(0).satp.asid),
       io.csr_dup(0).hgatp.asid,
       memSelData(0),
-      refill.level_dup(2),
+      refill.level_dup(0),
       refill_prefetch_dup(0),
       !memPte(0).isPf(refill.level_dup(0)),
     )
@@ -699,93 +826,92 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
     rfOH.suggestName(s"sp_rfOH")
   }
 
-  val l2eccFlush = resp_res.l2.ecc && stageResp_valid_1cycle_dup(0) // RegNext(l2eccError, init = false.B)
-  val l3eccFlush = resp_res.l3.ecc && stageResp_valid_1cycle_dup(1) // RegNext(l3eccError, init = false.B)
+  val l1eccFlush = resp_res.l1.ecc && stageResp_valid_1cycle_dup(0) // RegNext(l1eccError, init = false.B)
+  val l0eccFlush = resp_res.l0.ecc && stageResp_valid_1cycle_dup(1) // RegNext(l0eccError, init = false.B)
   val eccVpn = stageResp.bits.req_info.vpn
 
-  XSError(l2eccFlush, "l2tlb.cache.l2 ecc error. Should not happen at sim stage")
-  XSError(l3eccFlush, "l2tlb.cache.l3 ecc error. Should not happen at sim stage")
-  when (l2eccFlush) {
-    val flushSetIdxOH = UIntToOH(genPtwL2SetIdx(eccVpn))
-    val flushMask = VecInit(flushSetIdxOH.asBools.map { a => Fill(l2tlbParams.l2nWays, a.asUInt) }).asUInt
-    l2v := l2v & ~flushMask
-    l2g := l2g & ~flushMask
-  }
-
-  when (l3eccFlush) {
-    val flushSetIdxOH = UIntToOH(genPtwL3SetIdx(eccVpn))
-    val flushMask = VecInit(flushSetIdxOH.asBools.map { a => Fill(l2tlbParams.l3nWays, a.asUInt) }).asUInt
-    l3v := l3v & ~flushMask
-    l3g := l3g & ~flushMask
-  }
-
-  // sfence for l3
-  val sfence_valid_l3 = sfence_dup(3).valid && !sfence_dup(3).bits.hg && !sfence_dup(3).bits.hv
-  when (sfence_valid_l3) {
-    val l3hhit = VecInit(l3h.flatMap(_.map{a => io.csr_dup(0).priv.virt && a === onlyStage1 || !io.csr_dup(0).priv.virt && a === noS2xlate})).asUInt
-    val sfence_vpn = sfence_dup(3).bits.addr(sfence_dup(3).bits.addr.getWidth-1, offLen)
-    when (sfence_dup(3).bits.rs1/*va*/) {
-      when (sfence_dup(3).bits.rs2) {
+  XSError(l1eccFlush, "l2tlb.cache.l1 ecc error. Should not happen at sim stage")
+  XSError(l0eccFlush, "l2tlb.cache.l0 ecc error. Should not happen at sim stage")
+  when (l1eccFlush) {
+    val flushSetIdxOH = UIntToOH(genPtwL1SetIdx(eccVpn))
+    val flushMask = VecInit(flushSetIdxOH.asBools.map { a => Fill(l2tlbParams.l1nWays, a.asUInt) }).asUInt
+    l1v := l1v & ~flushMask
+    l1g := l1g & ~flushMask
+  }
+
+  when (l0eccFlush) {
+    val flushSetIdxOH = UIntToOH(genPtwL0SetIdx(eccVpn))
+    val flushMask = VecInit(flushSetIdxOH.asBools.map { a => Fill(l2tlbParams.l0nWays, a.asUInt) }).asUInt
+    l0v := l0v & ~flushMask
+    l0g := l0g & ~flushMask
+  }
+
+  // sfence for l0
+  val sfence_valid_l0 = sfence_dup(0).valid && !sfence_dup(0).bits.hg && !sfence_dup(0).bits.hv
+  when (sfence_valid_l0) {
+    val l0hhit = VecInit(l0h.flatMap(_.map{a => io.csr_dup(0).priv.virt && a === onlyStage1 || !io.csr_dup(0).priv.virt && a === noS2xlate})).asUInt
+    val sfence_vpn = sfence_dup(0).bits.addr(sfence_dup(0).bits.addr.getWidth-1, offLen)
+    when (sfence_dup(0).bits.rs1/*va*/) {
+      when (sfence_dup(0).bits.rs2) {
         // all va && all asid
-        l3v := l3v & ~l3hhit
+        l0v := l0v & ~l0hhit
       } .otherwise {
         // all va && specific asid except global
-        l3v := l3v & (l3g | ~l3hhit)
+        l0v := l0v & (l0g | ~l0hhit)
       }
     } .otherwise {
-      // val flushMask = UIntToOH(genTlbL2Idx(sfence.bits.addr(sfence.bits.addr.getWidth-1, offLen)))
-      val flushSetIdxOH = UIntToOH(genPtwL3SetIdx(sfence_vpn))
-      // val flushMask = VecInit(flushSetIdxOH.asBools.map(Fill(l2tlbParams.l3nWays, _.asUInt))).asUInt
-      val flushMask = VecInit(flushSetIdxOH.asBools.map { a => Fill(l2tlbParams.l3nWays, a.asUInt) }).asUInt
+      // val flushMask = UIntToOH(genTlbl1Idx(sfence.bits.addr(sfence.bits.addr.getWidth-1, offLen)))
+      val flushSetIdxOH = UIntToOH(genPtwL0SetIdx(sfence_vpn))
+      // val flushMask = VecInit(flushSetIdxOH.asBools.map(Fill(l2tlbParams.l0nWays, _.asUInt))).asUInt
+      val flushMask = VecInit(flushSetIdxOH.asBools.map { a => Fill(l2tlbParams.l0nWays, a.asUInt) }).asUInt
       flushSetIdxOH.suggestName(s"sfence_nrs1_flushSetIdxOH")
       flushMask.suggestName(s"sfence_nrs1_flushMask")
 
-      when (sfence_dup(3).bits.rs2) {
+      when (sfence_dup(0).bits.rs2) {
         // specific leaf of addr && all asid
-        l3v := l3v & ~flushMask & ~l3hhit
+        l0v := l0v & ~flushMask & ~l0hhit
       } .otherwise {
         // specific leaf of addr && specific asid
-        l3v := l3v & (~flushMask | l3g | ~l3hhit)
+        l0v := l0v & (~flushMask | l0g | ~l0hhit)
       }
     }
   }
 
-  // hfencev, simple implementation for l3
-  val hfencev_valid_l3 = sfence_dup(3).valid && sfence_dup(3).bits.hv
-  when(hfencev_valid_l3) {
-    val flushMask = VecInit(l3h.flatMap(_.map(_  === onlyStage1))).asUInt
-    l3v := l3v & ~flushMask // all VS-stage l3 pte
+  // hfencev, simple implementation for l0
+  val hfencev_valid_l0 = sfence_dup(0).valid && sfence_dup(0).bits.hv
+  when(hfencev_valid_l0) {
+    val flushMask = VecInit(l0h.flatMap(_.map(_  === onlyStage1))).asUInt
+    l0v := l0v & ~flushMask // all VS-stage l0 pte
   }
 
-  // hfenceg, simple implementation for l3
-  val hfenceg_valid_l3 = sfence_dup(3).valid && sfence_dup(3).bits.hg
-  when(hfenceg_valid_l3) {
-    val flushMask = VecInit(l3h.flatMap(_.map(_ === onlyStage2))).asUInt
-    l3v := l3v & ~flushMask // all G-stage l3 pte
+  // hfenceg, simple implementation for l0
+  val hfenceg_valid_l0 = sfence_dup(0).valid && sfence_dup(0).bits.hg
+  when(hfenceg_valid_l0) {
+    val flushMask = VecInit(l0h.flatMap(_.map(_ === onlyStage2))).asUInt
+    l0v := l0v & ~flushMask // all G-stage l0 pte
   }
 
-
-  val l1asidhit = VecInit(l1asids.map(_ === sfence_dup(0).bits.id)).asUInt
+  val l2asidhit = VecInit(l2asids.map(_ === sfence_dup(2).bits.id)).asUInt
   val spasidhit = VecInit(spasids.map(_ === sfence_dup(0).bits.id)).asUInt
   val sfence_valid = sfence_dup(0).valid && !sfence_dup(0).bits.hg && !sfence_dup(0).bits.hv
   when (sfence_valid) {
-    val l1vmidhit = VecInit(l1vmids.map(_.getOrElse(0.U) === io.csr_dup(0).hgatp.asid)).asUInt
+    val l2vmidhit = VecInit(l2vmids.map(_.getOrElse(0.U) === io.csr_dup(2).hgatp.asid)).asUInt
     val spvmidhit = VecInit(spvmids.map(_.getOrElse(0.U) === io.csr_dup(0).hgatp.asid)).asUInt
-    val l1hhit = VecInit(l1h.map{a => io.csr_dup(0).priv.virt && a === onlyStage1 || !io.csr_dup(0).priv.virt && a === noS2xlate}).asUInt
+    val l2hhit = VecInit(l2h.map{a => io.csr_dup(2).priv.virt && a === onlyStage1 || !io.csr_dup(2).priv.virt && a === noS2xlate}).asUInt
     val sphhit = VecInit(sph.map{a => io.csr_dup(0).priv.virt && a === onlyStage1 || !io.csr_dup(0).priv.virt && a === noS2xlate}).asUInt
-    val l2hhit = VecInit(l2h.flatMap(_.map{a => io.csr_dup(0).priv.virt && a === onlyStage1 || !io.csr_dup(0).priv.virt && a === noS2xlate})).asUInt
+    val l1hhit = VecInit(l1h.flatMap(_.map{a => io.csr_dup(1).priv.virt && a === onlyStage1 || !io.csr_dup(1).priv.virt && a === noS2xlate})).asUInt
     val sfence_vpn = sfence_dup(0).bits.addr(sfence_dup(0).bits.addr.getWidth-1, offLen)
 
     when (sfence_dup(0).bits.rs1/*va*/) {
       when (sfence_dup(0).bits.rs2) {
         // all va && all asid
-        l2v := l2v & ~l2hhit
-        l1v := l1v & ~(l1hhit & VecInit(l1vmidhit.asBools.map{a => io.csr_dup(0).priv.virt && a || !io.csr_dup(0).priv.virt}).asUInt)
+        l1v := l1v & ~l1hhit
+        l2v := l2v & ~(l2hhit & VecInit(l2vmidhit.asBools.map{a => io.csr_dup(2).priv.virt && a || !io.csr_dup(2).priv.virt}).asUInt)
         spv := spv & ~(sphhit & VecInit(spvmidhit.asBools.map{a => io.csr_dup(0).priv.virt && a || !io.csr_dup(0).priv.virt}).asUInt)
       } .otherwise {
         // all va && specific asid except global
-        l2v := l2v & (l2g | ~l2hhit)
-        l1v := l1v & ~(~l1g & l1hhit & l1asidhit & VecInit(l1vmidhit.asBools.map{a => io.csr_dup(0).priv.virt && a || !io.csr_dup(0).priv.virt}).asUInt)
+        l1v := l1v & (l1g | ~l1hhit)
+        l2v := l2v & ~(~l2g & l2hhit & l2asidhit & VecInit(l2vmidhit.asBools.map{a => io.csr_dup(2).priv.virt && a || !io.csr_dup(2).priv.virt}).asUInt)
         spv := spv & ~(~spg & sphhit & spasidhit & VecInit(spvmidhit.asBools.map{a => io.csr_dup(0).priv.virt && a || !io.csr_dup(0).priv.virt}).asUInt)
       }
     } .otherwise {
@@ -801,20 +927,20 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
 
   val hfencev_valid = sfence_dup(0).valid && sfence_dup(0).bits.hv
   when (hfencev_valid) {
-    val l1vmidhit = VecInit(l1vmids.map(_.getOrElse(0.U) === io.csr_dup(0).hgatp.asid)).asUInt
+    val l2vmidhit = VecInit(l2vmids.map(_.getOrElse(0.U) === io.csr_dup(2).hgatp.asid)).asUInt
     val spvmidhit = VecInit(spvmids.map(_.getOrElse(0.U) === io.csr_dup(0).hgatp.asid)).asUInt
-    val l1hhit = VecInit(l1h.map(_ === onlyStage1)).asUInt
+    val l2hhit = VecInit(l2h.map(_ === onlyStage1)).asUInt
     val sphhit = VecInit(sph.map(_ === onlyStage1)).asUInt
-    val l2hhit = VecInit(l2h.flatMap(_.map(_ === onlyStage1))).asUInt
+    val l1hhit = VecInit(l1h.flatMap(_.map(_ === onlyStage1))).asUInt
     val hfencev_vpn = sfence_dup(0).bits.addr(sfence_dup(0).bits.addr.getWidth-1, offLen)
     when(sfence_dup(0).bits.rs1) {
       when(sfence_dup(0).bits.rs2) {
-        l2v := l2v & ~l2hhit
-        l1v := l1v & ~(l1hhit & l1vmidhit)
+        l1v := l1v & ~l1hhit
+        l2v := l2v & ~(l2hhit & l2vmidhit)
         spv := spv & ~(sphhit & spvmidhit)
       }.otherwise {
-        l2v := l2v & (l2g | ~l2hhit)
-        l1v := l1v & ~(~l1g & l1hhit & l1asidhit & l1vmidhit)
+        l1v := l1v & (l1g | ~l1hhit)
+        l2v := l2v & ~(~l2g & l2hhit & l2asidhit & l2vmidhit)
         spv := spv & ~(~spg & sphhit & spasidhit & spvmidhit)
       }
     }.otherwise {
@@ -829,20 +955,20 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
 
   val hfenceg_valid = sfence_dup(0).valid && sfence_dup(0).bits.hg
   when(hfenceg_valid) {
-    val l1vmidhit = VecInit(l1vmids.map(_.getOrElse(0.U) === sfence_dup(0).bits.id)).asUInt
+    val l2vmidhit = VecInit(l2vmids.map(_.getOrElse(0.U) === sfence_dup(2).bits.id)).asUInt
     val spvmidhit = VecInit(spvmids.map(_.getOrElse(0.U) === sfence_dup(0).bits.id)).asUInt
-    val l1hhit = VecInit(l1h.map(_ === onlyStage2)).asUInt
+    val l2hhit = VecInit(l2h.map(_ === onlyStage2)).asUInt
     val sphhit = VecInit(sph.map(_ === onlyStage2)).asUInt
-    val l2hhit = VecInit(l2h.flatMap(_.map(_ === onlyStage2))).asUInt
+    val l1hhit = VecInit(l1h.flatMap(_.map(_ === onlyStage2))).asUInt
     val hfenceg_gvpn = (sfence_dup(0).bits.addr << 2)(sfence_dup(0).bits.addr.getWidth - 1, offLen)
     when(sfence_dup(0).bits.rs1) {
       when(sfence_dup(0).bits.rs2) {
-        l2v := l2v & ~l2hhit
         l1v := l1v & ~l1hhit
+        l2v := l2v & ~l2hhit
         spv := spv & ~sphhit
       }.otherwise {
-        l2v := l2v & ~l2hhit
-        l1v := l1v & ~(l1hhit & l1vmidhit)
+        l1v := l1v & ~l1hhit
+        l2v := l2v & ~(l2hhit & l2vmidhit)
         spv := spv & ~(sphhit & spvmidhit)
       }
     }.otherwise {
@@ -854,6 +980,54 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
     }
   }
 
+  if (EnableSv48) {
+    val l3asidhit = VecInit(l3asids.get.map(_ === sfence_dup(2).bits.id)).asUInt
+    val l3vmidhit = VecInit(l3vmids.get.map(_.getOrElse(0.U) === io.csr_dup(2).hgatp.asid)).asUInt
+    val l3hhit = VecInit(l3h.get.map{a => io.csr_dup(2).priv.virt && a === onlyStage1 || !io.csr_dup(2).priv.virt && a === noS2xlate}).asUInt
+
+    when (sfence_valid) {
+      val l3vmidhit = VecInit(l3vmids.get.map(_.getOrElse(0.U) === io.csr_dup(2).hgatp.asid)).asUInt
+      val l3hhit = VecInit(l3h.get.map{a => io.csr_dup(2).priv.virt && a === onlyStage1 || !io.csr_dup(2).priv.virt && a === noS2xlate}).asUInt
+      val sfence_vpn = sfence_dup(2).bits.addr(sfence_dup(2).bits.addr.getWidth-1, offLen)
+
+      when (sfence_dup(2).bits.rs1/*va*/) {
+        when (sfence_dup(2).bits.rs2) {
+          // all va && all asid
+          l3v.map(_ := l3v.get & ~(l3hhit & VecInit(l3vmidhit.asBools.map{a => io.csr_dup(2).priv.virt && a || !io.csr_dup(2).priv.virt}).asUInt))
+        } .otherwise {
+          // all va && specific asid except global
+          l3v.map(_ := l3v.get & ~(~l3g.get & l3hhit & l3asidhit & VecInit(l3vmidhit.asBools.map{a => io.csr_dup(2).priv.virt && a || !io.csr_dup(2).priv.virt}).asUInt))
+        }
+      }
+    }
+
+    when (hfencev_valid) {
+      val l3vmidhit = VecInit(l3vmids.get.map(_.getOrElse(0.U) === io.csr_dup(2).hgatp.asid)).asUInt
+      val l3hhit = VecInit(l3h.get.map(_ === onlyStage1)).asUInt
+      val hfencev_vpn = sfence_dup(2).bits.addr(sfence_dup(2).bits.addr.getWidth-1, offLen)
+      when(sfence_dup(2).bits.rs1) {
+        when(sfence_dup(2).bits.rs2) {
+          l3v.map(_ := l3v.get & ~(l3hhit & l3vmidhit))
+        }.otherwise {
+          l3v.map(_ := l3v.get & ~(~l3g.get & l3hhit & l3asidhit & l3vmidhit))
+        }
+      }
+    }
+
+    when (hfenceg_valid) {
+      val l3vmidhit = VecInit(l3vmids.get.map(_.getOrElse(0.U) === sfence_dup(2).bits.id)).asUInt
+      val l3hhit = VecInit(l3h.get.map(_ === onlyStage2)).asUInt
+      val hfenceg_gvpn = (sfence_dup(2).bits.addr << 2)(sfence_dup(2).bits.addr.getWidth - 1, offLen)
+      when(sfence_dup(2).bits.rs1) {
+        when(sfence_dup(2).bits.rs2) {
+          l3v.map(_ := l3v.get & ~l3hhit)
+        }.otherwise {
+          l3v.map(_ := l3v.get & ~(l3hhit & l3vmidhit))
+        }
+      }
+    }
+  }
+
   def InsideStageConnect(in: DecoupledIO[PtwCacheReq], out: DecoupledIO[PtwCacheReq], inFire: Bool): Unit = {
     in.ready := !in.valid || out.ready
     out.valid := in.valid
@@ -869,109 +1043,152 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   }
 
   // Perf Count
-  val resp_l3 = resp_res.l3.hit
+  val resp_l0 = resp_res.l0.hit
   val resp_sp = resp_res.sp.hit
-  val resp_l1_pre = resp_res.l1.pre
+  val resp_l3_pre = if (EnableSv48) Some(resp_res.l3.get.pre) else None
   val resp_l2_pre = resp_res.l2.pre
-  val resp_l3_pre = resp_res.l3.pre
+  val resp_l1_pre = resp_res.l1.pre
+  val resp_l0_pre = resp_res.l0.pre
   val resp_sp_pre = resp_res.sp.pre
   val base_valid_access_0 = !from_pre(io.resp.bits.req_info.source) && io.resp.fire
   XSPerfAccumulate("access", base_valid_access_0)
-  XSPerfAccumulate("l1_hit", base_valid_access_0 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l2_hit", base_valid_access_0 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l3_hit", base_valid_access_0 && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("l3_hit", base_valid_access_0 && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("l2_hit", base_valid_access_0 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l1_hit", base_valid_access_0 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l0_hit", base_valid_access_0 && resp_l0)
   XSPerfAccumulate("sp_hit", base_valid_access_0 && resp_sp)
   XSPerfAccumulate("pte_hit",base_valid_access_0 && io.resp.bits.hit)
 
-  XSPerfAccumulate("l1_hit_pre", base_valid_access_0 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l2_hit_pre", base_valid_access_0 && resp_l2_pre && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l3_hit_pre", base_valid_access_0 && resp_l3_pre && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("l3_hit_pre", base_valid_access_0 && resp_l3_pre.get && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("l2_hit_pre", base_valid_access_0 && resp_l2_pre && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l1_hit_pre", base_valid_access_0 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l0_hit_pre", base_valid_access_0 && resp_l0_pre && resp_l0)
   XSPerfAccumulate("sp_hit_pre", base_valid_access_0 && resp_sp_pre && resp_sp)
-  XSPerfAccumulate("pte_hit_pre",base_valid_access_0 && (resp_l3_pre && resp_l3 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
+  XSPerfAccumulate("pte_hit_pre",base_valid_access_0 && (resp_l0_pre && resp_l0 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
 
   val base_valid_access_1 = from_pre(io.resp.bits.req_info.source) && io.resp.fire
   XSPerfAccumulate("pre_access", base_valid_access_1)
-  XSPerfAccumulate("pre_l1_hit", base_valid_access_1 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l2_hit", base_valid_access_1 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l3_hit", base_valid_access_1 && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("pre_l3_hit", base_valid_access_1 && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("pre_l2_hit", base_valid_access_1 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l1_hit", base_valid_access_1 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l0_hit", base_valid_access_1 && resp_l0)
   XSPerfAccumulate("pre_sp_hit", base_valid_access_1 && resp_sp)
   XSPerfAccumulate("pre_pte_hit",base_valid_access_1 && io.resp.bits.hit)
 
-  XSPerfAccumulate("pre_l1_hit_pre", base_valid_access_1 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l2_hit_pre", base_valid_access_1 && resp_l2_pre && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l3_hit_pre", base_valid_access_1 && resp_l3_pre && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("pre_l3_hit_pre", base_valid_access_1 && resp_l3_pre.get && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("pre_l2_hit_pre", base_valid_access_1 && resp_l2_pre && io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l1_hit_pre", base_valid_access_1 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l0_hit_pre", base_valid_access_1 && resp_l0_pre && resp_l0)
   XSPerfAccumulate("pre_sp_hit_pre", base_valid_access_1 && resp_sp_pre && resp_sp)
-  XSPerfAccumulate("pre_pte_hit_pre",base_valid_access_1 && (resp_l3_pre && resp_l3 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
+  XSPerfAccumulate("pre_pte_hit_pre",base_valid_access_1 && (resp_l0_pre && resp_l0 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
 
   val base_valid_access_2 = stageResp.bits.isFirst && !from_pre(io.resp.bits.req_info.source) && io.resp.fire
   XSPerfAccumulate("access_first", base_valid_access_2)
-  XSPerfAccumulate("l1_hit_first", base_valid_access_2 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l2_hit_first", base_valid_access_2 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l3_hit_first", base_valid_access_2 && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("l3_hit_first", base_valid_access_2 && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("l2_hit_first", base_valid_access_2 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l1_hit_first", base_valid_access_2 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l0_hit_first", base_valid_access_2 && resp_l0)
   XSPerfAccumulate("sp_hit_first", base_valid_access_2 && resp_sp)
   XSPerfAccumulate("pte_hit_first",base_valid_access_2 && io.resp.bits.hit)
 
-  XSPerfAccumulate("l1_hit_pre_first", base_valid_access_2 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l2_hit_pre_first", base_valid_access_2 && resp_l2_pre && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("l3_hit_pre_first", base_valid_access_2 && resp_l3_pre && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("l3_hit_pre_first", base_valid_access_2 && resp_l3_pre.get && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("l2_hit_pre_first", base_valid_access_2 && resp_l2_pre && io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l1_hit_pre_first", base_valid_access_2 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("l0_hit_pre_first", base_valid_access_2 && resp_l0_pre && resp_l0)
   XSPerfAccumulate("sp_hit_pre_first", base_valid_access_2 && resp_sp_pre && resp_sp)
-  XSPerfAccumulate("pte_hit_pre_first",base_valid_access_2 && (resp_l3_pre && resp_l3 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
+  XSPerfAccumulate("pte_hit_pre_first",base_valid_access_2 && (resp_l0_pre && resp_l0 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
 
   val base_valid_access_3 = stageResp.bits.isFirst && from_pre(io.resp.bits.req_info.source) && io.resp.fire
   XSPerfAccumulate("pre_access_first", base_valid_access_3)
-  XSPerfAccumulate("pre_l1_hit_first", base_valid_access_3 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l2_hit_first", base_valid_access_3 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l3_hit_first", base_valid_access_3 && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("pre_l3_hit_first", base_valid_access_3 && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("pre_l2_hit_first", base_valid_access_3 && io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l1_hit_first", base_valid_access_3 && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l0_hit_first", base_valid_access_3 && resp_l0)
   XSPerfAccumulate("pre_sp_hit_first", base_valid_access_3 && resp_sp)
   XSPerfAccumulate("pre_pte_hit_first", base_valid_access_3 && io.resp.bits.hit)
 
-  XSPerfAccumulate("pre_l1_hit_pre_first", base_valid_access_3 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l2_hit_pre_first", base_valid_access_3 && resp_l2_pre && io.resp.bits.toFsm.l2Hit && !io.resp.bits.hit)
-  XSPerfAccumulate("pre_l3_hit_pre_first", base_valid_access_3 && resp_l3_pre && resp_l3)
+  if (EnableSv48) {
+    XSPerfAccumulate("pre_l3_hit_pre_first", base_valid_access_3 && resp_l3_pre.get && io.resp.bits.toFsm.l3Hit.get && !io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  }
+  XSPerfAccumulate("pre_l2_hit_pre_first", base_valid_access_3 && resp_l2_pre && io.resp.bits.toFsm.l2Hit && !io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l1_hit_pre_first", base_valid_access_3 && resp_l1_pre && io.resp.bits.toFsm.l1Hit && !io.resp.bits.hit)
+  XSPerfAccumulate("pre_l0_hit_pre_first", base_valid_access_3 && resp_l0_pre && resp_l0)
   XSPerfAccumulate("pre_sp_hit_pre_first", base_valid_access_3 && resp_sp_pre && resp_sp)
-  XSPerfAccumulate("pre_pte_hit_pre_first",base_valid_access_3 && (resp_l3_pre && resp_l3 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
+  XSPerfAccumulate("pre_pte_hit_pre_first",base_valid_access_3 && (resp_l0_pre && resp_l0 || resp_sp_pre && resp_sp) && io.resp.bits.hit)
 
   XSPerfAccumulate("rwHarzad", io.req.valid && !io.req.ready)
   XSPerfAccumulate("out_blocked", io.resp.valid && !io.resp.ready)
-  l1AccessPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"L1AccessIndex${i}", l) }
-  l2AccessPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"L2AccessIndex${i}", l) }
-  l3AccessPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"L3AccessIndex${i}", l) }
+  if (EnableSv48) {
+    l3AccessPerf.get.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l3AccessIndex${i}", l) }
+  }
+  l2AccessPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l2AccessIndex${i}", l) }
+  l1AccessPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l1AccessIndex${i}", l) }
+  l0AccessPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l0AccessIndex${i}", l) }
   spAccessPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"SPAccessIndex${i}", l) }
-  l1RefillPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"L1RefillIndex${i}", l) }
-  l2RefillPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"L2RefillIndex${i}", l) }
-  l3RefillPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"L3RefillIndex${i}", l) }
+  if (EnableSv48) {
+    l3RefillPerf.get.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l3RefillIndex${i}", l) }
+  }
+  l2RefillPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l2RefillIndex${i}", l) }
+  l1RefillPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l1RefillIndex${i}", l) }
+  l0RefillPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"l0RefillIndex${i}", l) }
   spRefillPerf.zipWithIndex.map{ case (l, i) => XSPerfAccumulate(s"SPRefillIndex${i}", l) }
 
-  XSPerfAccumulate("l1Refill", Cat(l1RefillPerf).orR)
+  if (EnableSv48) {
+    XSPerfAccumulate("l3Refill", Cat(l3RefillPerf.get).orR)
+  }
   XSPerfAccumulate("l2Refill", Cat(l2RefillPerf).orR)
-  XSPerfAccumulate("l3Refill", Cat(l3RefillPerf).orR)
+  XSPerfAccumulate("l1Refill", Cat(l1RefillPerf).orR)
+  XSPerfAccumulate("l0Refill", Cat(l0RefillPerf).orR)
   XSPerfAccumulate("spRefill", Cat(spRefillPerf).orR)
-  XSPerfAccumulate("l1Refill_pre", Cat(l1RefillPerf).orR && refill_prefetch_dup(0))
+  if (EnableSv48) {
+    XSPerfAccumulate("l3Refill_pre", Cat(l3RefillPerf.get).orR && refill_prefetch_dup(0))
+  }
   XSPerfAccumulate("l2Refill_pre", Cat(l2RefillPerf).orR && refill_prefetch_dup(0))
-  XSPerfAccumulate("l3Refill_pre", Cat(l3RefillPerf).orR && refill_prefetch_dup(0))
+  XSPerfAccumulate("l1Refill_pre", Cat(l1RefillPerf).orR && refill_prefetch_dup(0))
+  XSPerfAccumulate("l0Refill_pre", Cat(l0RefillPerf).orR && refill_prefetch_dup(0))
   XSPerfAccumulate("spRefill_pre", Cat(spRefillPerf).orR && refill_prefetch_dup(0))
 
   // debug
   XSDebug(sfence_dup(0).valid, p"[sfence] original v and g vector:\n")
-  XSDebug(sfence_dup(0).valid, p"[sfence] l1v:${Binary(l1v)}\n")
+  if (EnableSv48) {
+    XSDebug(sfence_dup(0).valid, p"[sfence] l3v:${Binary(l3v.get)}\n")
+  }
   XSDebug(sfence_dup(0).valid, p"[sfence] l2v:${Binary(l2v)}\n")
-  XSDebug(sfence_dup(0).valid, p"[sfence] l3v:${Binary(l3v)}\n")
-  XSDebug(sfence_dup(0).valid, p"[sfence] l3g:${Binary(l3g)}\n")
+  XSDebug(sfence_dup(0).valid, p"[sfence] l1v:${Binary(l1v)}\n")
+  XSDebug(sfence_dup(0).valid, p"[sfence] l0v:${Binary(l0v)}\n")
+  XSDebug(sfence_dup(0).valid, p"[sfence] l0g:${Binary(l0g)}\n")
   XSDebug(sfence_dup(0).valid, p"[sfence] spv:${Binary(spv)}\n")
   XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] new v and g vector:\n")
-  XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l1v:${Binary(l1v)}\n")
+  if (EnableSv48) {
+    XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l3v:${Binary(l3v.get)}\n")
+  }
   XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l2v:${Binary(l2v)}\n")
-  XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l3v:${Binary(l3v)}\n")
-  XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l3g:${Binary(l3g)}\n")
+  XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l1v:${Binary(l1v)}\n")
+  XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l0v:${Binary(l0v)}\n")
+  XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] l0g:${Binary(l0g)}\n")
   XSDebug(RegNext(sfence_dup(0).valid), p"[sfence] spv:${Binary(spv)}\n")
 
   val perfEvents = Seq(
     ("access           ", base_valid_access_0             ),
-    ("l1_hit           ", l1Hit                           ),
     ("l2_hit           ", l2Hit                           ),
-    ("l3_hit           ", l3Hit                           ),
+    ("l1_hit           ", l1Hit                           ),
+    ("l0_hit           ", l0Hit                           ),
     ("sp_hit           ", spHit                           ),
-    ("pte_hit          ", l3Hit || spHit                  ),
+    ("pte_hit          ", l0Hit || spHit                  ),
     ("rwHarzad         ",  io.req.valid && !io.req.ready  ),
     ("out_blocked      ",  io.resp.valid && !io.resp.ready),
   )
diff --git a/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala b/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala
index 9ae896cb7d3..e0ceb2f6026 100644
--- a/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala
+++ b/src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala
@@ -41,14 +41,15 @@ import xiangshan.backend.fu.{PMPReqBundle, PMPRespBundle}
 class PTWIO()(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwConst {
   val req = Flipped(DecoupledIO(new Bundle {
     val req_info = new L2TlbInnerBundle()
-    val l1Hit = Bool()
+    val l3Hit = if (EnableSv48) Some(new Bool()) else None
+    val l2Hit = Bool()
     val ppn = UInt(gvpnLen.W)
     val stage1Hit = Bool()
     val stage1 = new PtwMergeResp
   }))
   val resp = DecoupledIO(new Bundle {
     val source = UInt(bSourceWidth.W)
-    val s2xlate = UInt(2.W) 
+    val s2xlate = UInt(2.W)
     val resp = new PtwMergeResp
     val h_resp = new HptwResp
   })
@@ -79,7 +80,7 @@ class PTWIO()(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwConst {
 
   val refill = Output(new Bundle {
     val req_info = new L2TlbInnerBundle()
-    val level = UInt(log2Up(Level).W)
+    val level = UInt(log2Up(Level + 1).W)
   })
 }
 
@@ -92,16 +93,24 @@ class PTW()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
   val onlyS1xlate = req_s2xlate === onlyStage1
   val onlyS2xlate = req_s2xlate === onlyStage2
 
-  val satp = Mux(enableS2xlate, io.csr.vsatp, io.csr.satp)
+  val satp = Wire(new TlbSatpBundle())
+  when (io.req.fire) {
+    satp := Mux(io.req.bits.req_info.s2xlate =/= noS2xlate, io.csr.vsatp, io.csr.satp)
+  } .otherwise {
+    satp := Mux(enableS2xlate, io.csr.vsatp, io.csr.satp)
+  }
+
+  val mode = satp.mode
   val hgatp = io.csr.hgatp
   val flush = io.sfence.valid || io.csr.satp.changed || io.csr.vsatp.changed || io.csr.hgatp.changed
   val s2xlate = enableS2xlate && !onlyS1xlate
-  val level = RegInit(0.U(log2Up(Level).W))
-  val af_level = RegInit(0.U(log2Up(Level).W)) // access fault return this level
-  val ppn = Reg(UInt(gvpnLen.W)) 
+  val level = RegInit(3.U(log2Up(Level + 1).W))
+  val af_level = RegInit(3.U(log2Up(Level + 1).W)) // access fault return this level
+  val ppn = Reg(UInt(gvpnLen.W))
   val vpn = Reg(UInt(vpnLen.W)) // vpn or gvpn(onlyS2xlate)
-  val levelNext = level + 1.U
-  val l1Hit = Reg(Bool())
+  val levelNext = level - 1.U
+  val l3Hit = Reg(Bool())
+  val l2Hit = Reg(Bool())
   val pte_valid = RegInit(false.B) // avoid the x states
   val fake_pte = 0.U.asTypeOf(new PteBundle())
   fake_pte.perm.v := true.B
@@ -109,6 +118,7 @@ class PTW()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
   fake_pte.perm.w := true.B
   fake_pte.perm.x := true.B
   val pte = Mux(pte_valid, mem.resp.bits.asTypeOf(new PteBundle()), fake_pte)
+
   // s/w register
   val s_pmp_check = RegInit(true.B)
   val s_mem_req = RegInit(true.B)
@@ -133,7 +143,7 @@ class PTW()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
   val last_s2xlate = RegInit(false.B)
   val stage1Hit = RegEnable(io.req.bits.stage1Hit, io.req.fire)
   val stage1 = RegEnable(io.req.bits.stage1, io.req.fire)
-  val hptw_resp_stage2 = Reg(Bool()) 
+  val hptw_resp_stage2 = Reg(Bool())
 
   val ppn_af = Mux(s2xlate, pte.isStage1Af(), pte.isAf()) // In two-stage address translation, stage 1 ppn is a vpn for host, so don't need to check ppn_high
   val guest_fault = hptw_pageFault || hptw_accessFault
@@ -141,28 +151,43 @@ class PTW()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
   val to_find_pte = level === 1.U && find_pte === false.B
   val source = RegEnable(io.req.bits.req_info.source, io.req.fire)
 
-  val l1addr = MakeAddr(satp.ppn, getVpnn(vpn, 2))
-  val l2addr = MakeAddr(Mux(l1Hit, ppn, pte.getPPN()), getVpnn(vpn, 1))
-  val mem_addr = Mux(af_level === 0.U, l1addr, l2addr)
+  val l3addr = Wire(UInt(PAddrBits.W))
+  val l2addr = Wire(UInt(PAddrBits.W))
+  val l1addr = Wire(UInt(PAddrBits.W))
+  val mem_addr = Wire(UInt(PAddrBits.W))
+
+  l3addr := MakeAddr(satp.ppn, getVpnn(vpn, 3))
+  if (EnableSv48) {
+    when (mode === Sv48) {
+      l2addr := MakeAddr(Mux(l3Hit, ppn, pte.getPPN()), getVpnn(vpn, 2))
+    } .otherwise {
+      l2addr := MakeAddr(satp.ppn, getVpnn(vpn, 2))
+    }
+  } else {
+    l2addr := MakeAddr(satp.ppn, getVpnn(vpn, 2))
+  }
+  l1addr := MakeAddr(Mux(l2Hit, ppn, pte.getPPN()), getVpnn(vpn, 1))
+  mem_addr := Mux(af_level === 3.U, l3addr, Mux(af_level === 2.U, l2addr, l1addr))
 
   val hptw_resp = RegEnable(io.hptw.resp.bits.h_resp, io.hptw.resp.fire)
   val gpaddr = MuxCase(mem_addr, Seq(
     stage1Hit -> Cat(stage1.genPPN(), 0.U(offLen.W)),
     onlyS2xlate -> Cat(vpn, 0.U(offLen.W)),
-    !s_last_hptw_req -> Cat(MuxLookup(level, pte.getPPN())(Seq(
-      0.U -> Cat(pte.getPPN()(gvpnLen - 1, vpnnLen * 2), vpn(vpnnLen * 2 - 1, 0)),
+    !s_last_hptw_req -> Cat(MuxLookup(level, pte.ppn)(Seq(
+      3.U -> Cat(pte.getPPN()(gvpnLen - 1, vpnnLen * 3), vpn(vpnnLen * 3 - 1, 0)),
+      2.U -> Cat(pte.getPPN()(gvpnLen - 1, vpnnLen * 2), vpn(vpnnLen * 2 - 1, 0)),
       1.U -> Cat(pte.getPPN()(gvpnLen - 1, vpnnLen), vpn(vpnnLen - 1, 0)
-    ))), 
+    ))),
     0.U(offLen.W))
   ))
   val hpaddr = Cat(hptw_resp.genPPNS2(get_pn(gpaddr)), get_off(gpaddr))
 
   io.req.ready := idle
   val ptw_resp = Wire(new PtwMergeResp)
-  ptw_resp.apply(pageFault && !accessFault && !ppn_af, accessFault || ppn_af, Mux(accessFault, af_level,level), pte, vpn, satp.asid, hgatp.asid, vpn(sectortlbwidth - 1, 0), not_super = false)
+  ptw_resp.apply(pageFault && !accessFault && !ppn_af, accessFault || ppn_af, Mux(accessFault, af_level, level), pte, vpn, satp.asid, hgatp.asid, vpn(sectortlbwidth - 1, 0), not_super = false)
 
-  val normal_resp = idle === false.B && mem_addr_update && !last_s2xlate && (guest_fault || (w_mem_resp && find_pte) || (s_pmp_check && accessFault) || onlyS2xlate )
-  val stageHit_resp = idle === false.B && hptw_resp_stage2 
+  val normal_resp = idle === false.B && mem_addr_update && !last_s2xlate && (guest_fault || (w_mem_resp && find_pte) || (s_pmp_check && accessFault) || onlyS2xlate)
+  val stageHit_resp = idle === false.B && hptw_resp_stage2
   io.resp.valid := Mux(stage1Hit, stageHit_resp, normal_resp)
   io.resp.bits.source := source
   io.resp.bits.resp := Mux(stage1Hit, stage1, ptw_resp)
@@ -216,11 +241,26 @@ class PTW()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
 
   when (io.req.fire && !io.req.bits.stage1Hit){
     val req = io.req.bits
-    level := Mux(req.l1Hit, 1.U, 0.U)
-    af_level := Mux(req.l1Hit, 1.U, 0.U)
-    ppn := Mux(req.l1Hit, io.req.bits.ppn, satp.ppn)
+    if (EnableSv48) {
+      when (mode === Sv48) {
+        level := Mux(req.l2Hit, 1.U, Mux(req.l3Hit.get, 2.U, 3.U))
+        af_level := Mux(req.l2Hit, 1.U, Mux(req.l3Hit.get, 2.U, 3.U))
+        ppn := Mux(req.l2Hit || req.l3Hit.get, io.req.bits.ppn, satp.ppn)
+        l3Hit := req.l3Hit.get
+      } .otherwise {
+        level := Mux(req.l2Hit, 1.U, 2.U)
+        af_level := Mux(req.l2Hit, 1.U, 2.U)
+        ppn := Mux(req.l2Hit, io.req.bits.ppn, satp.ppn)
+        l3Hit := false.B
+      }
+    } else {
+      level := Mux(req.l2Hit, 1.U, 2.U)
+      af_level := Mux(req.l2Hit, 1.U, 2.U)
+      ppn := Mux(req.l2Hit, io.req.bits.ppn, satp.ppn)
+      l3Hit := false.B
+    }
     vpn := io.req.bits.req_info.vpn
-    l1Hit := req.l1Hit
+    l2Hit := req.l2Hit
     accessFault := false.B
     idle := false.B
     hptw_pageFault := false.B
@@ -304,14 +344,14 @@ class PTW()(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
 
   when(mem.resp.fire && w_mem_resp === false.B){
     w_mem_resp := true.B
-    af_level := af_level + 1.U
+    af_level := af_level - 1.U
     s_llptw_req := false.B
     mem_addr_update := true.B
     pte_valid := true.B
   }
 
   when(mem_addr_update){
-    when(level === 0.U && !onlyS2xlate && !(guest_fault || find_pte || accessFault)){
+    when(level >= 2.U && !onlyS2xlate && !(guest_fault || find_pte || accessFault)) {
       level := levelNext
       when(s2xlate){
         s_hptw_req := false.B
@@ -408,7 +448,7 @@ class LLPTWIO(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwConst {
     val req_info = Output(new L2TlbInnerBundle())
     val id = Output(UInt(bMemID.W))
     val h_resp = Output(new HptwResp)
-    val first_s2xlate_fault = Output(Bool()) // Whether the first stage 2 translation occurs pf/af 
+    val first_s2xlate_fault = Output(Bool()) // Whether the first stage 2 translation occurs pf/af
     val af = Output(Bool())
   })
   val mem = new Bundle {
@@ -479,7 +519,7 @@ class LLPTW(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
     mem_arb.io.in(i).bits := entries(i)
     mem_arb.io.in(i).valid := is_mems(i) && !io.mem.req_mask(i)
   }
-  
+
   // process hptw requests in serial
   val hyper_arb1 = Module(new RRArbiterInit(new LLPTWEntry(), l2tlbParams.llptwsize))
   for (i <- 0 until l2tlbParams.llptwsize) {
@@ -544,7 +584,7 @@ class LLPTW(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
 
   val enq_ptr_reg = RegNext(enq_ptr)
   val need_addr_check = GatedValidRegNext(enq_state === state_addr_check && io.in.fire && !flush)
-    
+
   val hasHptwResp = ParallelOR(state.map(_ === state_hptw_resp)).asBool
   val hptw_resp_ptr_reg = RegNext(io.hptw.resp.bits.id)
   val hptw_need_addr_check = RegNext(hasHptwResp && io.hptw.resp.fire && !flush) && state(hptw_resp_ptr_reg) === state_addr_check
@@ -570,8 +610,8 @@ class LLPTW(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
 
   when (mem_arb.io.out.fire) {
     for (i <- state.indices) {
-      when (state(i) =/= state_idle && state(i) =/= state_mem_out && state(i) =/= state_last_hptw_req && state(i) =/= state_last_hptw_resp 
-      && entries(i).req_info.s2xlate === mem_arb.io.out.bits.req_info.s2xlate 
+      when (state(i) =/= state_idle && state(i) =/= state_mem_out && state(i) =/= state_last_hptw_req && state(i) =/= state_last_hptw_resp
+      && entries(i).req_info.s2xlate === mem_arb.io.out.bits.req_info.s2xlate
       && dup(entries(i).req_info.vpn, mem_arb.io.out.bits.req_info.vpn)) {
         // NOTE: "dup enq set state to mem_wait" -> "sending req set other dup entries to mem_wait"
         state(i) := state_mem_waiting
@@ -586,7 +626,7 @@ class LLPTW(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
         val req_paddr = MakeAddr(entries(i).ppn, getVpnn(entries(i).req_info.vpn, 0))
         val req_hpaddr = MakeAddr(entries(i).hptw_resp.genPPNS2(get_pn(req_paddr)), getVpnn(entries(i).req_info.vpn, 0))
         val index =  Mux(entries(i).req_info.s2xlate === allStage, req_hpaddr, req_paddr)(log2Up(l2tlbParams.blockBytes)-1, log2Up(XLEN/8))
-        state(i) := Mux(entries(i).req_info.s2xlate === allStage && !(ptes(index).isPf(2.U) || !ptes(index).isLeaf() || ptes(index).isAf()), state_last_hptw_req, state_mem_out)
+        state(i) := Mux(entries(i).req_info.s2xlate === allStage && !(ptes(index).isPf(0.U) || !ptes(index).isLeaf() || ptes(index).isAf()), state_last_hptw_req, state_mem_out)
         mem_resp_hit(i) := true.B
         entries(i).ppn := ptes(index).getPPN() // for last stage 2 translation
       }
@@ -670,12 +710,12 @@ class LLPTW(implicit p: Parameters) extends XSModule with HasPtwConst with HasPe
   hptw_req_arb.io.in(0).bits.id := hyper_arb1.io.chosen
   hyper_arb1.io.out.ready := hptw_req_arb.io.in(0).ready
   // last stage 2 translation
-  hptw_req_arb.io.in(1).valid := hyper_arb2.io.out.valid 
+  hptw_req_arb.io.in(1).valid := hyper_arb2.io.out.valid
   hptw_req_arb.io.in(1).bits.source := hyper_arb2.io.out.bits.req_info.source
   hptw_req_arb.io.in(1).bits.ppn := hyper_arb2.io.out.bits.ppn
   hptw_req_arb.io.in(1).bits.id := hyper_arb2.io.chosen
-  hyper_arb2.io.out.ready := hptw_req_arb.io.in(1).ready 
-  hptw_req_arb.io.out.ready := io.hptw.req.ready 
+  hyper_arb2.io.out.ready := hptw_req_arb.io.in(1).ready
+  hptw_req_arb.io.out.ready := io.hptw.req.ready
   io.hptw.req.valid := hptw_req_arb.io.out.fire && !flush
   io.hptw.req.bits.gvpn := hptw_req_arb.io.out.bits.ppn
   io.hptw.req.bits.id := hptw_req_arb.io.out.bits.id
@@ -736,8 +776,9 @@ class HPTWIO()(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwConst
     val id = UInt(log2Up(l2tlbParams.llptwsize).W)
     val gvpn = UInt(vpnLen.W)
     val ppn = UInt(ppnLen.W)
-    val l1Hit = Bool()
+    val l3Hit = if (EnableSv48) Some(new Bool()) else None
     val l2Hit = Bool()
+    val l1Hit = Bool()
     val bypassed = Bool() // if bypass, don't refill
   }))
   val resp = DecoupledIO(new Bundle {
@@ -753,7 +794,7 @@ class HPTWIO()(implicit p: Parameters) extends MMUIOBaseBundle with HasPtwConst
   }
   val refill = Output(new Bundle {
     val req_info = new L2TlbInnerBundle()
-    val level = UInt(log2Up(Level).W)
+    val level = UInt(log2Up(Level + 1).W)
   })
   val pmp = new Bundle {
     val req = ValidIO(new PMPReqBundle())
@@ -766,23 +807,41 @@ class HPTW()(implicit p: Parameters) extends XSModule with HasPtwConst {
   val hgatp = io.csr.hgatp
   val sfence = io.sfence
   val flush = sfence.valid || hgatp.changed || io.csr.satp.changed || io.csr.vsatp.changed
+  val mode = hgatp.mode
 
-  val level = RegInit(0.U(log2Up(Level).W))
+  val level = RegInit(3.U(log2Up(Level + 1).W))
   val gpaddr = Reg(UInt(GPAddrBits.W))
   val req_ppn = Reg(UInt(ppnLen.W))
   val vpn = gpaddr(GPAddrBits-1, offLen)
-  val levelNext = level + 1.U
-  val l1Hit = Reg(Bool())
+  val levelNext = level - 1.U
+  val l3Hit = Reg(Bool())
   val l2Hit = Reg(Bool())
+  val l1Hit = Reg(Bool())
   val bypassed = Reg(Bool())
-  val pg_base = MakeGPAddr(hgatp.ppn, getGVpnn(vpn, 2.U)) // for l0
 //  val pte = io.mem.resp.bits.MergeRespToPte()
   val pte = io.mem.resp.bits.asTypeOf(new PteBundle().cloneType)
-  val ppn_l1 = Mux(l1Hit, req_ppn, pte.ppn)
+  val ppn_l3 = Mux(l3Hit, req_ppn, pte.ppn)
   val ppn_l2 = Mux(l2Hit, req_ppn, pte.ppn)
-  val ppn = Mux(level === 1.U, ppn_l1, ppn_l2) //for l1 and l2
-  val p_pte = MakeAddr(ppn, getVpnn(vpn, 2.U - level))
-  val mem_addr = Mux(level === 0.U, pg_base, p_pte)
+  val ppn_l1 = Mux(l1Hit, req_ppn, pte.ppn)
+  val ppn = Wire(UInt(PAddrBits.W))
+  val p_pte = MakeAddr(ppn, getVpnn(vpn, level))
+  val pg_base = Wire(UInt(PAddrBits.W))
+  val mem_addr = Wire(UInt(PAddrBits.W))
+  if (EnableSv48) {
+    when (mode === Sv48) {
+      ppn := Mux(level === 2.U, ppn_l3, Mux(level === 1.U, ppn_l2, ppn_l1)) // for l2, l1 and l3
+      pg_base := MakeGPAddr(hgatp.ppn, getGVpnn(vpn, 3.U, mode = Sv48)) // for l3
+      mem_addr := Mux(level === 3.U, pg_base, p_pte)
+    } .otherwise {
+      ppn := Mux(level === 1.U, ppn_l2, ppn_l1) //for l1 and l2
+      pg_base := MakeGPAddr(hgatp.ppn, getGVpnn(vpn, 2.U, mode = Sv39))
+      mem_addr := Mux(level === 2.U, pg_base, p_pte)
+    }
+  } else {
+    ppn := Mux(level === 1.U, ppn_l2, ppn_l1) //for l1 and l2
+    pg_base := MakeGPAddr(hgatp.ppn, getGVpnn(vpn, 2.U, mode = Sv39))
+    mem_addr := Mux(level === 2.U, pg_base, p_pte)
+  }
 
   //s/w register
   val s_pmp_check = RegInit(true.B)
@@ -793,7 +852,7 @@ class HPTW()(implicit p: Parameters) extends XSModule with HasPtwConst {
   val finish = WireInit(false.B)
 
   val sent_to_pmp = !idle && (!s_pmp_check || mem_addr_update) && !finish
-  val pageFault = pte.isPf(level) || (!pte.isLeaf() && level >= 2.U)
+  val pageFault = pte.isPf(level) || (!pte.isLeaf() && level === 0.U)
   val accessFault = RegEnable(io.pmp.resp.ld || io.pmp.resp.mmio, sent_to_pmp)
 
   val ppn_af = pte.isAf()
@@ -828,15 +887,26 @@ class HPTW()(implicit p: Parameters) extends XSModule with HasPtwConst {
   when (idle){
     when(io.req.fire){
       bypassed := io.req.bits.bypassed
-      level := Mux(io.req.bits.l2Hit, 2.U, Mux(io.req.bits.l1Hit, 1.U, 0.U))
       idle := false.B
       gpaddr := Cat(io.req.bits.gvpn, 0.U(offLen.W))
       accessFault := false.B
       s_pmp_check := false.B
       id := io.req.bits.id
       req_ppn := io.req.bits.ppn
-      l1Hit := io.req.bits.l1Hit
+      if (EnableSv48) {
+        when (mode === Sv48) {
+          level := Mux(io.req.bits.l1Hit, 0.U, Mux(io.req.bits.l2Hit, 1.U, Mux(io.req.bits.l3Hit.get, 2.U, 3.U)))
+          l3Hit := io.req.bits.l3Hit.get
+        } .otherwise {
+          level := Mux(io.req.bits.l1Hit, 0.U, Mux(io.req.bits.l2Hit, 1.U, 2.U))
+          l3Hit := false.B
+        }
+      } else {
+        level := Mux(io.req.bits.l1Hit, 0.U, Mux(io.req.bits.l2Hit, 1.U, 2.U))
+        l3Hit := false.B
+      }
       l2Hit := io.req.bits.l2Hit
+      l1Hit := io.req.bits.l1Hit
     }
   }
 
diff --git a/src/main/scala/xiangshan/cache/mmu/TLB.scala b/src/main/scala/xiangshan/cache/mmu/TLB.scala
index 84a1bf23446..ed563450c8a 100644
--- a/src/main/scala/xiangshan/cache/mmu/TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/TLB.scala
@@ -100,11 +100,15 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
   val resp_gpa_refill = RegInit(false.B)
   val hasGpf = Wire(Vec(Width, Bool()))
 
+  val Sv39Enable = satp.mode === 8.U
+  val Sv48Enable = satp.mode === 9.U
+  val Sv39x4Enable = vsatp.mode === 8.U || hgatp.mode === 8.U
+  val Sv48x4Enable = vsatp.mode === 9.U || hgatp.mode === 9.U
   val vmEnable = (0 until Width).map(i => !(isHyperInst(i) || virt_out(i)) && (
-    if (EnbaleTlbDebug) (satp.mode === 8.U)
-    else (satp.mode === 8.U) && (mode(i) < ModeM))
+    if (EnbaleTlbDebug) (Sv39Enable || Sv48Enable)
+    else (Sv39Enable || Sv48Enable) && (mode(i) < ModeM))
   )
-  val s2xlateEnable = (0 until Width).map(i => (isHyperInst(i) || virt_out(i)) && (vsatp.mode === 8.U || hgatp.mode === 8.U) && (mode(i) < ModeM))
+  val s2xlateEnable = (0 until Width).map(i => (isHyperInst(i) || virt_out(i)) && (Sv39x4Enable || Sv48x4Enable) && (mode(i) < ModeM))
   val portTranslateEnable = (0 until Width).map(i => (vmEnable(i) || s2xlateEnable(i)) && RegEnable(!req(i).bits.no_translate, req(i).valid))
 
 
@@ -120,7 +124,7 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
     resp(i).bits.debug.isFirstIssue := RegEnable(req(i).bits.debug.isFirstIssue, req(i).valid)
     resp(i).bits.debug.robIdx := RegEnable(req(i).bits.debug.robIdx, req(i).valid)
   }
-  
+
   // read TLB, get hit/miss, paddr, perm bits
   val readResult = (0 until Width).map(TLBRead(_))
   val hitVec = readResult.map(_._1)
@@ -158,7 +162,7 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
     val (p_hit, p_ppn, p_perm, p_gvpn, p_g_perm, p_s2xlate) = ptw_resp_bypass(get_pn(req_in(i).bits.vaddr), req_in_s2xlate(i))
     val enable = portTranslateEnable(i)
     val isOnlys2xlate = req_out_s2xlate(i) === onlyStage2
-    val need_gpa_vpn_hit = need_gpa_vpn === get_pn(req_out(i).vaddr) 
+    val need_gpa_vpn_hit = need_gpa_vpn === get_pn(req_out(i).vaddr)
     val isitlb = TlbCmd.isExec(req_out(i).cmd)
 
     when (!isitlb && need_gpa_robidx.needFlush(redirect) || isitlb && flush_pipe(i)){
@@ -178,9 +182,9 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
     when (req_out_v(i) && hasGpf(i) && resp_gpa_refill && need_gpa_vpn_hit ){
       need_gpa := false.B
     }
-    
+
     TimeOutAssert(need_gpa && !resp_gpa_refill, timeOutThreshold, s"port{i} need gpa long time not refill.")
-  
+
     val hit = e_hit || p_hit
     val miss = (!hit && enable) || hasGpf(i) && !p_hit && !(resp_gpa_refill && need_gpa_vpn_hit) && !isOnlys2xlate
     hit.suggestName(s"hit_read_${i}")
@@ -293,7 +297,7 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
       (csr.vsatp.mode === 0.U) -> onlyStage2,
       (csr.hgatp.mode === 0.U || req_need_gpa) -> onlyStage1
     ))
-   
+
     val ptw_just_back = ptw.resp.fire && req_s2xlate === ptw.resp.bits.s2xlate && ptw.resp.bits.hit(get_pn(req_out(idx).vaddr), io.csr.satp.asid, io.csr.vsatp.asid, io.csr.hgatp.asid, true, false)
     // TODO: RegNext enable: ptw.resp.valid ? req.valid
     val ptw_resp_bits_reg = RegEnable(ptw.resp.bits, ptw.resp.valid)
@@ -364,7 +368,7 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
     assert(RegNext(req_out_v(idx) || !(miss_v || miss_req_v), true.B), "when not req_out_v, should not set miss_v/miss_req_v")
 
     val ptw_req = io.ptw.req(idx)
-    ptw_req.valid := miss_req_v 
+    ptw_req.valid := miss_req_v
     ptw_req.bits.vpn := miss_req_vpn
     ptw_req.bits.s2xlate := miss_req_s2xlate
     ptw_req.bits.getGpa := req_need_gpa && hitVec(idx)
```
