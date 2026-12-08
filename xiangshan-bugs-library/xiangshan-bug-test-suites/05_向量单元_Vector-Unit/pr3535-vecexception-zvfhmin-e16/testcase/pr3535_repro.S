# #3535 repro: VecExceptionGen.fpEewIllegal used
#   (((!doubleFpInst || !ZvfhminInst) && SEW==1) || SEW==0)
# so the two Zvfhmin conversion instructions (VFWCVT.F.F.V, VFNCVT.F.F.W)
# were flagged illegal at SEW=16, although they are exactly the
# half<->single conversions Zvfhmin adds.  The fix changes the term to
#   (((!doubleFpInst && !ZvfhminInst) && SEW==1) || SEW==0)
# so only plain FP arithmetic (which would need Zvfh) stays illegal at
# SEW=16.
#
# Program (M-mode): enable FS+VS, then
#   1. SEW=16 vector widening conversion: vfwcvt.f.f.v v2, v1
#      (4 x f16 -> 4 x f32) and check the f32 results;
#   2. SEW=16 vector narrowing conversion: vfncvt.f.f.w v6, v4
#      (4 x f32 -> 4 x f16) and check the f16 results;
#   3. control: vfadd.vv at SEW=16 must still raise illegal instruction
#      (the fix only allows the Zvfhmin conversions, not FS=16 arithmetic).
# bug RTL: step 1 traps with mcause=2 (illegal) -> FAIL.
# fixed RTL: both conversions compute correctly, control traps once -> PASS.
#include "common.inc"
.option norvc
.option arch, +zvfhmin

.equ SRC16, 0x80180000
.equ OUT32, 0x80180040
.equ SRC32, 0x80180100
.equ OUT16, 0x80180140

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
  li t0, (0x3 << 13) | (0x3 << 9)   # mstatus.FS=3, mstatus.VS=3
  csrs mstatus, t0

  # source data: f16 [1.0, -2.5, 0.5, 3.0]; f32 [1.0, -2.5, 0.5, 3.0]
  li t0, SRC16
  li t1, 0x42003800C1003C00      # f16 [1.0, -2.5, 0.5, 3.0]
  sd t1, 0(t0)
  li t0, SRC32
  li t1, 0xC02000003F800000
  sd t1, 0(t0)
  li t1, 0x404000003F000000
  sd t1, 8(t0)

  la a0, msg_m
  call puts

  # ---- 1. widening f16 -> f32 with SEW=16 ----
  vsetivli zero, 4, e16, m1, ta, ma
  li a0, SRC16
  li a1, OUT32
  vle16.v v1, (a0)
  vfwcvt.f.f.v v2, v1
  vse32.v v2, (a1)

  # ---- 2. narrowing f32 -> f16 with SEW=16 ----
  vsetivli zero, 4, e16, m1, ta, ma
  li a0, SRC32
  li a1, OUT16
  vle32.v v4, (a0)
  vfncvt.f.f.w v6, v4
  vse16.v v6, (a1)

  # ---- 3. check results ----
  li s0, 0                        # mismatch count
  li t0, OUT32
  la t1, exp32
  li t3, 4
1:
  lwu t2, 0(t0)
  lwu t4, 0(t1)
  beq t2, t4, 2f
  addi s0, s0, 1
2:
  addi t0, t0, 4
  addi t1, t1, 4
  addi t3, t3, -1
  bnez t3, 1b

  li t0, OUT16
  la t1, exp16
  li t3, 4
3:
  lhu t2, 0(t0)
  lhu t4, 0(t1)
  beq t2, t4, 4f
  addi s0, s0, 1
4:
  addi t0, t0, 2
  addi t1, t1, 2
  addi t3, t3, -1
  bnez t3, 3b

  la a0, msg_mism
  call puts
  mv a0, s0
  call putdec
  la a0, msg_nl
  call puts

  # ---- 4. control: vfadd.vv at SEW=16 must still be illegal ----
  li s1, 0                        # count of the expected illegal trap
  vsetivli zero, 4, e16, m1, ta, ma
ctrl_vfadd:
  vfadd.vv v2, v1, v1
ctrl_after:
  la a0, msg_ctrl
  call puts
  mv a0, s1
  call putdec
  la a0, msg_nl
  call puts

  bnez s0, fail_halt
  li t0, 1
  bne s1, t0, fail_halt
  la a0, msg_pass
  call puts
  li a0, 0
  j halt_code

fail_halt:
  li a0, 1
halt_code:
  .word 0x0000006b
  j halt_code

# ---- trap handler -------------------------------------------------------
m_trap:
  csrr t0, mcause
  li t1, 2                        # illegal instruction
  bne t0, t1, mt_bad
  csrr t0, mepc
  la t1, ctrl_vfadd
  bne t0, t1, mt_bad
  addi t0, t0, 4                  # skip the expected-illegal vfadd
  csrw mepc, t0
  addi s1, s1, 1
  mret

mt_bad:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  la a0, msg_nl
  call puts
  la a0, msg_fail
  call puts
  j fail_halt

.section .rodata
msg_m:    .asciz "IN_M\n"
msg_mism: .asciz "MISMATCH "
msg_ctrl: .asciz "CTRL_ILLEGAL_TRAPS "
msg_nl:   .asciz "\n"
msg_mtrap:.asciz "M_TRAP "
msg_pass: .asciz "PASS pr3535\n"
msg_fail: .asciz "FAIL pr3535\n"
.align 3
exp32: .word 0x3F800000, 0xC0200000, 0x3F000000, 0x40400000
exp16: .half 0x3C00, 0xC100, 0x3800, 0x4200

.section .pt,"aw",@progbits
.align 12
pt_dummy: .zero 8
