# PR #3658: VFALU must not modify fflags when vl is zero
#
# Bug (XiangShan d275ad0e):
#   io.out.bits.res.fflags.get := outFFlags
# Fix (XiangShan 97e37a22):
#   io.out.bits.res.fflags.get := Mux(notModifyVd, 0.U(5.W), outFFlags)
#   (notModifyVd = !notUseVl && outVl === 0)
#
# A vector FP instruction with vl = 0 has no active elements and must leave
# fflags untouched.  vfredusum's unordered folding still runs the FP datapath
# over the VLMAX lanes (outVlFix for reductions is vlMax, not the
# architectural vl), so the buggy version ORs the inevitable inexact flag
# into fflags.  The fix masks the fflags output with notModifyVd.
#
# Cases:
#   ADD0: vfadd.vv   with vl=0 -- no flags (both versions; control)
#   RED0: vfredusum.vs with vl=0 -- bug sets NX, fix keeps 0 (target)
#   RED4: vfredusum.vs with vl=4 -- NX set on both versions (live control)
#include "common.inc"
.option norvc

.section .text.init,"ax",@progbits
.globl _start
_start:
  la t0, m_trap_default
  csrw mtvec, t0
  li t0, 0x6600                # mstatus.FS=3, VS=3
  csrs mstatus, t0

  la s2, inf4
  la s3, ninf4
  li a0, 4
  vsetvli t0, a0, e32, m1, ta, ma
  vle32.v v1, (s2)             # v1 = +inf x4
  vle32.v v2, (s3)             # v2 = -inf x4

  li a0, 0
  vsetvli t0, a0, e32, m1, ta, ma   # vl = 0

  # ---- control: vfadd with vl=0 -------------------------------------------
  csrw fflags, zero
  vfadd.vv v4, v1, v2
  csrr s4, fflags
  la a0, msg_add0
  call puts
  mv a0, s4
  call puthex

  # ---- target: vfredusum with vl=0 ----------------------------------------
  csrw fflags, zero
  vfredusum.vs v3, v1, v2
  csrr s5, fflags
  la a0, msg_red0
  call puts
  mv a0, s5
  call puthex

  # ---- live control: vfredusum with vl=4 ----------------------------------
  li a0, 4
  vsetvli t0, a0, e32, m1, ta, ma
  csrw fflags, zero
  vfredusum.vs v3, v1, v2
  csrr s6, fflags
  la a0, msg_red4
  call puts
  mv a0, s6
  call puthex

  andi a0, s5, 0x1f
  bnez a0, bug
  la a0, msg_pass
  call puts
  j halt
bug:
  la a0, msg_bug
  call puts
  j halt

.section .data
.balign 64
inf4:  .word 0x7F800000, 0x7F800000, 0x7F800000, 0x7F800000
ninf4: .word 0xFF800000, 0xFF800000, 0xFF800000, 0xFF800000

.section .rodata
msg_add0: .asciz "ADD_VL0 "
msg_red0: .asciz "REDU_VL0 "
msg_red4: .asciz "REDU_VL4 "
msg_pass: .asciz "PASS pr3658\n"
msg_bug:  .asciz "BUG pr3658\n"
