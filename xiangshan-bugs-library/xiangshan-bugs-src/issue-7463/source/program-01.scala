// src/main/scala/xiangshan/cache/mmu/TLB.scala:351-359
      when(canGetGpa(i)) {
        maybe_need_gpa_not_allow_refill := true.B
        need_gpa_wire := true.B
        need_gpa := true.B
        need_gpa_vpn := get_pn(req_out(i).vaddr)
        need_gpa_s2xlate := req_out_s2xlate(i)
        resp_gpa_refill := false.B
        need_gpa_robidx := req_out(i).debug.robIdx
        need_gpa_robidx_valid := true.B
