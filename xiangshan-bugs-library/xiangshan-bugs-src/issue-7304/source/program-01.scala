// src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:1268-1284
  val btot_evict_set_hit = entries.map(e => e.io.req_isBtoT && e.io.req_vaddr.valid && addr_to_dcache_set(e.io.req_vaddr.bits) === io.evict_set) ++
    Seq(miss_req_pipe_reg.evict_set_match(io.evict_set))
  val btot_occupy_ways = entries.map(e => e.io.occupy_way) ++ Seq(miss_req_pipe_reg.req.occupy_way)
  io.btot_ways_for_set := btot_evict_set_hit.zip(btot_occupy_ways).map {
    case (hit, way) => Fill(nWays, hit) & way
  }.reduce(_|_)
...
    val occupy_ways = occupy_set_hits.zip(btot_occupy_ways).map {
      case (hit, way) => Fill(nWays, hit) & way
    }.reduce(_|_)
    io.occupy_fail(i) := PopCount(occupy_ways) > (nWays-2).U
