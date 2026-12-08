# PR #3955: menvcfg.DTE must only control the *S-mode* view of mstatus.SDT
#           (sstatus.SDT) and the sstatus alias write.  The M-level field
#           mstatus.SDT itself must keep its value, and an sstatus alias
#           write must not shadow-write mstatus.SDT when DTE=0.
#
# bug RTL 7b274d12 (MachineLevel.scala MstatusModule):
#     writeSDT := Mux(menvcfg.DTE, (w.SDT && w.wen) ||
#                                  (wAliasSstatus.SDT && wAliasSstatus.wen), 0.U)
#     when (!menvcfg.DTE) { regOut.SDT := false.B }     // read of *mstatus* is 0
#
#   -> the sstatus alias field update (addOtherUpdate of wAliasSstatus) is
#      unconditional, so with DTE=0 a write of sstatus.SDT still lands in
#      reg.SDT (a shadow write), while every read of mstatus.SDT is forced 0.
#
# fix 5e3dd635:
#     writeSDT := (w.SDT && w.wen) || (DTE && alias.SDT && alias.wen)
#     when (!DTE && alias.SDT && alias.wen) { reg.SDT := reg.SDT }
#     sstatus.SDT := regOut.SDT && menvcfg.DTE
#
# Test (M mode, menvcfg.DTE reset value is 0):
#   A) DTE=0; csrs mstatus, 1<<24; read mstatus.SDT
#        buggy: 0 (read masked)        fixed: 1 (real field value)
#      read sstatus.SDT: 0 in both (S-mode view is gated by DTE)
#   B) DTE=1; csrc mstatus, 1<<24 (clear SDT); DTE=0; csrs sstatus, 1<<24
#      (alias write); DTE=1; read mstatus.SDT
#        buggy: 1 (alias shadow write leaked into mstatus)
#        fixed: 0 (alias write blocked while DTE=0)
#   PASS requires A==1 and B==0.
#
# buggy RTL: A=0, B=1 -> BUG pr3955
# fixed RTL: A=1, B=0 -> PASS pr3955
#include "common.inc"
.option norvc

.equ MSTATUS_SDT, (1 << 24)
.equ MENVCFG_DTE, (1 << 59)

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

  # make sure DTE=0 (it is the reset value as well)
  li t0, MENVCFG_DTE
  csrrc zero, 0x30a, t0          # menvcfg.DTE = 0
  csrr s7, 0x30a
  srli s7, s7, 59
  andi s7, s7, 1
  PRV msg_dte0, s7               # expect 0x0

  # ---- A: direct mstatus.SDT write while DTE=0 ---------------------------
  li t0, MSTATUS_SDT
  csrs mstatus, t0               # mstatus.SDT = 1
  csrr s1, mstatus
  srli s1, s1, 24
  andi s1, s1, 1
  PRV msg_a_m, s1                # buggy 0x0, fixed 0x1
  csrr s2, sstatus
  srli s2, s2, 24
  andi s2, s2, 1
  PRV msg_a_s, s2                # 0x0 in both (S view is && DTE)

  # ---- clear SDT again with DTE=1 ---------------------------------------
  li t0, MENVCFG_DTE
  csrs menvcfg, t0               # DTE = 1
  li t0, MSTATUS_SDT
  csrc mstatus, t0               # mstatus.SDT = 0
  csrr s3, mstatus
  srli s3, s3, 24
  andi s3, s3, 1
  PRV msg_clr, s3                # expect 0x0 in both
  bnez s3, v_err

  # ---- B: sstatus alias write of SDT while DTE=0 -------------------------
  li t0, MENVCFG_DTE
  csrrc zero, 0x30a, t0          # DTE = 0 again
  li t0, MSTATUS_SDT
  csrs sstatus, t0               # alias write: buggy shadow-writes reg.SDT
  li t0, MENVCFG_DTE
  csrs menvcfg, t0               # DTE = 1 to expose the shadowed value
  csrr s4, mstatus
  srli s4, s4, 24
  andi s4, s4, 1
  PRV msg_b_m, s4                # buggy 0x1, fixed 0x0

  # ---- verdict -----------------------------------------------------------
  li t0, 1
  bne s1, t0, v_bug
  bnez s4, v_bug
  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt
v_err:
  la a0, msg_err
  call puts
  j halt

# ---- unexpected trap ------------------------------------------------------
m_trap:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  la a0, msg_err
  call puts
  j halt

.section .rodata
msg_dte0:   .asciz "DTE "
msg_a_m:    .asciz "A_MSTATUS_SDT "
msg_a_s:    .asciz "A_SSTATUS_SDT "
msg_clr:    .asciz "CLR_SDT "
msg_b_m:    .asciz "B_MSTATUS_SDT "
msg_mtrap:  .asciz "FAIL_MTRAP "
msg_pass:   .asciz "PASS pr3955 mstatus.SDT keeps its value with DTE=0 and the sstatus alias write is blocked\n"
msg_bug:    .asciz "BUG pr3955 DTE=0 forces mstatus.SDT to 0 / sstatus alias write shadows mstatus.SDT\n"
msg_err:    .asciz "ERROR pr3955 unexpected state\n"
