# PR #3827: mip.seip is the alias of mvip.seip when mvien.seie = 0.
#
# Before the fix, the mip write path gated the propagation into mvip.SEIP on
# mvien.SSIE (bit 1) instead of mvien.SEIE (bit 9):
#
#   toMvip.SEIP.valid := wen && !this.mvien.SSIE      # bug
#   toMvip.SEIP.valid := wen && !this.mvien.SEIE      # fix
#
# mvip (0x309) .SEIP is the storage bit that mip (0x344) .SEIP aliases when
# mvien (0x308) .SEIE = 0.  So with mvien = {SSIE=1, SEIE=0}:
#   - spec/fix : writing mip.SEIP=1 must land in mvip.SEIP, and csrr mip must
#                read back SEIP=1 (alias read).
#   - bug      : write is dropped (!SSIE = 0), csrr mip reads SEIP=0.
# And with mvien = {SSIE=0, SEIE=1}:
#   - spec/fix : mip.SEIP is read-only 0 and the write must NOT touch
#                mvip.SEIP (!SEIE = 0).
#   - bug      : write wrongly propagates (!SSIE = 1), mvip.SEIP becomes 1.
#
# Verdict:
#   Phase A: mip.SEIP == 1 && mvip.SEIP == 1
#   Phase B: mip.SEIP == 0 && mvip.SEIP == 0
#   -> PASS.  Anything else -> BUG (with per-phase hex printout).
#
# ecall (M-mode, cause 11) is used as a serialisation point between the mvien
# write and the mip access so the two CSR writes cannot be reordered
# speculatively.
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  csrw mie, zero               # no interrupts from pending SEIP

  csrr s5, 0x344               # initial mip
  csrr s6, 0x309               # initial mvip

  # ---------------- Phase A: mvien.SSIE=1, SEIE=0 ----------------
  li t0, 0x2                   # bit 1 = SSIE
  csrw 0x308, t0               # mvien
  ecall                        # serialise

  li t0, 0x200                 # bit 9 = SEIP
  csrs 0x344, t0               # set mip.SEIP
  ecall                        # serialise

  csrr s1, 0x344               # mip
  csrr s2, 0x309               # mvip
  andi s1, s1, 0x200
  andi s2, s2, 0x200

  # ---------------- cleanup ----------------
  csrw 0x308, zero             # mvien = 0 -> SSIE=0, SEIE=0
  nop
  nop
  nop
  nop
  csrw 0x344, zero             # clear mvip.SEIP through the alias
  ecall                        # serialise

  # ---------------- Phase B: mvien.SSIE=0, SEIE=1 ----------------
  li t0, 0x200                 # bit 9 = SEIE
  csrw 0x308, t0               # mvien
  ecall                        # serialise

  li t0, 0x200
  csrs 0x344, t0               # set mip.SEIP (must be dropped)
  ecall                        # serialise

  csrr s3, 0x344               # mip
  csrr s4, 0x309               # mvip
  andi s3, s3, 0x200
  andi s4, s4, 0x200

  # ---------------- report ----------------
  la a0, msg_init
  call puts
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex

  la a0, msg_a
  call puts
  mv a0, s1
  call puthex
  mv a0, s2
  call puthex

  la a0, msg_b
  call puts
  mv a0, s3
  call puthex
  mv a0, s4
  call puthex

  li t0, 0x200
  bne s1, t0, v_bug
  bne s2, t0, v_bug
  bnez s3, v_bug
  bnez s4, v_bug
  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt

# M-mode trap handler: only M-mode ecall (cause 11) is expected.
m_trap:
  csrr t0, mcause
  li t1, 11
  bne t0, t1, v_mtrap
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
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
msg_init: .asciz "INIT_MIP_MVIP "
msg_a:    .asciz "PHASE_A mip.seip mvip.seip "
msg_b:    .asciz "PHASE_B mip.seip mvip.seip "
msg_pass: .asciz "PASS pr3827 mip.seip aliases mvip.seip when mvien.seie=0\n"
msg_bug:  .asciz "BUG pr3827 mip.seip/mvip.seip alias gated on mvien.SSIE\n"
msg_mtrap:.asciz "FAIL_MTRAP "
