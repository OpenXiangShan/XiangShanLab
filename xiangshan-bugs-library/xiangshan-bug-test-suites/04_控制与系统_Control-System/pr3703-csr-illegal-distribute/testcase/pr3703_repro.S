# PR #3703: the distributed (shadow) CSR write to the PMP/PMA unit must be
#           gated by the CSR legality check, not by the raw write enable.
#
# Bug version 0861ab05, backend/fu/wrapper/CSR.scala:
#
#   custom.distribute_csr.w.valid := csrWen
#
# where csrWen = valid && (CSRRW || CSRRS/CSRC with rs1 != 0), i.e. it does
# NOT include permitMod.io.out.hasLegalWen.  The PMP module (which owns the
# PMP/PMA copy used by the memory pipeline) applies any distributed write:
#
#   MaskedRegMap.generate(mapping, w.bits.addr, rdata, w.valid, w.bits.data)
#
# The architectural copy in NewCSR (pmpEntryMod.io.in.wen := wenLegal) does
# check legality.  So an *illegal* CSR write (e.g. a PMP write from S mode,
# which must raise illegal-instruction and change nothing) still updates the
# PMP shadow: the CSR read-back still shows the old value while the memory
# pipeline starts enforcing the new one.
#
# The fix (676ddb73) passes wenLegal out of NewCSR:
#
#   io.distributedWenLegal := wenLegal
#   custom.distribute_csr.w.valid := csrMod.io.distributedWenLegal
#
# Test:
#   M  : PMP entry 0 = TOR [0, 2^46) R/W/X (allow-all), mret -> S.
#   S  : load a word (must succeed), then execute
#          csrw pmpcfg0, zero
#        which is an illegal CSR write in S mode (mcause 2, no effect).
#   M  : handler advances mepc and mrets back to S.
#   S  : load the same word again, then ecall to M.
#   M  : read pmpcfg0 (architectural copy) and compare.
#
#   - fixed RTL: the illegal write never reaches the PMP unit; the second
#     load succeeds and pmpcfg0 still reads 0x0f              -> PASS
#   - buggy RTL: PMP entry 0 became A=OFF in the memory pipeline; the
#     second load (or its fetch) raises an access fault               -> BUG
#
# Verdict: second load == 0x12345678 && pmpcfg0 == 0x0f -> PASS pr3703
#include "common.inc"
.option norvc

.equ SANITY, 0x12345678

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
  csrw medeleg, zero

  # PMP entry 0: TOR [0, 2^46), R/W/X
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  csrr s7, pmpcfg0
  PRV msg_pmpcfg, s7

  # mstatus.MPP = S
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

s_entry:
  la a0, msg_s
  call puts
  la t0, sdata
  lw s1, 0(t0)                # sanity load with PMP entry 0 active
  PRV msg_ld1, s1

  # illegal in S mode: PMP CSRs are M-mode only.  The architectural copy
  # must not change; the bug leaks the write to the distributed PMP unit.
  csrw pmpcfg0, zero

s_after:
  la t0, sdata
  lw s2, 0(t0)                # must still succeed
  PRV msg_ld2, s2
  ecall                       # cause 9, not delegated -> M

# ---- M-mode trap handler ----------------------------------------------
m_trap:
  csrr t0, mcause
  li t1, 2
  beq t0, t1, m_illegal
  li t1, 9
  beq t0, t1, m_ecall
  # instruction/load access fault (or anything else): the PMP shadow was
  # modified by the illegal CSR write
  mv s5, t0
  la a0, msg_other
  call puts
  PRV msg_mcause, s5
  csrr s6, mepc
  PRV msg_mepc, s6
  la a0, msg_bug
  call puts
  j halt

m_illegal:
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

m_ecall:
  csrr s4, pmpcfg0            # architectural copy (NewCSR)
  la a0, msg_rep
  call puts
  PRV msg_ld1, s1
  PRV msg_ld2, s2
  PRV msg_pmpcfg, s4

  li t0, SANITY
  bne s1, t0, v_bug
  bne s2, t0, v_bug
  li t0, 0x0F
  bne s4, t0, v_bug
  la a0, msg_pass
  call puts
  j halt
v_bug:
  la a0, msg_bug
  call puts
  j halt

.section .data
.balign 8
sdata: .word SANITY

.section .rodata
msg_pmpcfg: .asciz "pmpcfg0 "
msg_s:      .asciz "IN_S\n"
msg_ld1:    .asciz "ld1     "
msg_ld2:    .asciz "ld2     "
msg_rep:    .asciz "REPORT\n"
msg_other:  .asciz "M_TRAP\n"
msg_mcause: .asciz "mcause  "
msg_mepc:   .asciz "mepc    "
msg_pass:   .asciz "PASS pr3703 illegal CSR write did not update the distributed PMP copy\n"
msg_bug:    .asciz "BUG pr3703 illegal CSR write leaked into the distributed PMP copy\n"
