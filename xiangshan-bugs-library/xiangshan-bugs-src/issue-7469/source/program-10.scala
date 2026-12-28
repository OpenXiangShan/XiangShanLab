    pmaEntries.zip(pmaDefault +: pmaEntries.take(num-1)).zipWithIndex.foreach{ case ((pma, last_pma), i) =>
      val is_match = pma.is_match(addr, size, lgMaxSize, last_pma) &&
                     Mux(addr >= debugStart.U && addr <= debugEnd.U, debug, true.B)
