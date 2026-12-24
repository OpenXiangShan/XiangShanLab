  // NewLoadUnit.scala:1431, 1442-1460
  val vaddr = Mux(s4HeadValid, s4HeadVAddr, in.vaddr)
  ...
  val exceptionFullva = Mux(s4HeadValid && s4HeadHasException, s4Head.fullva, in.fullva)
