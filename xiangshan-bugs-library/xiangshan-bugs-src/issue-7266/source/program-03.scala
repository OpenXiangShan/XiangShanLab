// IFU.scala#L764-L765
val needResend = !isRVC && f3_paddrs(0)(2, 1) === 3.U && !ExceptionType.hasException(exception)
mmio_state      := Mux(needResend, m_sendTLB, m_waitCommit)
