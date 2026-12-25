  for ((a, entry) <- txreqArb.io.in.zip(entries)) {
    val req = entry.io.chi.tx.req
    val isRead = entry.io.isRead
    val block = isRead && waitOnReadReceipt
    assert(!req.valid || !isRead || req.bits.opcode === ReadNoSnp)
    req.ready := a.ready && !block
    a.valid := req.valid && !block
    a.bits := req.bits
  }
