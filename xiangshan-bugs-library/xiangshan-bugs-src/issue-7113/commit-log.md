# Commit Log
- Issue: #7113
- Issue URL: https://github.com/OpenXiangShan/XiangShan/issues/7113
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6968
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6968
- Changed files: 11
- Additions: 116
- Deletions: 495

## Files
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
- `src/main/scala/xiangshan/cache/mmu/Repeater.scala`
- `src/main/scala/xiangshan/cache/mmu/TLB.scala`
- `src/main/scala/xiangshan/frontend/Frontend.scala`
- `src/main/scala/xiangshan/mem/MemBlock.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`
- `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`
- `src/main/scala/xiangshan/mem/prefetch/Berti.scala`
- `src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala`
- `src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index 40524c67782..1d0f726dc65 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -280,7 +280,6 @@ case class XSCoreParameters
       xscache.coupledL2.prefetch.TPParameters()),
   )),
   L2NBanks: Int = 1,
-  usePTWRepeater: Boolean = false,
   softTLB: Boolean = false, // dpi-c l1tlb debug only
   softPTW: Boolean = false, // dpi-c l2tlb debug only
   softPTWDelay: Int = 1,
diff --git a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
index 91ce71aa641..be9cc4ad9ec 100644
--- a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
+++ b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
@@ -225,7 +225,7 @@ class TlbSectorEntry(pageNormal: Boolean, pageSuper: Boolean)(implicit p: Parame
     vpn_hit && index_hit.reduce(_ || _) && PopCount(wb_valididx) === 1.U && s2xlate_hit && pteidx_hit
   }
 
-  def apply(item: PtwRespS2withMemIdx): TlbSectorEntry = {
+  def apply(item: PtwRespS2WithGpa): TlbSectorEntry = {
     this.asid := item.s1.entry.asid
     val merge_level = MuxLookup(item.s2xlate, 2.U)(Seq(
       onlyStage1 -> item.s1.entry.level.getOrElse(0.U),
@@ -426,12 +426,12 @@ class TlbStorageIO(nSets: Int, nWays: Int, ports: Int, nDups: Int = 1)(implicit
   val r = new TlbStorageReadIO(ports, nDups)
   val w = Flipped(ValidIO(new Bundle {
     val wayIdx = Output(UInt(log2Up(nWays).W))
-    val data = Output(new PtwRespS2withMemIdx)
+    val data = Output(new PtwRespS2WithGpa)
   }))
   val pfClear = Input(Bool())
   val access = Vec(ports, new ReplaceAccessBundle(nSets, nWays))
 
-  def w_apply(valid: Bool, wayIdx: UInt, data: PtwRespS2withMemIdx): Unit = {
+  def w_apply(valid: Bool, wayIdx: UInt, data: PtwRespS2WithGpa): Unit = {
     this.w.valid := valid
     this.w.bits.wayIdx := wayIdx
     this.w.bits.data := data
@@ -458,12 +458,12 @@ class TlbStorageWrapperIO(ports: Int, q: TLBParameters, nDups: Int = 1)(implicit
   val multiHit = Output(Bool())
   val r = new TlbStorageReadIO(ports, nDups)
   val w = Flipped(ValidIO(new Bundle {
-    val data = Output(new PtwRespS2withMemIdx)
+    val data = Output(new PtwRespS2WithGpa)
   }))
   val pfClear = Input(Bool())
   val replace = if (q.outReplace) Flipped(new TlbReplaceIO(ports, q)) else null
 
-  def w_apply(valid: Bool, data: PtwRespS2withMemIdx): Unit = {
+  def w_apply(valid: Bool, data: PtwRespS2WithGpa): Unit = {
     this.w.valid := valid
     this.w.bits.data := data
   }
@@ -499,12 +499,6 @@ class TlbReplaceIO(Width: Int, q: TLBParameters)(implicit p: Parameters) extends
 
 }
 
-class MemBlockidxBundle(implicit p: Parameters) extends TlbBundle {
-  val is_ld = Bool()
-  val is_st = Bool()
-  val idx = UInt(log2Ceil(VirtualLoadQueueMaxStoreQueueSize).W)
-}
-
 class TlbReq(implicit p: Parameters) extends TlbBundle {
   /**
     * TODO:
@@ -519,7 +513,6 @@ class TlbReq(implicit p: Parameters) extends TlbBundle {
   val hlvx = Output(Bool())
   val size = Output(UInt(log2Ceil(log2Ceil(VLEN/8)+1).W))
   val kill = Output(Bool()) // Kill the response for this request
-  val memidx = Output(new MemBlockidxBundle)
   val fromHwPrefetch = Output(Bool())
   // do not translate, but still do pmp/pma check
   val no_translate = Output(Bool())
@@ -633,7 +626,6 @@ class TlbResp(nDups: Int = 1)(implicit p: Parameters) extends TlbBundle {
   val isForVSnonLeafPTE = Output(Bool())
   val excp = Output(Vec(nDups, new TlbRespExcp))
   val ptwBack = Output(Bool()) // when ptw back, wake up replay rs's state
-  val memidx = Output(new MemBlockidxBundle)
 
   val debug = new Bundle {
     val robIdx = Output(new RobPtr)
@@ -660,9 +652,9 @@ class TlbPtwIO(Width: Int = 1)(implicit p: Parameters) extends TlbBundle {
   }
 }
 
-class TlbPtwIOwithMemIdx(Width: Int = 1)(implicit p: Parameters) extends TlbBundle {
-  val req = Vec(Width, DecoupledIO(new PtwReqwithMemIdx))
-  val resp = Flipped(DecoupledIO(new PtwRespS2withMemIdx()))
+class TlbPtwIOWithGpa(Width: Int = 1)(implicit p: Parameters) extends TlbBundle {
+  val req = Vec(Width, DecoupledIO(new PtwReqWithGpa))
+  val resp = Flipped(DecoupledIO(new PtwRespS2WithGpa()))
 
 
   override def toPrintable: Printable = {
@@ -709,19 +701,13 @@ class MMUIOBaseBundle(implicit p: Parameters) extends TlbBundle {
   }
 }
 
-class TlbRefilltoMemIO()(implicit p: Parameters) extends TlbBundle {
-  val valid = Bool()
-  val memidx = new MemBlockidxBundle
-}
-
 class TlbIO(Width: Int, nRespDups: Int = 1, q: TLBParameters)(implicit p: Parameters) extends
   MMUIOBaseBundle {
   val hartId = Input(UInt(hartIdLen.W))
   val requestor = Vec(Width, Flipped(new TlbRequestIO(nRespDups)))
   val flushPipe = Vec(Width, Input(Bool()))
   val redirect = Flipped(ValidIO(new Redirect)) // flush the signal need_gpa in tlb
-  val ptw = new TlbPtwIOwithMemIdx(Width)
-  val refill_to_mem = Output(new TlbRefilltoMemIO())
+  val ptw = new TlbPtwIOWithGpa(Width)
   val replace = if (q.outReplace) Flipped(new TlbReplaceIO(Width, q)) else null
   val pmp = Vec(Width, ValidIO(new PMPReqBundle(q.lgMaxSize)))
   val pmpMode = Vec(Width, Output(UInt(2.W)))
@@ -730,14 +716,14 @@ class TlbIO(Width: Int, nRespDups: Int = 1, q: TLBParameters)(implicit p: Parame
 }
 
 class VectorTlbPtwIO(Width: Int)(implicit p: Parameters) extends TlbBundle {
-  val req = Vec(Width, DecoupledIO(new PtwReqwithMemIdx()))
+  val req = Vec(Width, DecoupledIO(new PtwReqWithGpa()))
   val resp = Flipped(DecoupledIO(new Bundle {
-    val data = new PtwRespS2withMemIdx
+    val data = new PtwRespS2WithGpa
     val vector = Output(Vec(Width, Bool()))
     val getGpa = Output(Vec(Width, Bool()))
   }))
 
-  def connect(normal: TlbPtwIOwithMemIdx): Unit = {
+  def connect(normal: TlbPtwIOWithGpa): Unit = {
     req <> normal.req
     resp.ready := normal.resp.ready
     normal.resp.bits := resp.bits.data
@@ -1152,8 +1138,7 @@ class PtwReq(implicit p: Parameters) extends PtwBundle {
   }
 }
 
-class PtwReqwithMemIdx(implicit p: Parameters) extends PtwReq {
-  val memidx = new MemBlockidxBundle
+class PtwReqWithGpa(implicit p: Parameters) extends PtwReq {
   val getGpa = Bool() // this req is to get gpa when having guest page fault
   // True only when this PTW request is sourced solely from hardware prefetch
   val fromHwPrefetch = Bool()
@@ -1481,8 +1466,7 @@ class PtwRespS2(implicit p: Parameters) extends PtwBundle {
   }
 }
 
-class PtwRespS2withMemIdx(implicit p: Parameters) extends PtwRespS2 {
-  val memidx = new MemBlockidxBundle()
+class PtwRespS2WithGpa(implicit p: Parameters) extends PtwRespS2 {
   val getGpa = Bool() // this req is to get gpa when having guest page fault
   // True only when this response/refill should keep hardware-prefetch-origin semantics
   val fromHwPrefetch = Bool()
diff --git a/src/main/scala/xiangshan/cache/mmu/Repeater.scala b/src/main/scala/xiangshan/cache/mmu/Repeater.scala
index 228c6774c58..3132a822bfc 100644
--- a/src/main/scala/xiangshan/cache/mmu/Repeater.scala
+++ b/src/main/scala/xiangshan/cache/mmu/Repeater.scala
@@ -20,11 +20,8 @@ import org.chipsalliance.cde.config.Parameters
 import chisel3._
 import chisel3.util._
 import xiangshan._
-import xiangshan.cache.{HasDCacheParameters, MemoryOpConstants}
 import utils._
 import utility._
-import freechips.rocketchip.diplomacy.{LazyModule, LazyModuleImp}
-import freechips.rocketchip.tilelink._
 
 class PTWReapterIO(Width: Int)(implicit p: Parameters) extends MMUIOBaseBundle {
   val tlb = Flipped(new TlbPtwIO(Width))
@@ -45,48 +42,6 @@ class PTWReapterIO(Width: Int)(implicit p: Parameters) extends MMUIOBaseBundle {
 
 }
 
-class PTWRepeater(Width: Int = 1, FenceDelay: Int)(implicit p: Parameters) extends XSModule with HasPtwConst {
-  val io = IO(new PTWReapterIO(Width))
-
-  val req_in = if (Width == 1) {
-    io.tlb.req(0)
-  } else {
-    val arb = Module(new RRArbiterInit(io.tlb.req(0).bits.cloneType, Width))
-    arb.io.in <> io.tlb.req
-    arb.io.out
-  }
-  val (tlb, ptw, flush) = (io.tlb, io.ptw, DelayN(io.csr.isMmuFlush(io.sfence), FenceDelay))
-  val req = RegEnable(req_in.bits, req_in.fire)
-  val resp = RegEnable(ptw.resp.bits, ptw.resp.fire)
-  val haveOne = BoolStopWatch(req_in.fire, tlb.resp.fire || flush)
-  val sent = BoolStopWatch(ptw.req(0).fire, req_in.fire || flush)
-  val recv = BoolStopWatch(ptw.resp.fire && haveOne, req_in.fire || flush)
-
-  req_in.ready := !haveOne
-  ptw.req(0).valid := haveOne && !sent
-  ptw.req(0).bits := req
-
-  tlb.resp.bits := resp
-  tlb.resp.valid := haveOne && recv
-  ptw.resp.ready := !recv
-
-  XSPerfAccumulate("req_count", ptw.req(0).fire)
-  XSPerfAccumulate("tlb_req_cycle", BoolStopWatch(req_in.fire, tlb.resp.fire || flush))
-  XSPerfAccumulate("ptw_req_cycle", BoolStopWatch(ptw.req(0).fire, ptw.resp.fire || flush))
-
-  XSDebug(haveOne, p"haveOne:${haveOne} sent:${sent} recv:${recv} sfence:${flush} req:${req} resp:${resp}")
-  XSDebug(req_in.valid || io.tlb.resp.valid, p"tlb: ${tlb}\n")
-  XSDebug(io.ptw.req(0).valid || io.ptw.resp.valid, p"ptw: ${ptw}\n")
-  assert(!RegNext(recv && io.ptw.resp.valid, init = false.B), "re-receive ptw.resp")
-  XSError(io.ptw.req(0).valid && io.ptw.resp.valid && !flush, "ptw repeater recv resp when sending")
-  XSError(io.ptw.resp.valid && (req.vpn =/= io.ptw.resp.bits.s1.entry.tag), "ptw repeater recv resp with wrong tag")
-  XSError(io.ptw.resp.valid && !io.ptw.resp.ready, "ptw repeater's ptw resp back, but not ready")
-}
-
-/* dtlb
- *
- */
-
 class PTWRepeaterNB(Width: Int = 1, passReady: Boolean = false, FenceDelay: Int)(implicit p: Parameters) extends XSModule with HasPtwConst {
   val io = IO(new PTWReapterIO(Width))
 
@@ -100,7 +55,6 @@ class PTWRepeaterNB(Width: Int = 1, passReady: Boolean = false, FenceDelay: Int)
   val (tlb, ptw, flush) = (io.tlb, io.ptw, DelayN(io.csr.isMmuFlush(io.sfence), FenceDelay))
   /* sent: tlb -> repeater -> ptw
    * recv: ptw -> repeater -> tlb
-   * different from PTWRepeater
    */
 
   // tlb -> repeater -> ptw
@@ -133,6 +87,7 @@ class PTWFilterIO(Width: Int, hasHint: Boolean = false)(implicit p: Parameters)
   val tlb = Flipped(new VectorTlbPtwIO(Width))
   val ptw = new TlbPtwIO()
   val hint = if (hasHint) Some(new TlbHintIO) else None
+  val fastHint = Option.when(hasHint)(ValidIO(new TLBHintResp))
   val rob_head_miss_in_tlb = Output(Bool())
   val debugTopDown = new Bundle {
     val robHeadVaddr = Flipped(Valid(UInt(VAddrBits.W)))
@@ -153,29 +108,21 @@ class PTWFilterIO(Width: Int, hasHint: Boolean = false)(implicit p: Parameters)
 
 }
 
-class PTWNewFilterIO(Width: Int)(implicit p: Parameters) extends PTWFilterIO(Width, hasHint = true) {
-  val fastHint = ValidIO(new TLBHintResp)
-}
-
 class PTWFilterEntryIO(Width: Int, hasHint: Boolean = false)(implicit p: Parameters) extends PTWFilterIO(Width, hasHint){
   val flush = Input(Bool())
   val refill = Output(Bool())
   val getGpa = Output(Bool())
-  val memidx = Output(new MemBlockidxBundle)
   val fromHwPrefetch = Output(Bool())
   val fastResp = if (hasHint) Some(Flipped(ValidIO(new PtwRespS2))) else None
-  val fastHint = if (hasHint) Some(ValidIO(new TLBHintResp)) else None
 }
 
 class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p: Parameters) extends XSModule with HasPtwConst {
-  private val LdExuCnt = backendParams.LdExuCnt
-
   val io = IO(new PTWFilterEntryIO(Width, hasHint))
   require(isPow2(Size), s"Filter Size ($Size) must be a power of 2")
 
   def firstValidIndex(v: Seq[Bool], valid: Bool): UInt = {
     val index = WireInit(0.U(log2Up(Size).W))
-    for (i <- 0 until v.size) {
+    for (i <- v.indices.reverse) {
       when (v(i) === valid) {
         index := i.U
       }
@@ -189,15 +136,12 @@ class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p
   val mptOnly = Option.when(HasMptCheck) (RegInit(Vec(Size, Bool()), 0.U.asTypeOf(Vec(Size, Bool()))))
   val s2xlate = Reg(Vec(Size, UInt(2.W)))
   val getGpa = Reg(Vec(Size, Bool()))
-  val memidx = Reg(Vec(Size, new MemBlockidxBundle))
   val fromHwPrefetch = Reg(Vec(Size, Bool()))
 
   val enqvalid = WireInit(VecInit(Seq.fill(Width)(false.B)))
   val canenq = WireInit(VecInit(Seq.fill(Width)(false.B)))
   val enqidx = WireInit(VecInit(Seq.fill(Width)(0.U(log2Up(Size).W))))
 
-  //val selectCount = RegInit(0.U(log2Up(Width).W))
-
   val entryIsMatchVec = WireInit(VecInit(Seq.fill(Width)(false.B)))
   val entryMatchIndexVec = WireInit(VecInit(Seq.fill(Width)(0.U(log2Up(Size).W))))
   val ptwResp_EntryMatchVec = vpn.zip(v).zip(s2xlate).map{ case ((pi, vi), s2xlatei) => vi && s2xlatei === io.ptw.resp.bits.s2xlate && io.ptw.resp.bits.hit(pi, io.csr.satp.asid, io.csr.vsatp.asid, io.csr.hgatp.vmid, allType = true)}
@@ -209,22 +153,22 @@ class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p
   // DontCare
   io.tlb.req.map(_.ready := true.B)
   io.tlb.resp.valid := false.B
-  io.tlb.resp.bits.data := 0.U.asTypeOf(new PtwRespS2withMemIdx)
+  io.tlb.resp.bits.data := 0.U.asTypeOf(new PtwRespS2WithGpa)
   io.tlb.resp.bits.vector := 0.U.asTypeOf(Vec(Width, Bool()))
   io.tlb.resp.bits.getGpa := 0.U.asTypeOf(Vec(Width, Bool()))
-  io.memidx := 0.U.asTypeOf(new MemBlockidxBundle)
-  io.getGpa := 0.U
+  io.getGpa := false.B
   io.fromHwPrefetch := false.B
 
-  require(Width > 0 && Width <= 4, s"DTLB Filter Width ($Width) must equal or less than 4")
-  require(Size >= Width && ((Size & (Size-1)) == 0), s"DTLB Filter Size ($Size) must be bigger than Width ($Width) and a power of 2")
+  require(Width > 0 && Width <= 4, s"Filter Width ($Width) must equal or less than 4")
+  require(Size >= Width && ((Size & (Size-1)) == 0), s"Filter Size ($Size) must be bigger than Width ($Width) and a power of 2")
   val step = Size / Width
-  for(i <- 0 until (Width - 1)) {
-    canenq(i) := !(Cat(VecInit(v.slice(i * step, (i + 1) * step))).andR)
-    enqidx(i) := firstValidIndex(v.slice(i * step, (i + 1) * step), false.B) + (i * step).U
+  for (i <- 0 until Width) {
+    val start = i * step
+    val end = if (i == Width - 1) Size else (i + 1) * step
+    val partition = v.slice(start, end)
+    canenq(i) := !Cat(partition).andR
+    enqidx(i) := firstValidIndex(partition, false.B) + start.U
   }
-  canenq(Width-1) := !(Cat(VecInit(v.slice((Width - 1) * step, Size))).andR)
-  enqidx(Width-1) := firstValidIndex(v.slice((Width - 1) * step, Size), false.B) + ((Width - 1) * step).U
 
   for (i <- 0 until Width) {
     enqvalid(i) := io.tlb.req(i).valid && !ptwResp_ReqMatchVec(i) && !entryIsMatchVec(i) && canenq(i)
@@ -256,7 +200,6 @@ class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p
       }
       s2xlate(enqidx(i)) := io.tlb.req(i).bits.s2xlate
       getGpa(enqidx(i)) := io.tlb.req(i).bits.getGpa
-      memidx(enqidx(i)) := io.tlb.req(i).bits.memidx
       fromHwPrefetch(enqidx(i)) := io.tlb.req(i).bits.fromHwPrefetch
     }
   }
@@ -264,13 +207,11 @@ class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p
   val issuevec = v.zip(sent).map{ case (v, s) => v && !s}
   val issueindex = firstValidIndex(issuevec, true.B)
   val canissue = Cat(issuevec).orR
-  for (i <- 0 until Size) {
-    io.ptw.req(0).valid := canissue
-    io.ptw.req(0).bits.vpn := vpn(issueindex)
-    io.ptw.req(0).bits.s2xlate := s2xlate(issueindex)
-    if (HasMptCheck) {
-      io.ptw.req(0).bits.mptOnly.get := mptOnly.get(issueindex)
-    }
+  io.ptw.req(0).valid := canissue
+  io.ptw.req(0).bits.vpn := vpn(issueindex)
+  io.ptw.req(0).bits.s2xlate := s2xlate(issueindex)
+  if (HasMptCheck) {
+    io.ptw.req(0).bits.mptOnly.get := mptOnly.get(issueindex)
   }
   when (io.ptw.req(0).fire) {
     sent(issueindex) := true.B
@@ -278,7 +219,6 @@ class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p
 
   when (io.ptw.resp.fire) {
     v.zip(ptwResp_EntryMatchVec).map{ case (vi, mi) => when (mi) { vi := false.B }}
-    io.memidx := memidx(ptwResp_EntryMatchFirst)
     io.getGpa := getGpa(ptwResp_EntryMatchFirst)
     io.fromHwPrefetch := fromHwPrefetch(ptwResp_EntryMatchFirst)
   }
@@ -291,7 +231,7 @@ class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p
     val hintIO = io.hint.getOrElse(new TlbHintIO)
     val fastResp = io.fastResp.getOrElse(Flipped(ValidIO(new PtwRespS2)))
     val fastHint = io.fastHint.getOrElse(ValidIO(new TLBHintResp))
-    for (i <- 0 until LdExuCnt) {
+    for (i <- hintIO.req.indices) {
       hintIO.req(i).id := enqidx(i)
       hintIO.req(i).full := !canenq(i) || ptwResp_ReqMatchVec(i)
     }
@@ -350,368 +290,102 @@ class PTWFilterEntry(Width: Int, Size: Int, hasHint: Boolean = false)(implicit p
 
 }
 
-class PTWNewFilter(Width: Int, Size: Int, FenceDelay: Int)(implicit p: Parameters) extends XSModule with HasPtwConst {
+class PTWFilter(Width: Int, Size: Int, FenceDelay: Int, isITLB: Boolean = false)(implicit p: Parameters) extends XSModule with HasPtwConst {
   require(Size >= Width)
 
-  private val LduCnt = backendParams.LduCnt
-  private val HyuCnt = backendParams.HyuCnt
-  private val StaCnt = backendParams.StaCnt
-  // all load execute units, including ldu and hyu
   private val LdExuCnt = backendParams.LdExuCnt
-  // all store address execute units, including sta and hyu
-  private val StaExuCnt = backendParams.StaExuCnt
-
-  val io = IO(new PTWNewFilterIO(Width))
-
-  val load_filter = VecInit(Seq.fill(1) {
-    val load_entry = Module(new PTWFilterEntry(Width = LdExuCnt + PfNumInDtlbLD, Size = loadfiltersize, hasHint = true))
-    load_entry.io
-  })
-
-  val store_filter = VecInit(Seq.fill(1) {
-    val store_entry = Module(new PTWFilterEntry(Width = StaCnt, Size = storefiltersize))
-    store_entry.io
-  })
-
-  val prefetch_filter = VecInit(Seq.fill(1) {
-    val prefetch_entry = Module(new PTWFilterEntry(Width = PfNumInDtlbPF, Size = prefetchfiltersize))
-    prefetch_entry.io
-  })
-
-  val filter = load_filter ++ store_filter ++ prefetch_filter
-
-  load_filter.map(_.tlb.req := io.tlb.req.take(LdExuCnt + PfNumInDtlbLD))
-  store_filter.map(_.tlb.req := io.tlb.req.drop(LdExuCnt + PfNumInDtlbLD).take(StaCnt))
-  prefetch_filter.map(_.tlb.req := io.tlb.req.drop(LdExuCnt + PfNumInDtlbLD + StaCnt))
+  private val StaCnt = backendParams.StaCnt
+  private val loadWidth = LdExuCnt + PfNumInDtlbLD
+  private val groupWidths = if (isITLB) Seq(Width) else Seq(loadWidth, StaCnt, PfNumInDtlbPF)
+  private val groupStarts =
+    if (isITLB) Seq(0)
+    else Seq(0, loadWidth, loadWidth + StaCnt)
+  require(Width == groupWidths.sum)
 
-  val flush = DelayN(io.csr.isMmuFlush(io.sfence), FenceDelay)
-  val ptwResp = RegEnable(io.ptw.resp.bits, io.ptw.resp.fire)
-  val ptwResp_valid = Cat(filter.map(_.refill)).orR
-  filter.map(_.tlb.resp.ready := true.B)
-  filter.map(_.ptw.resp.valid := RegNext(io.ptw.resp.fire, init = false.B))
-  filter.map(_.ptw.resp.bits := ptwResp)
-  filter.map(_.flush := flush)
-  filter.map(_.sfence := io.sfence)
-  filter.map(_.csr := io.csr)
-  filter.map(_.debugTopDown.robHeadVaddr := io.debugTopDown.robHeadVaddr)
+  val io = IO(new PTWFilterIO(Width, hasHint = !isITLB))
 
-  io.tlb.req.map(_.ready := true.B)
-  io.tlb.resp.valid := ptwResp_valid
-  io.tlb.resp.bits.data.s2xlate := ptwResp.s2xlate
-  io.tlb.resp.bits.data.getGpa := DontCare // not used
-  io.tlb.resp.bits.data.s1 := ptwResp.s1
-  io.tlb.resp.bits.data.s2 := ptwResp.s2
-  if (HasMptCheck) {
-    io.tlb.resp.bits.data.mpt.get := ptwResp.mpt.get
-  }
-  io.tlb.resp.bits.data.memidx := 0.U.asTypeOf(new MemBlockidxBundle)
-  io.tlb.resp.bits.data.fromHwPrefetch := false.B
-  // vector used to represent different requestors of DTLB
-  // (e.g. the store DTLB has StuCnt requestors)
-  // However, it is only necessary to distinguish between different DTLB now
-  for (i <- 0 until Width) {
-    io.tlb.resp.bits.vector(i) := false.B
-    io.tlb.resp.bits.getGpa(i) := false.B
-  }
-  io.tlb.resp.bits.vector(0) := load_filter(0).refill
-  io.tlb.resp.bits.vector(LdExuCnt + PfNumInDtlbLD) := store_filter(0).refill
-  io.tlb.resp.bits.vector(LdExuCnt + PfNumInDtlbLD + StaCnt) := prefetch_filter(0).refill
-  io.tlb.resp.bits.getGpa(0) := load_filter(0).getGpa
-  io.tlb.resp.bits.getGpa(LdExuCnt + PfNumInDtlbLD) := store_filter(0).getGpa
-  io.tlb.resp.bits.getGpa(LdExuCnt + PfNumInDtlbLD + StaCnt) := prefetch_filter(0).getGpa
-
-  val hintIO = io.hint.getOrElse(new TlbHintIO)
-  val load_hintIO = load_filter(0).hint.getOrElse(new TlbHintIO)
-  val load_fastResp = load_filter(0).fastResp.getOrElse(Flipped(ValidIO(new PtwRespS2)))
-  val load_fastHint = load_filter(0).fastHint.getOrElse(ValidIO(new TLBHintResp))
-  load_fastResp.valid := io.ptw.resp.fire
-  load_fastResp.bits := io.ptw.resp.bits
-  io.fastHint := load_fastHint
-  for (i <- 0 until LdExuCnt) {
-    hintIO.req(i) := RegNext(load_hintIO.req(i))
-  }
-  hintIO.resp.valid := RegNext(load_hintIO.resp.valid)
-  hintIO.resp.bits := RegEnable(load_hintIO.resp.bits, load_hintIO.resp.valid)
-
-  when (load_filter(0).refill) {
-    io.tlb.resp.bits.vector(0) := true.B
-    io.tlb.resp.bits.data.memidx := load_filter(0).memidx
-    io.tlb.resp.bits.data.fromHwPrefetch := load_filter(0).fromHwPrefetch
-  }
-  when (store_filter(0).refill) {
-    io.tlb.resp.bits.vector(LdExuCnt + PfNumInDtlbLD) := true.B
-    io.tlb.resp.bits.data.memidx := store_filter(0).memidx
-    io.tlb.resp.bits.data.fromHwPrefetch := store_filter(0).fromHwPrefetch
-  }
-  when (prefetch_filter(0).refill) {
-    io.tlb.resp.bits.vector(LdExuCnt + PfNumInDtlbLD + StaCnt) := true.B
-    io.tlb.resp.bits.data.memidx := 0.U.asTypeOf(new MemBlockidxBundle)
-    io.tlb.resp.bits.data.fromHwPrefetch := prefetch_filter(0).fromHwPrefetch
+  val filters = if (isITLB) {
+    Seq(Module(new PTWFilterEntry(Width, Size)).io)
+  } else {
+    Seq(
+      Module(new PTWFilterEntry(loadWidth, loadfiltersize, hasHint = true)).io,
+      Module(new PTWFilterEntry(StaCnt, storefiltersize)).io,
+      Module(new PTWFilterEntry(PfNumInDtlbPF, prefetchfiltersize)).io
+    )
   }
-
-  val ptw_arb = Module(new RRArbiterInit(new PtwReq, 3))
-  for (i <- 0 until 3) {
-    ptw_arb.io.in(i).valid := filter(i).ptw.req(0).valid
-    ptw_arb.io.in(i).bits.vpn := filter(i).ptw.req(0).bits.vpn
-    ptw_arb.io.in(i).bits.s2xlate := filter(i).ptw.req(0).bits.s2xlate
-    if (HasMptCheck) {
-      ptw_arb.io.in(i).bits.mptOnly.get := filter(i).ptw.req(0).bits.mptOnly.get
+  for (((filter, start), width) <- filters.zip(groupStarts).zip(groupWidths)) {
+    for ((request, input) <- filter.tlb.req.zip(io.tlb.req.slice(start, start + width))) {
+      request.valid := input.valid
+      request.bits := input.bits
     }
-    filter(i).ptw.req(0).ready := ptw_arb.io.in(i).ready
-  }
-  ptw_arb.io.out.ready := io.ptw.req(0).ready
-  io.ptw.req(0).valid := ptw_arb.io.out.valid
-  io.ptw.req(0).bits.vpn := ptw_arb.io.out.bits.vpn
-  io.ptw.req(0).bits.s2xlate := ptw_arb.io.out.bits.s2xlate
-  if (HasMptCheck) {
-    io.ptw.req(0).bits.mptOnly.get := ptw_arb.io.out.bits.mptOnly.get
   }
-  io.ptw.resp.ready := true.B
-
-  io.rob_head_miss_in_tlb := Cat(filter.map(_.rob_head_miss_in_tlb)).orR
-}
-
-class PTWFilter(Width: Int, Size: Int, FenceDelay: Int)(implicit p: Parameters) extends XSModule with HasPtwConst {
-  require(Size >= Width)
 
-  val io = IO(new PTWFilterIO(Width))
-
-  val v = RegInit(VecInit(Seq.fill(Size)(false.B)))
-  val ports = Reg(Vec(Size, Vec(Width, Bool()))) // record which port(s) the entry come from, may not able to cover all the ports
-  val vpn = Reg(Vec(Size, UInt(vpnLen.W)))
-  val mptOnly = Option.when(HasMptCheck)(Reg(Vec(Size,Bool())))
-  val s2xlate = Reg(Vec(Size, UInt(2.W)))
-  val getGpa = Reg(Vec(Size, Bool()))
-  val memidx = Reg(Vec(Size, new MemBlockidxBundle))
-  val fromHwPrefetch = Reg(Vec(Size, Bool()))
-  val enqPtr = RegInit(0.U(log2Up(Size).W)) // Enq
-  val issPtr = RegInit(0.U(log2Up(Size).W)) // Iss to Ptw
-  val deqPtr = RegInit(0.U(log2Up(Size).W)) // Deq
-  val mayFullDeq = RegInit(false.B)
-  val mayFullIss = RegInit(false.B)
-  val counter = RegInit(0.U(log2Up(Size+1).W))
   val flush = DelayN(io.csr.isMmuFlush(io.sfence), FenceDelay)
-  val tlb_req = WireInit(io.tlb.req) // NOTE: tlb_req is not io.tlb.req, see below codes, just use cloneType
-  tlb_req.suggestName("tlb_req")
-
-  val inflight_counter = RegInit(0.U(log2Up(Size + 1).W))
-  val inflight_full = inflight_counter === Size.U
-
-  def ptwResp_hit(vpn: UInt, s2xlate: UInt, resp: PtwRespS2): Bool = {
-    s2xlate === resp.s2xlate && resp.hit(vpn, io.csr.satp.asid, io.csr.vsatp.asid, io.csr.hgatp.vmid, allType = true)
-  }
-
-  when (io.ptw.req(0).fire =/= io.ptw.resp.fire) {
-    inflight_counter := Mux(io.ptw.req(0).fire, inflight_counter + 1.U, inflight_counter - 1.U)
-  }
-
-  val canEnqueue = Wire(Bool()) // NOTE: actually enqueue
   val ptwResp = RegEnable(io.ptw.resp.bits, io.ptw.resp.fire)
-  val ptwResp_OldMatchVec = vpn.zip(v).zip(s2xlate).map { case (((vpn, v), s2xlate)) =>{
-    v && ptwResp_hit(vpn, s2xlate, io.ptw.resp.bits)
-  }
-  }
-  val ptwResp_valid = GatedValidRegNext(io.ptw.resp.fire && Cat(ptwResp_OldMatchVec).orR, init = false.B)
-  // May send repeated requests to L2 tlb with same vpn(26, 3) when sector tlb
-  val oldMatchVec_early = io.tlb.req.map(a => vpn.zip(v).zip(s2xlate).map{ case ((pi, vi), s2xlate) => vi && pi === a.bits.vpn && s2xlate === a.bits.s2xlate })
-  val lastReqMatchVec_early = io.tlb.req.map(a => tlb_req.map{ b => b.valid && b.bits.vpn === a.bits.vpn && canEnqueue && b.bits.s2xlate === a.bits.s2xlate})
-  val newMatchVec_early = io.tlb.req.map(a => io.tlb.req.map(b => a.bits.vpn === b.bits.vpn && a.bits.s2xlate === b.bits.s2xlate))
-
-  (0 until Width) foreach { i =>
-    tlb_req(i).valid := GatedValidRegNext(io.tlb.req(i).valid &&
-      !(ptwResp_valid && ptwResp_hit(io.tlb.req(i).bits.vpn, io.tlb.req(i).bits.s2xlate, ptwResp)) &&
-      !Cat(lastReqMatchVec_early(i)).orR,
-      init = false.B)
-    tlb_req(i).bits := RegEnable(io.tlb.req(i).bits, io.tlb.req(i).valid)
-  }
-
-
-  val oldMatchVec = oldMatchVec_early.map(a => GatedValidRegNext(Cat(a).orR))
-  val newMatchVec = (0 until Width).map(i => (0 until Width).map(j =>
-    GatedValidRegNext(newMatchVec_early(i)(j)) && tlb_req(j).valid
-  ))
-  val ptwResp_newMatchVec = tlb_req.map(a =>
-    ptwResp_valid && ptwResp_hit(a.bits.vpn, a.bits.s2xlate, ptwResp))
-
-  val oldMatchVec2 = (0 until Width).map(i => oldMatchVec_early(i).map(GatedValidRegNext(_)).map(_ & tlb_req(i).valid))
-  val update_ports = v.indices.map(i => oldMatchVec2.map(j => j(i)))
-  val ports_init = (0 until Width).map(i => (1 << i).U(Width.W))
-  val filter_ports = (0 until Width).map(i => ParallelMux(newMatchVec(i).zip(ports_init).drop(i)))
-  val resp_vector = RegEnable(ParallelMux(ptwResp_OldMatchVec zip ports), io.ptw.resp.fire)
-  val resp_getGpa = RegEnable(ParallelMux(ptwResp_OldMatchVec zip getGpa), io.ptw.resp.fire)
-  val resp_fromHwPrefetch = RegEnable(ParallelMux(ptwResp_OldMatchVec zip fromHwPrefetch), io.ptw.resp.fire)
-
-  def canMerge(index: Int) : Bool = {
-    ptwResp_newMatchVec(index) || oldMatchVec(index) ||
-    Cat(newMatchVec(index).take(index)).orR
+  val ptwRespValid = RegNext(io.ptw.resp.fire, init = false.B)
+  for (filter <- filters) {
+    filter.tlb.resp.ready := true.B
+    filter.ptw.resp.valid := ptwRespValid
+    filter.ptw.resp.bits := ptwResp
+    filter.flush := flush
+    filter.sfence := io.sfence
+    filter.csr := io.csr
+    filter.debugTopDown.robHeadVaddr := io.debugTopDown.robHeadVaddr
   }
 
-  def filter_req() = {
-    val reqs =  tlb_req.indices.map{ i =>
-      val req = Wire(ValidIO(new PtwReqwithMemIdx()))
-      val merge = canMerge(i)
-      req.bits := tlb_req(i).bits
-      req.valid := !merge && tlb_req(i).valid
-      req
-    }
-    reqs
-  }
-
-  val reqs = filter_req()
-  val req_ports = filter_ports
-  val isFull = enqPtr === deqPtr && mayFullDeq
-  val isEmptyDeq = enqPtr === deqPtr && !mayFullDeq
-  val isEmptyIss = enqPtr === issPtr && !mayFullIss
-  val accumEnqNum = (0 until Width).map(i => PopCount(reqs.take(i).map(_.valid)))
-  val enqPtrVecInit = VecInit((0 until Width).map(i => enqPtr + i.U))
-  val enqPtrVec = VecInit((0 until Width).map(i => enqPtrVecInit(accumEnqNum(i))))
-  val enqNum = PopCount(reqs.map(_.valid))
-  canEnqueue := counter +& enqNum <= Size.U
-
-  // the req may recv false ready, but actually received. Filter and TLB will handle it.
-  val enqNum_fake = PopCount(io.tlb.req.map(_.valid))
-  val canEnqueue_fake = counter +& enqNum_fake <= Size.U
-  io.tlb.req.map(_.ready := canEnqueue_fake) // NOTE: just drop un-fire reqs
-
-  // tlb req flushed by ptw resp: last ptw resp && current ptw resp
-  // the flushed tlb req will fakely enq, with a false valid
-  val tlb_req_flushed = reqs.map(a => io.ptw.resp.valid && ptwResp_hit(a.bits.vpn, a.bits.s2xlate, io.ptw.resp.bits))
-
-  io.tlb.resp.valid := ptwResp_valid
+  io.tlb.req.map(_.ready := true.B)
+  io.tlb.resp.valid := Cat(filters.map(_.refill)).orR
   io.tlb.resp.bits.data.s2xlate := ptwResp.s2xlate
+  if (isITLB) {
+    io.tlb.resp.bits.data.getGpa := filters.head.getGpa
+  } else {
+    io.tlb.resp.bits.data.getGpa := DontCare // DTLBs use the per-group getGpa vector
+  }
   io.tlb.resp.bits.data.s1 := ptwResp.s1
   io.tlb.resp.bits.data.s2 := ptwResp.s2
   if (HasMptCheck) {
     io.tlb.resp.bits.data.mpt.get := ptwResp.mpt.get
   }
-  io.tlb.resp.bits.data.memidx := RegNext(PriorityMux(ptwResp_OldMatchVec, memidx))
-  io.tlb.resp.bits.data.fromHwPrefetch := resp_fromHwPrefetch
-  io.tlb.resp.bits.vector := resp_vector
-  io.tlb.resp.bits.data.getGpa := RegNext(PriorityMux(ptwResp_OldMatchVec, getGpa))
-  io.tlb.resp.bits.getGpa := DontCare
-
-  val issue_valid = v(issPtr) && !isEmptyIss && !inflight_full
-  val issue_filtered = ptwResp_valid && ptwResp_hit(io.ptw.req(0).bits.vpn, io.ptw.req(0).bits.s2xlate, ptwResp)
-  val issue_fire_fake = issue_valid && io.ptw.req(0).ready
-  io.ptw.req(0).valid := issue_valid && !issue_filtered
-  io.ptw.req(0).bits.vpn := vpn(issPtr)
-  io.ptw.req(0).bits.s2xlate := s2xlate(issPtr)
-  io.ptw.resp.ready := true.B
-  if (HasMptCheck) {
-    io.ptw.req(0).bits.mptOnly.get := mptOnly.get(issPtr)
-  }
-  reqs.zipWithIndex.map{
-    case (req, i) =>
-      when (req.valid && canEnqueue) {
-        v(enqPtrVec(i)) := !tlb_req_flushed(i)
-        vpn(enqPtrVec(i)) := req.bits.vpn
-        if (HasMptCheck) {
-          mptOnly.get(enqPtrVec(i)) := req.bits.mptOnly.get
-        }
-        s2xlate(enqPtrVec(i)) := req.bits.s2xlate
-        getGpa(enqPtrVec(i)) := req.bits.getGpa
-        memidx(enqPtrVec(i)) := req.bits.memidx
-        fromHwPrefetch(enqPtrVec(i)) := req.bits.fromHwPrefetch
-        ports(enqPtrVec(i)) := req_ports(i).asBools
-      }
-  }
-  for (i <- ports.indices) {
-    when (v(i)) {
-      ports(i) := ports(i).zip(update_ports(i)).map(a => a._1 || a._2)
+  io.tlb.resp.bits.data.fromHwPrefetch := false.B
+  // Preserve DTLB priority on simultaneous refills (prefetch > store > load)
+  for (filter <- filters) {
+    when (filter.refill) {
+      io.tlb.resp.bits.data.fromHwPrefetch := filter.fromHwPrefetch
     }
   }
-
-  val do_enq = canEnqueue && Cat(reqs.map(_.valid)).orR
-  val do_deq = (!v(deqPtr) && !isEmptyDeq)
-  val do_iss = issue_fire_fake || (!v(issPtr) && !isEmptyIss)
-  when (do_enq) {
-    enqPtr := enqPtr + enqNum
-  }
-  when (do_deq) {
-    deqPtr := deqPtr + 1.U
-  }
-  when (do_iss) {
-    issPtr := issPtr + 1.U
-  }
-  when (issue_fire_fake && issue_filtered) { // issued but is filtered
-    v(issPtr) := false.B
-  }
-  when (do_enq =/= do_deq) {
-    mayFullDeq := do_enq
-  }
-  when (do_enq =/= do_iss) {
-    mayFullIss := do_enq
-  }
-
-  when (io.ptw.resp.fire) {
-    v.zip(ptwResp_OldMatchVec).map{ case (vi, mi) => when (mi) { vi := false.B }}
-  }
-
-  counter := counter - do_deq + Mux(do_enq, enqNum, 0.U)
-  assert(counter <= Size.U, "counter should be no more than Size")
-  assert(inflight_counter <= Size.U, "inflight should be no more than Size")
-  when (counter === 0.U) {
-    assert(!io.ptw.req(0).fire, "when counter is 0, should not req")
-    assert(isEmptyDeq && isEmptyIss, "when counter is 0, should be empty")
-  }
-  when (counter === Size.U) {
-    assert(mayFullDeq, "when counter is Size, should be full")
-  }
-
-  when (flush) {
-    v.map(_ := false.B)
-    deqPtr := 0.U
-    enqPtr := 0.U
-    issPtr := 0.U
-    ptwResp_valid := false.B
-    mayFullDeq := false.B
-    mayFullIss := false.B
-    counter := 0.U
-    inflight_counter := 0.U
+  // Only each DTLB group's first port marks that group's refill/GPA result
+  for (port <- 0 until Width) {
+    val group = groupStarts.indexOf(port)
+    io.tlb.resp.bits.vector(port) := (if (group >= 0) filters(group).refill else false.B)
+    io.tlb.resp.bits.getGpa(port) := (if (group >= 0) filters(group).getGpa else false.B)
+  }
+
+  if (!isITLB) {
+    val loadFilter = filters.head
+    val hint = io.hint.get
+    val loadHint = loadFilter.hint.get
+    loadFilter.fastResp.get.valid := io.ptw.resp.fire
+    loadFilter.fastResp.get.bits := io.ptw.resp.bits
+    io.fastHint.get := loadFilter.fastHint.get
+    for (i <- hint.req.indices) {
+      hint.req(i) := RegNext(loadHint.req(i))
+    }
+    hint.resp.valid := RegNext(loadHint.resp.valid)
+    hint.resp.bits := RegEnable(loadHint.resp.bits, loadHint.resp.valid)
   }
 
-  val robHeadVaddr = io.debugTopDown.robHeadVaddr
-  io.rob_head_miss_in_tlb := VecInit(v.zip(vpn).map{case (vi, vpni) => {
-    vi && robHeadVaddr.valid && vpni === get_pn(robHeadVaddr.bits)
-  }}).asUInt.orR
-
-  // perf
-  XSPerfAccumulate("tlb_req_count", PopCount(Cat(io.tlb.req.map(_.valid))))
-  XSPerfAccumulate("tlb_req_fire_count", PopCount(io.tlb.req.map(_.fire)))
-  XSPerfAccumulate("tlb_req_blocked_count", PopCount(io.tlb.req.map(req => req.valid && !req.ready)))
-  XSPerfAccumulate("tlb_req_count_filtered", Mux(do_enq, enqNum, 0.U))
-  XSPerfAccumulate("itlb_filter_allocated_cycle", counter)
-  XSPerfAccumulate("ptw_req_count", io.ptw.req(0).fire)
-  XSPerfAccumulate("ptw_req_blocked", io.ptw.req(0).valid && !io.ptw.req(0).ready)
-  XSPerfAccumulate("ptw_req_cycle", inflight_counter)
-  XSPerfAccumulate("tlb_resp_count", io.tlb.resp.fire)
-  XSPerfAccumulate("ptw_resp_count", io.ptw.resp.fire)
-  XSPerfAccumulate("inflight_cycle", !isEmptyDeq)
-}
-
-object PTWRepeater {
-  def apply(fenceDelay: Int,
-    tlb: TlbPtwIO,
-    sfence: SfenceBundle,
-    csr: TlbCsrBundle
-  )(implicit p: Parameters) = {
-    val width = tlb.req.size
-    val repeater = Module(new PTWRepeater(width, fenceDelay))
-    repeater.io.apply(tlb, sfence, csr)
-    repeater
+  if (isITLB) {
+    io.ptw.req(0) <> filters.head.ptw.req(0)
+  } else {
+    val ptwArb = Module(new RRArbiterInit(new PtwReq, 3))
+    for ((input, filter) <- ptwArb.io.in.zip(filters)) {
+      input <> filter.ptw.req(0)
+    }
+    io.ptw.req(0) <> ptwArb.io.out
   }
+  io.ptw.resp.ready := true.B
 
-  def apply(fenceDelay: Int,
-    tlb: TlbPtwIO,
-    ptw: TlbPtwIO,
-    sfence: SfenceBundle,
-    csr: TlbCsrBundle
-  )(implicit p: Parameters) = {
-    val width = tlb.req.size
-    val repeater = Module(new PTWRepeater(width, fenceDelay))
-    repeater.io.apply(tlb, ptw, sfence, csr)
-    repeater
-  }
+  io.rob_head_miss_in_tlb := Cat(filters.map(_.rob_head_miss_in_tlb)).orR
 }
 
 object PTWRepeaterNB {
@@ -740,54 +414,31 @@ object PTWRepeaterNB {
 }
 
 object PTWFilter {
-  def apply(fenceDelay: Int,
+  def apply(
+    fenceDelay: Int,
     tlb: VectorTlbPtwIO,
     ptw: TlbPtwIO,
     sfence: SfenceBundle,
     csr: TlbCsrBundle,
-    size: Int
+    size: Int,
+    isITLB: Boolean
   )(implicit p: Parameters) = {
     val width = tlb.req.size
-    val filter = Module(new PTWFilter(width, size, fenceDelay))
+    val filter = Module(new PTWFilter(width, size, fenceDelay, isITLB))
     filter.io.apply(tlb, ptw, sfence, csr)
     filter
   }
 
-  def apply(fenceDelay: Int,
+  def apply(
+    fenceDelay: Int,
     tlb: VectorTlbPtwIO,
     sfence: SfenceBundle,
     csr: TlbCsrBundle,
-    size: Int
+    size: Int,
+    isITLB: Boolean
   )(implicit p: Parameters) = {
     val width = tlb.req.size
-    val filter = Module(new PTWFilter(width, size, fenceDelay))
-    filter.io.apply(tlb, sfence, csr)
-    filter
-  }
-}
-
-object PTWNewFilter {
-  def apply(fenceDelay: Int,
-            tlb: VectorTlbPtwIO,
-            ptw: TlbPtwIO,
-            sfence: SfenceBundle,
-            csr: TlbCsrBundle,
-            size: Int
-           )(implicit p: Parameters) = {
-    val width = tlb.req.size
-    val filter = Module(new PTWNewFilter(width, size, fenceDelay))
-    filter.io.apply(tlb, ptw, sfence, csr)
-    filter
-  }
-
-  def apply(fenceDelay: Int,
-            tlb: VectorTlbPtwIO,
-            sfence: SfenceBundle,
-            csr: TlbCsrBundle,
-            size: Int
-           )(implicit p: Parameters) = {
-    val width = tlb.req.size
-    val filter = Module(new PTWNewFilter(width, size, fenceDelay))
+    val filter = Module(new PTWFilter(width, size, fenceDelay, isITLB))
     filter.io.apply(tlb, sfence, csr)
     filter
   }
diff --git a/src/main/scala/xiangshan/cache/mmu/TLB.scala b/src/main/scala/xiangshan/cache/mmu/TLB.scala
index 02050a7695e..b94c68883cd 100644
--- a/src/main/scala/xiangshan/cache/mmu/TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/TLB.scala
@@ -53,7 +53,6 @@ class TLB(Width: Int, nRespDups: Int = 1, q: TLBParameters)(implicit p: Paramete
   val resp = io.requestor.map(_.resp)
   val ptw = io.ptw
   val pmp = io.pmp
-  val refill_to_mem = io.refill_to_mem
 
   /** Sfence.vma & Svinval
     * Sfence.vma will 1. flush old entries 2. flush inflight 3. flush pipe
@@ -172,7 +171,6 @@ class TLB(Width: Int, nRespDups: Int = 1, q: TLBParameters)(implicit p: Paramete
   // mpt only mode also returns and save to l1tlb
   // prevent ptw refill when: 1) it's a getGpa request; 2) l1tlb is in need_gpa state; 3) mmu is being flushed.
 
-  refill_to_mem := DontCare
   val entries = Module(new TlbStorageWrapper(Width, q, nRespDups))
   entries.io.base_connect(sfence, csr, csr.satp)
   if (q.outReplace) { io.replace <> entries.io.replace }
@@ -351,7 +349,6 @@ class TLB(Width: Int, nRespDups: Int = 1, q: TLBParameters)(implicit p: Paramete
     resp(i).bits.gpaddr := result.gpaddr
     resp(i).bits.miss := result.miss
     resp(i).bits.ptwBack := ptw.resp.fire
-    resp(i).bits.memidx := RegEnable(req_in(i).bits.memidx, req_in(i).valid)
     resp(i).bits.fastMiss := !result.hit && enable
 
     XSDebug(req_out_v(i), p"(${i.U}) hit:${result.hit} miss:${result.miss} ppn:${Hexadecimal(ppn(0))} perm:${result.perm(0)}\n")
@@ -447,7 +444,6 @@ class TLB(Width: Int, nRespDups: Int = 1, q: TLBParameters)(implicit p: Paramete
     io.ptw.req(idx).bits.vpn := get_pn(req_out(idx).vaddr)
     io.ptw.req(idx).bits.s2xlate := req_s2xlate
     io.ptw.req(idx).bits.getGpa := ptw_getGpa
-    io.ptw.req(idx).bits.memidx := req_out(idx).memidx
     io.ptw.req(idx).bits.fromHwPrefetch := req_out(idx).fromHwPrefetch
   }
 
diff --git a/src/main/scala/xiangshan/frontend/Frontend.scala b/src/main/scala/xiangshan/frontend/Frontend.scala
index b4e6fa7a9db..a6f24c31ba6 100644
--- a/src/main/scala/xiangshan/frontend/Frontend.scala
+++ b/src/main/scala/xiangshan/frontend/Frontend.scala
@@ -211,7 +211,7 @@ class FrontendInlinedImp(outer: FrontendInlined) extends FrontendInlinedImpBase(
   private val ptw = Wire(new VectorTlbPtwIO(coreParams.itlbPortNum))
   ptw.connect(itlb.io.ptw)
   private val itlbRepeater1 =
-    PTWFilter(itlbParams.fenceDelay, ptw, sfence, tlbCsr, l2tlbParams.ifilterSize)
+    PTWFilter(itlbParams.fenceDelay, ptw, sfence, tlbCsr, l2tlbParams.ifilterSize, isITLB = true)
   private val itlbRepeater2 =
     PTWRepeaterNB(passReady = false, itlbParams.fenceDelay, itlbRepeater1.io.ptw, io.ptw, sfence, tlbCsr)
 
diff --git a/src/main/scala/xiangshan/mem/MemBlock.scala b/src/main/scala/xiangshan/mem/MemBlock.scala
index f65be98c9cb..5829f2057fe 100644
--- a/src/main/scala/xiangshan/mem/MemBlock.scala
+++ b/src/main/scala/xiangshan/mem/MemBlock.scala
@@ -746,7 +746,7 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
   dtlb_st.foreach(_.ptw.resp.bits.getGpa := Cat(ptw_resp_next.getGpa.slice(TlbStartVec(dtlb_st_idx), TlbEndVec(dtlb_st_idx))).orR)
   dtlb_prefetch.foreach(_.ptw.resp.bits.getGpa := Cat(ptw_resp_next.getGpa.slice(TlbStartVec(dtlb_pf_idx), TlbEndVec(dtlb_pf_idx))).orR)
 
-  val dtlbRepeater  = PTWNewFilter(ldtlbParams.fenceDelay, ptwio, ptw.io.tlb(1), sfence, tlbcsr, l2tlbParams.dfilterSize)
+  val dtlbRepeater  = PTWFilter(ldtlbParams.fenceDelay, ptwio, ptw.io.tlb(1), sfence, tlbcsr, l2tlbParams.dfilterSize, isITLB = false)
   val itlbRepeater3 = PTWRepeaterNB(passReady = false, itlbParams.fenceDelay, io.fetch_to_mem.itlb, ptw.io.tlb(0), sfence, tlbcsr)
 
   lsq.io.debugTopDown.robHeadMissInDTlb := dtlbRepeater.io.rob_head_miss_in_tlb
@@ -983,7 +983,7 @@ class MemBlockInlinedImp(outer: MemBlockInlined) extends LazyModuleImp(outer)
     newLoadUnits(i).io.csrTrigger.debugMode := debugMode
   }
 
-  lsq.io.fast_tlb_hint <> dtlbRepeater.io.fastHint
+  lsq.io.fast_tlb_hint <> dtlbRepeater.io.fastHint.get
 
   lsq.io.cmoOpReq <> dcache.io.cmoOpReq
   lsq.io.cmoOpResp <> dcache.io.cmoOpResp
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
index 04c3b429dd1..b51c2fc08ff 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala
@@ -419,9 +419,6 @@ class LoadUnitS0(param: ExeUnitParams)(
   io.tlbReq.bits.hlvx := tlbHlvx
   io.tlbReq.bits.size := DontCare
   io.tlbReq.bits.kill := noQuery
-  io.tlbReq.bits.memidx.is_ld := true.B
-  io.tlbReq.bits.memidx.is_st := false.B
-  io.tlbReq.bits.memidx.idx := uop.lqIdx.value
   io.tlbReq.bits.fromHwPrefetch := isHwPrefetch
   io.tlbReq.bits.no_translate := noQuery
   io.tlbReq.bits.pmp_addr := DontCare // TODO: move this outside of TlbReq
diff --git a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
index f742dea80a0..0efce286930 100644
--- a/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
+++ b/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala
@@ -221,9 +221,6 @@ class StoreUnitS0(param: ExeUnitParams)(
   io.tlbReq.bits.fromHwPrefetch := isHwPrefetch
   io.tlbReq.bits.size := sink.bits.size
   io.tlbReq.bits.kill := false.B
-  io.tlbReq.bits.memidx.is_ld := false.B
-  io.tlbReq.bits.memidx.is_st := true.B
-  io.tlbReq.bits.memidx.idx := uop.sqIdx.value
   io.tlbReq.bits.no_translate := false.B
   io.tlbReq.bits.pmp_addr := DontCare
   // TODO: Should be fixed later; see https://github.com/OpenXiangShan/XiangShan/pull/5610
diff --git a/src/main/scala/xiangshan/mem/prefetch/Berti.scala b/src/main/scala/xiangshan/mem/prefetch/Berti.scala
index c6608b7ca89..aa6a093b0fd 100644
--- a/src/main/scala/xiangshan/mem/prefetch/Berti.scala
+++ b/src/main/scala/xiangshan/mem/prefetch/Berti.scala
@@ -915,7 +915,6 @@ extends DCacheModule {
     tlbReqArb.io.in(i).bits.no_translate := false.B
     tlbReqArb.io.in(i).bits.fullva := 0.U
     tlbReqArb.io.in(i).bits.checkfullva := false.B
-    tlbReqArb.io.in(i).bits.memidx := DontCare
     tlbReqArb.io.in(i).bits.debug := DontCare
     tlbReqArb.io.in(i).bits.hlvx := DontCare
     tlbReqArb.io.in(i).bits.hyperinst := DontCare
diff --git a/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala b/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
index be6c62b8441..885c8a11a2f 100644
--- a/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
+++ b/src/main/scala/xiangshan/mem/prefetch/L1PrefetchComponent.scala
@@ -358,7 +358,6 @@ class MutiLevelPrefetchFilter(implicit p: Parameters) extends XSModule with HasL
     req.bits.no_translate := false.B
     req.bits.fullva := 0.U
     req.bits.checkfullva := false.B
-    req.bits.memidx := DontCare
     req.bits.debug := DontCare
     req.bits.hlvx := DontCare
     req.bits.hyperinst := DontCare
diff --git a/src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala b/src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala
index 8208e393b37..926aa7003e4 100644
--- a/src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala
+++ b/src/main/scala/xiangshan/mem/prefetch/SMSPrefetcher.scala
@@ -983,7 +983,6 @@ class PrefetchFilter()(implicit p: Parameters) extends XSModule with HasSMSModul
     tlb_req_arb.io.in(i).bits.no_translate := false.B
     tlb_req_arb.io.in(i).bits.fullva := 0.U
     tlb_req_arb.io.in(i).bits.checkfullva := false.B
-    tlb_req_arb.io.in(i).bits.memidx := DontCare
     tlb_req_arb.io.in(i).bits.debug := DontCare
     tlb_req_arb.io.in(i).bits.hlvx := DontCare
     tlb_req_arb.io.in(i).bits.hyperinst := DontCare
```
