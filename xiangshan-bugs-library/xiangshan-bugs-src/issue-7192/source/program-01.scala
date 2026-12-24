val sieMask = "h222".U & mideleg
val sipMask = "h222".U & mideleg
val sipWMask = "h2".U(XLEN.W) // ssip is writeable in smode
...
MaskedRegMap(Sip, mipReg.asUInt, sipWMask, MaskedRegMap.NoSideEffect, sipMask)
