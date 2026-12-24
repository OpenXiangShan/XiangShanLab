  val matched = completeRetirement || completeTrap && !in.trap.bits.toDebug
  val fired = completeTrap && selected && !in.trap.bits.isInterrupt &&
    in.trap.bits.breakpoint && in.trap.bits.trigger === out.response.status.action
  ...
  out.update.valid := enabled && (matched || fired)
  out.update.bits := count.asUInt
  when(fired) {
    out.update.bits.PENDING := 0.U
  }
  when(matched && count.COUNT.asUInt =/= 0.U) {
    out.update.bits.COUNT := count.COUNT.asUInt - 1.U
    when(count.COUNT.asUInt === 1.U) {
      out.update.bits.PENDING := 1.U
    }
  }
