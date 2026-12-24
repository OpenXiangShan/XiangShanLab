# nospec.S: set slvpredctl.NO_SPEC_LOAD (CSR 0x5c2, bit 1), then run a store whose address comes late and a load
# from the same address, eight times. Good trap: a0 = 0 + 0x0005006b.
.option norelax
.section .text.init
.globl _start
_start:
  li   s0, 0x80100000
  li   s1, 1
  li   t0, 0x2
  csrs 0x5c2, t0         # slvpredctl.NO_SPEC_LOAD = 1
  li   s6, 8
1:
  div  t2, s0, s1
  div  t2, t2, s1
  sd   s1, 0(t2)         # store, address known late
  ld   t3, 0(s0)         # load from the same address
  sd   t3, 8(s0)
  addi s6, s6, -1
  bnez s6, 1b
  li   a0, 0
  .word 0x0005006b
