// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:307-309
  val s1_fullva    = Mux(s1_frm_mabuf,
    PointerMasking.clearTag16(s1_out.vaddr, io.tlb.resp.bits.pmTag16),
    io.tlb.resp.bits.fullva)
