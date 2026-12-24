// src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala:68-85
nonFixedLatFuPortIndices.foreach { regfilePortIdx =>
  val busyTableShift = nonFixedLatFuBusyTable(regfilePortIdx) >> 1.U
  val inSet = Mux(
    in.fromNonFixedLatFu(regfilePortIdx).valid,
    UIntToOH(in.fromNonFixedLatFu(regfilePortIdx).bits, nonFixedLatTableSize),
    0.U(nonFixedLatTableSize.W)
  )
  nonFixedLatFuBusyTableNext(regfilePortIdx) := busyTableShift | inSet

  val nextNormalFuBlock = Mux(
    in.fromIssueQueueNonFixedLatFu(regfilePortIdx),
    true.B,
    Mux(in.fromNonFixedLatFu(regfilePortIdx).valid, false.B, ctrlBlock(regfilePortIdx).normalFuBlock)
  )
  ctrlBlockNext(regfilePortIdx).normalFuBlock := nextNormalFuBlock
  ctrlBlockNext(regfilePortIdx).nonFixedLatFuBlock :=
    nextNormalFuBlock || nonFixedLatFuBusyTableNext(regfilePortIdx)(nonFixedLatTableSize - 1, exLatency).orR
}
