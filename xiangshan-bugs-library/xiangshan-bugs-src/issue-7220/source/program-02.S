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

    # Initialize v24 to recognizable non-zero pattern before enabling trigger
    vsetivli x0, 4, e32, m1, tu, ma
    csrw vstart, x0
    la t0, vec_init
    vl1r.v v24, (t0)

    # Configure Sdtrig mcontrol6 (match=3 lt, M/S/U=1, load=1, action=0)
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 16
    csrw tdata2, t0
    li t0, 0x60000000000001d9
    csrw tdata1, t0

    # Enable MIE/SIE so trigger can raise breakpoint exception in M-mode
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

    la a5, target_buf
    li a1, 8
test_load:
    vlse32.v v24, (a5), a1
    li a0, 1
    .4byte 0x0000006b

.align 2
trap_handler:
    li a0, 0
    .4byte 0x0000006b

.section .data
.align 4
vec_init:
    .dword 0xfedcba9876543210
    .dword 0x0123456789abcdef
.align 6
target_buf:
    .dword 0x1111111122222222
    .dword 0x3333333344444444
    .dword 0x5555555566666666
    .dword 0x7777777788888888
