.section .text
.globl _start
_start:
    # Unlock PMP
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Enable FP/Vector (FS=Dirty, VS=Dirty) and set trap vector
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Clear triggers 0 and 1 cleanly before programming
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    csrw tdata1, x0
    li t0, 1
    csrw tselect, t0
    csrw tdata1, x0

    la a5, target_buf

    # T1: Store LT (target_buf + 16), chain=0, M/S/U=1, action=0
    li t0, 1
    csrw tselect, t0
    la t0, target_buf
    addi t0, t0, 16
    csrw tdata2, t0
    li t0, 0x60000000000001da
    csrw tdata1, t0

    # T0: Store GE (target_buf + 48), chain=1, M/S/U=1, action=0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 48
    csrw tdata2, t0
    li t0, 0x600000000000095a
    csrw tdata1, t0

    # Enable MIE and SIE
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

test_insn:
    .4byte 0x0047a00f          # cbo.zero (a5)
pass_no_trap:
    li a0, 0
    .4byte 0x0000006b

.align 2
trap_handler:
    csrw tselect, x0
    csrw tdata1, x0
    li t0, 1
    csrw tselect, t0
    csrw tdata1, x0
    csrr t0, mcause
    li t1, 3
    bne t0, t1, bug_other_trap
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, bug_other_trap
bug_false_trap_bp:
    li a0, 1
    .4byte 0x0000006b
bug_other_trap:
    li a0, 2
    .4byte 0x0000006b

.section .data
.align 6
target_buf:
    .dword 0x1111111122222222
    .dword 0x3333333344444444
    .dword 0x5555555566666666
    .dword 0x7777777788888888
    .dword 0x99999999aaaaaaaa
    .dword 0xbbbbbbbbcccccccc
    .dword 0xddddddddeeeeeeee
    .dword 0xffffffff00000000
