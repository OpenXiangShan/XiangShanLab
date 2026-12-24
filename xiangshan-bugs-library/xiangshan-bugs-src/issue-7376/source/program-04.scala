// src/main/scala/openncb/logical/NCBOrderAddressCAM.scala:209-214
    private val debugWireQueryHit = regCAM.map(entry => {
        XZBarrier(entry.valid, funcCompare(entry.addr, io.query.addr, entry.mask & io.query.mask))
    })
    debug.QueryResultMultipleHit := PopCount(debugWireQueryHit) > 1.U
    assert(!debug.QueryResultMultipleHit,
        "multiple query result hit")
