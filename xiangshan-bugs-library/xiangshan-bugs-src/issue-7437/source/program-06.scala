  val pf = tlbHit && tlbResp.bits.excp.head.pf.ld
  val af = tlbHit && tlbResp.bits.excp.head.af.ld
  val gpf = tlbHit && tlbResp.bits.excp.head.gpf.ld
  val tlbException = pf || af || gpf

  val killDCache = kill || tlbMiss || tlbException || specialModeReplay
