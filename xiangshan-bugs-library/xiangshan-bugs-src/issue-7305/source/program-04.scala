// src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala:1717-1719
  when (bus.a.fire) {
    assert(PmemRanges.map(_.cover(bus.a.bits.address)).reduce(_ || _))
  }
