// VirtualSupervisorLevel.scala:40-50
val writeSDT = Wire(Bool())
writeSDT := Mux(this.menvcfg.DTE && this.henvcfg.DTE, w.wdataFields.SDT.asBool, 0.U)
when (!(this.menvcfg.DTE && this.henvcfg.DTE)) {
  regOut.SDT := false.B
}
// SDT and SIE is the same as mstatus
when (writeSDT && w.wen ) {
  reg.SIE := false.B
}
