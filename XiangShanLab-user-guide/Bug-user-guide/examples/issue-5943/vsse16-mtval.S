# SPDX-License-Identifier: Apache-2.0
# XiangShan #5943. Run in M-mode on the MinimalConfig EMU with --no-diff.
#ifndef TEST_VL
#define TEST_VL 25
#endif
.section .text.init, "ax"
.globl _start
_start:
    la t0, trap_handler
    csrw mtvec, t0
    li t0, 0x600                 # Enable vector state (mstatus.VS).
    csrs mstatus, t0
    li s3, 0x19
    li t4, 1
    vsetivli t0, TEST_VL, e8, m2, tu, mu
    li t1, TEST_VL
    bne t0, t1, wrong_setup

faulting_store:
    vsse16.v v20, (s3), t4
    j wrong_setup

.balign 4
trap_handler:
    csrr t0, mcause
    csrr t1, mepc
    csrr t2, mtval
    li t3, 7
    bne t0, t3, wrong_setup
    la t3, faulting_store
    bne t1, t3, wrong_setup
    beq t2, s3, expected
    .if TEST_VL == 25
    li t3, 0x31
    bne t2, t3, other_address
    la a1, msg_last
    li a0, 1
    j print
    .else
    j other_address
    .endif
expected:
    la a1, msg_first
    li a0, 0
    j print
other_address:
    la a1, msg_other
    li a0, 2
    j print
wrong_setup:
    la a1, msg_setup
    li a0, 3

# Use the emulator's UART and exit instruction. Preserve a0 as the exit code.
print:
    li t0, 0x40600000
    li t1, 3
    sb t1, 12(t0)
next_char:
    lbu t1, 0(a1)
    beqz t1, finish
wait_uart:
    lbu t2, 8(t0)
    andi t2, t2, 8
    bnez t2, wait_uart
    sb t1, 4(t0)
    addi a1, a1, 1
    j next_char
finish:
    .word 0x0005006b
    j finish

.section .rodata
msg_last:  .asciz "BUG #5943: mtval=0x31\n"
msg_first: .asciz "PASS: mtval=0x19\n"
msg_other: .asciz "FAIL: unexpected mtval\n"
msg_setup: .asciz "CHECK: vl, mcause or mepc\n"
