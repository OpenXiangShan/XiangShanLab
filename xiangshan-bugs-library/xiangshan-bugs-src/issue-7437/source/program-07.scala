  val pmpUnaccessable = (pmp.ld || pmp.instr && LSUOpType.isHlvx(uop.fuOpType)) && tlbHit
  ...
  io.dcacheKill := kill || exception || isUncache || isUncacheReplay ||
    specialModeReplay
  ...
  io.prefetchTrain.valid := pipeIn.valid && tlbHit && !exception && !isUncache && !isUncacheReplay &&
    in.isFirstIssue() && !isVector
