// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:430-438
  val IssuePtrMoveStride = 4
  ...
  val addrReadyLookupVec = (0 until IssuePtrMoveStride).map(addrReadyPtrExt + _.U)
  ...
  val nextAddrReadyPtr = addrReadyPtrExt + PriorityEncoder(VecInit(addrReadyLookup.map(!_) :+ true.B))
  addrReadyPtrExt := nextAddrReadyPtr
