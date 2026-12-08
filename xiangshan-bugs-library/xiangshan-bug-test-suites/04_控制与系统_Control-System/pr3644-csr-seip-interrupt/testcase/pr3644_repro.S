# PR #3644: NewCSR feeds intrMod with mip.regOut instead of mip.rdataFields,
# so a non-delegated SEIP (from the PLIC S-context output) never raises an
# interrupt.
#
# Bug  (XiangShan 65b2b1ea): intrMod.io.in.mip := mip.regOut
#       regOut.SEIP only carries the software-writable mvip.SEIP bit.
# Fix  (XiangShan e2216eca): intrMod.io.in.mip := mip.rdataFields
#       rdataFields.SEIP = regOut.SEIP || platformIRP.SEIP || aiaToCSR.seip
#
# Test shape (program runs in S-mode, SEI deliberately NOT delegated so the
# interrupt is a machine-level cause 9):
#   1. mie.SEIE = 1, mideleg.SEIE = 0, mstatus.MIE = 0 (irrelevant in S mode)
#   2. PLIC source 1: priority 1, enabled only in the S context, threshold 0
#   3. raise SimMMIO intrGen bit0 (0x40070000), wait 1500 loop iterations
#   4. bug  -> no interrupt; wait expires, TIMEOUT printed, result = BUG
#      fix  -> machine trap with mcause = 0x8000000000000009, result = PASS
#include "common.inc"
.option norvc

.section .text.init,"ax",@progbits
.globl _start
_start:
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x6600
  csrs mstatus, t0
  li t0, 0x3fffffffffff
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  li sp, 0x80100000
  li t0, 0x200
  csrs mie, t0               # SEIE
  csrw mideleg, zero         # SEI NOT delegated -> machine-level interrupt
  la t0, s_trap
  csrw stvec, t0
  li t0, 0x3c000000
  li t1, 1
  sw t1, 4(t0)               # PLIC source 1 priority = 1
  li t0, 0x3c002080
  li t1, 2
  sw t1, 0(t0)               # enable source 1 for S context
  li t0, 0x3c201000
  sw zero, 0(t0)             # S context threshold = 0
  li t0, 2
  csrs sstatus, t0           # SIE
  la t0, s_entry
  csrw mepc, t0
  li t0, 0x1800
  csrc mstatus, t0
  li t0, 0x0800
  csrs mstatus, t0           # MPP = S
  mret

s_entry:
  la t3, phase
  li t4, 1
  sw t4, 0(t3)
  li t0, 0x40070000
  li t1, 1
  sw t1, 0(t0)               # raise interrupt generator bit0
  li t2, 1500
wait:
  addi t2, t2, -1
  bnez t2, wait
  # timeout: no interrupt was raised
  la t3, phase
  li t4, 2
  sw t4, 0(t3)
  la a0, msg_timeout
  call puts
  ecall                      # -> m_trap, mcause = 9 (ecall from S)

s_trap:
  csrr t0, scause
  la t3, rec
  sd t0, 0(t3)
  ecall

m_trap:
  li t0, 0x40070000
  sw zero, 0(t0)             # drop the interrupt generator source
  csrr s2, mcycle
  la s0, rec
  sd s2, 48(s0)              # mcycle
  csrr s2, mcause
  sd s2, 8(s0)
  csrr s2, mip
  sd s2, 16(s0)
  csrr s2, sip
  sd s2, 24(s0)
  li t0, 0x3c001000
  lw s2, 0(t0)
  sd s2, 32(s0)              # PLIC pending
  li t0, 0x3c201004
  lw s2, 0(t0)
  sd s2, 40(s0)              # claim
  sw s2, 0(t0)               # complete
  la s0, rec
  ld a0, 48(s0)              # mcycle
  call puthex
  ld a0, 8(s0)               # mcause
  call puthex
  ld a0, 16(s0)              # mip
  call puthex
  ld a0, 24(s0)              # sip
  call puthex
  ld a0, 32(s0)              # PLIC pending
  call puthex
  ld a0, 40(s0)              # PLIC claim
  call puthex
  la s0, rec
  ld s2, 8(s0)
  li t0, 0x8000000000000009
  beq s2, t0, pass
  la a0, msg_bug
  call puts
  j halt
pass:
  la a0, msg_pass
  call puts
  j halt

.section .data
.balign 8
phase:  .word 0
.balign 8
rec:    .space 64
.section .rodata
msg_timeout: .asciz "TIMEOUT pr3644\n"
msg_pass:    .asciz "PASS pr3644\n"
msg_bug:     .asciz "BUG pr3644\n"
