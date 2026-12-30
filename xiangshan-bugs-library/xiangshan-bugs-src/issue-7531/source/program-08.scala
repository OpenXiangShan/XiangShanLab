    io.toUncacheBuffer.req.bits.data := Mux(headDataEntry.vaddr(3), outData.head(VLEN - 1, 64), outData.head(63,0))
    io.toUncacheBuffer.req.bits.mask := Mux(headDataEntry.vaddr(3), outMask.head(VLENB - 1 , 8), outMask.head(7,0))
