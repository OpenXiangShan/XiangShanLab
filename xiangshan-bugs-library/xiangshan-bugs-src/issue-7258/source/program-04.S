.section .text
.globl _start
_start:
    li      t0, 0x600
    csrs    mstatus, t0
    li      t0, 0x35
    vsetvli t2, t0, e8, m4, tu, mu
    fence.i
    vsetvl  x0, x0, x0
    li      a0, 0
    .4byte  0x0000006b
