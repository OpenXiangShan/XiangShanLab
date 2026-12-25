.section .text
.globl _start
_start:
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    lla t0, m_handler
    csrw mtvec, t0
    lla t0, s_handler
    csrw stvec, t0

    # Warm ICache line at target_line_1a (0x80000200)
    lla t0, target_line_1a
    jalr ra, t0, 0
    fence

    # Inject ICache DataArray parity error (overwrites line data with 0x00000000 + bad parity)
    li t1, 0x38022080
    lla t2, target_line_1a
    sd t2, 8(t1)
    li t3, 0x0b           # enable=1, inject=1, iTarget=DataArray(2)
    sd t3, 0(t1)
    fence
poll_1a:
    ld t4, 0(t1)
    srli t4, t4, 4
    andi t4, t4, 7
    li t5, 1
    beq t4, t5, poll_1a
    li t5, 2
    bne t4, t5, inj_fail

    # Delegate Illegal Instruction (bit 2) to S-mode; keep Hardware Error (bit 19) in M-mode
    li t0, (1 << 2)
    csrw medeleg, t0

    # Enter S-mode and jump to poisoned target_line_1a (0x80000200)
    csrw satp, zero
    li t0, (3 << 11)
    csrc mstatus, t0
    li t0, (1 << 11)
    csrs mstatus, t0
    lla t0, smode_entry
    csrw mepc, t0
    mret

.align 4
smode_entry:
    lla s0, target_line_1a
    jalr ra, s0, 0
    li a0, 99
    .word 0x0000006b

.align 4
m_handler:
    li a1, 'M'
    csrr a2, mcause
    call print_kv
    li a1, 'E'
    csrr a2, mepc
    call print_kv
    li a1, 'T'
    csrr a2, mtval
    call print_kv
    li a0, 0
    .word 0x0000006b

.align 4
s_handler:
    li a1, 'S'
    csrr a2, scause
    call print_kv
    li a1, 'E'
    csrr a2, sepc
    call print_kv
    li a1, 'T'
    csrr a2, stval
    call print_kv
    li a0, 2
    .word 0x0000006b

inj_fail:
    li a1, 'F'
    mv a2, t4
    call print_kv
    li a0, 77
    .word 0x0000006b

print_kv:
    li t0, 0x40600004
    sw a1, 0(t0)
    li t1, '='
    sw t1, 0(t0)
    li t2, 60
1:
    srl t3, a2, t2
    andi t3, t3, 0xf
    li t4, 10
    blt t3, t4, 2f
    addi t3, t3, ('a' - 10)
    j 3f
2:
    addi t3, t3, '0'
3:
    sw t3, 0(t0)
    addi t2, t2, -4
    bgez t2, 1b
    li t1, 10
    sw t1, 0(t0)
    ret

.balign 256
target_line_1a:
    ret
