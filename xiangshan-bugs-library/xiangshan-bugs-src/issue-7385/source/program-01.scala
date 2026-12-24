class TinfoBundle extends CSRBundle{
  val VERSION     = TriggerVer(31, 24).withReset(TriggerVer.Spec_1dot0)
  val MCONTROL6EN = RO(6).withReset(1.U)
}
