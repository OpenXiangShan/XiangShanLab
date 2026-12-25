  replay_req(i).bits.vaddr := replay_req_vaddr
  replay_req(i).bits.fullva := replay_req_vaddr
  ...
  when (needEnqueue(w) && enq.ready) {
    allocated(enqIndex) := true.B
    uop(enqIndex)       := enq.bits.uop
    uop(enqIndex).exceptionVec.zeroInit()
    ...
    vaddr(enqIndex) := enq.bits.vaddr
  }
