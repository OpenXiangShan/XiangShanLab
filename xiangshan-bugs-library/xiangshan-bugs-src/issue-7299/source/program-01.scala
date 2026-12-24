// src/main/scala/device/AXI4DMAC.scala:95-115
masterBundle.ar.valid := (state_axi === State_axi.sAr)
masterBundle.ar.bits.addr := srcAddrReg(47,0)
...
masterBundle.aw.valid := (state_axi === State_axi.sAw)
masterBundle.aw.bits.addr := dstAddrReg(47,0)
