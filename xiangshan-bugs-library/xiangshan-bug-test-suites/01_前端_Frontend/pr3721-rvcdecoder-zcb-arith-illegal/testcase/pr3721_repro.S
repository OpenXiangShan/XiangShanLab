# PR #3721: the RVC expander (rocket-chip RVCDecoder, used by
# PreDecode.RVCExpander in the IFU) wrongly marked every Zcb arithmetic
# instruction as illegal on RV64.
#
# Buggy q1_ill entry for funct3=100:
#   def arith_res = x(12,10).andR && (if (xLen == 32) true.B else x(6) === 1.U)
#   Seq(..., arith_res, ...)
# All Zcb arithmetic encodings have x[12:10] = 111 and x[6:5] = 11
# (e.g. c.zext.b = 0x9d61, c.mul a4,a5 = 0x9f5d), so on RV64 they were all
# flagged illegal by the frontend.  The fix removes arith_res, so they
# expand and execute normally.
#
# The program executes c.zext.b / c.sext.b / c.zext.h / c.sext.h /
# c.zext.w / c.not / c.mul and self-checks the results.  Any trap means
# the instruction was rejected -> BUG.  Correct results -> PASS.
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  la a0, msg_in
  call puts

  li a0, 0x1ff
  .2byte 0x9d61              # c.zext.b a0
  li t0, 0xff
  bne a0, t0, fail1

  li a1, 0x8000
  .2byte 0x9ded              # c.sext.h a1
  li t0, 0xffffffffffff8000
  bne a1, t0, fail2

  li a2, 0xFFFFFFFFDEADBEEF
  .2byte 0x9e71              # c.zext.w a2
  li t0, 0xDEADBEEF
  bne a2, t0, fail3

  li a3, 0x0F0F0F0F
  .2byte 0x9ef5              # c.not a3
  li t0, 0xfffffffff0f0f0f0
  bne a3, t0, fail4

  li a4, 7
  li a5, 6
  .2byte 0x9f5d              # c.mul a4, a5
  li t0, 42
  bne a4, t0, fail5

  li s0, 0x80
  .2byte 0x9c65              # c.sext.b s0
  li t0, 0xffffffffffffff80
  bne s0, t0, fail6

  li s1, 0x8001
  .2byte 0x9ce9              # c.zext.h s1
  li t0, 0x8001
  bne s1, t0, fail7

  la a0, msg_pass
  call puts
  j halt

fail1: la a0, msg_f1; j fail_common
fail2: la a0, msg_f2; j fail_common
fail3: la a0, msg_f3; j fail_common
fail4: la a0, msg_f4; j fail_common
fail5: la a0, msg_f5; j fail_common
fail6: la a0, msg_f6; j fail_common
fail7: la a0, msg_f7
fail_common:
  call puts
  la a0, msg_bug
  call puts
  j halt

m_trap:
  la a0, msg_bug
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt

.section .rodata
msg_in:   .asciz "IN_ZCB_ARITH\n"
msg_pass: .asciz "PASS pr3721 all Zcb arith instructions legal and correct\n"
msg_bug:  .asciz "BUG pr3721 Zcb arith instruction rejected/miscomputed\n"
msg_f1:   .asciz "FAIL_1 zext.b\n"
msg_f2:   .asciz "FAIL_2 sext.h\n"
msg_f3:   .asciz "FAIL_3 zext.w\n"
msg_f4:   .asciz "FAIL_4 not\n"
msg_f5:   .asciz "FAIL_5 mul\n"
msg_f6:   .asciz "FAIL_6 sext.b\n"
msg_f7:   .asciz "FAIL_7 zext.h\n"
