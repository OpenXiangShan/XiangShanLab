  private val s1_icacheMeta = WireDefault(s1_icacheMetaIn)
  s1_icacheMeta.zipWithIndex.foreach { case (meta, i) =>
    meta.exception := s1_icacheMetaIn(i).exception || ExceptionType.fromEcc(
      io.fromICache.corrupt(i).reduce(_ || _), // FIXME: how to distinguish between Ecc failures in different cachelines
      s1_valid
    )
  }
...
  private val s1_instrCount = MuxCase(
    s1_specInstrCount,
    Seq(
      s1_exception(0)    -> 1.U((log2Ceil(FetchBlockInstNum) + 1).W),
      s1_invalidTaken(0) -> s1_firstInstrCount,
      s1_exception(1)    -> (s1_firstInstrCount +& 1.U)
    )
  )
...
  private val s1_icacheExceptionIdx = Mux(
    s1_icacheMeta(0).exception.hasException,
    s1_alignShiftInstrNum,
    s1_alignShiftInstrNum +& s1_firstInstrCount
  )
