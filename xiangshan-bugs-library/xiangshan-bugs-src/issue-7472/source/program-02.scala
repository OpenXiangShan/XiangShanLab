  // Ifu.scala:714-717 (under when(s2_useUncacheFetch))
  io.toIBuffer.bits.exceptionType := s2_icacheMeta(0).exception || uncacheException || uncacheRvcException
  // execption can happen in next page only when cross page.
  io.toIBuffer.bits.exceptionCrossPage :=
    s2_prevEndIsHalfRviInfo.valid && (s2_icacheMeta(0).exception.hasException || uncacheException.hasException)
