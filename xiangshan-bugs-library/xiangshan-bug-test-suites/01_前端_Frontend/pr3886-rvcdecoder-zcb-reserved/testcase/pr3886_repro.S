# PR #3886: add the reserved-space check for Zcb arithmetic encodings in
# the rocket-chip RVCDecoder (frontend RVC expander).
#
# Zcb arith (q1, funct3=100, x[12:10]=111, x[6:5]=11) uses x[4:2] to pick
# the operation; 0b110 and 0b111 are reserved.  After #3721 those
# encodings were not flagged illegal in the frontend, so they expanded to
# opcode 0 (the decoder's `unimp = 0.U`), i.e. the backend saw instruction
# 0x00000000 and raised an illegal-instruction exception with mtval = 0
# instead of mtval = the original 16-bit encoding.
# The fix adds
#   def zcb_res = x(12,10).andR && x(6,3).andR
# so the reserved encodings are rejected before expansion and mtval keeps
# the original instruction bits.
#
# Program: execute .2byte 0x9d79 (c.zext.b-like encoding with x[4:2]=110)
# and inspect the illegal-instruction trap.
#   fixed : mcause=2, mtval=0x9d79
#   buggy : mcause=2, mtval=0x0   (expanded to 0), or no trap at all
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  la a0, msg_in
  call puts

  # sanity: a legal Zcb arith instruction runs (c.zext.b a0)
  li a0, 0x1ff
  .2byte 0x9d61
  li t0, 0xff
  bne a0, t0, v_legal_bad

  .2byte 0x9d79              # reserved Zcb arith encoding
  # no trap -> fall through and report BUG
  j v_no_trap

m_trap:
  csrr s1, mcause
  csrr s2, mepc
  csrr s3, mtval
  la a0, msg_trap
  call puts
  mv a0, s1
  call puthex
  mv a0, s2
  call puthex
  mv a0, s3
  call puthex
  li t0, 2
  bne s1, t0, v_bad_cause
  li t0, 0x9d79
  bne s3, t0, v_bad_tval
  la a0, msg_pass
  call puts
  j halt

v_bad_tval:
  la a0, msg_bad_tval
  call puts
  j halt
v_bad_cause:
  la a0, msg_bad_cause
  call puts
  j halt
v_no_trap:
  la a0, msg_no_trap
  call puts
  j halt
v_legal_bad:
  la a0, msg_legal_bad
  call puts
  j halt

.section .rodata
msg_in:       .asciz "IN_ZCB_RES\n"
msg_trap:     .asciz "TRAP "
msg_pass:     .asciz "PASS pr3886 reserved Zcb arith encoding illegal with original mtval\n"
msg_bad_tval: .asciz "BUG pr3886 reserved Zcb arith trap has wrong mtval (expanded to 0)\n"
msg_bad_cause:.asciz "BUG pr3886 unexpected trap cause\n"
msg_no_trap:  .asciz "BUG pr3886 reserved Zcb arith encoding executed without trap\n"
msg_legal_bad:.asciz "FAIL legal c.zext.b miscomputed\n"
