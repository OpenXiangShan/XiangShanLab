// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:170-184
  val dup_vec = state.indices.map(i =>
    dupBitmapPPN(req_real_ppn, entries(i).ppn)
  )
  val dup_req_fire = mem_arb.io.out.fire && dupBitmapPPN(req_real_ppn, mem_arb.io.out.bits.ppn)
  val dup_vec_wait = dup_vec.zip(is_waiting).map{case (d, w) => d && w}
  val dup_wait_resp = io.mem.resp.fire && VecInit(dup_vec_wait)(io.mem.resp.bits.id - (l2tlbParams.llptwsize + 2).U)
  val wait_id = Mux(dup_req_fire, mem_arb.io.chosen, ParallelMux(dup_vec_wait zip entries.map(_.wait_id)))

  val to_wait = Cat(dup_vec_wait).orR || dup_req_fire
  val to_mem_out = dup_wait_resp

  val enq_state_normal = MuxCase(state_addr_check, Seq(
    to_mem_out -> state_mem_out,
    to_wait -> state_mem_waiting
  ))
