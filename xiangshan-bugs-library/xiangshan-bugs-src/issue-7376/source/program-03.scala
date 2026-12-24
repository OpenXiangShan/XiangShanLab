// src/main/scala/openncb/logical/NCBOrderAddressCAM.scala:119-165
    def funcCompare(a: UInt, b: UInt, mask: UInt) = {

        require(a.isWidthKnown && b.isWidthKnown && mask.isWidthKnown)
        require(a.getWidth == b.getWidth)

        val wireUpperA  = a.head(a.getWidth - mask.getWidth)
        val wireUpperB  = b.head(b.getWidth - mask.getWidth)

        val logicLowerA = a(mask.getWidth - 1, 0) & mask
        val logicLowerB = b(mask.getWidth - 1, 0) & mask

        (wireUpperA === wireUpperB) && (logicLowerA === logicLowerB)
    }
...
        when (io.allocate.en) {
            when (io.allocate.strb(i)) {
                entry.valid := true.B
                entry.mask  := io.allocate.mask
                entry.addr  := io.allocate.addr

            }.elsewhen (funcCompare(entry.addr, io.allocate.addr, entry.mask & io.allocate.mask)) {
                entry.valid := false.B
            }
        }
...
    val logicCAMHit = regCAM.map(entry => {
        ValidMux(entry.valid,
            funcCompare(entry.addr, io.query.addr, entry.mask & io.query.mask))
    })

    io.query.resultValid    := VecInit(logicCAMHit).asUInt.orR
    io.query.resultIndex    := ParallelMux(logicCAMHit.zipWithIndex.map({ case(entry, i) => {
        (entry, i.U(paramNCB.outstandingIndexWidth.W))
    }}))
