// IFU.scala#L851-L853
when(f3_ftq_flush_self || f3_ftq_flush_by_older || mmioF3Flush && !f3_need_not_flush) {
  mmio_state := m_idle
}
