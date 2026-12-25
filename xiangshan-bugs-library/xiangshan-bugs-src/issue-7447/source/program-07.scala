  val shouldWriteback = Mux(
    s4HeadValid,
    s4HeadAlwaysWriteback || s4HeadWritebackDependOnTail && s3ShouldWriteback,
    s3ShouldWriteback
  )
  ...
  val ldoutValid = pipeIn.valid && shouldWriteback && !uop.vecWen && endPipe
  ...
  val useS4HeadReplay = s4HeadValid && s4HeadShouldReplay
  val lqWriteNeedReplay = useS4HeadReplay || causeOrR
