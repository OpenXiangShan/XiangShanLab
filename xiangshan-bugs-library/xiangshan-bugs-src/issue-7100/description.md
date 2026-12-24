Under AIA, VS-level interrupts are pending whenever vstopi is non-zero,
and hvictl-injected interrupts deliver the full 12-bit hvictl.IID
directly without VS-to-host cause remapping. Previously, InterruptFilter
and TrapHandleModule dropped or misrouted injected interrupts because:

- vsIRNotZero and interruptVec.valid checked IID != 0 / intrVec != 0,
  dropping IID 0 even when vstopi.IPRIO != 0, and NewCSR.wfiEvent missed
  vstopi.IPRIO != 0.
- hvictl-injected interrupts passed through UIntToOH(_, 64) and the
  VS-to-host remapping table, discarding IIDs with (IID & 0x3f) in
  {0, 2, 6, 10} and truncating IIDs >= 64; interruptVec was only 8 bits
  wide, and TrapHandleModule subtracted 1 on IID 2/6/10 and truncated
  vectored offsets to 6 bits.
- viIsHvictlInjectReg was not gated by vstopi != 0, irToVS, or
  disabled/debug/NMI conditions, and was not latched with
  interruptVec.valid in NewCSR.

Fix these by tracking VS interrupt validity from vstopi != 0 explicitly,
bypassing UIntToOH(_, 64) and VS-to-host remapping for hvictl-injected
interrupts, widening interruptVec to 12 bits, gating and latching
virtualInterruptIsHvictlInject into TrapHandleModule (skipping - 1 and
6-bit truncation for vectored xtvec), and checking vstopi.IPRIO != 0 in
wfiEvent.

Fixes [#7074](https://github.com/OpenXiangShan/XiangShan/issues/7074)
