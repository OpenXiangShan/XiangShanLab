  override def genTable(op: VecInstPattern): BitPat = {
    op match {
      case _: VecMemWhole => y
      case _: VecConfigInstPattern | _: ScaMultUopInstPattern => dc
      case _ => n
    }
  }
