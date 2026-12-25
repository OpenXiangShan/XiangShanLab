// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:206-214
    when (to_mem_out) {
      val index = getBitmapAddr(req_real_ppn)(log2Up(l2tlbParams.blockBytes)-1, log2Up(XLEN/8))
      entries(enq_ptr).cf := bitmapdata(index)(req_real_ppn(log2Up(XLEN)-1, 0))
      val ppnPart = req_real_ppn(log2Up(XLEN)-1, log2Up(8))
      val selectedBits = bitmapdata(index).asTypeOf(Vec(XLEN/8, UInt(8.W)))(ppnPart)
      for (j <- 0 until tlbcontiguous) {
        entries(enq_ptr).cfs(j) := selectedBits(j)
      }
    }
