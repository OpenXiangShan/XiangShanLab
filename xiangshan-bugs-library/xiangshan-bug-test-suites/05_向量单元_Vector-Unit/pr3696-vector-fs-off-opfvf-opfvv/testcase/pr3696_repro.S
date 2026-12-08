# PR #3696: with mstatus.FS = 0, vector instructions whose encoding is
# OPFVV/OPFVF (any FP vector operation) must raise an illegal-instruction
# exception.  Before the fix the decode check used the FuType set
#     vecOPF = {vfpu, vfalu, vfma, vfdiv, vfcvt}
# which misses vfslide1up.vf / vfslide1down.vf: they decode to FuType.vppu
# (vector permute) even though their encoding is OPFVF (funct3=101).
# The fix replaces the FuType test with raw-instruction checks
#     inst.isOPFVF || inst.isOPVV
# so every OP-V instruction with funct3 101/001 is rejected when FS is Off.
#
# Program:
#   A. FS=0, vfslide1up.vx  (OPIVX, integer sliding)  -> legal in both
#   B. FS=0, vfslide1up.vf  (OPFVF)                   -> illegal only after fix
#   C. FS=3, vfslide1up.vf  (OPFVF)                   -> legal in both
# Verdict: buggy RTL never traps on B -> BUG; fixed RTL traps with
# cause=2 on B and executes A/C -> PASS.
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0

  # mstatus: VS=3 (vector state enabled), FS=0 (FP state off)
  li t0, (3<<9)
  csrs mstatus, t0
  li t0, (3<<13)
  csrc mstatus, t0

  la a0, msg_in
  call puts

  vsetvli t0, zero, e32, m1, ta, ma
  vmv.v.i v4, 5
  li s5, 7

  # ---- A: OPIVX slide, FS=0 (integer op, must be legal) ------------------
  vslide1up.vx v2, v4, s5
  la t0, out
  vse32.v v2, (t0)
  li t1, 0
  lw t2, 0(t1)
  la t3, out
  lw t4, 0(t3)
  add s7, s7, t4
  addi s7, s7, -7
  la a0, msg_a
  call puts
  mv a0, s7
  call puthex

  # ---- B: OPFVF slide, FS=0 (must trap; cause 2) ------------------------
  la t0, trap_count
  ld s1, 0(t0)              # trap count before B
  vfslide1up.vf v6, v4, f0  # FS=0: illegal in fixed RTL
  la t0, trap_count
  ld s2, 0(t0)
  sub s3, s2, s1            # 1 if trapped

  # ---- C: OPFVF slide, FS=3 (FP on, legal in both) ----------------------
  li t0, (3<<13)
  csrs mstatus, t0
  fmv.w.x f0, s5
  vfslide1up.vf v8, v4, f0
  la t0, out
  vse32.v v8, (t0)
  la t3, out
  lw s4, 0(t3)              # expected 7
  la t0, trap_count
  ld s6, 0(t0)
  sub s6, s6, s2            # 1 if C trapped unexpectedly

  la a0, msg_b
  call puts
  mv a0, s3
  call puthex
  la a0, msg_c
  call puts
  mv a0, s4
  call puthex
  la a0, msg_tc
  call puts
  csrr a0, 0x342            # mcause of the last trap (if any)
  call puthex

  # ---- verdict ----------------------------------------------------------
  bnez s6, v_fail_c
  bnez s7, v_fail_a
  beqz s3, v_bug            # B did not trap -> FS-off check missing
  li t0, 2
  bne a0, t0, v_fail_cause
  li t0, 7
  bne s4, t0, v_fail_c
  la a0, msg_pass
  call puts
  j halt
v_fail_a:
  la a0, msg_fail_a
  call puts
  j halt
v_fail_c:
  la a0, msg_fail_c
  call puts
  j halt
v_fail_cause:
  la a0, msg_fail_cause
  call puts
  j halt
v_bug:
  la a0, msg_bug
  call puts
  j halt

m_trap:
  csrr t0, mcause
  la t1, trap_cause
  sd t0, 0(t1)
  csrr t0, mepc
  la t1, trap_mepc
  sd t0, 0(t1)
  la t1, trap_count
  ld t0, 0(t1)
  addi t0, t0, 1
  sd t0, 0(t1)
  csrr t0, mepc
  addi t0, t0, 4            # skip the faulting instruction
  csrw mepc, t0
  mret

.section .rodata
msg_in:   .asciz "IN_FS_OFF_SLIDE\n"
msg_a:    .asciz "A_ERR "
msg_b:    .asciz "B_TRAPS "
msg_c:    .asciz "C_VAL "
msg_tc:   .asciz "MCAUSE_LAST "
msg_pass: .asciz "PASS pr3696 vfslide*.vf illegal when mstatus.FS=0 (OPFVF check via inst encoding)\n"
msg_bug:  .asciz "BUG pr3696 vfslide*.vf executed with mstatus.FS=0 (FuType vppu missed by isVecOPF)\n"
msg_fail_a: .asciz "FAIL_A vfslide1up.vx broke with FS=0\n"
msg_fail_c: .asciz "FAIL_C vfslide1up.vf trapped even with FS=3\n"
msg_fail_cause: .asciz "FAIL_CAUSE unexpected mcause\n"

.section .data
.balign 16
out: .space 16
.balign 8
trap_count: .dword 0
trap_cause: .dword 0
trap_mepc:  .dword 0
