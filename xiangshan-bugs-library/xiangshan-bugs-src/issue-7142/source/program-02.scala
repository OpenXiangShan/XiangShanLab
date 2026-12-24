  val dma = socMisc.map(m => IO(Flipped(new VerilogAXI4Record(m.dma.elts.head.params))))
  ...
  socMisc match {
    case Some(m) =>
      m.dma.elements.head._2 <> dma.get.viewAs[AXI4Bundle]
      dontTouch(dma.get)
    case None =>
  }
