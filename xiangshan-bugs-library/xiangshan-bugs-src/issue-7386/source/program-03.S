# S mode, Sv39. An LR/SC loop on normal, cached memory; only the page of the loop's code is mapped with PBMT = PB (Svpbmt).
# The SC must succeed at some time, then a0 = 0 (HIT GOOD TRAP). a0 = 2: an unexpected trap.
#ifndef PB
#define PB 1                            /* 0 = PMA (cached), 1 = NC, 2 = IO */
#endif
  .section .text.init, "ax", @progbits
  .option norvc
  .option norelax
  .globl _start
_start:
  la    t0, handler
  csrw  mtvec, t0
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0                     # all memory open
  csrw  medeleg, zero
  csrw  mie, zero
  li    t0, 1 << 62
  csrs  menvcfg, t0                     # PBMTE
  la    s0, root                        # VA 0x40000000: the code page; VA 0x40001000: the data page
  la    t1, mid
  srli  t1, t1, 2
  ori   t1, t1, 1
  sd    t1, 8(s0)
  la    s1, mid
  la    t1, leaf
  srli  t1, t1, 2
  ori   t1, t1, 1
  sd    t1, 0(s1)
  la    s1, leaf
  la    t1, loop_page
  srli  t1, t1, 2
  li    t2, 0xcb | (PB << 61)           # D A X R V
  or    t1, t1, t2
  sd    t1, 0(s1)
  la    t1, data
  srli  t1, t1, 2
  ori   t1, t1, 0xc7                    # D A W R V, PBMT = 0
  sd    t1, 8(s1)
  srli  s0, s0, 12
  li    t0, 8 << 60
  or    t0, t0, s0
  fence rw, rw
  csrw  satp, t0
  sfence.vma
  fence.i
  li    t0, 0x1800
  csrc  mstatus, t0
  li    t0, 0x0800
  csrs  mstatus, t0                     # MPP = S
  li    t0, 0x40000000
  csrw  mepc, t0
  li    a1, 0x40001000
  li    a0, 0
  mret
  .align 6
handler:
  csrr  t0, mcause
  addi  t0, t0, -9                      # the ecall from S mode
  beqz  t0, 1f
  li    a0, 2
1:.word 0x0005006b                      # NEMU trap, a0 = code
  j     1b

  .align 12
loop_page:
  ld    t0, 0(a1)                       # the data line is in the D-cache
  fence rw, rw
1:lr.d  t0, (a1)                        # a constrained LR/SC loop
  addi  t0, t0, 1
  sc.d  t1, t0, (a1)
  bnez  t1, 1b
  ecall
  .align 12
root: .fill 512, 8, 0
mid:  .fill 512, 8, 0
leaf: .fill 512, 8, 0
data: .fill 512, 8, 0
