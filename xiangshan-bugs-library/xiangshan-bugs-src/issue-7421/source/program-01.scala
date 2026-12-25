   // src/main/scala/xiangshan/cache/dcache/Uncache.scala:258-264
   val skidOccupied = skidBuffer(
     io.lsq.req,
     req,
     false.B,
     "UncacheSkidBuffer",
     !(io.flush.valid || do_uarch_drain)   // <-- blocks io.lsq.req.ready while io.flush.valid is true!
   )
