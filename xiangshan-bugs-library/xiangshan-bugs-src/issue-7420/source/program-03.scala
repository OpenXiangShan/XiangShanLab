// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:195-197
  io.enq.zipWithIndex.map{
    case (reqPort, index) => reqPort.req.ready := reqSelCanEnq(index) && (!req_valid || cross4KBPageBoundary && cross4KBPageEnq)
  }
