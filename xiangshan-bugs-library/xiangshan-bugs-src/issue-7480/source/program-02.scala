// src/main/scala/xiangshan/cache/mmu/TLB.scala:377-380
    when (req_out_v(i) && hasGpf(i) && resp_gpa_refill && need_gpa_req_match){
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
    }
