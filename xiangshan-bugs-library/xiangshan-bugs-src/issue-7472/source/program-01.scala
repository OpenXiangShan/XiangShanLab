  // InstrUncacheEntry.scala:145-158
  val needResend = crossBusBoundary && !crossPageBoundary && !respCorrupt && !respIsRvc && !resending

  state     := Mux(needResend, State.RefillReq, State.SendResp)
  resending := needResend
  ...
  respCorruptReg := io.mmioGrant.bits.corrupt
  respDeniedReg  := io.mmioGrant.bits.denied
