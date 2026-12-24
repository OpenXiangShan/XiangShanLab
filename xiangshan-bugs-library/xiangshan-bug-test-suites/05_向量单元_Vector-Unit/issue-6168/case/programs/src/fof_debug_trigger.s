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

    # Enable FS and VS (mstatus.FS=01 bit 13, mstatus.VS=01 bit 9).
    lui a0, 0x2
    addiw a0, a0, 512
    csrs mstatus, a0
    csrwi vcsr, 0

    # Read back trigger[0] configured by debug_routine in Debug Mode:
    #   tdata1 = type=Mcontrol6 | dmode=1 | action=1 (Debug Mode) | M=1 | LOAD=1
    #          = 0x6800000000001041
    #   tdata2 = &fof_buf + 1
    li t0, 0
    csrw tselect, t0
    nop
    nop
    csrr s2, tdata1
    csrr s3, tdata2

    # Fault-only-first unit-stride byte load, e8/m1, vl=4 from a 16-byte
    # aligned buffer. tdata2 = base+1 lies in the same 16-byte line, so the
    # vector unit-stride trigger matches element 1 (non-first element).
    la s4, fof_buf
    li t1, 4
    vsetvli t0, t1, e8, m1, ta, ma
    csrr s5, vl
    vle8ff.v v1, (s4)
    csrr s6, vl

    # Bug condition: Fault-only-first non-first element trigger fired but
    # VMergeBuffer discarded the Debug Mode trigger and reduced vl to 1.
    # Expected hardware behavior: no vl reduction; Debug Mode trap is taken
    # on the vle8ff.v instruction (so this code path would not execute).
    li a6, 0
    li t2, 1
    bne s6, t2, print_result
    li a6, 1

print_result:
    la a0, msg_result
    jal ra, puts
    mv a0, s2
    jal ra, puthex64
    la a0, msg_tdata2
    jal ra, puts
    mv a0, s3
    jal ra, puthex64
    la a0, msg_vl_before
    jal ra, puts
    mv a0, s5
    jal ra, puthex64
    la a0, msg_vl_after
    jal ra, puts
    mv a0, s6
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

    li a0, 0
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
    # Configure trigger[0] in Debug Mode:
    #   tdata1 = type=Mcontrol6 | dmode=1 | action=1 (Debug Mode) | M=1 | LOAD=1
    #          = 0x6800000000001041
    #   tdata2 = &fof_buf + 1 (element 1 of an e8 unit-stride load)
    #   match = EQ, chain = 0
    li a0, 0
    csrw tselect, a0
    la a1, fof_buf
    addi a1, a1, 1
    csrw tdata2, a1
    li a2, 0x6800000000001041
    csrw tdata1, a2
    # Keep tselect/tdata stable for the delayed memory trigger update.
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    csrr a3, tdata1
    csrr a4, tdata2
    la a5, vals
    sd a3, 0(a5)
    sd a4, 8(a5)

    # Publish completion so M-mode continues after dret.
    la a5, done_flag
    li a3, 1
    sd a3, 0(a5)

    # Signal JTAG driver that the debug routine completed.
    li a5, UART_TX
    li a3, 'D'
    sb a3, 0(a5)
    li a3, 10
    sb a3, 0(a5)

    ebreak

.section .rodata, "a", @progbits
.p2align 2
msg_boot:
    .asciz "BOOT\n"
msg_ready:
    .asciz "READY\n"
msg_result:
    .asciz "RESULT: tdata1="
msg_tdata2:
    .asciz " tdata2="
msg_vl_before:
    .asciz " vl_before="
msg_vl_after:
    .asciz " vl_after="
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
    .dword 0, 0
.balign 16
fof_buf:
    .zero 16

.option pop
