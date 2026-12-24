// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1387
  val s2_safe_writeback = s2_real_exception || s2_safe_wakeup || s2_vp_match_fail
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1658
  s3_out.valid                := s3_valid && s3_safe_writeback && !toMisalignBufferValid
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1731-1733
  val s3_late_writeback_error = s3_safe_writeback && s3_vecActive && !s3_in.isPrefetch &&
    s3_uses_dcache && !s3_mis_align && (s3_hw_err || io.dcache.resp.bits.tl_error_delayed.asUInt.orR)
  s3_fast_rep := RegNext(s2_fast_rep) && !s3_late_writeback_error
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1851
  io.fast_rep_out.valid := s3_valid && s3_fast_rep
