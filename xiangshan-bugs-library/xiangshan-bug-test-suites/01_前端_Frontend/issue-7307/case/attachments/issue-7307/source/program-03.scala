// src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:173-176
  (0 until PortNumber).foreach { i =>
    val vaddr = Mux(s1_need_itlb(i), s1_req_vaddr(i), s0_req_vaddr(i))
    toITLB(i).valid               := s1_need_itlb(i) || (s0_valid && (if (i == 0) true.B else s0_doubleline))
    toITLB(i).bits                := DontCare
