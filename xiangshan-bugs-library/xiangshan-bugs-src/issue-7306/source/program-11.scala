// src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:694-698
      when (replayInfo.cause(LoadReplayCauses.C_TM)) {
        blocking(enqIndex) := replayInfo.tlb_wait_rob || !replayInfo.tlb_full &&
          !(io.tlb_hint.resp.valid && (io.tlb_hint.resp.bits.id === replayInfo.tlb_id || io.tlb_hint.resp.bits.replay_all))
        tlbHintId(enqIndex) := replayInfo.tlb_id
      }
