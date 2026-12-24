val retireBaseVec = VecInit((0 until CommitWidth).map(i =>
  retireRobIdxVec(i).isBeforeSlot(robHeadPtr) && retireAllocatedVec(i)))   // relative to deqPtrVec (cycle T)
val retireCount = PopCount(retireVec)
val deqPtrVecNext = deqPtrVec.map(_ + retireCount)
...
retireCarryVec(i) := (retireBaseVec(i) && retireCarryVec(i - 1)) || releaseHit
retireVec(i) := RegNext(retireCarryVec(i), false.B)                        // used in cycle T+1
...
deqReqNumVec = VecInit(deqPtrVec.map(ptr => dataEntries(ptr.value).reqNum.asUInt))  // read with deqPtrVec of T+1
deqPtrVec := deqPtrVecNext
