.globl m_trap_entry
.align 4
m_trap_entry:
    csrr t2, 0x342
    la   t0, trap_mcause
    sd   t2, 0(t0)
    csrr t2, 0x341
    la   t0, trap_mepc
    sd   t2, 0(t0)
    csrr t2, 0x343
    la   t0, trap_mtval
    sd   t2, 0(t0)
    li   t1, 1
    la   t0, trap_taken
    sd   t1, 0(t0)
    csrr t2, 0x341
    addi t2, t2, 4
    csrw 0x341, t2
    mret
