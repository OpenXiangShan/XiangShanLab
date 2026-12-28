     s2_need_replay_from_rs :=
       s2_tlb_miss ||
       s2_cache_replay && !s2_is_prefetch && !s2_mmio && !s2_exception && !io.dataForwarded ||
       s2_data_invalid && !s2_is_prefetch
     io.rsFeedback.bits.hit := !s2_need_replay_from_rs
