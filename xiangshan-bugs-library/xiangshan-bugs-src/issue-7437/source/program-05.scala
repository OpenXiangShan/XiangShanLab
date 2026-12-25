  val isWritePrefetch = sink.bits.accessType.isWritePrefetch()
  io.tlbReq.bits.cmd := Mux(isWritePrefetch, TlbCmd.write, TlbCmd.read)
  ...
  io.dcacheReq.bits.cmd := Mux(isPrefetch, Mux(isWritePrefetch, MemoryOpConstants.M_PFW, MemoryOpConstants.M_PFR), MemoryOpConstants.M_XRD)
