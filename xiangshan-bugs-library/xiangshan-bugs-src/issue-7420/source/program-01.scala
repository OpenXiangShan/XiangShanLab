// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:184-187
  val s0_rs_cross16Bytes = s0_addr_Up_low(4) =/= s0_addr_low(4)
  val s0_misalignWith16Byte = !s0_rs_cross16Bytes && !s0_addr_aligned && !s0_use_flow_prf
  val s0_misalignNeedReplay = s0_rs_cross16Bytes && (!(s0_uop.sqIdx === io.sqCommitPtr ||
    s0_uop.robIdx === io.sqCommitRobIdx && s0_uop.uopIdx === io.sqCommitUopIdx) || !s0_vecIsFirstActiveElement && s0_use_flow_vec)
