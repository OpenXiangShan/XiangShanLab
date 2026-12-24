// src/main/scala/xiangshan/backend/fu/wrapper/VFDivWrapper.scala:85-89
// The divider has no latency output. Reserve the non-fixed-latency WB
// entry conservatively when the request is accepted; the result wakeup
// below releases dependent vector operations at the actual completion.
outFuLat.valid := divInFire
outFuLat.bits := ((1 << WbFuBusyTable.NonFixedLatencyWidth) - 1).U
