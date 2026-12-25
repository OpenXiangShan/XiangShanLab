  // mshr: valid when fromMiss.valid
  private val s1_mshrValid = VecInit((0 until MaxFetchReqNum).map { i =>
    checkMshrHitVec(
      fromMiss,
      s1_req(i).vSetIdx,
      s1_pTag,
      VecInit(s1_lineValid(i).map(s1_valid && _)),
      allowCorrupt = true // we also need to update registers when fromMiss.bits.corrupt
    )
  })
...
  private val s1_mshrValidReg              = RegNext(s1_mshrValid)
  private val s1_bankMshrValidReg          = RegNext(s1_bankMshrValid)
  private val s1_mshrDatasReg              = RegNext(s1_mshrDatas)
  private val s1_mshrAlignedMaybeRvcMapReg = RegNext(s1_mshrAlignedMaybeRvcMap)
...
  private val s1_tlException = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
    val reg = Reg(new ExceptionType)
    when(s1_mshrValid(reqIdx).reduce(_ || _)) {
      reg := reg || ExceptionType.fromTileLink(fromMiss.bits.corrupt, fromMiss.bits.denied, canAssert = fromMiss.valid)
    }.elsewhen(s0_fire) {
      reg := ExceptionType.None
    }
    reg
  })
