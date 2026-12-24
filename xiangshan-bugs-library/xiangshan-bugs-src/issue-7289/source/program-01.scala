  // NewStoreUnit.scala#L439-L443 (StoreUnitS1)
  def alignVWordAddr(addr: UInt) = {
    Cat(addr(addr.getWidth - 1, DCacheVWordOffset), 0.U(DCacheVWordOffset.W))
  }
  toSqAddr.paddr := Mux(isCbo, alignVWordAddr(paddr), paddr)
  toSqAddr.vaddr := Mux(isCbo, alignVWordAddr(vaddr), vaddr)

  // NewStoreQueue.scala#L1144-L1145 (DeqModule)
  // TODO: why not fullVaddr and why don't have gpaddr ?
  io.exceptionInfo.bits.vaddr        := dataEntries.head.vaddr
