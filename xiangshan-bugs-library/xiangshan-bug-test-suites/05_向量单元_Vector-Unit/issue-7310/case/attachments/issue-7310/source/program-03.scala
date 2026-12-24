// src/main/scala/xiangshan/cache/mmu/TLB.scala:331-380
    val need_gpa_req_match = need_gpa_vpn === get_pn(req_out(i).vaddr) && need_gpa_s2xlate === req_out_s2xlate(i)
    val isitlb = TlbCmd.isExec(req_out(i).cmd)
...
    when (
      (!isitlb && need_gpa_robidx_valid && need_gpa_robidx.needFlush(redirect)) ||
      (isitlb && flush_pipe(i)) || need_clear_need_gpa || need_gpa_count_full || entries.io.multiHit
    ) {
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
      resp_gpa_refill := false.B
      need_gpa_vpn := 0.U
      need_gpa_robidx_valid := false.B
    }.elsewhen (
...
    }.elsewhen (ptw.resp.fire && need_gpa &&
      need_gpa_s2xlate === ptw.resp.bits.s2xlate &&
      need_gpa_vpn === ptw.resp.bits.getVpn(need_gpa_vpn)) {
      resp_gpa_gvpn := Mux(ptw.resp.bits.s2xlate === onlyStage2, ptw.resp.bits.s2.entry.tag, ptw.resp.bits.s1.genGVPN(need_gpa_vpn))
      resp_s1_level := ptw.resp.bits.s1.entry.level.get
      resp_s1_isLeaf := ptw.resp.bits.s1.isLeaf()
      resp_s1_isFakePte := ptw.resp.bits.s1.isFakePte()
      resp_gpa_refill := true.B
    }

    when (req_out_v(i) && hasGpf(i) && resp_gpa_refill && need_gpa_req_match){
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
    }
