# XiangShan kunminghu-v3, DefaultConfig: a timer interrupt right behind a jump to a malformed address. M mode, no address translation.
# Case k: `jr a2` goes to M = ((k + 1) << 48) | A, after two trainings with a valid target. The program awaits a tick of `time` shortly before the interrupt and jumps k + 2 cycles later.
# Right: a fetch fault with mepc = M. An interrupt in between has to leave M or another invalid address in mepc.
# Wrong: the interrupt leaves mepc = A, a valid address. mret then runs the code at A and the fault is lost.
# Then a second jump goes to another malformed address M2. Right: mepc = mtval = M2. Wrong: both hold the old M.
# Expected end: a0 = 0. a0 = number of cases with a lost fault + 256 * number of cases with the old address. a0 = 0x10000 + mcause: another trap.
# -DCONTROL leaves the timer interrupt disabled.
#ifndef CASES
#define CASES 80                 /* at most 128 */
#endif
#ifdef BENCH
#define LEAD 3                   /* our bench: 50 cycles per tick */
#else
#define LEAD 2                   /* XiangShan's emulator: 100 cycles per tick */
#endif
  .option norvc
  .option norelax
  .text
  .globl _start
_start:
  csrsi 0x744, 8                 # mnstatus.NMIE = 1
  li    t0, 1
  slli  t0, t0, 42
  csrc  mstatus, t0              # mstatus.MDT = 0
  la    t0, trap
  csrw  mtvec, t0
  csrw  mie, x0
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0
  li    t0, 0x38004000           # mtimecmp
  li    t1, -1
  sd    t1, 0(t0)
  li    t0, 0x1880               # MPP = M, MPIE = 1
  csrs  mstatus, t0
  li    s0, 0                    # case
  li    gp, 0                    # lost faults
  li    tp, 0                    # old addresses
next:
  li    t0, CASES
  bgeu  s0, t0, alldone
  addi  t1, s0, 2
  slli  t1, t1, 2
  la    s11, sled_end
  sub   s11, s11, t1             # entry into the sled
  slli  t1, s0, 6
  la    s9, blk
  add   s9, s9, t1               # own copy of the jump
  la    s2, valid                # training
  li    s5, 0                    # 1: the code at A has run
  li    s6, 0                    # 0 training, 1 the jump, 2 the second jump
  li    s7, 0
  li    s8, 0                    # tick to wait for
again:
  csrw  mie, x0
  la    t3, user
  csrw  mepc, t3
  mret
  .balign 64
trap:
  csrr  t3, mcause
  csrr  t4, mepc
  csrr  t5, mtval
  bltz  t3, irq
  beqz  s6, trained
  li    t6, 11
  beq   t3, t6, 1f               # ecall
  li    t6, 1
  bne   t3, t6, other            # fetch fault
1:
  addi  t6, s6, -2
  beqz  t6, second
  csrw  mie, x0
  add   gp, gp, s5
  li    s6, 2
  la    t3, user2
  csrw  mepc, t3
  mret
irq:
  csrw  mie, x0
  mret                           # back to the address that the hardware has written
second:
  xor   t4, t4, s4
  xor   t5, t5, s4
  or    t4, t4, t5
  snez  t4, t4
  add   tp, tp, t4
  addi  s0, s0, 1
  j     next
trained:
  addi  s7, s7, 1
  li    t3, 2
  bltu  s7, t3, again
  li    s6, 1
  la    s2, A
  addi  t1, s0, 1
  slli  t1, t1, 48
  or    s2, s2, t1               # M
  la    s4, A2
  addi  t1, s0, 0x80
  slli  t1, t1, 48
  or    s4, s4, t1               # M2
  rdtime t0
  addi  t0, t0, 16
  li    t1, 0x38004000
  sd    t0, 0(t1)                # the interrupt comes in 16 ticks
  fence iorw, iorw
  ld    t1, 0(t1)
  addi  s8, t0, -LEAD
#ifdef CONTROL
  li    t3, 0
#else
  li    t3, 0x80
#endif
  csrw  mie, t3
  la    t3, user
  csrw  mepc, t3
  mret
other:
  li    a0, 0x10000
  add   a0, a0, t3
  j     over
alldone:
  slli  a0, tp, 8
  add   a0, a0, gp
over:
#ifdef BENCH
  li    t0, 0x10100000           # our bench: prints words written to offset 8, 0x5555 at offset 0 ends the run
  sw    a0, 8(t0)
  li    a0, 0x5555
  fence iorw, iorw
  sw    a0, 0(t0)
#else
  .word 0x0005006b               # the trap of XiangShan's emulator, code in a0
#endif
  j     .
# ---------------------------------------------------------------- the jumping program
  .balign 4096
user:
  rdtime a0
  bltu  a0, s8, user             # the tick before the interrupt
  sltu  a1, a0, s8
  li    a5, 3
  jr    s11
  .balign 64
sled:
  .rept 256
  xori  a1, a1, 1                # one cycle each
  .endr
sled_end:
  andi  a1, a1, 0
  add   a2, s2, a1
  jr    s9
  .balign 128
valid:
  .rept 24
  nop
  .endr
  ecall
  .balign 64
A:                               # runs only if the fault is lost
  addi  s5, s5, 1                # writes a register, which matters here
  ecall
  .balign 64
A2:
  ecall
  .balign 64
user2:
  jr    s4
  .balign 64
blk:
  .rept 128
  jr    a2                       # THE JUMP
  .rept 15
  nop
  .endr
  .endr
