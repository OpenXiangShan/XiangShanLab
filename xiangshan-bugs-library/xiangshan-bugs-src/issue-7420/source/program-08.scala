// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:526-532
    when (io.storeAddrIn(i).fire &&
          io.storeAddrIn(i).bits.updateAddrValid &&
          !io.storeAddrIn(i).bits.miss) {
      addrvalid(stWbIndex) := true.B
      nc(stWbIndex) := io.storeAddrIn(i).bits.nc

    }
