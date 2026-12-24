// src/main/scala/openncb/logical/NCBTransactionQueue.scala:746-757
    io.downstreamAw.opValid.valid.zipWithIndex.map({ case (valid, i) => {
        (valid, regQueue(i).bits.op, regQueue(i).bits.order)
    }}).foreach({ case (valid, entry, order) => {
        valid := entry.axi.WriteAddress.ready & !order.valid
    }})

    // AXI AR op valid output logic
    io.downstreamAr.opValid.valid.zipWithIndex.map({ case (valid, i) => {
        (valid, regQueue(i).bits.op, regQueue(i).bits.order)
    }}).foreach({ case (valid, entry, order) => {
        valid := entry.axi.ReadAddress.ready & !order.valid
    }})
