// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:436-439
  val s1_toMisalignBufferValid = s1_valid && !s1_in.isHWPrefetch &&
    !s1_frm_mabuf && !s1_isCbo && s1_in.isMisalign && !s1_in.misalignWith16Byte &&
    GatedValidRegNext(io.csrCtrl.hd_misalign_st_enable)
  io.misalign_enq.req.valid := s1_toMisalignBufferValid && !s1_misalignNeedReplay
