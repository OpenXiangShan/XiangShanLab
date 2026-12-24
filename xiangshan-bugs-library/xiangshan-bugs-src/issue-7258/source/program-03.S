.section .text
.globl _start
_start:
    li      t0, 0x600
    csrs    mstatus, t0
    li      t0, 0x74
    vsetvli t2, t0, e8, m8, ta, mu
    li      x29, 0x83
    fence.i
    vsetvl  x0, x0, x29
    li      a0, 0
    .4byte  0x0000006b
