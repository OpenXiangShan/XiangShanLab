def isMmuFlush(sfence: SfenceBundle): Bool = {
  sfence.valid || satp.changed || vsatp.changed || hgatp.changed ||
    priv.virtChanged || (if (HasMptCheck) mmpt.changed else false.B)
}
