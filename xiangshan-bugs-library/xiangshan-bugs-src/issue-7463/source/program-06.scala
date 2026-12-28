// src/main/scala/xiangshan/cache/mmu/TLB.scala:267
  val refill = ptw.resp.fire && !(ptw.resp.bits.getGpa) && !need_gpa && !maybe_need_gpa_not_allow_refill && !flush_mmu
