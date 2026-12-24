// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:375-384
  val s1_repl_way_en = WireInit(0.U(nWays.W))
  s1_repl_way_en := Mux(
    GatedValidRegNext(s0_fire),
    Mux(
      io.pseudo_error.valid && s1_has_real_tag_eq_way,
      s1_real_tag_match_way,
      Mux(s1_req.miss_fail_cause_evict_btot, s1_req.occupy_way, UIntToOH(io.replace_way.way)
    )),
    RegEnable(s1_repl_way_en, s1_valid)
  )
