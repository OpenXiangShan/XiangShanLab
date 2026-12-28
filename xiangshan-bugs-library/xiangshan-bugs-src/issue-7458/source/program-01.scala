   io.reriError.valid := mem_grant.fire && isStore(entries(mem_grant.bits.source)) &&
     (mem_grant.bits.denied || mem_grant.bits.corrupt)
   io.reriError.bits.errorSource := Mux(mem_grant.bits.denied,
     ErrorSource.addressError, ErrorSource.dataError)
