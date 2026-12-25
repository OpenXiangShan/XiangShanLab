  val ptwResp_EntryMatchVec = vpn.zip(v).zip(s2xlate).map{ ... }
  val ptwResp_EntryMatchFirst = firstValidIndex(ptwResp_EntryMatchVec, true.B)
  ...
    enqvalid(i) := io.tlb.req(i).valid && !ptwResp_ReqMatchVec(i) && !entryIsMatchVec(i) && canenq(i)
    ...
    when (enqvalid(i)) {
      ...
      getGpa(enqidx(i)) := io.tlb.req(i).bits.getGpa
      fromHwPrefetch(enqidx(i)) := io.tlb.req(i).bits.fromHwPrefetch
    }
  ...
  when (io.ptw.resp.fire) {
    v.zip(ptwResp_EntryMatchVec).map{ case (vi, mi) => when (mi) { vi := false.B }}
    io.getGpa := getGpa(ptwResp_EntryMatchFirst)
    io.fromHwPrefetch := fromHwPrefetch(ptwResp_EntryMatchFirst)
  }
