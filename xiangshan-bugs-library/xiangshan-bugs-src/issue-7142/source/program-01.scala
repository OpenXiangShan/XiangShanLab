    withClockAndReset(io.clock, reset_sync) {
      val resetChain = Seq(Seq(misc.module) ++ l3cacheOpt.map(_.module))
      ResetGen(resetChain, reset_sync, !debugOpts.ResetGen) // +3-cycle tail when --reset-gen is passed (6 cycles total)
    }
