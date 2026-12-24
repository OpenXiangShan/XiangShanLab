// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1040-1047
  when (s1_nc_with_data) {
    // NC returns do not query the TLB; preserve the completed access's exception metadata.
    s1_out.uop.exceptionVec := s1_in.uop.exceptionVec
    s1_out.fullva            := s1_in.fullva
    s1_out.vaNeedExt         := s1_in.vaNeedExt
    s1_out.isHyper           := s1_in.isHyper
    s1_out.gpaddr            := s1_in.gpaddr
    s1_out.isForVSnonLeafPTE := s1_in.isForVSnonLeafPTE
