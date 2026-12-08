# PR #3989: CSR access to IMSIC must use the registered wdata/op.
#
# Bug (NewCSR.scala):  private val csrAccess = wenLegal || ren
# Fix:                 private val csrAccess = wenLegalReg || RegNext(ren)
#
# toAIA.wdata.bits.{op,data} are RegNext(io.in.bits.{op,src}), i.e. they are
# valid one cycle AFTER the CSR instruction is presented.  The AIA IMSIC
# (imsic_csr_reg.sv) commits a write only when i_csr_addr_vld (= csr_rd) and
# i_csr_wdata_vld are high in the SAME cycle.  In the bug version addr_vld is
# asserted from the combinational wenLegal/ren, i.e. one cycle too early, so
# an isolated mireg write is committed with the stale (previous-cycle) op/src
# or dropped entirely.
#
# Test: write 5 to mireg at miselect=0x72 (eithreshold, RW, readable), then
# read it back.  Bug: read-back is not 5 (0 or a stale value); Fix: 5.
#include "common.inc"
.option norvc
.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0

  # PMP: allow everything in M mode (defensive; M mode bypasses PMP anyway)
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x1F
  csrw pmpcfg0, t0

  la a0, str_start
  call puts

  # select IMSIC CSR 0x72 = EITHRESHOLD
  li t0, 0x72
  csrw 0x350, t0

  # let the CSR pipeline drain so the next CSR instruction issues in its
  # first valid cycle (exercises the one-cycle access/wdata misalignment)
  .rept 32
  nop
  .endr

  # mireg write: eithreshold := 5
  li t0, 5
  csrw 0x351, t0

  # let the write settle, then read the register back
  .rept 16
  nop
  .endr
  csrr t1, 0x351
  mv s2, t1

  la a0, str_read
  call puts
  mv a0, s2
  call puthex

  li t0, 5
  beq s2, t0, pass
  la a0, str_bug
  call puts
  j halt

pass:
  la a0, str_pass
  call puts
  j halt

m_trap:
  la a0, str_trap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  j halt

.section .rodata
str_start: .asciz "pr3989 start\n"
str_read:  .asciz "pr3989 mireg[miselect=0x72] = "
str_pass:  .asciz "PASS pr3989 IMSIC eithreshold write reached the interrupt file\n"
str_bug:   .asciz "BUG pr3989 IMSIC eithreshold write was lost/corrupted (read-back != 5)\n"
str_trap:  .asciz "UNEXPECTED_TRAP mcause="
