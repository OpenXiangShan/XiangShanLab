# amocas.q with an odd rd is a reserved encoding: an illegal-instruction exception is expected.
# Good trap (a0 = 0): exactly WANT illegal-instruction exceptions were taken and x0 reads 0.
#   -DRD=x31 -DWANT=1   (default)   -DRD=x29 -DWANT=1 (odd rd)   -DRD=x30 -DWANT=0 (even rd, legal)
#ifndef RD
#define RD x31
#define WANT 1
#endif
.option norvc
.section .text.init
.globl _start
_start:
  la   t0, handler
  csrw mtvec, t0
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0
  li   s0, 0                          # number of illegal-instruction exceptions
  la   a1, data
  li   a2, 0
  li   a3, 0
  .insn r 0x2f, 4, 0x14, RD, a1, a2   # amocas.q RD, a2, (a1)
  add  a4, x0, x0
  bnez a4, fail
  li   t1, WANT
  bne  s0, t1, fail
  li   a0, 0
  .word 0x0005006b
fail:
  li   a0, 1
  .word 0x0005006b
.align 4
handler:
  csrr t0, mcause
  li   t1, 2
  bne  t0, t1, fail
  addi s0, s0, 1
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret
.align 6
data:
  .dword 0, 0
