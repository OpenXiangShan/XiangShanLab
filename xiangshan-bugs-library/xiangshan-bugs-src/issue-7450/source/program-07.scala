  private val s2_corruptInfo = VecInit((0 until MaxFetchReqNum).map { reqIdx =>
    val metaCorrupt = checkMetaEcc(
      VecInit(s2_wayLookupEntry(reqIdx).maybeRvcMap.map(rvc => ICacheMetadata(s2_pTag, rvc))),
      s2_wayLookupEntry(reqIdx).metaCodes,
      s2_wayMask(reqIdx),
      eccEnable && s2_reqValid(reqIdx),
      s2_isCrossLine(reqIdx)
    )

    val dataCorrupt = checkDataEcc(
      s2_sramDatas(reqIdx),
      s2_sramCodes(reqIdx),
      eccEnable && s2_reqValid(reqIdx),
      getBankSel(s2_offset(reqIdx), s2_blkEndOffset(reqIdx), s2_isCrossLine(reqIdx)),
      s2_bankSramValid(reqIdx),
      s2_sramHits(reqIdx)
    )
...
      io.toIfu.corrupt(reqIdx)(portIdx) := DataHoldBypass(metaCorrupt(portIdx) || dataCorrupt(portIdx), s2_fire)
...
  io.error.valid           := s2_firstCorruptPortInfo.valid && s2_fire
