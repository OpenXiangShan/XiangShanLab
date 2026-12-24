// src/main/scala/xiangshan/frontend/NewFtq.scala:1360-1363
  XSError(
    io.toBpu.redirect.valid && isBefore(io.toBpu.redirect.bits.ftqIdx, commPtr),
    "Ftq received a redirect after its commit, check backend or replay"
  )
