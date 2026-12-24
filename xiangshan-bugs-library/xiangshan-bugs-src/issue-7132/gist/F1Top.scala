package audit
import chisel3._
import chisel3.util._
import org.chipsalliance.cde.config.Parameters
import xiangshan._
import xiangshan.frontend._
import xiangshan.frontend.icache._

class F1Top(implicit p: Parameters) extends ICacheModule with ICacheEccHelper with ICacheDataHelper {
  val dut = Module(new ICacheMainPipe)
  val io = IO(new Bundle {
    val reqValid   = Input(Bool())
    val reqReady   = Output(Bool())
    val poisonData = Input(Bool())
    val sramHit0   = Input(Bool())
    val isCross    = Input(Bool())
    val ifuReady   = Input(Bool())
    val missValid  = Input(Bool())

    val ifuFire    = Output(Bool())
    val corrupt0   = Output(Bool())
    val corrupt1   = Output(Bool())
    val beuErr     = Output(Bool())
  })

  dut.io.hartId            := 0.U
  dut.io.eccEnable         := true.B
  dut.io.flush             := false.B
  dut.io.flushFromBpu      := 0.U.asTypeOf(dut.io.flushFromBpu)
  dut.io.pmp.resp          := 0.U.asTypeOf(dut.io.pmp.resp)
  dut.io.topdownOverride   := 0.U.asTypeOf(dut.io.topdownOverride)
  dut.io.perf_prefetch     := 0.U.asTypeOf(dut.io.perf_prefetch)
  dut.io.perf_waylookup    := 0.U.asTypeOf(dut.io.perf_waylookup)
  dut.io.fromFtq.bits      := 0.U.asTypeOf(dut.io.fromFtq.bits)
  dut.io.fromWayLookup.bits := 0.U.asTypeOf(dut.io.fromWayLookup.bits)
  dut.io.missResp.bits     := 0.U.asTypeOf(dut.io.missResp.bits)
  dut.io.dataRead.req.ready := true.B
  dut.io.missReq.ready     := true.B

  val startPc = "h80010038".U(VAddrBits.W)
  val nextPc  = "h80010040".U(VAddrBits.W)
  val pTag    = get_phy_tag("h80010000".U(PAddrBits.W))

  // FTQ fetch request (slot 0)
  dut.io.fromFtq.valid := io.reqValid
  val r0 = dut.io.fromFtq.bits.req(0)
  r0.valid       := true.B
  r0.vAddr(0)    := startPc.asTypeOf(r0.vAddr(0))
  r0.vAddr(1)    := nextPc.asTypeOf(r0.vAddr(1))
  r0.endPosition := Mux(io.isCross, 20.U, 14.U) // 32B-aligned offset of 0x38 is 12: 14=single-line, 20=cross-line
  r0.bankSel     := getBankSel(r0.startVAddr, r0.endPosition)
  r0.vSetIdx(0)  := get_idx(startPc)
  r0.vSetIdx(1)  := get_idx(nextPc)
  io.reqReady    := dut.io.fromFtq.ready && dut.io.fromWayLookup.ready

  // WayLookup entry with valid Meta ECC
  dut.io.fromWayLookup.valid := io.reqValid
  val wl0 = dut.io.fromWayLookup.bits.wayLookupInfo(0)
  wl0.valid                 := true.B
  wl0.bits.entry.vSetIdx(0) := get_idx(startPc)
  wl0.bits.entry.vSetIdx(1) := get_idx(nextPc)
  wl0.bits.entry.waymask(0) := Mux(io.sramHit0, 1.U, 0.U)
  wl0.bits.entry.waymask(1) := Mux(io.isCross, 1.U, 0.U)
  wl0.bits.entry.pTag       := pTag
  wl0.bits.entry.debug_startVAddr.foreach(_ := startPc.asTypeOf(Pc()))
  val validMeta = ICacheMetadata(pTag, 0.U)
  val validMetaCode = encodeMetaEccByPort(validMeta, false.B)
  wl0.bits.entry.metaCodes(0) := validMetaCode
  wl0.bits.entry.metaCodes(1) := validMetaCode

  // SRAM data response (valid 1 cycle after dataRead.req.fire, held only on read cycle — outputs driven from TB/reg)
  val s0_readFire = RegNext(dut.io.dataRead.req.fire, false.B)
  val s0_poison   = RegEnable(io.poisonData, false.B, dut.io.dataRead.req.fire)
  val cleanWord   = "h00150513_00150513".U(ICacheDataBits.W)
  for (port <- 0 until MaxFetchReqNum; b <- 0 until DataBanks) {
    // Only drive valid/poisoned data on the SRAM response cycle; on later cycles drive 0 with clean code of 0,
    // or hold SRAM output — even if SRAM holds its output, s1_bankSramValid in ORIG drops to 0!
    val d = cleanWord
    val poisonThis = s0_poison && Mux(io.isCross, b.U === 0.U, b.U === 7.U)
    dut.io.dataRead.resp(port).datas(b) := d
    dut.io.dataRead.resp(port).codes(b) := encodeDataEccByBank(d, Mux(s0_readFire, poisonThis, s0_poison && (b.U === 0.U || b.U === 7.U)))
  }

  // Miss refill for line 0 when sramHit0 == false
  dut.io.missResp.valid       := io.missValid
  dut.io.missResp.bits.vSetIdx := get_idx(startPc)
  dut.io.missResp.bits.waymask := 1.U
  dut.io.missResp.bits.blkPAddr := ("h80010000".U(PAddrBits.W) >> blockOffBits).asUInt
  dut.io.missResp.bits.data    := Fill(DataBanks, cleanWord)

  dut.io.toIfu.req.ready := io.ifuReady
  io.ifuFire  := dut.io.toIfu.req.fire
  io.corrupt0 := dut.io.toIfu.corrupt(0)(0)
  io.corrupt1 := dut.io.toIfu.corrupt(0)(1)
  io.beuErr   := dut.io.error.valid && dut.io.error.bits.report_to_beu
}

object Main extends App {
  implicit val p: Parameters = AuditCfg()
  print(_root_.circt.stage.ChiselStage.emitSystemVerilog(
    new F1Top,
    firtoolOpts = Array("-disable-all-randomization", "-strip-debug-info")
  ))
}
