# PR #3717: CSRPermitModule missed the EX_II (illegal instruction) trap for
#           an access to stimecmp/vstimecmp from a mode less privileged than M
#           when mcounteren.TM=0 or menvcfg.STCE=0.
#
#           The old expression was a piecewise OR of conditions that only
#           covered HS accesses to vstimecmp and HS/VS accesses to stimecmp:
#
#             rwStimecmp_EX_II = csrAccess && (
#               ((isModeHS && !mcounterenTM || !isModeM && !menvcfgSTCE) &&
#                 addr === vstimecmp) ||
#               (((isModeHS || isModeVS) && !mcounterenTM || !isModeM && !menvcfgSTCE) &&
#                 addr === stimecmp))
#
#           For a VS/VU access to the H-level CSR vstimecmp (0x24D) with
#           mcounteren.TM=0 and menvcfg.STCE=1 only the menvcfg term was
#           evaluated, so EX_II stayed 0.  The access still fails the
#           privilege table check and raises EX_VI (virtual instruction),
#           i.e. the architectural cause is 22 instead of 2.
#
#           The fix 533ad426 replaces the expression with
#             csrAccess && !isModeM && (!mcounterenTM || !menvcfgSTCE) &&
#               (addr === vstimecmp || addr === stimecmp)
#           so EX_II is raised for both addresses from any non-M mode.
#           Illegal instruction (2) has priority over virtual instruction
#           (22) in ExceptionNO.priorities, so the trap cause becomes 2.
#
# Scenario (M -> HS -> VS):
#   mcounteren.TM = 0, menvcfg.STCE = 1 (the reset value of menvcfg.STCE),
#   medeleg delegates illegal instruction (2) and virtual instruction (22)
#   to HS, hedeleg = 0 so nothing is taken in VS itself.
#   vsatp = Bare; hgatp = Sv39x4 with an identity 1GB leaf for GPA
#   0x8000_0000..0xBFFF_FFFF, so the VS stub executes at its own PA.
#   hstatus.SPV=1, sstatus.SPP=1, sret to the VS stub.
#   VS stub: csrr t0, 0x24D  (vstimecmp)   then ecall (fallback)
#
# buggy RTL (ecac006d5/9acb8f93): EX_VI only       -> scause 22 -> BUG pr3717
# fixed RTL (533ad426/753370f8):  EX_II wins       -> scause  2 -> PASS pr3717
#include "common.inc"
.option norvc
.option arch, +h

.equ CSR_MEDELEG,   0x302
.equ CSR_HEDELEG,   0x602
.equ CSR_MCOUNTEREN,0x306
.equ CSR_MENVCFG,   0x30a
.equ CSR_HSTATUS,   0x600
.equ CSR_HGATP,     0x680
.equ CSR_VSTIMECMP, 0x24d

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
  li s3, 2                    # 0 = buggy (scause 22), 1 = fixed (scause 2), 2 = error
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # delegate illegal instruction (2) and virtual instruction (22) to HS;
  # nothing to VS (hedeleg = 0)
  li t0, (1<<2)|(1<<22)
  csrw CSR_MEDELEG, t0
  csrw CSR_HEDELEG, zero

  # mcounteren.TM = 0, menvcfg.STCE = 1
  csrw CSR_MCOUNTEREN, zero
  li t0, 1
  slli t0, t0, 63
  csrw CSR_MENVCFG, t0

  la a0, msg_m
  call puts
  csrr s9, CSR_MENVCFG
  csrr s10, CSR_MCOUNTEREN
  PRV msg_menvcfg, s9
  PRV msg_mcounteren, s10

  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)              # MPP = S
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  la t0, hs_trap
  csrw stvec, t0
  csrw satp, zero

# ---- G-stage: Sv39x4 with an identity 1GB leaf for 0x8000_0000 ----------
  la t0, g_root
  srli t0, t0, 12
  li t1, (8 << 60)            # Sv39x4
  or t0, t0, t1
  csrw CSR_HGATP, t0
  csrr s8, CSR_HGATP
  PRV msg_hgatp, s8

  csrw vsatp, zero            # VS-stage translation off: VA == GPA

  fence
  .word 0x12000073            # sfence.vma zero, zero
  .word 0x62000073            # hfence.gvma zero, zero
  fence.i

  li t0, (1<<7)               # hstatus.SPV = 1
  csrs CSR_HSTATUS, t0
  li t0, (1<<8)               # sstatus.SPP = 1
  csrs sstatus, t0
  li t0, (1<<1)               # sstatus.SIE = 0
  csrc sstatus, t0
  la t0, vs_stub
  csrw sepc, t0
  sret

# ---- VS stub: read vstimecmp with mcounteren.TM = 0 ----------------------
.balign 4
vs_stub:
  csrr t0, CSR_VSTIMECMP      # buggy: EX_VI (22); fixed: EX_II (2)
  ecall                       # fallback only, should never be reached
  j .
.balign 4

# ---- HS trap handler -----------------------------------------------------
hs_trap:
  csrr s4, scause
  csrr s5, sepc
  csrr s6, stval
  csrr s7, 0x643              # htval
  la a0, msg_trap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  csrr a0, 0x643
  call puthex

  li s3, 2
  li t0, 2                    # illegal instruction -> fixed behaviour
  beq s4, t0, 1f
  li t0, 22                   # virtual instruction -> buggy behaviour
  beq s4, t0, 2f
  j 3f
1:
  li s3, 1
  j 3f
2:
  li s3, 0
3:
  ecall                       # mcause 9 -> M verdict

# ---- M trap handler ------------------------------------------------------
m_trap:
  csrr t0, mcause
  li t1, 9
  beq t0, t1, verdict
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt

# ---- verdict -------------------------------------------------------------
verdict:
  PRV msg_sc, s4
  PRV msg_sepc, s5
  PRV msg_flag, s3
  li t0, 1
  beq s3, t0, verdict_pass
  li t0, 0
  beq s3, t0, verdict_bug
  la a0, msg_err
  call puts
  j halt
verdict_pass:
  la a0, msg_pass
  call puts
  j halt
verdict_bug:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:          .asciz "IN_M\n"
msg_hs:         .asciz "IN_HS\n"
msg_menvcfg:    .asciz "MENVCFG "
msg_mcounteren: .asciz "MCOUNTEREN "
msg_hgatp:      .asciz "HGATP "
msg_trap:       .asciz "H_TRAP "
msg_mtrap:      .asciz "M_TRAP "
msg_sc:         .asciz "SCAUSE "
msg_sepc:       .asciz "SEPC "
msg_flag:       .asciz "RESULT "
msg_pass:       .asciz "PASS pr3717 VS access to vstimecmp with mcounteren.TM=0 raises illegal instruction (scause 2)\n"
msg_bug:        .asciz "BUG pr3717 VS access to vstimecmp with mcounteren.TM=0 raises virtual instruction (scause 22), EX_II missing\n"
msg_err:        .asciz "ERROR pr3717 unexpected trap cause\n"

.section .pt,"aw",@progbits
.balign 16384
g_root:                       # Sv39x4 root, 2048 entries (16KB)
  .space 2*8
  .dword 0x200000DF           # [2] 1GB leaf (G-stage: U=1), PPN 0x80000, identity PA 0x80000000
  .space (2048-3)*8
