// src/main/scala/xiangshan/cache/mmu/TLB.scala:69
  val flush_mmu = sfence.valid || csr.satp.changed || csr.vsatp.changed || csr.hgatp.changed || csr.priv.virt_changed
