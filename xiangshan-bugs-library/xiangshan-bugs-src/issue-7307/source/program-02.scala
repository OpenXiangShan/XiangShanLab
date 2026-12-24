// src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:113-116
  private val s0_can_go = s1_ready && toITLB(0).ready && toITLB(1).ready && toMeta.ready
  io.req.ready := s0_can_go

  s0_fire := s0_valid && s0_can_go && !s0_flush
