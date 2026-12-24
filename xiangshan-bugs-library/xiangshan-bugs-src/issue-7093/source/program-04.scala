// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:479-485
  val s2_can_go_to_s3 = (s2_sc || s2_req.replace || s2_req.probe ||
    Mux(
      s2_req.miss,
      io.refill_info.valid && !s2_replace_block,
      (s2_req.isStore || s2_req.isAMO) && s2_hit
    )
  ) && s3_ready
