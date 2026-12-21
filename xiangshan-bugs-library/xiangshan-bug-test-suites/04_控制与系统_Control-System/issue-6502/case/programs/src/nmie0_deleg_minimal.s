    .option norvc
    .section .text.init, "ax", @progbits
    .globl _start
_start:
    # Allow S-mode access to all memory for the delegated exception test.
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    la t0, m_trap
    csrw mtvec, t0
    la t0, s_trap
    csrw stvec, t0
    li t0, 1 << 9
    csrw medeleg, t0

    # Phase 1 control: with NMIE=1, the delegated S-mode ecall must reach stvec.
    li t0, 0x1800
    csrc mstatus, t0
    li t0, 0x800
    csrs mstatus, t0
    la t0, s_phase1
    csrw mepc, t0
    mret

s_phase1:
    ecall
    ebreak
    la a0, msg_phase1_fail
    call puts
    li a0, 1
    .word 0x0005006b
1:
    j 1b

phase1_done:
    la a0, msg_phase1_ok
    call puts

    # Clear mnstatus.NMIE on the 2acbf327cf build where it resets to 1.
    csrr t0, 0x744
    andi t1, t0, 8
    beqz t1, nmi_ready
    li t1, 8
    csrc 0x744, t1
nmi_ready:
    csrr t0, 0x744
    andi t1, t0, 8
    bnez t1, nmi_stuck

    la a0, msg_phase2_enter
    call puts

    # MPP=S, MIE=0, then enter S-mode at the delegated ecall.
    li t0, 0x1800
    csrc mstatus, t0
    li t0, 0x800
    csrs mstatus, t0
    la t0, s_phase2
    csrw mepc, t0
    mret

s_phase2:
    ecall
    la a0, msg_ok
    call puts
    li a0, 0
    .word 0x0005006b
2:
    j 2b

nmi_stuck:
    la a0, msg_nmi_stuck
    call puts
    li a0, 1
    .word 0x0005006b
3:
    j 3b

    .align 4
m_trap:
    csrr t0, mcause
    li t1, 3
    bne t0, t1, m_trap_bad
    li t0, 0x1800
    csrs mstatus, t0
    la t0, phase1_done
    csrw mepc, t0
    mret

m_trap_bad:
    la a0, msg_mtrap_bad
    call puts
    li a0, 1
    .word 0x0005006b
4:
    j 4b

    .align 4
s_trap:
    csrr t0, scause
    li t1, 9
    bne t0, t1, s_trap_bad
    csrr t0, sepc
    addi t0, t0, 4
    csrw sepc, t0
    sret

s_trap_bad:
    la a0, msg_strap_bad
    call puts
    li a0, 1
    .word 0x0005006b
5:
    j 5b

puts:
    mv t3, a0
    li t4, 0x4060000c
    li t5, 3
    sb t5, 0(t4)
    li t4, 0x40600004
    li s0, 0x40600008
6:
    lbu t5, 0(t3)
    beqz t5, 7f
    lbu t6, 0(s0)
    andi t6, t6, 8
    bnez t6, 6b
    sb t5, 0(t4)
    addi t3, t3, 1
    j 6b
7:
    ret

    .section .rodata
msg_start:
    .asciz "NMIE0-DELEG\n"
msg_phase1_fail:
    .asciz "P1:FAIL\n"
msg_phase1_ok:
    .asciz "P1:OK\n"
msg_nmi_stuck:
    .asciz "NMIE:STUCK\n"
msg_phase2_enter:
    .asciz "P2:NMIE=0\n"
msg_ok:
    .asciz "RESULT: OK\n"
msg_mtrap_bad:
    .asciz "MTRAP:FAIL\n"
msg_strap_bad:
    .asciz "STRAP:FAIL\n"
