val highEq = highBitsEq()
val lowMatch = tdataVec.map(tdata => UIntToOH(tdata.tdata2(lowBitWidth-1, 0)) & mask)
val lowEq  = VecInit(lowMatch.map(lm => lm.orR))
val hitVecVectorStride = VecInit(highEq.zip(lowEq).map{case(hi, lo) => hi && lo})
