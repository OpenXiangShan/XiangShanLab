    is(m_waitResp) {
      when(fromUncache.fire) {
        val isRVC        = fromUncache.bits.data(1, 0) =/= 3.U
        val busException = ExceptionType.fromTilelink(fromUncache.bits.corrupt)
        val crossPageException = Mux(!isRVC && isLastInLine(f3_paddrs(0)), f3_exception(1), ExceptionType.none)
        val exception = ExceptionType.merge(busException, crossPageException)

        val needResend = !isRVC && f3_paddrs(0)(2, 1) === 3.U && !ExceptionType.hasException(exception)
        mmio_state      := Mux(needResend, m_sendTLB, m_waitCommit)
        mmio_exception  := exception
        mmio_is_RVC     := isRVC
        mmio_has_resend := needResend
        ...
      }
    }
