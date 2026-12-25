  val skidOccupied = skidBuffer(
    io.lsq.req,
    req,
    false.B,
    "UncacheSkidBuffer",
    !do_uarch_drain
  )
