# Comments for #6214

## good-circle @ 2026-07-10T09:08:34Z

Thank you for your issue!

This does appear to be a bug. We also need to use the pointer-masked address when matching triggers. We will confirm and fix this issue as soon as possible.

Feel free to continue the discussion!

## oChunCai @ 2026-09-06T20:13:22Z

A related but distinct issue in the same comparison, still present after #6311 on kunminghu-v2 (5d39341) and v3 (a2340a5):
`backend/fu/util/Trigger.scala:239-242`
```scala
val eq = data(VAddrBits - 1, 0) === tdata(VAddrBits - 1, 0)
val ge = data(VAddrBits - 1, 0) >= tdata(VAddrBits - 1, 0)
val lt = data(VAddrBits - 1, 0) <  tdata(VAddrBits - 1, 0)
```
TriggerCmp compares only the low VAddrBits (39/48/50) bits of both operands, and tdata2 is stored as raw RW(63,0) without legalization. Sdtrig 5.5.4: "If virtual addresses are less than XLEN bits wide, they are sign-extended" — i.e. the comparison is over the XLEN-wide sign-extended value. For canonical tdata2 the result is identical, but a non-canonical tdata2 matches as if it were canonical: Sv39, mcontrol6{load=1, match=EQ}, tdata2=0x0003_FFC0_0000_1000 (reads back unchanged), ld from 0xFFFF_FFC0_0000_1000 → fires. 5.5.4.1 allows either converting invalid tdata2 to another invalid address or inhibiting matching on invalid addresses; the current code does neither.
