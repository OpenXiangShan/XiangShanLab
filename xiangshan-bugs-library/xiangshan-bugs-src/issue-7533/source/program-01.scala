// TXREQ.scala:57-69 (kunminghu-v2) / 58-70 (kunminghu-v3)
val s2ReturnCredit = pipeStatus_s2.valid && !(pipeStatus_s2.bits.mshrTask && pipeStatus_s2.bits.toTXREQ)
val inflightCnt = PopCount(Cat(pipeStatus_s2_s5.map(s => s.valid && s.bits.mshrTask && s.bits.toTXREQ))) +
  1.U - s2ReturnCredit.asUInt + queueCnt
io.toReqArb.blockMSHRReqEntrance := inflightCnt >= mshrsAll.U

// GrantBuffer.scala:326 (kunminghu-v2 & kunminghu-v3)
io.toReqArb.blockMSHRReqEntrance := noSpaceForMSHRReq || noSpaceWaitSinkEForMSHRReq || noSpaceForMSHRPft.getOrElse(false.B)

// RequestArb.scala:114-118 (kunminghu-v2, with isDefined guards) / 116-119 (kunminghu-v3)
io.mshrTask.ready := !io.fromGrantBuffer.blockMSHRReqEntrance && !s1_needs_replRead && !(mshr_task_s1.valid && !s2_ready) &&
  !io.fromTXDAT.blockMSHRReqEntrance && !io.fromTXRSP.blockMSHRReqEntrance && !io.fromTXREQ.blockMSHRReqEntrance

// MSHRCtl.scala:180-181 (kunminghu-v2: fastArb) / 179-185 (kunminghu-v3: twoLevelArb)
val mshrTaskArb = twoLevelArb(mshrs.map(_.io.tasks.mainpipe), mshrTask, Some("mshr_task"))
io.mshrTask <> mshrTask
