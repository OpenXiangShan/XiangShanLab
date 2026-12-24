// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:899-919
  io.pmp(0).req.valid := need_addr_check
  io.pmp(0).req.bits.addr := addr
  io.pmp(0).req.bits.cmd := TlbCmd.read
  io.pmp(0).req.bits.size := 3.U // TODO: fix it
  when (io.pmp(0).req.valid) {  // same cycle
    val ptr = enq_ptr_reg
    val accessFault = io.pmp(0).resp.ld || io.pmp(0).resp.mmio
    entries(ptr).af := accessFault
    state(ptr) := Mux(accessFault, state_mem_out, state_mem_req)
  }

  io.pmp(1).req.valid := hptw_need_addr_check
  io.pmp(1).req.bits.addr := hpaddr
  io.pmp(1).req.bits.cmd := TlbCmd.read
  io.pmp(1).req.bits.size := 3.U // TODO: fix it
  when (io.pmp(1).req.valid) {  // same cycle
    val ptr = hptw_resp_ptr_reg
    val accessFault = io.pmp(1).resp.ld || io.pmp(1).resp.mmio
    entries(ptr).af := accessFault
    state(ptr) := Mux(accessFault, state_mem_out, state_mem_req)
  }
