# PR #3894: the immediate of vnclip.wi is an *unsigned* 5-bit uimm and must be
#           zero-extended, not sign-extended (the signedness applies to vs2 only).
#
# Bug version dd980d61: VecDecoder's VNCLIP_WI uses the default
#   selImm = IMM_OPIVIS, so a uimm with bit4=1 (16..31) is sign-extended to
#   0xFFFFFFF0.. by the immediate extractor.
# Fix 6266af83: VNCLIP_WI gets selImm = IMM_OPIVIU (zero extension).
#
# Where the sign extension becomes architecturally visible:
#   shiftOneElement() masks the shift amount to 3/4/5 bits for SEW=8/16/32,
#   but for SEW=64 it uses 6 bits (shiftAmount(5,0)).  vnclip.wi with SEW=32
#   narrows from 64-bit elements, so it takes the SEW=64 path: a uimm of 16
#   sign-extends to a value whose 6-bit shift amount is 0x30 = 48 instead of
#   the correct 16 (with SEW=16 / 32-bit sources the 5-bit/4-bit mask hides
#   the difference entirely - verified by probing all shamt 0..31).
#
# Test (M mode, mstatus.VS = Dirty), VLEN=128, source vs2 = v4/v5 (4 x 64-bit):
#   src = {0x0000000000010000, 0x0000000000020000,
#          0x0000000000040000, 0x0000000000080000}
#   control  vnclip.wi  v2, v4, 8   -> {0x100, 0x200, 0x400, 0x800}
#            vnclip.wi  v2, v4, 16  -> {1, 2, 4, 8}     (bug: shift 48 -> all 0)
#            vnclip.wi  v2, v4, 17  -> {1, 1, 2, 4}     (bug: shift 49 -> all 0)
#   control  vnclipu.wi v2, v4, 16  -> {1, 2, 4, 8}     (already uimm in bug)
# All shifts use vxrm=0 (round-to-nearest-up).
#
# buggy RTL: shamt 16/17 produce all zeros           -> BUG pr3894
# fixed RTL: all four vectors match the uimm results -> PASS pr3894
#include "common.inc"

# load the 4 x 64-bit source operands into v4/v5 (EMUL=2 for SEW=32 narrow)
.macro LOADSRC
  vsetvli t0, zero, e64, m2, ta, ma
  vle64.v v4, (s0)
  vsetvli t0, zero, e32, m1, ta, ma
.endm

# compare 4 x 32-bit results at s1 with expected vector at s2
# s4 accumulates the number of mismatches
check4:
  li t0, 0
1:
  slli t1, t0, 2
  add t2, s1, t1
  lwu t2, 0(t2)
  add t3, s2, t1
  lwu t3, 0(t3)
  beq t2, t3, 2f
  addi s4, s4, 1
2:
  addi t0, t0, 1
  li t4, 4
  blt t0, t4, 1b
  ret

# print 4 x 32-bit results at s1 after a label (puthex clobbers t0..t5,
# so the four loads are unrolled instead of looped)
.macro PRINT4 lbl
  la a0, \lbl
  call puts
  lwu a0, 0(s1)
  call puthex
  lwu a0, 4(s1)
  call puthex
  lwu a0, 8(s1)
  call puthex
  lwu a0, 12(s1)
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x600                # mstatus.VS = Dirty
  csrs mstatus, t0
  la s0, src
  la s1, out
  li s4, 0                    # mismatch count

  # 1) control: shamt = 8 (bit4 = 0; sign/zero extension identical)
  LOADSRC
  vnclip.wi v2, v4, 8
  vse32.v v2, (s1)
  la s2, exp_sh8
  jal check4
  PRINT4 msg_sh8

  # 2) shamt = 16 (bit4 = 1): the discriminating case
  LOADSRC
  vnclip.wi v2, v4, 16
  vse32.v v2, (s1)
  la s2, exp_sh16
  jal check4
  PRINT4 msg_sh16

  # 3) shamt = 17 (bit4 = 1)
  LOADSRC
  vnclip.wi v2, v4, 17
  vse32.v v2, (s1)
  la s2, exp_sh17
  jal check4
  PRINT4 msg_sh17

  # 4) control: vnclipu.wi already uses uimm in the buggy version
  LOADSRC
  vnclipu.wi v2, v4, 16
  vse32.v v2, (s1)
  la s2, exp_clipu
  jal check4
  PRINT4 msg_clipu

  la a0, msg_bad
  call puts
  mv a0, s4
  call putdec

  bnez s4, bad
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

.balign 4
m_trap:
  la a0, msg_trap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  j halt

.section .rodata
msg_sh8:   .asciz "SH8  "
msg_sh16:  .asciz "SH16 "
msg_sh17:  .asciz "SH17 "
msg_clipu: .asciz "CLIPU "
msg_bad:   .asciz "MISMATCH "
msg_trap:  .asciz "TRAP "
msg_pass:  .asciz "PASS pr3894 vnclip.wi uimm zero-extended at SEW=32 (shamt 16/17)\n"
msg_bug:   .asciz "BUG pr3894 vnclip.wi uimm sign-extended to 6-bit shift at SEW=32\n"

.section .data
.align 8
src:  .dword 0x0000000000010000, 0x0000000000020000, 0x0000000000040000, 0x0000000000080000
exp_sh8:   .word 0x100, 0x200, 0x400, 0x800
exp_sh16:  .word 1, 2, 4, 8
exp_sh17:  .word 1, 1, 2, 4
exp_clipu: .word 1, 2, 4, 8
out:  .word 0, 0, 0, 0
