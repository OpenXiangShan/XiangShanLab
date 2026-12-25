// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:493-504
  s2_out        := s2_in
  s2_out.af     := s2_out.uop.exceptionVec(storeAccessFault)
  s2_out.mmio   := s2_mmio && !s2_exception
  s2_out.memBackTypeMM := s2_memBackTypeMM
  s2_out.uop.exceptionVec(storeAccessFault) := (s2_in.uop.exceptionVec(storeAccessFault) ||
                                                s2_pmp.st ||
                                                s2_pmp.ld && s2_isCbo_noZero || // cmo need read permission but produce store exception
                                                (s2_in.isvec && s2_actually_uncache) ||
                                                s2_actually_all_mmio && (s2_in.isMisalign || s2_in.isFrmMisAlignBuf) ||
                                                s2_actually_mmio && s2_isCbo
                                                ) && s2_vecActive
  s2_out.uop.exceptionVec(storeAddrMisaligned) := s2_actually_pbmt_nc && !s2_in.isvec && (s2_in.isMisalign || s2_in.isFrmMisAlignBuf) && !s2_un_misalign_exception
