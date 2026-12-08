# PR #4064: vectored trap entry PC for VS-mode interrupts must use the
#           *mapped* vscause, not the host interrupt number.
#
# Before the fix (TrapHandleModule.scala):
#
#   pcFromXtvec = xtvec.addr + Mux(xtvec.mode === Vectored && hasIR,
#                                  interruptNO, 0.U)
#
# `interruptNO` is the bit position in the interrupt vector, i.e. the HOST
# numbering (VSSIP = 2, VSTIP = 6, VSEIP = 10).  But when the trap is taken
# into VS mode, TrapEntryVSEvent already writes vscause with the VS-level
# (supervisor) numbering (VSSIP -> SSIP = 1, VSTIP -> STIP = 5,
# VSEIP -> SEIP = 9).  So with a Vectored vstvec the hardware jumped to
#
#   bug : vstvec.base + 4 * 2 = base + 8     (vscause says 1!)
#   fix : vstvec.base + 4 * 1 = base + 4
#
# The fix adds adjustinterruptNO = interruptNO - 1 for
# InterruptNO.getVS when vsHasIR, used only in the vectoring offset.
#
# Test (VS software interrupt VSSIP, the simplest VS interrupt):
#   M  : PMP allow-all; mstatus.MPP=S -> mret to HS.
#        (mideleg[2] is hard-wired 1: VS interrupts always bypass M.)
#        mie.VSSIE = 1 so the va/vsie alias view is enabled.
#   HS : hideleg.VSSIE = 1 (re-delegate to VS), hvip.VSSIP = 1 (pending),
#        hstatus.SPV = 1, sstatus.SPP = 1 / SIE = 0, sret -> VS.
#   VS : vstvec = vstvec_base | 1 (Vectored), vsstatus.SIE = 1.
#        The pending VSSIP is then delivered to VS mode.
#
# vstvec_base holds three 4-byte trampolines:
#   base+0 : J vs_entry_other     (unexpected)
#   base+4 : J vs_entry_off1      (fixed: 4 * vscause = 4 * 1)
#   base+8 : J vs_entry_off2      (buggy: 4 * interruptNO = 4 * 2)
#
# Verdict:
#   entry offset == 4  and vscause == 0x8000000000000001 -> PASS pr4064
#   otherwise                                           -> BUG pr4064
#include "common.inc"

.equ MSTATUS_FS_VS, 0x6600        # FS = VS = Dirty(3)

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
  la t0, m_trap_default
  csrw mtvec, t0
  li t0, MSTATUS_FS_VS
  csrs mstatus, t0

  # PMP: entry 0 TOR [0, 2^56), R/W/X -- HS/VS fetch and MMIO pass
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # enable VSSIE in mie (mideleg[2] is read-only 1)
  li t0, 4
  csrs mie, t0
  csrr s1, mideleg
  csrr s2, mie
  PRV msg_mideleg, s1
  PRV msg_mie, s2

  la a0, msg_m
  call puts

  # enter HS: mstatus.MPP = S
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  # any unexpected HS-mode trap lands here (prints FAIL_STRAP)
  la t0, s_trap_default
  csrw stvec, t0

  # re-delegate VS interrupts to VS and make VSSIP pending
  li t0, 4
  csrs hideleg, t0
  csrs hvip, t0
  csrr s3, hideleg
  csrr s4, hvip
  PRV msg_hideleg, s3
  PRV msg_hvip, s4

  # hstatus.SPV = 1; sstatus.SPP = 1, sstatus.SIE = 0; sret -> VS
  li t0, (1<<7)
  csrs hstatus, t0
  li t0, (1<<8)
  csrs sstatus, t0
  li t0, (1<<1)
  csrc sstatus, t0
  la t0, vs_entry
  csrw sepc, t0
  sret

vs_entry:
  la a0, msg_vs
  call puts
  # vstvec = vstvec_base | 1 (Vectored); base is 4-byte aligned
  la t0, vstvec_base
  ori t0, t0, 1
  csrw stvec, t0
  csrr s7, stvec
  PRV msg_stvec, s7
  csrr s4, sie                 # VS view: SSIE must be 1
  csrr s5, sip                 # VS view: SSIP must be 1
  csrr s6, sstatus
  PRV msg_sie, s4
  PRV msg_sip, s5
  PRV msg_sstatus, s6

  # enable VS-mode interrupts; the pending VSSIP must now be delivered
  csrsi sstatus, 2
  li s10, 500
1:
  addi s10, s10, -1
  bnez s10, 1b

  # no trap within the window
  la a0, msg_notrap
  call puts
  la a0, msg_bug_notrap
  call puts
  j halt

# ---- vectored trap entry trampolines --------------------------------
# Each trampoline MUST occupy exactly 4 bytes (the hardware jumps to
# base + 4*offset), so disable the C extension here: a compressed `j`
# would be 2 bytes and shift the whole table.  Keeping the table in its
# own input section makes the linker honour the 64-byte alignment of the
# base (plain .balign inside .text is not enough here).
.section .text.vstvec_tbl,"ax",@progbits
.option push
.option norvc
.balign 64
vstvec_base:
  j vs_entry_other             # base+0
  j vs_entry_off1              # base+4  (4 * vscause = 4 * 1)
  j vs_entry_off2              # base+8  (4 * interruptNO = 4 * 2)
.option pop
.text

vs_entry_off1:
  li s9, 4
  j vs_common

vs_entry_off2:
  li s9, 8
  j vs_common

vs_entry_other:
  li s9, 0
  j vs_common

vs_common:
  la a0, msg_entry
  call puts
  mv a0, s9
  call putdec
  csrr s4, scause                # VS-mode view of vscause
  csrr s5, sepc                  # VS-mode view of vsepc
  csrr s6, stval                 # VS-mode view of vstval
  PRV msg_vscause, s4
  PRV msg_vsepc, s5
  PRV msg_vstval, s6

  # vscause must be {Interrupt=1, code=SSIP=1}
  li t0, 0x8000000000000001
  bne s4, t0, bad
  # trap entry must have gone through offset 4 * vscause = 4
  li t0, 4
  bne s9, t0, bad

  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:         .asciz "IN_M\n"
msg_hs:        .asciz "IN_HS\n"
msg_vs:        .asciz "IN_VS\n"
msg_mideleg:   .asciz "MIDELEG "
msg_mie:       .asciz "MIE "
msg_hideleg:   .asciz "HIDELEG "
msg_hvip:      .asciz "HVIP "
msg_stvec:     .asciz "VSTVEC "
msg_sie:       .asciz "VS_SIE "
msg_sip:       .asciz "VS_SIP "
msg_sstatus:   .asciz "VS_SSTATUS "
msg_notrap:    .asciz "NO_TRAP\n"
msg_entry:     .asciz "ENTRY_OFFSET "
msg_vscause:   .asciz "VSCAUSE "
msg_vsepc:     .asciz "VSEPC "
msg_vstval:    .asciz "VSTVAL "
msg_pass:      .asciz "PASS pr4064 VS interrupt vectored entry PC = base + 4*vscause\n"
msg_bug:       .asciz "BUG pr4064 VS interrupt vectored entry PC used host interrupt number\n"
msg_bug_notrap:.asciz "BUG pr4064 VSSIP was never delivered to VS mode\n"
