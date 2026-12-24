// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:291-303
      when (writeBack && (!isCrossPage || globalUncache || globalException)) {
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
