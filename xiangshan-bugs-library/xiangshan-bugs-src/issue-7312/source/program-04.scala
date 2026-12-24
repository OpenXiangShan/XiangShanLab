// src/main/scala/coupledL2/RequestBuffer.scala:316-330
  val cancel = !Mux1H(chosenQ.io.deq.bits.idOH, buffer.map(e => e.rdy && !prefetchBlockedByMSHR(e.task)))

  chosenQ.io.deq.ready := io.out.ready || cancel
  io.out.valid := chosenQValid && !cancel || io.in.valid && canFlow
  io.out.bits := {
    if (!flow) chosenQ.io.deq.bits.bits.task
    else Mux(chosenQValid, chosenQ.io.deq.bits.bits.task, io.in.bits)
  }

  buffer.zip(chosenQ.io.deq.bits.idOH.asBools).foreach {
    case (e, y) =>
      when(chosenQ.io.deq.fire && y && !cancel) {
        e.valid := false.B
      }
  }
