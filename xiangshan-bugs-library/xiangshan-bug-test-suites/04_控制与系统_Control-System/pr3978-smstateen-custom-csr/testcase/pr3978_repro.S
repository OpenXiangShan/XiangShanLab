# PR #3978: Smstateen custom-bit check has its address decode inverted.
#
# bug RTL fad7803d (CSRPermitModule.scala):
#   private val csrIsUCustom = (addr(11,8) =/= "b1000".U) ||
#                              (addr(11,6) =/= "b100011".U)
#   private val allCustom    = csrIsHVSCustom || csrIsSCustom || csrIsUCustom
#   accessCustom_EX_II = allCustom && (!isModeM && !mstateen0.C || ...)
#
# With the inverted (=/=) decode csrIsUCustom is true for almost every CSR
# address (e.g. sstatus=0x100, mstatus=0x300, ...).  Therefore, once M-mode
# clears mstateen0.C, *every* CSR access from S/VS takes the illegal-
# instruction exception.
#
# fix ad15bdb2:
#   csrIsUCustom = (addr(11,8) === "b1000".U) ||
#                  (addr(11,6) === "b110011".U)      // [0x800,0x8ff],[0xcc0,0xcff]
#   (plus the AIA stopi/hstateen0.AIA fix and removal of rwCustom_EX_II)
#
# Test:
#   M: PMP entry 0 = TOR [0, 2^46) RWX (S-mode needs it);
#      medeleg = 0; mstateen0.C reset value is 1.
#   Phase 0 (control, mstateen0.C=1): mret to S, S executes
#      csrr t0, sstatus ; ecall
#      -> ecall from S traps to M with mcause 9 in both versions.
#   M: back to M, clear mstateen0.C (CSR 0x30C bit 0), enter S again.
#   Phase 1 (mstateen0.C=0): S executes
#      csrr t0, sstatus ; ecall
#      buggy: the sstatus access itself traps with mcause 2 (illegal)
#      fixed: sstatus read succeeds, then ecall gives mcause 9
#
# buggy RTL: phase1 mcause=2 -> BUG pr3978
# fixed RTL: phase1 mcause=9 -> PASS pr3978
#include "common.inc"
.option norvc

.equ MSTATEEN0, 0x30c
.equ MSTATEEN0_C, (1 << 0)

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

  # PMP entry 0: TOR [0, 2^46), R/W/X -- S-mode must be able to fetch/load
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  csrr s6, MSTATEEN0
  PRV msg_st0, s6                # mstateen0 with C=1 (reset)

  li s1, 0                       # 0 = control phase, 2 = test phase
  # MPP = S
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1 << 11)
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

# ---- back in M after the control phase -----------------------------------
m_after_ctrl:
  la a0, msg_ctrl_ok
  call puts

  # clear mstateen0.C
  li t0, MSTATEEN0_C
  csrrc zero, MSTATEEN0, t0
  csrr s7, MSTATEEN0
  PRV msg_st1, s7                # bit0 must now be 0

  li s1, 2                       # test phase
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1 << 11)
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

# ---- S-mode stub ---------------------------------------------------------
s_entry:
  csrr t0, sstatus               # legal for S; buggy rejects it when C=0
  ecall                          # S ecall -> M (medeleg=0), mcause 9

# ---- M-mode trap handler -------------------------------------------------
m_trap:
  csrr t0, mcause
  mv s8, t0
  li t1, 2
  beq t0, t1, m_illegal
  li t1, 9
  beq t0, t1, m_ecall
  la a0, msg_mtrap
  call puts
  mv a0, s8
  call puthex
  csrr a0, mepc
  call puthex
  la a0, msg_err
  call puts
  j halt

m_illegal:
  li t1, 2
  beq s1, t1, v_bug              # illegal S CSR access with C=0 -> buggy
  la a0, msg_ill_ctrl
  call puts
  mv a0, s8
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  la a0, msg_err
  call puts
  j halt

m_ecall:
  li t1, 0
  beq s1, t1, m_ctrl_done        # control phase ecall
  la a0, msg_pass
  call puts
  j halt

m_ctrl_done:
  la a0, msg_ctrl
  call puts
  li t0, 0x1800
  csrc mstatus, t0               # clear MPP
  csrs mstatus, t0               # MPP = M (11)
  la t0, m_after_ctrl
  csrw mepc, t0
  mret

v_bug:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_st0:      .asciz "MSTATEEN0_C1 "
msg_st1:      .asciz "MSTATEEN0_C0 "
msg_ctrl:     .asciz "CTRL_PHASE ecall\n"
msg_ctrl_ok:  .asciz "CTRL_OK\n"
msg_ill_ctrl: .asciz "FAIL_ILL_IN_CTRL\n"
msg_mtrap:    .asciz "FAIL_MTRAP "
msg_pass:     .asciz "PASS pr3978 S-mode sstatus access stays legal with mstateen0.C=0\n"
msg_bug:      .asciz "BUG pr3978 every S-mode CSR access is illegal while mstateen0.C=0\n"
msg_err:      .asciz "ERROR pr3978 unexpected state\n"
