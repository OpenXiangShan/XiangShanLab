// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:515-525
  io.misalign_enq.revoke := s2_exception || RegNext(s1_tlb_miss)
  val s2_misalignNeedReplay = RegEnable(s1_toMisalignBufferValid && (!io.misalign_enq.req.ready || s1_misalignNeedReplay), false.B, s1_fire)
  val s2_misalignBufferNack = !io.misalign_enq.revoke && s2_misalignNeedReplay
...
  io.feedback_slow.valid := GatedValidRegNext(feedback_slow_valid)
  io.feedback_slow.bits  := RegEnable(s1_feedback.bits, feedback_slow_valid)
  io.feedback_slow.bits.hit  := RegEnable(s1_feedback.bits.hit, feedback_slow_valid) && !s2_misalignNeedReplay
