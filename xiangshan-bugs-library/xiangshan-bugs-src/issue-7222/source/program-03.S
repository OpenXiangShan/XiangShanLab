.option norvc
.section .text.init
.globl _start
_start:
    # Open PMP (allow RWX across all physical memory)
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Enable FP/Vector state (FS=Dirty, VS=Dirty) and set trap vector
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    vsetivli x0, 1, e64, m1, tu, ma
    csrw vstart, x0

    # Configure Sdtrig mcontrol6: type=6, match=0 (EQ), M/S/U=1, store=1, action=0
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 0x10
    csrw tdata2, t0
    li t0, 0x600000000000005a
    csrw tdata1, t0

    # Enable MIE/SIE so trigger raises breakpoint exception
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

    la a5, target_buf
    addi a5, a5, 0x0c
test_insn:
    vsse64.v v24, (a5), x0
fail_no_trap:
    li a0, 3
    .4byte 0x0000006b

.align 2
trap_handler:
    csrw tdata1, x0
    csrr t0, mcause
    li t1, 3
    bne t0, t1, fail_bad_cause_or_epc
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, fail_bad_cause_or_epc

    csrr t2, mtval
    la t3, target_buf
    addi t3, t3, 0x10
    beq t2, t3, pass_trap
    beq t2, t0, bug_mtval_is_pc

fail_other_mtval:
    li a0, 2
    .4byte 0x0000006b

bug_mtval_is_pc:
    li a0, 1
    .4byte 0x0000006b

fail_bad_cause_or_epc:
    li a0, 4
    .4byte 0x0000006b

pass_trap:
    li a0, 0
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
