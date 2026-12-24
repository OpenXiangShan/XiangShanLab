regionTargets(i) := GuardedPcInit(Mux(
  rTable.io.respHit(i) && !regionReadTargetOffset(i).usePcRegion,
  Cat(
    s2_startPc(GuardedVAddrBits - 1),
    rTable.io.respRegion(i),
    regionReadTargetOffset(i).offset.toUInt
  ),
  Cat(targetGetRegion(s2_startPc), regionReadTargetOffset(i).offset.toUInt)
))
