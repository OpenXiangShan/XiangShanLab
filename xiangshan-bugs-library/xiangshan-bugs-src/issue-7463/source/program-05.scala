// src/main/scala/xiangshan/cache/mmu/TLB.scala:337-346
    when (
      (!isitlb && need_gpa_robidx_valid && need_gpa_robidx.needFlush(redirect)) ||
      (isitlb && flush_pipe(i)) || need_clear_need_gpa || need_gpa_count_full || entries.io.multiHit || flush_mmu
    ) {
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
      resp_gpa_refill := false.B
      need_gpa_vpn := 0.U
      need_gpa_robidx_valid := false.B
    }.elsewhen (
