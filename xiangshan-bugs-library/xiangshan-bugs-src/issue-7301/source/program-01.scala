val s3_kill = RegEnable(io.lsu.s2_kill, s2_fire)

resp.bits.error_delayed := ((s3_uec && !s3_clean_data_uec) || s3_flag_error) && (s3_hit || s3_tag_error) && s3_valid
resp.bits.ecc_replay_delayed := (s3_ce || s3_clean_data_uec) && s3_valid
resp.bits.tl_error_delayed.tl_denied := s3_tl_error.tl_denied & s3_valid
resp.bits.tl_error_delayed.tl_corrupt := s3_tl_error.tl_corrupt & s3_valid
...
io.replace_access.valid := s3_valid && s3_hit && !s3_kill
