// src/main/scala/xiangshan/cache/mmu/TLB.scala:691-693
    val ptw_req = io.ptw.req(idx)
    ptw_req.valid := miss_req_v
    ptw_req.bits.vpn := miss_req_vpn
