  val triggerCanRaiseBpExp = !(privState.isModeM && !mstatus.regOut.MIE ||
    medeleg.regOut.EX_BP && privState.isModeHS && !mstatus.sstatus.SIE ||
    medeleg.regOut.EX_BP && hedeleg.regOut.EX_BP && privState.isModeVS && !vsstatus.regOut.SIE)
  ...
  trapTriggerMatcher.in.canRaiseBreakpoint := triggerCanRaiseBpExp   // <-- line 1300: pre-trap source-mode gate
  ...
  // Native triggers also obey reentrancy protection in the handler mode.
  // Trap entry clears that mode's xIE, so action0 is allowed only when the
  // breakpoint goes to a higher privilege. RNMI retains MIE unchanged.
  val handlerCanRaiseBreakpoint = MuxCase(false.B, Seq(
    trapEntryMNEvent.valid -> mstatus.regOut.MIE.asBool,
    trapEntryHSEvent.valid -> !medeleg.regOut.EX_BP.asBool,
    trapEntryVSEvent.valid -> !(medeleg.regOut.EX_BP.asBool && hedeleg.regOut.EX_BP.asBool),
  ))
