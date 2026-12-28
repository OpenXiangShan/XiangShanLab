// src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:296-310
      when(!entry.fof || vstart === 0.U){
        // For fof loads, if element 0 raises an exception, vl is not modified, and the trap is taken.
        entry.vstart       := vstart
        entry.exceptionVec := ExceptionNO.selectByFu(selExceptionVec, fuCfg)
        entry.uop.trigger     := selPort(0).trigger
        entry.vaddr        := vaddr
        entry.vaNeedExt    := selPort(0).vaNeedExt
        entry.gpaddr       := gpaddr
        entry.isForVSnonLeafPTE := selPort(0).isForVSnonLeafPTE
        when(entry.fof) {
          entry.vl         := entry.originVl
        }
      }.otherwise{
        entry.vl           := Mux(entry.vl < vstart, entry.vl, vstart)
      }
