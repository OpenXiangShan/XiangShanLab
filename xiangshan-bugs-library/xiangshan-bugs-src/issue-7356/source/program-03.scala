// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:311-325
    is (s_block) {
      when (io.sqControl.toStoreMisalignBuffer.doDeq) {
        bufferState := s_idle
        req_valid := false.B
        curPtr := 0.U
        unSentStores := 0.U
        unWriteStores := 0.U
        globalException := false.B
        globalUncache := false.B
        isCrossPage := false.B

        globalMMIO := false.B
        globalNC   := false.B
        globalMemBackTypeMM := false.B
      }
    }
