// src/main/scala/xiangshan/frontend/IFU.scala:1057-1084
  when(f3_req_is_mmio) {
...
    io.toIbuffer.bits.exceptionType(0) := mmio_exception
    // exception can happens in next page only when resend
    io.toIbuffer.bits.crossPageIPFFix(0) := mmio_has_resend && ExceptionType.hasException(mmio_exception)
    io.toIbuffer.bits.illegalInstr(0)    := mmioRVCExpander.io.ill

    io.toIbuffer.bits.enqEnable := f3_mmio_range.asUInt
...
  }
