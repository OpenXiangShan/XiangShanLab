  }.elsewhen(valid) {
    when(updateFromFlush && io.fromCtrlBlock.flush.bits.robIdx.isBeforeSlot(robIdx)) {
      valid := true.B
      tval := io.fromCtrlBlock.flush.bits.fullTarget
      robIdx := io.fromCtrlBlock.flush.bits.robIdx
    }.elsewhen(clearFromFlush && io.fromCtrlBlock.flush.bits.robIdx.isBeforeSlot(robIdx) || io.clear) {
      valid := false.B
    }
  }
