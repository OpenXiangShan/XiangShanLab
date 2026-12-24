   private val isFetchBkpt = isBpExcp && (TriggerAction.isFetch(in.trigger) || in.trigger === TriggerAction.Ebreak)
   private val isMemBkpt   = isBpExcp && TriggerAction.isMem(in.trigger)
   private val tvalFillPc       = (isFetchExcp || isFetchGuestExcp) && !fetchCrossPage || isFetchBkpt
   private val tvalFillMemVaddr = isMemExcp || isMemBkpt
