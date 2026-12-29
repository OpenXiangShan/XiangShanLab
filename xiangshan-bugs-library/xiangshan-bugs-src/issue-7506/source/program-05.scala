  val isVecUpdate = s1_out_bits.vstart < current.vstart || !current.vstartEn
  ...
      }.elsewhen (current.robIdx.isSameSlot(s1_out_bits.robIdx)) {
        current.excpVec := ExceptSparseVec.mux2(isVecUpdate, s1_out_bits.excpVec, current.excpVec)
        current.hasExcp := Mux(isVecUpdate, s1_out_bits.hasExcp, current.hasExcp)
        ...
        current.vstart    := Mux(isVecUpdate, s1_out_bits.vstart,     current.vstart)
        current.vstartEn  := Mux(isVecUpdate, s1_out_bits.vstartEn,   current.vstartEn)
