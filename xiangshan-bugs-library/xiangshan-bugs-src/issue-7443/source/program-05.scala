  private val s1_tlException = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
    val reg = Reg(new ExceptionType)
    when(s1_mshrValid(reqIdx).reduce(_ || _)) {
      reg := reg || ExceptionType.fromTileLink(fromMiss.bits.corrupt, fromMiss.bits.denied, canAssert = fromMiss.valid)
    }.elsewhen(s0_fire) {
      reg := ExceptionType.None
    }
    reg
  })
