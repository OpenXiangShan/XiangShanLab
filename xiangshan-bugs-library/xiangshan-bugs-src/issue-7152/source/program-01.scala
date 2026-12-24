io.msi.bits := Mux(genmsi.Busy, genmsiBits, topiBits)
io.msi.valid := (state===idle) && (genmsi.Busy || (domaincfg.IE && topi=/=0.U))

switch (state) {
  is (idle) { when (io.msi.fire) { state := waiting_ack } }
  is (waiting_ack) { when (io.ack) { state := idle
    when (genmsi.Busy) { genmsi.Busy := false.B }
    .otherwise { ips.wBitUI(topi, false.B) }
}}}
