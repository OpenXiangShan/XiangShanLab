// src/main/scala/xiangshan/backend/rob/Rob.scala:867-868
  io.lsq.pendingPtr := RegNext(deqPtr)
  io.lsq.pendingPtrNext := RegNext(deqPtrVec_next.head)
