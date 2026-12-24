.section .text
.globl _start

_start:
    # Unlock PMP
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    # Enable FP/Vector (FS=Dirty, VS=Dirty -> 0x6600)
    li t0, 0x6600
    csrs mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # Setup stack / data pointer
    la sp, target_buf

    # Initialize v8..v15 with non-zero pattern using valid vtype (vill=0)
    vsetivli x0, 16, e32, m8, ta, ma
    vmv.v.i v8, 7

    # Zero destination groups v0..v7 and v16..v23
    vmv.v.i v0, 0
    vsetivli x0, 16, e32, m8, ta, ma
    vmv.v.i v16, 0

    # Control 1: whole-register move while vill == 0 (should NOT trap)
    la a1, trap_count
    sd x0, 0(a1)
ctrl_vmv1r_ok:
    vmv1r.v v0, v8
    ld t0, 0(a1)
    bnez t0, fail_ctrl_ok

    # Set vtype.vill = 1 via reserved encoding (bit 10 = 1)
    li t1, (1 << 10)
    vsetvl t2, x0, t1
    csrr s0, vtype
    # Verify bit 63 (vill) is set
    bgez s0, fail_vill_not_set

    # Clear v0 again (using whole-reg load from zeroed buffer won't disturb vill)
    la t3, zero_buf
    vl1re8.v v0, (t3)
    ld t0, 0(a1)
    bnez t0, fail_vl1re8

    # Now execute vmv{1,2,4,8}r.v with vill == 1 (all legally aligned, MUST NOT trap per RVV 1.0)
insn_vmv1r:
    vmv1r.v v0, v8
insn_vmv2r:
    vmv2r.v v2, v8
insn_vmv4r:
    vmv4r.v v4, v8
insn_vmv8r:
    vmv8r.v v16, v8

    # Print summary to UARTLite (0x40600004)
    la a0, msg_done
    jal ra, puts
    la a1, trap_count
    ld a0, 0(a1)
    jal ra, puthex
    li a0, '\n'
    jal ra, putc

    la a1, trap_count
    ld a0, 0(a1)
    beqz a0, no_bug_exit
    li t0, 4
    bne a0, t0, unexpected_exit
    mv s1, a0
    li a0, 0
    .4byte 0x0000006b

no_bug_exit:
    li s1, 0
    li a0, 0
    .4byte 0x0000006b

fail_ctrl_ok:
    li a0, 0x11
    .4byte 0x0000006b

fail_vill_not_set:
    li a0, 0x12
    .4byte 0x0000006b

fail_vl1re8:
    li a0, 0x13
    .4byte 0x0000006b

unexpected_exit:
    li a0, 0x14
    .4byte 0x0000006b

.align 2
trap_handler:
    csrr t0, mcause
    csrr t1, mepc
    csrr t2, mtval

    la t3, trap_count
    ld t4, 0(t3)
    slli t5, t4, 5          # 32 bytes per entry
    la t6, trap_log
    add t6, t6, t5
    sd t0, 0(t6)            # mcause
    sd t1, 8(t6)            # mepc
    sd t2, 16(t6)           # mtval
    addi t4, t4, 1
    sd t4, 0(t3)

    # Print 'TRAP ', mcause, mepc, mtval
    mv s2, ra
    mv s3, t0
    mv s4, t1
    mv s5, t2
    la a0, msg_trap
    jal ra, puts
    mv a0, s3
    jal ra, puthex
    li a0, ' '
    jal ra, putc
    mv a0, s4
    jal ra, puthex
    li a0, ' '
    jal ra, putc
    mv a0, s5
    jal ra, puthex
    li a0, '\n'
    jal ra, putc
    mv ra, s2

    addi t1, s4, 4
    csrw mepc, t1
    mret

putc:
    li t0, 0x40600004
    sw a0, 0(t0)
    ret

puts:
    mv t2, ra
    mv t3, a0
1:
    lbu a0, 0(t3)
    beqz a0, 2f
    jal ra, putc
    addi t3, t3, 1
    j 1b
2:
    mv ra, t2
    ret

puthex:
    mv t2, ra
    mv t3, a0
    li t4, 60
1:
    srl t5, t3, t4
    andi t5, t5, 0xf
    li t6, 10
    blt t5, t6, 2f
    addi a0, t5, ('a' - 10)
    j 3f
2:
    addi a0, t5, '0'
3:
    jal ra, putc
    addi t4, t4, -4
    bgez t4, 1b
    mv ra, t2
    ret

.section .data
.align 6
target_buf:
    .fill 16, 8, 0xdeadbeef
zero_buf:
    .fill 16, 8, 0
trap_count:
    .dword 0
trap_log:
    .fill 32, 8, 0
msg_done:
    .asciz "TRAPS="
msg_trap:
    .asciz "TRAP "
