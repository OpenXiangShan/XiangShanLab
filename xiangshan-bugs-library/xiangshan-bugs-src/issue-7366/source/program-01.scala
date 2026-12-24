// src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:405-406
// Todo: summerize all difftest skip condition
csrOut.isPerfCnt := io.out.valid && csrMod.io.out.bits.isPerfCnt && RegEnable(func =/= CSROpType.jmp, false.B, io.in.fire)
