// Select translation stages from virtual mode and the VS/G-stage page-table modes
def getS2xlate(isVirt: Bool, vsatpMode: UInt, hgatpMode: UInt): UInt = {
    MuxCase(noS2xlate, Seq(
      !isVirt -> noS2xlate,
      (vsatpMode =/= 0.U && hgatpMode =/= 0.U) -> allStage,
      (vsatpMode === 0.U) -> onlyStage2,      // ← BUG: does not exclude hgatpMode === 0 (Bare)
      (hgatpMode === 0.U) -> onlyStage1
    ))
}
