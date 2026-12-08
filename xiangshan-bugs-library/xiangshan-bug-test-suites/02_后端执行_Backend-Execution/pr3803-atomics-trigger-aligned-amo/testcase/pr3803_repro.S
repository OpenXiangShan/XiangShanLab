# PR #3803: an aligned AMO that hits a store/load trigger raises the
#           breakpoint exception, but the buggy AtomicsUnit still walked its
#           FSM from s_pm to s_cache_req and executed the memory operation.
#           In s_pm the "exception" test only looked at page/access faults
#           (AtomicsUnit.scala:256-258) and ignored exceptionVec(breakPoint),
#           so only *misaligned* AMOs were stopped by the
#               when (!addrAligned) { s_finish }
#           branch; aligned ones reached the dcache and updated memory before
#           the breakpoint trap was taken.  Fix b0a60050 changes that branch
#           to
#               when (!addrAligned || triggerDebugMode || triggerBreakpoint)
#           so the AMO is finished immediately (and atom_override_xtval is
#           asserted), never issuing the dcache request.
#
# Detection (architectural side effect, not a timing signature):
#   1. memory 0x8010_0000 = 0x100
#   2. mcontrol6 trigger: tdata1 = 0x6000_0000_0000_0042 (TYPE=6, M=1,
#      STORE=1, ACTION=BreakpointExp, MATCH=EQ), tdata2 = 0x8010_0000
#   3. mstatus.MIE = 1 (triggerCanRaiseBpExp needs it in M mode, see
#      NewCSR.scala:1012)
#   4. amoadd.d x1, 0x55, (0x8010_0000)
#   In both RTL versions the AMO takes a breakpoint trap (mcause 3,
#   mepc == the AMO).  The difference is the memory side effect:
#     buggy : 0x8010_0000 == 0x155  (AMO executed) -> BUG
#     fixed : 0x8010_0000 == 0x100  (AMO suppressed) -> PASS
#
# Notes:
#   - STORE=1 only, so the verdict ld in the handler does not re-trigger.
#   - tdata2 is written before tdata1: memTriggerUpdate is broadcast as
#     RegNext(RegNext(...)), so the ~24 nops after the tdata1 write cover
#     the tupdate latency; writing tdata2 first guarantees the broadcast
#     already carries both new values.
#include "common.inc"
.option norvc

.equ AMO_ADDR, 0x80100000
.equ INIT_VAL, 0x100
.equ ADD_VAL,  0x55

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80200000
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  la a0, msg_m
  call puts

  li t0, AMO_ADDR
  li t1, INIT_VAL
  sd t1, 0(t0)

  csrw tselect, zero
  li t0, AMO_ADDR
  csrw tdata2, t0
  li t0, 0x6000000000000042     # mcontrol6, M, STORE, BPExp, EQ
  csrw tdata1, t0
  csrr t2, tdata1
  la a0, msg_td1
  call puts
  mv a0, t2
  call puthex

  .rept 24
  nop
  .endr

  li t0, 8                      # mstatus.MIE = 1
  csrs mstatus, t0
  li s1, ADD_VAL
  li t2, AMO_ADDR
.balign 4
mr_amo:
  amoadd.d a1, s1, (t2)
  # fell through: the trigger did not fire at all
  la a0, msg_nofire
  call puts
  j halt

# ---- M trap handler ------------------------------------------------------
.balign 4
m_trap:
  csrr t0, mcause
  csrr t1, mepc
  la t2, mr_amo
  li t3, 3                      # breakpoint
  bne t0, t3, m_fail
  bne t1, t2, m_fail
  li t0, AMO_ADDR
  ld s4, 0(t0)
  la a0, msg_val
  call puts
  mv a0, s4
  call puthex
  li t1, INIT_VAL
  beq s4, t1, verdict_pass
  li t1, (INIT_VAL + ADD_VAL)
  beq s4, t1, verdict_bug
  la a0, msg_err
  call puts
  j halt
m_fail:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  la a0, msg_err
  call puts
  j halt

# ---- verdict -------------------------------------------------------------
.balign 4
verdict_pass:
  la a0, msg_pass
  call puts
  j halt
verdict_bug:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:     .asciz "IN_M\n"
msg_td1:   .asciz "TDATA1 "
msg_val:   .asciz "MEMVAL "
msg_mtrap: .asciz "FAIL_MTRAP "
msg_nofire:.asciz "FAIL_NOFIRE (no breakpoint trap taken)\n"
msg_pass:  .asciz "PASS pr3803 trigger on aligned AMO: memory op suppressed, memory unchanged\n"
msg_bug:   .asciz "BUG pr3803 trigger on aligned AMO: AMO still executed before the breakpoint trap\n"
msg_err:   .asciz "ERROR pr3803 unexpected mcause/mepc/memory value\n"
