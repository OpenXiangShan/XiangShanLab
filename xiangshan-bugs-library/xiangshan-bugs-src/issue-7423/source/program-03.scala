// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:344-354
  val readyDeqVec = WireInit(VecInit((0 until EnsbufferWidth).map(i =>
    allocated(deqPtrExt(i).value) && completed(deqPtrExt(i).value)
  )))
  for (i <- 0 until EnsbufferWidth) {
    val ptr = deqPtrExt(i).value
    when(readyDeqVec.take(i + 1).reduce(_ && _)) {
      sqDeqCnt := (i + 1).U
      allocated(ptr) := false.B
      completed(ptr) := false.B
    }
  }
