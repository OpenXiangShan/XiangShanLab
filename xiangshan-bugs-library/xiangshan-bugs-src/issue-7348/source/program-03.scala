// src/main/scala/xiangshan/mem/lsqueue/FreeList.scala:112-128
  for (i <- 0 until allocWidth) {
    val offset = PopCount(io.allocateReq.take(i))

    if (enablePreAlloc) {
      val deqPtr = headPtr + numAllocate + offset
      io.canAllocate(i) := RegEnable(isBefore(deqPtr, tailPtr), enablePreAlloc.B)
      io.allocateSlot(i) := RegEnable(freeList(deqPtr.value), enablePreAlloc.B)
    } else {
      ...
    }
  }
  headPtrNext := headPtr + numAllocate
  headPtr := Mux(doAllocate, headPtrNext, headPtr)
