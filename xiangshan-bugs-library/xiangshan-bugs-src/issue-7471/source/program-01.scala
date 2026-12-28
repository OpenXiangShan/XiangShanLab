  // Ifu.scala:595-598
  io.toIBuffer.bits.instrEndOffset.zipWithIndex.foreach { case (a, i) =>
    a.predTaken := s2_expandedInstrVec(i).isPredTaken && !s2_useUncacheFetch
    a.offset    := s2_endOffsetVec(i)
  }
