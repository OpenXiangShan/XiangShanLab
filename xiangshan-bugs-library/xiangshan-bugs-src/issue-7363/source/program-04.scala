// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1022-1028
  s1_out                   := s1_in
  s1_out.vaddr             := s1_vaddr
  s1_out.fullva            := Mux(s1_in.isFastReplay,
    RegEnable(io.fast_rep_in.bits.fullva, s0_sel_src.fast_rep),
    Mux(s1_in.isFrmMisAlignBuf, PointerMasking.clearTag16(s1_in.vaddr, io.tlb.resp.bits.pmTag16 && !s1_in.tlbNoQuery), io.tlb.resp.bits.fullva))
  s1_out.vaNeedExt         := io.tlb.resp.bits.excp(0).vaNeedExt
  s1_out.isHyper           := io.tlb.resp.bits.excp(0).isHyper
