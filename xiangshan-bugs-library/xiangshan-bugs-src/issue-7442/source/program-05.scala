  txreq.bits.order := {
    if (needRR) {
      if (endpointOrderNC) {
        OrderEncodings.EndpointOrder
      } else {
        Mux(!isBackTypeMM, OrderEncodings.EndpointOrder, OrderEncodings.RequestOrder)
      }
    } else {
      OrderEncodings.None
    }
  }
  txreq.bits.memAttr := MemAttr(
    allocate = false.B,
    cacheable = false.B,
    device = !isBackTypeMM,
    ewa = if (bufferableNC) (isPageTypeNC || isBackTypeMM) else false.B
  )
