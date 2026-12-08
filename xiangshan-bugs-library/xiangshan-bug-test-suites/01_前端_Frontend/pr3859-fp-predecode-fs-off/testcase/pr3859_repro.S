# PR #3859 (fixes issue #3864): a compressed FP load/store executed with
#           mstatus.FS = Off must raise illegal-instruction in *predecode*,
#           so that the trap reports mtval = the original 16-bit encoding.
#
# Issue #3864: with FS=0, `fld fa0, 288(sp)` (assembler-compressed to
#   c.fldsp fa0, 288(sp), encoding 0x3512) traps with mcause=2 as it should,
#   but XiangShan's mtval is the *expanded 32-bit* fld encoding while
#   NEMU/Spike report mtval = 0x3512 (the original compressed encoding).
#
# Root cause: the compressed instruction is expanded in the frontend
# (RVCExpander), and the FS=Off illegal check happens later on the expanded
# 32-bit instruction; the reported faulting instruction is the expansion.
#
# Fix 71b6c42e:
#   - CustomCSRCtrlIO gets fsIsOff (= csrMod.io.toDecode.illegalInst.fsIsOff),
#     wired through Frontend into IFU
#   - RVCExpander gets an io.fsIsOff input and passes it to RVCDecoder
#     (rocket-chip d24ca81a), which raises EX_II for c.fp when FS is off, so
#     the compressed instruction itself is reported illegal.
#
# Test (M mode, mstatus.FS = Off):
#   - control: c.ld (integer compressed load) must stay legal, value checked
#   - c.fld   fs0, 0(a1)
#   - c.fsd   fs0, 8(a1)
#   - c.fldsp fs0, 0(sp)
#   - c.fsdsp fs0, 0(sp)
#   For every trap the handler compares mtval with the instruction word at
#   mepc (16-bit zero-extended for compressed encodings, 32-bit otherwise).
#
# buggy RTL (e3e0af7d): the traps are taken (expanded fld/fsd are caught by
#   the decode-side fsIsOff check), but mtval holds the expanded 32-bit
#   encoding -> mtval mismatches > 0                       -> BUG pr3859
# fixed RTL (71b6c42e): four mcause=2 traps, mtval == original compressed
#   encoding for all four, integer c.ld untouched          -> PASS pr3859
#
# (The CL-format compressed loads only accept x8..x15, so the base is a1=x11
#  and the control destination is a0=x10.)
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  csrw mie, zero

  # FS = Off
  li t0, (3<<13)
  csrc mstatus, t0

  li s5, 0                    # mtval mismatch count
  li s6, 0                    # trap index

  la a1, buf
  li t0, 0x1122334455667788
  sd t0, 0(a1)
  sd zero, 8(a1)

  # control: integer compressed load with FS = Off must be legal
  c.ld a0, 0(a1)
  li t0, 0x1122334455667788
  bne a0, t0, v_legal_bad
  la t1, trap_count
  ld t2, 0(t1)
  bnez t2, v_legal_trap

  # c.fp instructions with FS = Off: illegal (predecode) after the fix
  c.fld   fs0, 0(a1)
  c.fsd   fs0, 8(a1)
  c.fldsp fs0, 0(sp)
  c.fsdsp fs0, 0(sp)

  la t1, trap_count
  ld s2, 0(t1)
  la a0, msg_cnt
  call puts
  mv a0, s2
  call puthex
  csrr s3, mcause
  la a0, msg_cause
  call puts
  mv a0, s3
  call puthex
  ld s4, 8(a1)
  la a0, msg_mem8
  call puts
  mv a0, s4
  call puthex
  la a0, msg_mis
  call puts
  mv a0, s5
  call putdec

  # per-trap evidence: mtval, mepc, expected(insn at mepc)
  li s7, 0
print_loop:
  la t1, mtvals
  slli t2, s7, 3
  add t1, t1, t2
  ld a0, 0(t1)
  call puthex
  la t1, mepcs
  slli t2, s7, 3
  add t1, t1, t2
  ld a0, 0(t1)
  call puthex
  la t1, exps
  slli t2, s7, 3
  add t1, t1, t2
  ld a0, 0(t1)
  call puthex
  addi s7, s7, 1
  li t0, 4
  blt s7, t0, print_loop

  li t0, 4
  bne s2, t0, v_bug       # not all four c.fp traps taken
  li t0, 2
  bne s3, t0, v_bad_cause
  bnez s4, v_buf_changed  # c.fsd must not have stored anything
  bnez s5, v_bad_mtval    # mtval must be the original (compressed) encoding
  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt
v_bad_cause:
  la a0, msg_bad_cause
  call puts
  j halt
v_buf_changed:
  la a0, msg_buf_changed
  call puts
  j halt
v_bad_mtval:
  la a0, msg_bad_mtval
  call puts
  j halt
v_legal_trap:
  la a0, msg_legal_trap
  call puts
  j halt
v_legal_bad:
  la a0, msg_legal_bad
  call puts
  j halt

# ---- M-mode trap handler ------------------------------------------------
# Counts the trap, records mtval, compares mtval with the instruction at
# mepc, and advances mepc (RVC-aware).
.balign 4
m_trap:
  la t1, trap_count
  ld t2, 0(t1)
  addi t2, t2, 1
  sd t2, 0(t1)

  csrr t0, mepc
  csrr t3, mtval
  lhu t4, 0(t0)
  li t5, 3
  and t6, t4, t5
  bne t6, t5, 1f
  lwu t4, 0(t0)               # 32-bit instruction: full word expected
  addi t6, t0, 4
  j 2f
1:
  addi t6, t0, 2              # compressed: 16-bit zero-extended expected
2:
  la t1, mtvals
  slli t2, s6, 3
  add t1, t1, t2
  sd t3, 0(t1)
  la t1, mepcs
  add t1, t1, t2
  sd t0, 0(t1)
  la t1, exps
  add t1, t1, t2
  sd t4, 0(t1)
  addi s6, s6, 1
  beq t3, t4, 3f
  addi s5, s5, 1
3:
  csrw mepc, t6
  mret

.section .rodata
msg_cnt:         .asciz "TRAPCNT "
msg_cause:       .asciz "mcause  "
msg_mem8:        .asciz "mem[8]  "
msg_mis:         .asciz "MTVAL_MISMATCH "
msg_pass:        .asciz "PASS pr3859 c.fp illegal at predecode with FS=0, mtval is the original compressed encoding\n"
msg_bug:         .asciz "BUG pr3859 c.fp instructions not trapped with mstatus.FS=0\n"
msg_bad_mtval:   .asciz "BUG pr3859 c.fp mtval is the expanded encoding instead of the original compressed instruction\n"
msg_bad_cause:   .asciz "FAIL pr3859 wrong mcause for c.fp trap\n"
msg_buf_changed: .asciz "FAIL pr3859 c.fsd stored data with FS=0\n"
msg_legal_trap:  .asciz "FAIL pr3859 integer c.ld trapped with FS=0\n"
msg_legal_bad:   .asciz "FAIL pr3859 integer c.ld returned wrong data\n"

.section .bss
.balign 64
buf:        .space 16
trap_count: .space 8
mtvals:     .space 32
mepcs:      .space 32
exps:       .space 32
