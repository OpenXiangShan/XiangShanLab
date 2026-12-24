  // NewCSR.scala:1537-1545
  minstret match {
    case m: SmcntrpmfBundle =>
      m.countingEn := (privState.isModeM && !minstretcfg.regOut.MINH) ||
        (privState.isModeHS && !minstretcfg.regOut.SINH)  ||
        (privState.isModeHU && !minstretcfg.regOut.UINH)  ||
        (privState.isModeVS && !minstretcfg.regOut.VSINH) ||
        (privState.isModeVU && !minstretcfg.regOut.VUINH)
    case _ =>
  }
