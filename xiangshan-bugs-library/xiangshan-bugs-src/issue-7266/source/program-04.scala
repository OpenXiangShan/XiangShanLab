// TLB.scala#L704-L714
if (!q.outsideRecvFlush) {
  when (req_out_v(idx) && flush_pipe(idx) && portTranslateEnable(idx)) {
    resp(idx).valid := true.B
    for (d <- 0 until nRespDups) {
      resp(idx).bits.pbmt(d) := 0.U
      resp(idx).bits.excp(d).pf.ld := true.B
      resp(idx).bits.excp(d).pf.st := true.B
      resp(idx).bits.excp(d).pf.instr := true.B
    }
  }
}
