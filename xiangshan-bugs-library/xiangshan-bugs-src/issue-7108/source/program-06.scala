// src/main/scala/xiangshan/cache/dcache/loadpipe/LoadPipe.scala:320
  val s1_tl_error = Mux(s1_need_replacement, 0.U.asTypeOf(new TLError()), s1_hit_error) // error reported by exist dcache error bit
