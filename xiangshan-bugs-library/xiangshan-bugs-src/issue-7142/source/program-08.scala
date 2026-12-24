// Move the socMisc match block from Top.scala:250-255 to after the
// withClockAndReset(io.clock, reset_sync) / ResetGen(...) block (Top.scala:455-466):
socMisc match {
  case Some(m) =>
    val dmaIn      = dma.get.viewAs[AXI4Bundle]
    val dmaOut     = m.dma.elements.head._2
    val socInReset = m.module.reset.asBool
    dmaOut <> dmaIn
    // Backpressure external AXI4 DMA managers while SoCMisc is held in internal ResetGen tail
    dmaIn.aw.ready  := dmaOut.aw.ready && !socInReset
    dmaOut.aw.valid := dmaIn.aw.valid  && !socInReset
    dmaIn.w.ready   := dmaOut.w.ready  && !socInReset
    dmaOut.w.valid  := dmaIn.w.valid   && !socInReset
    dmaIn.ar.ready  := dmaOut.ar.ready && !socInReset
    dmaOut.ar.valid := dmaIn.ar.valid  && !socInReset
    // Keep slave response channels quiet during internal reset
    dmaIn.b.valid   := dmaOut.b.valid  && !socInReset
    dmaOut.b.ready  := dmaIn.b.ready   && !socInReset
    dmaIn.r.valid   := dmaOut.r.valid  && !socInReset
    dmaOut.r.ready  := dmaIn.r.ready   && !socInReset
    dontTouch(dma.get)
  case None =>
}
