# pr3577 repro: illegal privilege-mode encodings written to mstatus.MPP and
# mnstatus.MNPP must be ignored (WARL legalization).
#
#  mstatus.MPP is PrivMode (bits 12:11) and only U(0)/S(1)/M(3) are legal;
#  value 2 is reserved.  Same for mnstatus.MNPP.  The fix adds
#  PrivMode.isLegal = isOneOf(U,S,M), so a csrw with MPP/MNPP=2 leaves the
#  field unchanged.
#
#  The program reads the fields before/after writing 2 (illegal) and 1
#  (legal, control).  It prints every read-back, then checks:
#    MST2.MPP == 0 (unchanged from reset U)
#    MST1.MPP == 1 (legal S accepted)
#    MNS2.MNPP == 0
#    MNS1.MNPP == 1
#  Baseline stores 2 in both fields -> BUG; fixed RTL keeps them -> PASS.
#include "common.inc"
.option norvc

.equ MNSTATUS, 0x744

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80200000
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  la a0, msg_start
  call puts

  # initial values (reset: MPP=U, MNPP=U, NMIE=1)
  csrr s0, mstatus
  la a0, msg_mst0
  call puts
  mv a0, s0
  call puthex
  csrrs s1, MNSTATUS, zero
  la a0, msg_mns0
  call puts
  mv a0, s1
  call puthex

  call wave_begin

  # 1) mstatus.MPP = 2 (reserved encoding)
  li t0, (2 << 11)
  csrw mstatus, t0
  csrr s2, mstatus
  la a0, msg_mst2
  call puts
  mv a0, s2
  call puthex

  # 2) mstatus.MPP = 1 (legal S), control
  li t0, (1 << 11)
  csrw mstatus, t0
  csrr s3, mstatus
  la a0, msg_mst1
  call puts
  mv a0, s3
  call puthex

  # 3) mnstatus.MNPP = 2 (reserved), keep NMIE=1
  li t0, (2 << 11) | (1 << 3)
  csrrw zero, MNSTATUS, t0
  csrrs s4, MNSTATUS, zero
  la a0, msg_mns2
  call puts
  mv a0, s4
  call puthex

  # 4) mnstatus.MNPP = 1 (legal), keep NMIE=1
  li t0, (1 << 11) | (1 << 3)
  csrrw zero, MNSTATUS, t0
  csrrs s5, MNSTATUS, zero
  la a0, msg_mns1
  call puts
  mv a0, s5
  call puthex

  call wave_end

  # verdict: bits 12:11 of each read-back
  srli t0, s2, 11
  andi t0, t0, 3
  bnez t0, bad                  # MST2.MPP must stay 0
  srli t0, s3, 11
  andi t0, t0, 3
  li t1, 1
  bne t0, t1, bad               # MST1.MPP must be 1
  srli t0, s4, 11
  andi t0, t0, 3
  bnez t0, bad                  # MNS2.MNPP must stay 0
  srli t0, s5, 11
  andi t0, t0, 3
  bne t0, t1, bad               # MNS1.MNPP must be 1
  la a0, msg_pass
  call puts
  j halt

bad:
  la a0, msg_bug
  call puts
  j halt

m_trap:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_start: .asciz "START pr3577\n"
msg_mst0:  .asciz "MST0 "
msg_mst2:  .asciz "MST2 "
msg_mst1:  .asciz "MST1 "
msg_mns0:  .asciz "MNS0 "
msg_mns2:  .asciz "MNS2 "
msg_mns1:  .asciz "MNS1 "
msg_mtrap: .asciz "MTRAP "
msg_pass:  .asciz "PASS pr3577 (illegal MPP/MNPP=2 rejected, legal 1 kept)\n"
msg_bug:   .asciz "BUG pr3577 (illegal MPP/MNPP=2 stored)\n"
