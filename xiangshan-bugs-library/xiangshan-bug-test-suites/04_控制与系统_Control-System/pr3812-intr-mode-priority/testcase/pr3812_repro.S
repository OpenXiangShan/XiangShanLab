# PR #3812: the interrupt filter merged the M / HS / VS pending vectors with a
#           plain OR (InterruptFilter.scala:295):
#
#               val normalIntrVec = mIRVec | hsIRVec | vsMapHostIRVec
#
#           The winner was then picked by the group table in
#           TrapHandleModule (customHighest > localHigh > customMiddleHigh >
#           privArch(default) > ...).  Because "which mode the interrupt
#           belongs to" was not part of the priority, an HS/VS interrupt that
#           sits higher in that table could outrank a pending M-level
#           interrupt.  The fix (c5168940, "Debug > NMI > M > HS > VS")
#           changes it to a nested Mux so that a non-empty mIRVec masks the
#           HS and VS vectors entirely.
#
# Test (self-contained, no timer / external interrupt needed):
#   mip.LCOFIP (bit 13, custom "counter overflow", RW)  -> M-level interrupt
#   mip.SSIP   (bit 1,  RW) + mideleg.SSI=1             -> HS-level interrupt
#
#   Both are software-writable pending bits, so both can be asserted at the
#   same time.  In the default priority table SSI(1) comes BEFORE COI(13)
#   (InterruptBundle.scala interruptDefaultPrio = MEI,MSI,MTI,SEI,SSI,STI,
#   SGEI,VSEI,VSSI,VSTI,COI), so:
#
#     buggy : merged vector = {13,1} -> highest = SSI -> delegated to HS
#             -> first trap is an HS trap with scause = 1; while that handler
#                runs (sstatus.SIE=0) the still-pending LCOFI finally traps to
#                M with mcause = 13.  Observable: scause == 1.
#     fixed : mIRVec = {13} masks hsIRVec -> highest = LCOFI, not delegated
#             -> first trap goes straight to M with mcause = 13.
#             Observable: scause == 0 (never written).
#
#   Both versions end in the M handler with mcause=13, so the verdict reads
#   scause from M mode: 1 -> BUG, 0 -> PASS.
#
# Setup:
#   - M mode: mtvec=m_trap, stvec=hs_trap, PMP open, medeleg=0, hideleg=0,
#     mideleg.SSI=1, mie = LCOFIE|SSIE, mip = LCOFIP|SSIP, mstatus.MIE=0,
#     mstatus.SIE=1, MPP=S, mret -> HS.
#   - In HS the M-level LCOFI is visible regardless of MIE
#     (InterruptFilter.scala:259-263: mIRVec active when privState < ModeM),
#     and SSI is visible because sstatus.SIE=1 (hsIRVec).  mnstatus.NMIE
#     resets to 1 so disableAllIntr is deasserted.
#   - hs_trap spins; the pending M interrupt preempts it (in the buggy case).
#
# Verdict: mcause==13 && scause==0 -> PASS (fixed)
#          mcause==13 && scause==1 -> BUG  (buggy: HS SSI delivered first)
#          otherwise                -> ERROR
#include "common.inc"
.option norvc

.equ IRQ_SSI,   1
.equ IRQ_LCOFI, 13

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
  la t0, hs_trap
  csrw stvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  csrw medeleg, zero
  csrw hideleg, zero
  li t0, (1 << IRQ_SSI)        # SSI delegated to HS
  csrw mideleg, t0
  li t0, (1 << IRQ_LCOFI) | (1 << IRQ_SSI)
  csrw mie, t0
  li t0, (1 << IRQ_LCOFI) | (1 << IRQ_SSI)
  csrs mip, t0                 # M-level LCOFI + HS-level SSI both pending
  csrr s2, mip
  PRV msg_mip, s2
  csrr s3, mie
  PRV msg_mie, s3

  li t0, (1 << 1)              # mstatus.SIE = 1
  csrs mstatus, t0
  li t0, 0x1800                # clear MPP
  csrc mstatus, t0
  li t0, (1 << 11)             # MPP = S (HS)
  csrs mstatus, t0
  la a0, msg_m
  call puts
  la t0, hs_entry
  csrw mepc, t0
  mret

# ---- HS: the interrupt must be taken here (or straight to M in fixed RTL) --
.balign 4
hs_entry:
  la a0, msg_hs
  call puts
hs_spin:
  j hs_spin

# ---- HS trap handler: only entered by the buggy RTL (SSI wins) -------------
.balign 4
hs_trap:
hs_trap_spin:
  j hs_trap_spin

# ---- M trap handler --------------------------------------------------------
.balign 4
m_trap:
  csrr s4, mcause
  csrr s5, scause
  csrr s6, mepc
  la a0, msg_mtrap
  call puts
  PRV msg_mcause, s4
  PRV msg_scause, s5
  PRV msg_mepc, s6

  # mcause/scause are printed raw (bit63 = interrupt); compare the cause code
  slli s4, s4, 1
  srli s4, s4, 1
  slli s5, s5, 1
  srli s5, s5, 1
  li t0, IRQ_LCOFI
  bne s4, t0, verdict_err
  beqz s5, verdict_pass
  li t0, IRQ_SSI
  beq s5, t0, verdict_bug
  j verdict_err

# ---- verdict ---------------------------------------------------------------
.balign 4
verdict_pass:
  la a0, msg_pass
  call puts
  j halt
verdict_bug:
  la a0, msg_bug
  call puts
  j halt
verdict_err:
  la a0, msg_err
  call puts
  j halt

.section .rodata
msg_m:      .asciz "IN_M\n"
msg_hs:     .asciz "IN_HS\n"
msg_mip:    .asciz "MIP "
msg_mie:    .asciz "MIE "
msg_mtrap:  .asciz "M_TRAP\n"
msg_mcause: .asciz "MCAUSE "
msg_scause: .asciz "SCAUSE "
msg_mepc:   .asciz "MEPC "
msg_pass:   .asciz "PASS pr3812 M-level interrupt takes priority over a pending HS interrupt\n"
msg_bug:    .asciz "BUG pr3812 HS SSI delivered first while an M-level interrupt was pending\n"
msg_err:    .asciz "ERROR pr3812 unexpected mcause/scause\n"
