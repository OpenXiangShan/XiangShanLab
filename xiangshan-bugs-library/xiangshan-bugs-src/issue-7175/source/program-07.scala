def getS2xlate(isVirt: Bool, vsatpMode: UInt, hgatpMode: UInt): UInt = {
    MuxCase(noS2xlate, Seq(
      !isVirt -> noS2xlate,
      (vsatpMode =/= 0.U && hgatpMode =/= 0.U) -> allStage,
      (vsatpMode === 0.U && hgatpMode =/= 0.U) -> onlyStage2,  // onlyStage2 only when hgatp enabled
      (vsatpMode === 0.U && hgatpMode === 0.U) -> noS2xlate,   // both Bare → physical address
      (hgatpMode === 0.U && vsatpMode =/= 0.U) -> onlyStage1
    ))
}
