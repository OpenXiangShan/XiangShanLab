.macro EXPECT reg, val
  li t6, \val
  bne \reg, t6, fail
.endm
.macro SLOW
  li t2, 1000000007
  divu t1, t2, t3
  divu t1, t1, t3
  divu t1, t1, t3
  divu t1, t1, t2
.endm
.macro FSLOW
  fdiv.d f10, f12, f13
  fdiv.d f10, f10, f13
  fsqrt.d f10, f10
.endm
.option norelax
.option rvc
.text
.globl _start
_start:
  la t0, trap
  csrw mtvec, t0
  li t0, (1 << 13)                 // mstatus.FS = initial
  csrs mstatus, t0
  li t3, 3
  la t0, fpconst
  fld f12, 0(t0)                   // 4.0
  fld f13, 8(t0)                   // 2.0
// ---- case 6: ordinary CSRs after older writes of the same CSR
  li s0, 0
1:
  SLOW
  csrw mscratch, s0
  csrr a0, mscratch
  bne a0, s0, fail
  csrw sscratch, t1                // t1 = 0 from SLOW
  csrsi sscratch, 5
  csrr a0, sscratch
  EXPECT a0, 5
  csrci sscratch, 1
  csrrs a0, sscratch, x0
  EXPECT a0, 4
  la a1, trap
  addi a1, a1, 4
  csrw stvec, a1
  csrr a0, stvec
  bne a0, a1, fail
  FSLOW
  li a2, 0x1234
  csrrw x0, mscratch, a2
  csrrsi a0, mscratch, 0
  EXPECT a0, 0x1234
  addi s0, s0, 1
  li t0, 40
  blt s0, t0, 1b
// ---- case 7: nonexistent CSR read on a wrong path (branch resolved late) must not trap
  li s0, 0
1:
  SLOW
  addi a1, t1, 1                   // a1 = 1, available only after the divides
  bnez a1, 2f                      // always taken
  csrr a0, dpc                     // debug-mode only: illegal if it ever commits
  j fail
2:
  addi s0, s0, 1
  li t0, 40
  blt s0, t0, 1b
  li a0, 0
.balign 4
pass_trap:
  .word 0x0005006b                 // XiangShan/NEMU trap
2:
  j 2b
fail:
  li a0, 1
.balign 4
fail_trap:
  .word 0x0005006b                 // XiangShan/NEMU trap (a different pc)
3:
  j 3b
.balign 4
trap:                              // any trap is a failure
  li a0, 2
  j fail_trap
.balign 8
fpconst:
  .double 4.0, 2.0
