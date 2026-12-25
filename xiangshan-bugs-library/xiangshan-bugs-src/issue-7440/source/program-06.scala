  allMshr.foreach(mshr => mshr.io.finish := lastFireNext && idNext === mshr.id.U)
...
  private val respValid = mshrValid && lastFireNext
  private val writeSramValid = respValid && !corruptReg && !io.flush && !io.fencei
...
  io.metaWrite.req.valid := writeSramValid
  io.dataWrite.req.valid := writeSramValid

  io.resp.valid            := respValid
