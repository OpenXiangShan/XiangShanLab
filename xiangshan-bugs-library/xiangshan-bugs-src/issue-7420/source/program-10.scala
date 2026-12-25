// src/main/scala/xiangshan/mem/lsqueue/LoadQueueRAW.scala:187-194
  for (i <- 0 until LoadQueueRAWSize) {
    val deqNotBlock = Mux(!allAddrCheck, !isBefore(io.stAddrReadySqPtr, uop(i).sqIdx), true.B)
    val needCancel = uop(i).robIdx.needFlush(io.redirect)

    when (allocated(i) && (deqNotBlock || needCancel || olderCommittedVec(i))) {
      allocated(i) := false.B
      freeMaskVec(i) := true.B
    }
  }
