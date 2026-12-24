// src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:706-715
  when (io.main_pipe_replay || io.main_pipe_evict_BtoT_way) {
    s_mainpipe_req := false.B
  }
  when (io.main_pipe_replay) {
    evict_BtoT_way := false.B
  } .elsewhen (io.main_pipe_evict_BtoT_way) {
    evict_BtoT_way := true.B
    req.occupy_way := io.main_pipe_next_evict_way
  }
  XSError(req_valid && req.isBtoT && io.main_pipe_evict_BtoT_way, "BtoT request will never evict a way")
