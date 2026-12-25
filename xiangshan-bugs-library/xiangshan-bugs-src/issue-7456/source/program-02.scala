// src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:615-645
    val wakeup_req_delay_valid = OneCycleValid(io.bitmap_wakeup.get.fire, flush)
    val wakeup_req_delay = RegEnable(io.bitmap_wakeup.get.bits, io.bitmap_wakeup.get.fire)

    io.bitmap_wakeup.get.ready := !(io.bitmap_wakeup.get.valid && io.refill.valid)

    val wakeup_ridx = genPtwL0SetIdx(wakeup_vpn_search)
    when (io.bitmap_wakeup.get.fire) {
      l0.io.r.req.valid := true.B
      l0.io.r.req.bits.apply(setIdx = wakeup_ridx)
    }
    val wakeup_vVec_req = getl0vSet(wakeup_vpn_search)
    val wakeup_hVec_req = getl0hSet(wakeup_vpn_search)

    // delay one cycle after sram read
    val wakeup_delay_vpn = wakeup_req_delay.tag
    val wakeup_delay_h = Mux(wakeup_req_delay.s2xlate === allStage, onlyStage1, wakeup_req_delay.s2xlate)
    val wakeup_data_resp = DataHoldBypass(l0.io.r.resp.data, wakeup_req_delay_valid)
    val wakeup_vVec_delay = RegEnable(wakeup_vVec_req, io.bitmap_wakeup.get.fire)
    val wakeup_hVec_delay = RegEnable(wakeup_hVec_req, io.bitmap_wakeup.get.fire)
    val wakeup_hitVec_delay = VecInit(wakeup_data_resp.zip(wakeup_vVec_delay.asBools).zip(wakeup_hVec_delay).map { case ((wayData, v), h) =>
      wayData.entries.hit(wakeup_delay_vpn, io.csr_dup(0).satp.asid, io.csr_dup(0).vsatp.asid, io.csr_dup(0).hgatp.vmid, s2xlate = wakeup_delay_h) && v && (wakeup_delay_h === h)})

    val wakeup_req_valid = OneCycleValid(wakeup_req_delay_valid, flush)
    val wakeup_req = RegEnable(wakeup_req_delay, wakeup_req_delay_valid)
    val wakeup_hitVec = RegEnable(wakeup_hitVec_delay, wakeup_req_delay_valid)
    val wakeup_setindex = wakeup_req.setIndex
    val wakeup_way_info = wakeup_req.way_info

    when (wakeup_req_valid && wakeup_hitVec(OHToUInt(wakeup_way_info))) {
      l0BitmapReg(wakeup_setindex)(OHToUInt(wakeup_way_info))(wakeup_req.pte_index) := wakeup_req.check_success
    }
