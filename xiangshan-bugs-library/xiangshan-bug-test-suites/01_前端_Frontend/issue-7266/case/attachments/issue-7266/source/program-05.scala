// IFU.scala#L782-L791
val tlb_exception = ExceptionType.fromTlbResp(io.iTLBInter.resp.bits)
val pbmt_mismatch_exception = Mux(
  io.iTLBInter.resp.bits.pbmt(0) =/= f3_itlb_pbmt,
  ExceptionType.af,
  ExceptionType.none
)
val exception = ExceptionType.merge(tlb_exception, pbmt_mismatch_exception)
mmio_state := Mux(ExceptionType.hasException(exception), m_waitCommit, m_sendPMP)
