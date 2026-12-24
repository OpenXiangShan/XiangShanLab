# rasoff.S: clear sbpctl.RAS_ENABLE (CSR 0x5c0, bit 6) and call one function from two call sites in turn,
# so the return target taken from the MBTB is wrong every time. Good trap: a0 = 0 + 0x0005006b.
.option norelax
.section .text.init
.globl _start
_start:
  li   t1, 0x3f          # sbpctl: every predictor on except RAS
  csrw 0x5c0, t1
  li   s0, 100
1:
  call f
  call f
  addi s0, s0, -1
  bnez s0, 1b
  li   a0, 0
  .word 0x0005006b
.align 6
f:
  addi a1, a1, 1
  ret
