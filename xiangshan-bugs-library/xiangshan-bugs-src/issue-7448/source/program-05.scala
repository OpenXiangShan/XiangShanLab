  // Repeater.scala:336-341 (single shared wire; prefetch overwrites store/load!)
  io.tlb.resp.bits.data.fromHwPrefetch := false.B
  for (filter <- filters) {
    when (filter.refill) {
      io.tlb.resp.bits.data.fromHwPrefetch := filter.fromHwPrefetch
    }
  }

  // MemBlock.scala:741-751 (shared data.fromHwPrefetch broadcast to all DTLBs)
  dtlb.foreach(_.ptw.resp.bits := ptw_resp_next.data)
