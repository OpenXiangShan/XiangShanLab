// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:950-988
    is(nc_req_ack) {
      when(ncSlaveAck) {
        when(io.uncacheOutstanding) {
          ncState := nc_idle
        }.otherwise{
          ncState := nc_resp
        }
      }
    }
...
  ncSlaveAck := io.uncache.idResp.valid && io.uncache.idResp.bits.nc
  ncSlaveAckMid := io.uncache.idResp.bits.mid
...
  when (ncDeqTrigger) {
    completed(ncPtr) := true.B
  }
