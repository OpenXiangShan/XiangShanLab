# EXPECT: 0,1,1,1,0,1,1,0,0,0,0,0,0,0,0,0
# NCHECK: 7
#
# issue-6381: with menvcfg.DTE=0 and mstatus.SDT=1, writing sstatus.SIE=1
# must leave SIE=1. sstatus.SDT is read-only zero when DTE=0, so the sstatus
# write carries no SDT=1 side effect.
  .equ UART_TX, 0x40600004

  .section .text.init
  .globl _start
_start:
  la t0, trap_handler
  csrw mtvec, t0

  # Record menvcfg.DTE (reset 0); result[0] must be 0.
  csrr t0, menvcfg
  srli t0, t0, 59
  andi s1, t0, 1

  # Case 1 (issue trigger): menvcfg.DTE=0, set mstatus.SDT=1, then set sstatus.SIE=1.
  li t0, (1 << 24)
  csrrs zero, mstatus, t0
  li t0, (1 << 1)
  csrrs zero, sstatus, t0

  csrr t1, sstatus
  csrr t2, mstatus

  andi t0, t1, (1 << 1)
  snez s2, t0                 # result[1]: sstatus.SIE after write (expected 1)
  andi t0, t2, (1 << 1)
  snez s3, t0                 # result[2]: mstatus.SIE after write (expected 1)
  srli t0, t2, 24
  andi s4, t0, 1              # result[3]: mstatus.SDT remains 1 (expected 1)
  srli t0, t1, 24
  andi s5, t0, 1              # result[4]: sstatus.SDT reads 0 (expected 0)

  # Case 2 (control): clear mstatus.SDT and SIE, then set sstatus.SIE=1.
  li t0, ((1 << 24) | (1 << 1))
  csrc mstatus, t0
  li t0, (1 << 1)
  csrrs zero, sstatus, t0
  csrr t1, sstatus
  csrr t2, mstatus
  andi t0, t1, (1 << 1)
  snez s6, t0                 # result[5]: control sstatus.SIE (expected 1)
  andi t0, t2, (1 << 1)
  snez s7, t0                 # result[6]: control mstatus.SIE (expected 1)

  # Pack 16 result bytes.
  la a3, result
  sb s1, 0(a3)
  sb s2, 1(a3)
  sb s3, 2(a3)
  sb s4, 3(a3)
  sb s5, 4(a3)
  sb s6, 5(a3)
  sb s7, 6(a3)
  sb zero, 7(a3)
  sb zero, 8(a3)
  sb zero, 9(a3)
  sb zero, 10(a3)
  sb zero, 11(a3)
  sb zero, 12(a3)
  sb zero, 13(a3)
  sb zero, 14(a3)
  sb zero, 15(a3)

print_result:
  la s0, result
  la s1, expected
  li s2, 16
  li s3, 0                    # mismatch bitmap
  li s4, 0                    # byte index
  la t0, ncheck
  lbu s5, 0(t0)
  la a0, msg
  jal ra, puts
1:
  lbu a0, 0(s0)
  jal ra, puthex
  lbu t0, 0(s0)
  lbu t1, 0(s1)
  bgeu s4, s5, 2f
  beq t0, t1, 2f
  li t2, 1
  sll t2, t2, s4
  or s3, s3, t2
2:
  addi s0, s0, 1
  addi s1, s1, 1
  addi s4, s4, 1
  bne s4, s2, 1b
  li a0, '\n'
  jal ra, putc
  snez a0, s3                 # 0 = match -> GOOD TRAP, 1 = mismatch -> HIT BAD TRAP
  .word 0x0005006b
3:
  j 3b

putc:
  li t3, UART_TX
  sb a0, 0(t3)
  ret

puts:
  mv t4, ra
  mv t5, a0
4:
  lbu a0, 0(t5)
  beqz a0, 5f
  jal ra, putc
  addi t5, t5, 1
  j 4b
5:
  mv ra, t4
  ret

puthex:
  mv t4, ra
  mv t5, a0
  li a0, ' '
  jal ra, putc
  srli a0, t5, 4
  jal ra, nib
  andi a0, t5, 15
  jal ra, nib
  mv ra, t4
  ret

nib:
  li t6, 10
  blt a0, t6, 6f
  addi a0, a0, ('a' - 10)
  j putc
6:
  addi a0, a0, '0'
  j putc

  .align 2
trap_handler:
  csrr t0, mcause
  la t1, unexpected_cause
  sb t0, 0(t1)
  la a0, msg_trap
  jal ra, puts
  csrr a0, mcause
  andi a0, a0, 0xff
  jal ra, puthex
  li a0, '\n'
  jal ra, putc
  li a0, 2
  .word 0x0005006b
7:
  j 7b

  .section .rodata
msg:      .asciz "RESULT:"
msg_trap: .asciz "UNEXPECTED TRAP MCAUSE:"

  .align 4
expected:
  .byte 0,1,1,1,0,1,1,0,0,0,0,0,0,0,0,0
ncheck:
  .byte 7

  .section .data
  .align 4
result:   .zero 16
unexpected_cause: .byte 0
