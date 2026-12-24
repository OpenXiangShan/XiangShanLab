  .text
  .globl _start
_start:
  li t0, 0x200
  csrs mstatus, t0
  li t0, 128
  vsetvli t1, t0, e8, m8, ta, ma
  vmv.v.i v0, 5
  li t0, 1
  vsetvli t1, t0, e8, m8, ta, ma
  la a0, dst
  addi a0, a0, 7
  vse8.v v0, (a0)
  .rept 40
  addi t2, t2, 1
  .endr
  la a0, dst          # read back with scalar loads so a wrong memory value reaches a GPR
  ld s2, 0(a0)
  ld s3, 8(a0)
  ld s4, 16(a0)
  ld s5, 120(a0)
  ld s6, 128(a0)
  .rept 20
  addi t2, t2, 1
  .endr
  li a0, 0
  .word 0x0000006b
1: j 1b
  .align 6
dst: .fill 256, 1, 0xaa
