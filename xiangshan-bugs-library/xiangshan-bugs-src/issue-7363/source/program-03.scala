// src/main/scala/xiangshan/cache/mmu/TLB.scala:572
    resp(idx).bits.excp(nDups).isHyper := isHyperInst(idx)
