// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:511-523
  when (io.refill.valid) {
    bitmapcache.io.w.apply(
      valid = true.B,
      setIdx = bcRefillIdx,
      data = bcWdata,
      waymask = bcVictimWayOH
    )
    bitmapReplace.access(bcRefillIdx, bcVictimWay)
    bcv := bcv | bcRfvOH
  }
  when (bitmap_cache_clear === 1.U) {
    bcv := 0.U
  }
