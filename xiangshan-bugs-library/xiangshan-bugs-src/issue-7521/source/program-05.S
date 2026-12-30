# XiangShan kunminghu-v3, DefaultConfig: mret to a malformed address while a timer interrupt waits. M mode, no address translation.
# Right: the interrupt leaves the malformed address (or another invalid one) in mepc. The mret of the handler then raises the fetch fault. a0 = 0.
# Wrong: the interrupt leaves A in mepc, the address without its upper bits. The code at A runs and the fault is lost. a0 = 1.
# -DCONTROL leaves the interrupt disabled. -DNOP puts a nop in front of the code at A.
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
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0
  li    t0, 0x1880               # MPP = M, MPIE = 1
  csrs  mstatus, t0
  li    t0, 0x38004000           # mtimecmp = 0: the timer interrupt waits
  sd    x0, 0(t0)
1:
  csrr  t1, mip
  andi  t1, t1, 0x80
  beqz  t1, 1b
#ifndef CONTROL
  li    t1, 0x80
  csrw  mie, t1
#endif
  la    t2, A
  li    t3, 1
  slli  t3, t3, 48
  or    t2, t2, t3
  csrw  mepc, t2                 # malformed: bit 48 is set
  mret                           # sets mstatus.MIE
  .balign 64
trap:
  csrr  t3, mcause
  bltz  t3, irq
  li    a0, 0
  li    t4, 1
  beq   t3, t4, over             # fetch fault
  li    a0, 1
  li    t4, 11
  beq   t3, t4, over             # ecall behind A
  li    a0, 2                    # another trap
  j     over
irq:
  csrw  mie, x0
  mret                           # back to the address that the hardware has written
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
  .balign 64
A:                               # runs only if the fault is lost
#ifdef NOP
  nop
#endif
  addi  sp, sp, -16              # writes a register, which matters here
  ecall
