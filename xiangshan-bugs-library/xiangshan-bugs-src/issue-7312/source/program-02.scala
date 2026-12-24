// src/main/scala/coupledL2/RequestBuffer.scala:253-266
  issueArb.io.in zip buffer foreach {
    case(in, e) =>
      in.valid := e.valid && e.rdy && !prefetchBlockedByMSHR(e.task)
      in.bits  := e
  }
...
  chosenQ.io.enq.valid := issueArb.io.out.valid
  chosenQ.io.enq.bits.bits := issueArb.io.out.bits
  chosenQ.io.enq.bits.idOH := issueArb.io.chosenOH
  issueArb.io.out.ready := chosenQ.io.enq.ready
