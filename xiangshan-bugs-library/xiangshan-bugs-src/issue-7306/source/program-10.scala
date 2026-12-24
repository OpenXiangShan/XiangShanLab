// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:632
    val enqIndex = Mux(enq.bits.isLoadReplay, enq.bits.schedIndex, freeList.io.allocateSlot(offset))
