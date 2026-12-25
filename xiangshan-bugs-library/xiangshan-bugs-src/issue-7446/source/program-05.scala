  val kill = !pipeIn.valid || io.kill ||
             robIdx.needFlush(redirect) || robIdx.needFlush(redirectNext) ||
             (robIdx.needFlush(redirectNextNext) && isUnalignTail)
  ...
  io.swInstrPrefetch.valid := pipeIn.valid && isSwInstrPrefetch
  io.swInstrPrefetch.bits.vaddr := vaddr
