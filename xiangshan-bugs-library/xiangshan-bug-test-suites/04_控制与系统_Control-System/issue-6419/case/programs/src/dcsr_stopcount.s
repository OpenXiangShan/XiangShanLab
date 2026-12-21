.equ UART_TX, 0x40600004

.option push
.option norvc

.section .text.init, "ax", @progbits
.globl _start
_start:
    la a0, msg_boot
    jal ra, puts

    la a0, msg_ready
    jal ra, puts

    # Only s0/s1 are guaranteed preserved across the debug session.
    la s0, done_flag
    li s1, 0
wait_done:
    ld s1, 0(s0)
    beqz s1, wait_done

    # Resumed after dret: load recorded values and read live shadows again.
    la s2, vals
    ld s4, 0(s2)      # mcycle0
    ld s5, 8(s2)      # mcycle1
    ld s6, 16(s2)     # minstret0
    ld s7, 24(s2)     # minstret1
    ld s8, 32(s2)     # cycle0
    ld s9, 40(s2)     # cycle1
    ld s10, 48(s2)    # instret0
    ld s11, 56(s2)    # instret1
    ld s3, 64(s2)     # dcsr readback (stopcount)
    csrr s0, instret
    csrr s1, cycle

    # Bug conditions:
    #   dcsr.stopcount readback == 1
    #   mcycle1 > mcycle0, minstret1 > minstret0
    #   cycle1 == cycle0, instret1 == instret0
    #   minstret1 != instret1 (counter and shadow disagree)
    #   post-dret instret > frozen instret1 (shadow snaps to live counter)
    li a6, 0
    andi t1, s3, 0x400
    beqz t1, print_result
    bgeu s4, s5, print_result
    bgeu s6, s7, print_result
    bne s8, s9, print_result
    bne s10, s11, print_result
    beq s7, s11, print_result
    bgeu s10, s0, print_result
    li a6, 1

print_result:
    la a0, msg_result
    jal ra, puts
    mv a0, s3
    jal ra, puthex64
    la a0, msg_mcycle
    jal ra, puts
    mv a0, s4
    jal ra, puthex64
    li a0, '-'
    jal ra, putc
    mv a0, s5
    jal ra, puthex64
    la a0, msg_minstret
    jal ra, puts
    mv a0, s6
    jal ra, puthex64
    li a0, '-'
    jal ra, putc
    mv a0, s7
    jal ra, puthex64
    la a0, msg_cycle
    jal ra, puts
    mv a0, s8
    jal ra, puthex64
    li a0, '-'
    jal ra, putc
    mv a0, s9
    jal ra, puthex64
    la a0, msg_instret
    jal ra, puts
    mv a0, s10
    jal ra, puthex64
    li a0, '-'
    jal ra, putc
    mv a0, s11
    jal ra, puthex64
    la a0, msg_post
    jal ra, puts
    mv a0, s0
    jal ra, puthex64
    la a0, msg_status
    jal ra, puts
    beqz a6, status_ok
    la a0, msg_bug
    j status_print
status_ok:
    la a0, msg_ok
status_print:
    jal ra, puts
    li a0, 10
    jal ra, putc

    mv a0, a6
    .word 0x0005006b
1:
    j 1b

putc:
    li t0, UART_TX
    sb a0, 0(t0)
    ret

puts:
    mv t6, ra
    mv t5, a0
1:
    lbu a0, 0(t5)
    beqz a0, 2f
    jal ra, putc
    addi t5, t5, 1
    j 1b
2:
    mv ra, t6
    ret

puthex64:
    mv t3, ra
    mv t4, a0
    li t5, 60
1:
    srl t6, t4, t5
    andi t6, t6, 0xf
    li t2, 10
    blt t6, t2, 2f
    addi a0, t6, 55
    j 3f
2:
    addi a0, t6, 48
3:
    jal ra, putc
    addi t5, t5, -4
    bgez t5, 1b
    mv ra, t3
    ret

.section .debug_code, "ax", @progbits
.option norvc
.globl debug_routine
debug_routine:
    # Enable dcsr.stopcount while preserving other dcsr fields.
    csrr t0, dcsr
    ori t0, t0, 0x400
    csrw dcsr, t0
    nop
    nop
    nop
    nop

    la s2, vals
    csrr a0, mcycle
    csrr a1, minstret
    csrr a2, cycle
    csrr a3, instret
    sd a0, 0(s2)
    sd a1, 16(s2)
    sd a2, 32(s2)
    sd a3, 48(s2)
    csrr t0, dcsr
    sd t0, 64(s2)

    li t1, 128
1:
    addi t1, t1, -1
    bnez t1, 1b

    csrr a4, mcycle
    csrr a5, minstret
    csrr a6, cycle
    csrr a7, instret
    sd a4, 8(s2)
    sd a5, 24(s2)
    sd a6, 40(s2)
    sd a7, 56(s2)

    la t0, done_flag
    li t1, 1
    sd t1, 0(t0)

    # Signal JTAG driver that the debug routine completed.
    li t0, UART_TX
    li t1, 'D'
    sb t1, 0(t0)
    li t1, 10
    sb t1, 0(t0)

    ebreak

.section .rodata, "a", @progbits
.p2align 2
msg_boot:
    .asciz "BOOT\n"
msg_ready:
    .asciz "READY\n"
msg_result:
    .asciz "RESULT: dcsr="
msg_mcycle:
    .asciz " mcycle="
msg_minstret:
    .asciz " minstret="
msg_cycle:
    .asciz " cycle="
msg_instret:
    .asciz " instret="
msg_post:
    .asciz " post_instret="
msg_status:
    .asciz " "
msg_bug:
    .asciz "BUG_REPRODUCED"
msg_ok:
    .asciz "OK"

.section .data, "aw", @progbits
.balign 8
done_flag:
    .dword 0
vals:
    .dword 0, 0, 0, 0, 0, 0, 0, 0, 0

.option pop
