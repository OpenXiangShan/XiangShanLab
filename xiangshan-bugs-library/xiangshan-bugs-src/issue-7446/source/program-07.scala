  (prefetchQueue.io.enqFromSw zip io.softPrefetch).foreach { case (qPort, ioPort) =>
    qPort.valid := ioPort.valid
    qPort.bits  := ioPort.bits
  }
  ...
  io.toICache.redirectFlush := redirect.valid
  when(redirect.valid) {
    val newFtqIdx = redirect.bits.newFtqIdx
    Seq(bpuPtr, pfPtr, fetchPtr).foreach(_ := newFtqIdx)
    pnrPtr := newFtqIdx
  }
