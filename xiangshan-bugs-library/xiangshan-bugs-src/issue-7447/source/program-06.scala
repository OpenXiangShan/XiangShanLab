  val alwaysWriteback = exception || isMMIOReplay
  val troubleMaker = !isPrefetch && !alwaysWriteback
  ...
  cause(C_TM) := (troubleMaker && tlbMiss || specialModeReplay)
