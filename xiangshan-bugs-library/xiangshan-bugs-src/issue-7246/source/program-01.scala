  for(idx <- 0 until TriggerNum) {
    val tdata1Pre = Wire(new Tdata1Bundle)
    val mcontrol6Pre = Wire(new Mcontrol6)
    tdata1Pre := (if (idx > 0) tdata1RegVec(idx - 1) else tdata1RegVec(idx)).rdata.asUInt
    mcontrol6Pre := tdata1Pre.DATA.asUInt
    val canWriteDmode = WireInit(false.B)
    canWriteDmode := (if (idx > 0) (Mux(tdata1Pre.isMcontrol6 && mcontrol6Pre.CHAIN.asBool, tdata1Pre.DMODE.asBool, true.B)) && debugMode else debugMode).asBool

    val tdata1Next = Wire(new Tdata1Bundle)
    tdata1Next := (if (idx < TriggerNum - 1) tdata1RegVec(idx + 1) else tdata1RegVec(idx)).rdata.asUInt
    val dmodeNextTrigger = WireInit(false.B)
    dmodeNextTrigger := (if (idx < TriggerNum - 1) tdata1Next.TYPE.isLegal && tdata1Next.DMODE.asBool else false.B)
