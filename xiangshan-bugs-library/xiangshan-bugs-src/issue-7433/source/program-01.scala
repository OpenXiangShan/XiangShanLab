// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:196-215
  when (io.req.fire) {
    state(enq_ptr) := enq_state
    entries(enq_ptr).ppn := req_real_ppn
    entries(enq_ptr).vpn := io.req.bits.vpn
    entries(enq_ptr).id := io.req.bits.id
    entries(enq_ptr).wait_id := Mux(to_wait, wait_id, enq_ptr)
    entries(enq_ptr).cf := false.B
    for (i <- 0 until tlbcontiguous) {
      entries(enq_ptr).cfs(i) := false.B
    }
    when (to_mem_out) {
      val index = getBitmapAddr(req_real_ppn)(log2Up(l2tlbParams.blockBytes)-1, log2Up(XLEN/8))
      entries(enq_ptr).cf := bitmapdata(index)(req_real_ppn(log2Up(XLEN)-1, 0))
      val ppnPart = req_real_ppn(log2Up(XLEN)-1, log2Up(8))
      val selectedBits = bitmapdata(index).asTypeOf(Vec(XLEN/8, UInt(8.W)))(ppnPart)
      for (j <- 0 until tlbcontiguous) {
        entries(enq_ptr).cfs(j) := selectedBits(j)
      }
    }
    entries(enq_ptr).hit := to_wait || to_mem_out
