// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1256-1265
  val s2_tlb_unrelated_exceps = s2_in.uop.exceptionVec(breakPoint)
  when (!s2_in.delayedLoadError && (s2_prf || s2_in.tlbMiss && !s2_tlb_unrelated_exceps)) {
    s2_exception_vec := 0.U.asTypeOf(s2_exception_vec.cloneType)
    s2_isMisalign := false.B
  }
  when (s2_nc_with_data) {
    s2_exception_vec := s2_in.uop.exceptionVec
  }
  val s2_exception = s2_vecActive &&
                    (s2_trigger_debug_mode || ExceptionNO.selectByFu(s2_exception_vec, LduCfg).asUInt.orR)
