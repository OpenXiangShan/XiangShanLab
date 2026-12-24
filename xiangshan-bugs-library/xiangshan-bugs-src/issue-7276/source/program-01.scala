  // NewStoreUnit.scala (StoreUnitS1)
  val triggerAction = storeTrigger.io.toLoadStore.triggerAction
  val bp = TriggerAction.isBreakpoint(triggerAction)
  ...
  // pointer-masked address from the TLB, reported in tval on a store fault
  stageInfo.fullva := fullva

  // Debug.scala (BaseTrigger)
  val triggerFireOH = PriorityEncoderOH(triggerFireVec)
  val triggerVaddr  = Mux(triggerFireVec.asUInt.orR, PriorityMux(triggerFireOH, VecInit(tdataVec.map(_.tdata2))).asUInt, 0.U(VAddrBits.W))
