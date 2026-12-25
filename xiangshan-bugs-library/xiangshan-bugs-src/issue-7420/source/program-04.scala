// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:304-315
      } .elsewhen(writeBack && isCrossPage) {
        bufferState := s_block
      } .otherwise {
        bufferState := s_wb
      }
    }

    is (s_block) {
      when (io.sqControl.toStoreMisalignBuffer.doDeq) {
        bufferState := s_idle
        req_valid := false.B
