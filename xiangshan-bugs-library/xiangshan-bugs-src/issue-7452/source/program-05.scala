  io.pmp(0).req.valid := need_addr_check
  io.pmp(0).req.bits.addr := addr
  io.pmp(0).req.bits.cmd := TlbCmd.read
  io.pmp(0).req.bits.size := 3.U // TODO: fix it
  when (io.pmp(0).req.valid) {  // same cycle
    val ptr = enq_ptr_reg
    val accessFault = io.pmp(0).resp.ld || io.pmp(0).resp.mmio
    entries(ptr).af := accessFault
    state(ptr) := Mux(accessFault, state_mem_out, (if (HasMptCheck) Mux(mptEn && checkIntermediateNode, stage_mpt_req, state_mem_req) else state_mem_req))
  }
