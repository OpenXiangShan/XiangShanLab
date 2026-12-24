when (mem.d.valid) {
  assert(mem.d.bits.source < MemReqWidth.U)
  refill_data(refill_helper._4) := mem.d.bits.data
}
// refill_data_tmp is the wire fork of refill_data, but one cycle earlier
val refill_data_tmp = WireInit(refill_data)
refill_data_tmp(refill_helper._4) := mem.d.bits.data
