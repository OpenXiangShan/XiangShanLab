val isPerfCntRaw = csrMod.io.out.bits.isPerfCnt && RegEnable(func =/= CSROpType.jmp, false.B, io.in.fire)
csrOut.isPerfCnt := io.out.valid && Mux(isXRetReg, false.B, DelayNWithValid(isPerfCntRaw, csrModOutValid, 3)._2)
