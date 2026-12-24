// src/main/scala/openncb/logical/NCBTransactionQueue.scala:643-675
    regQueue.zipWithIndex.foreach({ case (entry, i) => {
        // free order relation
        val logicOrderHit = VecInit(logicEntryFree.zipWithIndex.map({ case (free, j) => {
            if (i == j) false.B else free && entry.bits.order.index === j.U
        }})).asUInt.orR

        when(logicOrderHit) {
            entry.bits.order.valid  := false.B
        }
    }})
...
    regQueue.zipWithIndex.foreach({ case (entry, i) => {

        when (io.allocate.en & io.allocate.strb(i)) {

            val logicOrderHit   = VecInit(logicEntryFree.zipWithIndex.map({ case (free, j) => {
                if (i == j) false.B else free && logicAllocateOrderOrdinal(j)
            }})).asUInt.orR
...
            entry.bits.order.index  := io.allocate.bits.order.index
            entry.bits.order.valid  := ValidMux(!logicOrderHit, io.allocate.bits.order.valid)
        }
    }})
