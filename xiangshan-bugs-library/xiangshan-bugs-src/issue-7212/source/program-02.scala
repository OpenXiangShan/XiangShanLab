  // NewStoreUnit.scala:765-773
  val headHasException = headValid && head.hasException.get

  wbData.vaddr := Mux(headValid, head.vaddr, in.vaddr)
  wbData.mask := Mux(headValid, head.mask, in.mask)
  wbData.fullva := Mux(headHasException, head.fullva, in.fullva)
