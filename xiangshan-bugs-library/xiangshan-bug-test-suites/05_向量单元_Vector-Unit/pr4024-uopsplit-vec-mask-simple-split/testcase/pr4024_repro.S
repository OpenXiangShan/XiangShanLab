# PR #4024: mask-register logical instructions must not be marked as
# "simple" (SCA_SIM) uops, otherwise Rename clears dynInst.dirtyVs and
# mstatus.VS is never set to Dirty when they commit.
#
# Bug (VecDecoder.scala): VMAND_MM/VMANDN_MM/.../VMSOF_M use
#     UopSplitType.VEC_MMM / VEC_M0M  == "b000000" == UopSplitType.SCA_SIM
# Fix: use UopSplitType.dummy "b111111" (complex instruction, 1 uop).
#
# Rename.scala:  uops(i).dirtyVs := (splitType =/= SCA_SIM && ...)
# Rob.scala:     dirty_vs = io.commits.isCommit && dirtyVs.orR
# CSR:           when (RegNext(vpu.dirty_vs)) mstatus.VS := Dirty
#
# Test: put mstatus.VS=Initial, execute vmand.mm, then read mstatus in a
# trap handler (the ecall commits after the vmand, so the trap serializes
# the commit-time VS-dirty update before the read).
#   Bug: VS stays 1 (Initial); Fix: VS becomes 3 (Dirty).
#
# Two ecalls are used:
#   trap 1: the handler resets VS to Initial *after* vsetvli has committed
#           (avoids racing the vsetvli's own commit-time dirty pulse);
#   trap 2: the handler reads mstatus after vmand.mm has committed.
#include "common.inc"
.option norvc
.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  li s0, 0                      # trap phase flag

  la a0, str_start
  call puts

  # initial enable of vector state: mstatus.VS = Initial
  csrr t0, mstatus
  li t1, ~(3 << 9)
  and t0, t0, t1
  li t1, (1 << 9)
  or t0, t0, t1
  csrw mstatus, t0

  # establish a valid vtype (vsetivli itself sets VS=Dirty at commit)
  vsetivli zero, 4, e8, m1, ta, ma
  ecall                         # trap 1 -> handler resets VS to Initial

after_trap1:
  # VS is Initial here; vmand.mm is a mask-register logical instruction
  vmand.mm v1, v2, v3
  ecall                         # trap 2 -> handler reads mstatus

after_trap2:
  la a0, str_ms
  call puts
  mv a0, s2
  call puthex

  li t0, 9
  srl s2, s2, t0
  andi s2, s2, 3                # VS field = mstatus[10:9]
  la a0, str_vs
  call puts
  mv a0, s2
  call puthex

  li t0, 3
  beq s2, t0, pass
  la a0, str_bug
  call puts
  j halt

pass:
  la a0, str_pass
  call puts
  j halt

m_trap:
  csrr t3, mcause
  li t4, 11                     # environment call from M-mode
  bne t3, t4, bad_trap
  beqz s0, trap_first

  # ---- second trap: vmand.mm has committed; read mstatus ----
  csrr s2, mstatus
  csrr t3, mepc
  addi t3, t3, 4
  csrw mepc, t3
  mret

trap_first:
  li s0, 1
  # reset mstatus.VS to Initial now that vsetvli has fully retired
  csrr t0, mstatus
  li t1, ~(3 << 9)
  and t0, t0, t1
  li t1, (1 << 9)
  or t0, t0, t1
  csrw mstatus, t0
  csrr t3, mepc
  addi t3, t3, 4
  csrw mepc, t3
  mret

bad_trap:
  la a0, str_badtrap
  call puts
  mv a0, t3
  call puthex
  j halt

.section .rodata
str_start:  .asciz "pr4024 start\n"
str_ms:     .asciz "pr4024 mstatus = "
str_vs:     .asciz "pr4024 mstatus.VS = "
str_pass:   .asciz "PASS pr4024 vmand.mm set mstatus.VS to Dirty\n"
str_bug:    .asciz "BUG pr4024 vmand.mm committed without setting mstatus.VS Dirty\n"
str_badtrap:.asciz "UNEXPECTED_TRAP mcause="
