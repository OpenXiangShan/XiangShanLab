.globl m_trap_entry
.align 4
m_trap_entry:
    csrr t2, 0x342
    la   t0, trap_mcause
    sd   t2, 0(t0)
    csrr t2, 0x341
    la   t0, trap_mepc
    sd   t2, 0(t0)
    la   t0, return_to_mmode
    ld   t0, 0(t0)
    csrw 0x341, t0
    li   t1, 0x1800
    csrs 0x300, t1
    mret

.globl s_mode_check
.align 4
s_mode_check:
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    csrr a0, 0xdb0

    li   t0, 0xfff
    srli a1, a0, 16
    and  a1, a1, t0
    andi a2, a0, 0xff

    la   t1, observed_stopi
    sd   a0, 0(t1)
    la   t1, observed_iid
    sd   a1, 0(t1)
    la   t1, observed_iprio
    sd   a2, 0(t1)

    li   t2, 1
    bne  a1, t2, 1f
    li   t2, 5
    bne  a2, t2, 1f

    la   t1, poc_result
    sd   zero, 0(t1)
    j    2f

1:
    la   t1, poc_result
    li   t2, 1
    sd   t2, 0(t1)

2:
    ecall
