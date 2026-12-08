.section .text.init
.globl _start
.option norvc

_start:
    la t0, trap_handler
    csrw mtvec, t0

    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    csrw satp, zero
    csrw medeleg, zero
    csrw mideleg, zero
    csrw 0x603, zero

    li t0, 0x10180000
    csrw pmpaddr0, t0
    li t0, 0x10180400
    csrw pmpaddr1, t0
    li t0, -1
    csrw pmpaddr2, t0
    li t0, 0x0F080F
    csrw pmpcfg0, t0

    la t0, u_entry
    csrw mepc, t0
    csrr t0, mstatus
    li t1, -0x21801
    and t0, t0, t1
    csrw mstatus, t0
    mret

.balign 4
u_entry:
    li t0, 0x40600005
    li t1, 0x4141414141414141
    sd t1, 0(t0)
    ecall
    .word 0x0000006b

.balign 4
trap_handler:
    csrr t0, mcause
    csrw pmpcfg0, zero
    li t1, 6
    beq t0, t1, do_bug
    li t1, 7
    beq t0, t1, do_fix
    j do_halt

do_bug:
    la a1, str_bug
    j print_and_halt

do_fix:
    la a1, str_fix
    j print_and_halt

do_halt:
    .word 0x0000006b

print_and_halt:
    li t2, 0x40600004
print_loop:
    lbu t3, 0(a1)
    beq t3, x0, print_done
    sb t3, 0(t2)
    addi a1, a1, 1
    j print_loop
print_done:
    li t3, 0x0a
    sb t3, 0(t2)
    .word 0x0000006b

.section .rodata
.balign 4
str_bug:
    .asciz "ISSUE4094_BUG_CAUSE6"
str_fix:
    .asciz "ISSUE4094_FIX_CAUSE7"
