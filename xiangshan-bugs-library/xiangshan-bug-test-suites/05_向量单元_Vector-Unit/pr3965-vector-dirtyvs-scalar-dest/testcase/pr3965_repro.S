# PR #3965: vmv.x.s / vcpop.m / vfirst.m / vfmv.f.s must NOT set
#           mstatus.VS = Dirty.
#
# Before the fix, Rename.scala set dirtyVs for every vector uop whose
# uopSplitType != SCA_SIM.  The fix excludes the four "vector read to scalar"
# instructions above, because they do not modify architectural vector state.
#
# Test:
#   1. mstatus.VS = Dirty(3); execute vmv.v.x v1, 5 (legitimately dirties VS).
#   2. ecall serialise, then set mstatus.VS = Initial(1) with ONE mstatus
#      write (avoids an Off-transition flush).
#   3. ecall serialise, then execute vmv.x.s a0, v1 (reads v1, writes a0).
#   4. ecall serialise (trap entry does not touch VS), sample mstatus.VS
#      in the trap handler.
#
# Verdict:
#   VS == Initial(1) -> PASS;  VS == Dirty(3) -> BUG.
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  csrw mie, zero
  li s7, 0                    # ecall phase counter
  li s1, 0                    # sampled mstatus.VS

  # ---- 1. make vector state valid and dirty ----
  li t0, 0x600                # mstatus.VS = 3 (Dirty)
  csrs mstatus, t0
  vsetvli t0, x0, e8, m1, ta, ma
  li t1, 5
  vmv.v.x v1, t1
  ecall                       # phase 0 -> 1

  # ---- 2. mstatus.VS = Initial(1) in a single write ----
  csrr t0, mstatus
  li t1, ~0x600
  and t0, t0, t1
  li t1, 0x200                # VS = 1 (Initial)
  or t0, t0, t1
  csrw mstatus, t0
  ecall                       # phase 1 -> 2

  # ---- 3. vector->scalar move: must not dirty VS ----
  vmv.x.s a0, v1
  ecall                       # phase 2 -> sample VS

  la a0, msg_vs
  call puts
  mv a0, s1
  call puthex

  li t0, 1
  bne s1, t0, v_bug
  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt

# M-mode trap: only ecall (cause 11) is expected.
m_trap:
  csrr t0, mcause
  li t1, 11
  bne t0, t1, v_mtrap
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  li t1, 2
  beq s7, t1, sample_vs
  addi s7, s7, 1
  mret
sample_vs:
  csrr t0, mstatus
  srli s1, t0, 9
  andi s1, s1, 3
  addi s7, s7, 1
  mret

v_mtrap:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  j halt

.section .rodata
msg_vs:   .asciz "MSTATUS_VS "
msg_pass: .asciz "PASS pr3965 vmv.x.s did not set mstatus.VS=Dirty\n"
msg_bug:  .asciz "BUG pr3965 vmv.x.s set mstatus.VS=Dirty\n"
msg_mtrap:.asciz "FAIL_MTRAP "
