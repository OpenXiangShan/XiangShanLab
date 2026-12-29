// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:366-372 (kunminghu-v2)
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:395-401 (kunminghu-v3)
  cache.io.resp.ready := MuxCase(mq_arb.io.in(0).ready || ptw.io.req.ready, Seq(
    (!cache.io.resp.bits.hit && cache.io.resp.bits.isHptwReq) -> hptw.io.req.ready,
    (cache.io.resp.bits.hit && cache.io.resp.bits.isHptwReq) -> hptw_resp_arb.io.in(HptwRespArbCachePort).ready,
    cache.io.resp.bits.hit -> outReady(cache.io.resp.bits.req_info.source, outArbCachePort),
    ((toFsm_toLLPTW || (cache.io.resp.bits.toFsm.l1Hit && !toFsm_toPTW)) && !cache.io.resp.bits.bypassed && llptw.io.in.ready) -> llptw.io.in.ready,
    (cache.io.resp.bits.bypassed || cache.io.resp.bits.isFirst) -> mq_arb.io.in(0).ready
  ))
