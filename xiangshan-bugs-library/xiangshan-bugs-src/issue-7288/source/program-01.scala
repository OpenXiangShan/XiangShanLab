  // VectorDecodeChannel.scala#L252, #L290-L294
  out.uop(i).bits.v0Ren := !instFields.VM
  ...
  out.uop(i).bits.exceptionII := Mux(
    instBundle(IsVecIntInstField),
    false.B,
    vecException,
  )

  // Dispatch.scala#L289-L292, #L378
  for (i <- in.allocPregs.indices) {
    in.allocPregs(i).valid := fromRename(i).valid && fromRename(i).bits.v0Wen
    in.allocPregs(i).bits := fromRename(i).bits.pdestV0
  }
  ...
  allSrcStateV0(i) := v0BusyTable.io.read(i).resp || !fromRename(i).bits.v0Ren
