.section .text
.globl _start
_start:
    lla t0, m_handler
    csrw mtvec, t0
    li s7, 0

    # Unrelated data-side Load Access Fault at VA 0x12340 (unmapped PMA < 0x10000000)
    li t1, 0x12340
    ld t2, 0(t1)

after_laf:
    # Explicitly clear mtval = 0 before faulting fetch
    csrw mtval, zero
    fence
    li s0, 0x10000040     # valid `nop; ret` in Flash, CHI RXDAT injected with DERR
    jalr ra, s0, 0

after_hwe:
    fence
    li a0, 0
    .word 0x0000006b

.align 4
m_handler:
    addi s7, s7, 1
    li t0, 1
    beq s7, t0, handle_laf
    csrr s4, mcause
    csrr s5, mtval
    csrr s6, mepc
    lla t0, after_hwe
    csrw mepc, t0
    mret

handle_laf:
    lla t0, after_laf
    csrw mepc, t0
    mret
