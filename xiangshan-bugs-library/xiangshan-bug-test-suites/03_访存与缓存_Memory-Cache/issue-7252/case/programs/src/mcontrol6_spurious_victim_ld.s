.option norvc
.section .text.init
.globl _start
_start:
    # Open PMP
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Pure M-mode, bare translation (satp = 0)
    csrw satp, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Configure Sdtrig mcontrol6 slot 0: EQ(0x80091000), load=1, m/s/u=1, action=0
    csrw mie, x0
    csrw sie, x0
    csrw 0x7a0, x0
    li t0, 0x80091000
    csrw 0x7a2, t0
    li t0, 0x6000000000000059
    csrw 0x7a1, t0

    # Enable MIE/SIE
    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop

    # Pre-warm cacheable addresses 0x80090040 and 0x80090000
    li a4, 0x80090040
    li a5, 0x80090000          # Does NOT match tdata2 = 0x80091000
    li a6, 0x80091000          # Trigger target VA
    sd x0, 0(a4)
    sd x0, 0(a5)
    ld t0, 0(a4)
    ld t1, 0(a5)
    fence rw, rw

    ld t0, 0(a4)
victim_ld:
    ld t1, 0(a5)               # Innocent load (VA 0x80090000 != tdata2)
younger_ld:
    ld t2, 0(a6)               # Expected trigger hit (VA 0x80091000 == tdata2)
    ld t3, 0(a6)
    ld t4, 0(a6)
    ld t5, 0(a6)
    li a0, 3
    .4byte 0x0000006b

.align 2
trap_handler:
    csrr a1, mepc
    csrr a2, mcause
    csrr a3, mtval
    li t0, 3
    bne a2, t0, fail_other
    la t0, victim_ld
    beq a1, t0, fail_victim_spurious
    la t0, younger_ld
    beq a1, t0, pass_expected
fail_other:
    li a0, 2
    .4byte 0x0000006b
fail_victim_spurious:
    li a0, 1
    .4byte 0x0000006b
pass_expected:
    li a0, 0
    .4byte 0x0000006b
