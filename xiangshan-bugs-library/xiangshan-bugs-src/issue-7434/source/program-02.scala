// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:566-569
      // mem -> bitmap
      Bitmap.io.mem.resp.valid := mem_resp_done && mem_resp_from_bitmap
      Bitmap.io.mem.resp.bits.id := DataHoldBypass(mem.d.bits.source, mem.d.valid)
      Bitmap.io.mem.resp.bits.value := DataHoldBypass(refill_data_tmp.asUInt, mem.d.valid)
