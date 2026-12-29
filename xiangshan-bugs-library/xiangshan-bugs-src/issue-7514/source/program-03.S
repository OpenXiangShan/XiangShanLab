# XiangShan kunminghu-v3, DefaultConfig: this user-mode program stops the hart for good.
# M mode only boots and reports. Rounds 0 and 1 run the same code. The branch behind the filler is taken in round 1 only, where it is mispredicted.
# With -DCONTROL the branch is never taken and the program ends. Right end: a0 = 0. If a0 = n + 1, store n of a round is missing.
#ifndef STORES
#define STORES 64                # 30 is the smallest number that we saw fail
#endif
  .option norvc
  .option norelax
  .text
  .globl _start
_start:                          # M mode
  csrsi 0x744, 8                 # mnstatus.NMIE = 1
  li    t0, 1
  slli  t0, t0, 42
  csrc  mstatus, t0              # mstatus.MDT = 0
  la    t0, report
  csrw  mtvec, t0
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0              # user mode may use all memory
  li    t0, 0x1800
  csrc  mstatus, t0
  la    t0, user
  csrw  mepc, t0
  mret
  .balign 64
user:                            # U mode
  li    s1, 0x80010000           # the doublewords
  li    s2, 0x80100000           # one untouched line per round
  li    s0, 0                    # round
round:
  addi  s4, s0, 1                # value of this round
  .set i, 0
  .rept STORES
  sd    x0, i(s1)                # the lines are in the L1D and owned
  .set i, i+8
  .endr
  slli  t0, s0, 16
  add   a0, s2, t0
#ifdef CONTROL
  li    a1, 0
#else
  mv    a1, s0
#endif
  fence rw, rw
  ld    t0, 0(a0)                # misses in every cache and holds the head of the ROB
  .set i, 0
  .rept STORES
  sd    s4, i(s1)                # they finish and retire when the load is back
  .set i, i+8
  .endr
  .rept 40                       # filler: 160 ROB entries, two instructions each
  xor   x0, s4, s1
  bne   x0, x0, 1f
  xor   x0, s4, s1
  bne   x0, x0, 1f
  xor   x0, s4, s1
  bne   x0, x0, 1f
  xor   x0, s4, s1
  auipc gp, 0
  .endr
  xor   x0, s4, s1
  bnez  a1, 1f                   # not taken in round 0, taken in round 1
  xor   x0, s4, s1
1:
  fence rw, rw                   # never completes in round 1
  .set i, 0
  .rept STORES
  ld    t1, i(s1)
  li    a0, i/8 + 1
  bne   t1, s4, 2f
  .set i, i+8
  .endr
  addi  s0, s0, 1
  li    t0, 2
  bne   s0, t0, round
  li    a0, 0
2:
  ecall
  .balign 64
report:                          # M mode
  .word 0x0005006b               # the trap of XiangShan's emulator, code in a0
  j     .
