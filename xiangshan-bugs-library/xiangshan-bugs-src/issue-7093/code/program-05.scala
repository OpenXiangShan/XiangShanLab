// src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:357-361
    when (io.dcache.resp.fire) {
      when (io.dcache.resp.bits.miss) {
        when (io.dcache.resp.bits.replay) {
          state := s_cache_req
        }
