// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:536-554
  val s2_misalign_cango = Mux(
    s2_in.isvec,
    !s2_mis_align || s2_misalignNeedReplay || s2_exception,
    !s2_misalignNeedReplay && (!s2_mis_align || s2_exception)
  )
...
  val s2_updateAddrValid = !s2_mis_align && (!s2_frm_mabuf || s2_out.isFinalSplit) || s2_exception
  io.lsq_replenish.updateAddrValid := s2_updateAddrValid && (s2_in.isvec || !s2_misalignNeedReplay)
  io.lsq_replenish.isvec := s2_out.isvec || s2_frm_mab_vec
