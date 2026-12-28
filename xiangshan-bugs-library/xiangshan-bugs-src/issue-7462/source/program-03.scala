// https://github.com/OpenXiangShan/XSCache/blob/5a6ef527d87d05c90dce44ca86815b1c29ee4dd7/src/main/scala/coupledL2/MMIOBridge.scala#L266-L271
  txreq.bits.memAttr := MemAttr(
    allocate = false.B,
    cacheable = false.B,
    device = !isBackTypeMM,
    ewa = if (bufferableNC) (isPageTypeNC || isBackTypeMM) else false.B
  )
