# #3515 "Fix mip implementation" -- diagnostic / control program.
#
# PR #3515 contains two commits:
#   14d856d964  MachineLevel.scala: mip.LCOFIP default assignment -> elsewhen(lcofiReq)
#   60b1c0814f  VirtualSupervisorLevel.scala: the vsip LocalIP write-through
#               gate to hvip used mvien[13] instead of hvien[13]
#
# The manifest baseline RTL (b6262ab3, "出现Bug时的RTL版本号") is the base of
# the PR branch and predates NewCSR (introduced 2024-03-08).  It has no
# NewCSR module, no hvien/mvien CSRs and no LCOFI fields at all, so the
# changed expressions do not exist in that build.  This program probes the
# exact CSR fields the PR touches and pins the *fixed* behaviour:
#
#   A. field probes      : mip[13], hvien[13], mvien[13], hvip[13], vsip[13]
#   B. T1 (hvien gate)   : hideleg[13]=0, hvien[13]=1, mvien[13]=0,
#                          write vsip.LCOFIP=1 -> vsip/hvip must both read 1
#   C. T2 (negative ctl) : hideleg[13]=0, hvien[13]=0, mvien[13]=1,
#                          write vsip.LCOFIP=1 -> vsip/hvip must both stay 0
#                          (the pre-fix code wrongly gated on mvien, so it
#                          would have accepted this write)
#
# A trap handler recovers from illegal-instruction traps so that CSRs that do
# not exist on the older baseline are reported as 0xdead instead of aborting.
#
# fix-side emu (contains the fix): A -> 0x2000, B -> 0x2000/0x2000,
#                                  C -> 0/0  => PASS pr3515
# baseline emu (no NewCSR / no hvien / no LCOFI): hvien/mvien trap,
#                                  every value 0     => BUG pr3515
#include "common.inc"
.option norvc

.equ HVIEN,   0x608
.equ MVIEN,   0x308
.equ HVIP,    0x645
.equ VSIP,    0x244
.equ MIP,     0x344
.equ HIDELEG, 0x603
.equ MIDELEG, 0x303

.macro ARM
  la t0, trap_armed
  li t1, 1
  sd t1, 0(t0)
  la t0, trap_fired
  sd zero, 0(t0)
.endm

.macro DISARM
  la t0, trap_armed
  sd zero, 0(t0)
.endm

# write csr; an illegal-instruction trap is absorbed and only flagged
.macro WRCSR csr, srcreg
  ARM
  csrw \csr, \srcreg
  DISARM
.endm

# read csr into dst (dst must not be t0/t1); trap -> 0xdead; then print
.macro RDCSR lbl, csr, dst
  ARM
  csrr \dst, \csr
  la t0, trap_fired
  ld t1, 0(t0)
  DISARM
  beqz t1, 9f
  li \dst, 0xdead
9:
  la a0, \lbl
  call puts
  mv a0, \dst
  call puthex
.endm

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

# ---- A. field probes ----------------------------------------------------
  li t2, 0x2000
  WRCSR MIP, t2
  RDCSR msg_mip, MIP, s0
  mv s4, s0                 # mip[13] read-back

  li t2, 0x2000
  WRCSR HVIEN, t2
  RDCSR msg_hvien, HVIEN, s0
  mv s3, s0                 # hvien[13] read-back

  li t2, 0x2000
  WRCSR MVIEN, t2
  RDCSR msg_mvien, MVIEN, s0
  mv s5, s0                 # mvien[13] read-back

  RDCSR msg_hvip0, HVIP, s0
  RDCSR msg_vsip0, VSIP, s0

# ---- B. T1: write vsip.LCOFIP with hvien=1, mvien=0 --------------------
  csrw HIDELEG, zero
  csrw MIDELEG, zero
  li t2, 0x2000
  WRCSR HVIEN, t2           # hvien[13] = 1
  WRCSR MVIEN, zero         # mvien[13] = 0
  WRCSR HVIP, zero
  WRCSR VSIP, zero
  li t2, 0x2000
  WRCSR VSIP, t2            # write vsip.LCOFIP = 1
  RDCSR msg_t1_vsip, VSIP, s0
  mv s8, s0
  RDCSR msg_t1_hvip, HVIP, s0
  mv s9, s0

# ---- C. T2: same write with hvien=0, mvien=1 (must be dropped) ---------
  WRCSR HVIP, zero
  WRCSR VSIP, zero
  WRCSR HVIEN, zero         # hvien[13] = 0
  li t2, 0x2000
  WRCSR MVIEN, t2           # mvien[13] = 1
  li t2, 0x2000
  WRCSR VSIP, t2            # write vsip.LCOFIP = 1
  RDCSR msg_t2_vsip, VSIP, s0
  mv s10, s0
  RDCSR msg_t2_hvip, HVIP, s0
  mv s11, s0

# ---- verdict ------------------------------------------------------------
  li t0, 0xdead
  beq s3, t0, fail          # hvien does not exist
  li t0, 0x2000
  bne s3, t0, fail          # hvien[13] not writable
  bne s4, t0, fail          # mip[13] not writable
  bne s8, t0, fail          # T1: vsip[13] not set
  bne s9, t0, fail          # T1: hvip[13] not set
  bnez s10, fail            # T2: vsip[13] must stay 0
  bnez s11, fail            # T2: hvip[13] must stay 0
  la a0, msg_pass
  call puts
  j halt
fail:
  la a0, msg_bug
  call puts
  j halt

m_trap:
  csrr t0, mcause
  li t1, 2
  bne t0, t1, m_unexpected
  la t0, trap_armed
  ld t1, 0(t0)
  beqz t1, m_unexpected
  li t1, 1
  la t0, trap_fired
  sd t1, 0(t0)
  la t0, trap_armed
  sd zero, 0(t0)
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret
m_unexpected:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  la a0, msg_bug
  call puts
  j halt

.section .data
.balign 8
trap_armed: .dword 0
trap_fired: .dword 0

.section .rodata
msg_mip:    .asciz "A_MIP    "
msg_hvien:  .asciz "A_HVIEN  "
msg_mvien:  .asciz "A_MVIEN  "
msg_hvip0:  .asciz "A_HVIP   "
msg_vsip0:  .asciz "A_VSIP   "
msg_t1_vsip: .asciz "T1_VSIP  "
msg_t1_hvip: .asciz "T1_HVIP  "
msg_t2_vsip: .asciz "T2_VSIP  "
msg_t2_hvip: .asciz "T2_HVIP  "
msg_mtrap:  .asciz "M_TRAP   "
msg_pass:   .asciz "PASS pr3515\n"
msg_bug:    .asciz "BUG pr3515\n"
