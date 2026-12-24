val socInReset = withClockAndReset(io.clock, m.module.reset) {
  val inReset = RegInit(true.B)
  inReset := false.B
  inReset
}
