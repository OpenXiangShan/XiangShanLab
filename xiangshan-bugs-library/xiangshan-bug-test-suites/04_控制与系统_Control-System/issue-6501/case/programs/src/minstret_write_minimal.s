    .option norvc
    .section .text.init, "ax", @progbits
    .globl _start
_start:
    csrw 0x320, zero
    li t0, 0x1000
    csrw minstret, t0
    csrr t1, minstret
    addi t2, t0, 1
    bne t1, t2, expected_value
    la a0, msg_bug
    call puts
    li a0, 1
    .word 0x0005006b
1:
    j 1b
expected_value:
    la a0, msg_ok
    call puts
    li a0, 0
    .word 0x0005006b
2:
    j 2b
puts:
    mv t3, a0
    li t4, 0x4060000c
    li t5, 3
    sb t5, 0(t4)
    li t4, 0x40600004
    li s0, 0x40600008
3:
    lbu t5, 0(t3)
    beqz t5, 4f
    lbu t6, 0(s0)
    andi t6, t6, 8
    bnez t6, 3b
    sb t5, 0(t4)
    addi t3, t3, 1
    j 3b
4:
    ret

    .section .rodata
msg_bug:
    .asciz "RESULT: BUG minstret=X+1\n"
msg_ok:
    .asciz "RESULT: OK minstret=X\n"
