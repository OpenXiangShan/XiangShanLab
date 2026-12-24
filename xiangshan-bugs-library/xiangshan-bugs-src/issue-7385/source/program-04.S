# Trigger 0 (or 1) gets type 15 (disabled). tdata1 returns type 15, so the trigger supports it; tinfo must have bit 15 set.
# a0 at the end: 0 = right; 1 = tdata1 keeps type 15, but bit 15 of tinfo is 0; 2 = tdata1 does not keep type 15 (nothing to test).
# -DCONTROL: the same with type 6 (mcontrol6) and bit 6.
#ifdef CONTROL
#define TYPE 6
#else
#define TYPE 15
#endif
#ifndef TRIGGER
#define TRIGGER 0
#endif
.option norvc
.section .text.init,"ax",@progbits
.globl _start
_start:
    csrsi 0x744, 8              # mnstatus.NMIE
    csrwi tselect, TRIGGER
    li    t0, TYPE << 60
    csrw  tdata1, t0
    csrr  t1, tdata1
    srli  t1, t1, 60
    li    t2, TYPE
    li    a0, 2
    bne   t1, t2, 1f
    csrr  t3, 0x7a4             # tinfo
    srli  t3, t3, TYPE
    andi  t3, t3, 1
    li    a0, 1
    beqz  t3, 1f
    li    a0, 0
1:  .word 0x0005006b            # end of simulation, a0 = 0: good trap
2:  j     2b
