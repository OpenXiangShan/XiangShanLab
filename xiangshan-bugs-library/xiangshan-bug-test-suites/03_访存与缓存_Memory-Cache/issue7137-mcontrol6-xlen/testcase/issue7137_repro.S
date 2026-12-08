.option norvc
.section .text.init, "ax"
.globl _start
_start:
    la t0, trap_handler
    csrw mtvec, t0

    li t0, -1
    csrw 0x3b0, t0
    li t0, 0x1f
    csrw 0x3a0, t0

    csrw satp, zero
    csrw 0x302, zero
    csrw 0x303, zero
    csrw 0x603, zero

    li s0, 0

    csrw 0x7a0, zero
    csrw 0x7a1, zero
    csrw 0x7a2, zero

    li t0, 1
    slli t0, t0, 50
    csrw 0x7a2, t0

    li t0, 6
    slli t0, t0, 60
    li t1, 0x1D1
    or t0, t0, t1
    csrw 0x7a1, t0

    fence rw, rw
    csrr t3, 0x7a1
    fence rw, rw
    nop
    nop
    nop
    nop

    csrr t0, mstatus
    li t1, 0x1800
    not t1, t1
    and t0, t0, t1
    li t1, 0x800
    or t0, t0, t1
    li t1, 0x20000
    not t1, t1
    and t0, t0, t1
    csrw mstatus, t0

    la t0, smode_entry
    csrw mepc, t0
    mret

smode_entry:
    la a1, test_data
    ld t1, 0(a1)
    ecall
    j m_print

.align 2
trap_handler:
    csrr t0, mcause
    li t1, 3
    beq t0, t1, handle_break
    li t1, 9
    beq t0, t1, m_print
    li s0, 0
    j m_print

handle_break:
    csrw 0x7a1, zero
    li s0, 1
    csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    mret

m_print:
    beq s0, zero, m_bug

m_fixed:
    li t1, 0x40600004
    li t0, 0x49
    sb t0, 0(t1)
    li t0, 0x53
    sb t0, 0(t1)
    li t0, 0x53
    sb t0, 0(t1)
    li t0, 0x55
    sb t0, 0(t1)
    li t0, 0x45
    sb t0, 0(t1)
    li t0, 0x37
    sb t0, 0(t1)
    li t0, 0x31
    sb t0, 0(t1)
    li t0, 0x33
    sb t0, 0(t1)
    li t0, 0x37
    sb t0, 0(t1)
    li t0, 0x20
    sb t0, 0(t1)
    li t0, 0x46
    sb t0, 0(t1)
    li t0, 0x49
    sb t0, 0(t1)
    li t0, 0x58
    sb t0, 0(t1)
    li t0, 0x45
    sb t0, 0(t1)
    li t0, 0x44
    sb t0, 0(t1)
    j m_halt

m_bug:
    li t1, 0x40600004
    li t0, 0x49
    sb t0, 0(t1)
    li t0, 0x53
    sb t0, 0(t1)
    li t0, 0x53
    sb t0, 0(t1)
    li t0, 0x55
    sb t0, 0(t1)
    li t0, 0x45
    sb t0, 0(t1)
    li t0, 0x37
    sb t0, 0(t1)
    li t0, 0x31
    sb t0, 0(t1)
    li t0, 0x33
    sb t0, 0(t1)
    li t0, 0x37
    sb t0, 0(t1)
    li t0, 0x20
    sb t0, 0(t1)
    li t0, 0x42
    sb t0, 0(t1)
    li t0, 0x55
    sb t0, 0(t1)
    li t0, 0x47
    sb t0, 0(t1)
    li t0, 0x47
    sb t0, 0(t1)
    li t0, 0x59
    sb t0, 0(t1)
    li t0, 0x5F
    sb t0, 0(t1)
    li t0, 0x4E
    sb t0, 0(t1)
    li t0, 0x4F
    sb t0, 0(t1)
    li t0, 0x5F
    sb t0, 0(t1)
    li t0, 0x46
    sb t0, 0(t1)
    li t0, 0x49
    sb t0, 0(t1)
    li t0, 0x52
    sb t0, 0(t1)
    li t0, 0x45
    sb t0, 0(t1)

m_halt:
    li t1, 0x40600004
    li t0, 0x0a
    sb t0, 0(t1)
    .word 0x0000006b

    .section .data
    .align 3
test_data:
    .quad 0x123456789abcdef0
