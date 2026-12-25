    when(alloc) {
      valid := true.B
      entry := req
    }.elsewhen(update) {
      entry.update(update_bit_vec = req.bit_vec)
    }
...
  when(s3_tlb_update_valid && s3_update_l1) {
    l1_array(s3_tlb_update_index).is_vaddr := s3_tlb_resp.miss

    when(!s3_tlb_resp.miss) {
      l1_array(s3_tlb_update_index).region := s3_paddr_region
      when(s3_drop) {
        _invalid(l1_array(s3_tlb_update_index), l1_valids(s3_tlb_update_index))
      }
    }
  }
...
  for(i <- 0 until MLP_L1_SIZE) {
    when(RegNext(io.flush)) {
      l1_valids(i) := false.B
    }
  }
