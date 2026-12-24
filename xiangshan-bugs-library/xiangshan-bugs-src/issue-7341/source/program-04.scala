// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1499-1505
  for (i <- 0 until StoreQueueSize) {
    needCancel(i) := allocated(i) && !committed(i) && uop(i).robIdx.needFlush(io.brqRedirect)
    when (needCancel(i)) {
      allocated(i) := false.B
      completed(i) := false.B
    }
  }
