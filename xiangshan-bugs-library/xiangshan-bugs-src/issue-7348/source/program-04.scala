// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:611-648
  // LoadQueueReplay can't backpressure.
  // We think LoadQueueReplay can always enter, as long as it is the same size as VirtualLoadQueue.
  val enqNewRequest = io.enq.map{ case enq =>
    enq.valid && !enq.bits.isLoadReplay
  }
  XSError(!freeList.io.canAllocate.reduce(_ || _) && enqNewRequest.reduce(_ || _), s"LoadQueueReplay Overflow")
  ...
  for ((enq, w) <- io.enq.zipWithIndex) {
    ...
    val offset = PopCount(newEnqueue.take(w))
    val enqIndex = Mux(enq.bits.isLoadReplay, enq.bits.schedIndex, freeList.io.allocateSlot(offset))
    ...
    enq.ready := true.B
    ...
    XSError(
      needEnqueue(w) && enq.ready &&
      allocated(enqIndex) && !enq.bits.isLoadReplay,
      p"LoadQueueReplay: can not accept more load, check: ldu $w, robIdx $debug_robIdx!")

    when (needEnqueue(w) && enq.ready) {
      freeList.io.doAllocate(w) := !enq.bits.isLoadReplay

      //  Allocate new entry
      allocated(enqIndex) := true.B
      scheduled(enqIndex) := false.B
      uop(enqIndex)       := enq.bits.uop
