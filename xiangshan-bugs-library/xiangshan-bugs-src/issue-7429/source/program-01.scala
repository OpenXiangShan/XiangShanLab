  bits.exceptionVec extendFrom mopInfo.exceptionVec
  bits.exceptionVec(illegalInstr) := mopInfo.exceptionVec(illegalInstr) || uopInfo.exceptionII
  bits.exceptionVec(virtualInstr) := uopInfo.exceptionVI
