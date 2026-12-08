# PR #3845: rnum of aes64ks1i must be in 0x0..0xA; 0xB..0xF are reserved and
#           must raise illegal-instruction.
#
# Bug version 16534be3: DecodeUnit has no rnum check, so aes64ks1i with a
# reserved rnum decodes/executes as a normal BKU instruction.
#
# Fix 9c13e962 adds
#   RiscvInst.scala:  RNUM = inst(23,20); isRnumIllegal = RNUM > 0xA
#   DecodeUnit.scala: isAes64ks1iIllegal -> exceptionII
#
# aes64ks1i rd, rs1, rnum encoding (funct7=0011000, rs2[4]=1, rs2[3:0]=rnum,
# funct3=001, opcode=OP-IMM):
#   0x31000000 | rnum<<20 | rs1<<15 | 1<<12 | rd<<7 | 0x13
#   rd=a0(x10), rs1=s1(x9): base 0x31049513
#     rnum=0xA -> 0x31a49513 (legal, assembler-verified)
#     rnum=0xB -> 0x31b49513 (reserved)
#     rnum=0xF -> 0x31f49513 (reserved)
#
# Test (M mode, mstatus.FS/VS = Initial):
#   1. aes64ks1i a0, s1, 0xA   must NOT trap
#   2. .word 0x31b49513        must trap with mcause = 2
#   3. .word 0x31f49513        must trap with mcause = 2
#
# buggy RTL: trap count stays 0                 -> BUG pr3845
# fixed RTL: legal no trap, count 2, cause 2    -> PASS pr3845
#include "common.inc"
.option norvc
.option arch, +zknd

.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  csrw mie, zero

  # FS/VS = Initial (scalar crypto needs the extensions enabled)
  li t0, 0x2200
  csrs mstatus, t0

  li s2, 0                    # trap count
  li s4, 0                    # last mcause
  li s1, 0x0123456789ABCDEF
  li a0, 0

  # 1) legal rnum = 0xA: must not trap
  aes64ks1i a0, s1, 0xA
  mv s3, s2                   # s3 = traps after the legal instruction

  # 2) reserved rnum = 0xB: must trap
  .word 0x31b49513
  # 3) reserved rnum = 0xF: must trap
  .word 0x31f49513

  la a0, msg_legal
  call puts
  mv a0, s3
  call putdec
  la a0, msg_trapcnt
  call puts
  mv a0, s2
  call putdec
  PRV msg_cause, s4
  PRV msg_a0, a0

  bnez s3, bad                # the legal instruction trapped
  li t0, 2
  bne s2, t0, bad             # reserved bytes did not both trap
  li t0, 2
  bne s4, t0, bad             # wrong cause
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

.balign 4
m_trap:
  csrr t0, mcause
  mv s4, t0
  addi s2, s2, 1
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

.section .rodata
msg_legal:   .asciz "TRAPS_AFTER_LEGAL "
msg_trapcnt: .asciz "TRAPCNT "
msg_cause:   .asciz "mcause  "
msg_a0:      .asciz "a0      "
msg_pass:    .asciz "PASS pr3845 reserved aes64ks1i rnum raises illegal, rnum 0xa legal\n"
msg_bug:     .asciz "BUG pr3845 reserved aes64ks1i rnum not rejected in decode\n"
