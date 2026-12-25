    private val topi = Wire(UInt(params.aplicIntSrcWidth.W)); /*for debug*/dontTouch(topi)
    topi := ParallelPriorityMux((
      (ips.bits0:+true.B) zip (ies.bits0:+true.B)
    ).zipWithIndex.map {
      case ((p: Bool, e: Bool), i: Int) => (p & e, i.U)
    })
...
      switch (state) {
        is (idle) { when (io.msi.fire) { state := waiting_ack } }
        is (waiting_ack) { when (io.ack) { state := idle
          when (genmsi.Busy) { genmsi.Busy := false.B }
          .otherwise { ips.wBitUI(topi, false.B) }
      }}}
