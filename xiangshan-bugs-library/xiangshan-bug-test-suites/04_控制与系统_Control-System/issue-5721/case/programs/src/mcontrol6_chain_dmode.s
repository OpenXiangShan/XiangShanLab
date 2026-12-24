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

    # Wait until debug_routine has configured trigger[1] (dmode=1), set done_flag,
    # and released this loop by setting s11=1 from Debug Mode.
    # The loop branch must be the first instruction of its FTQ fetch block (ftqOffset=1
    # for a non-RVC instruction at offset 0): a debug interrupt taken while the ROB head
    # is at a non-zero ftqOffset makes the post-interrupt FTQ pointer skip the flushed
    # entry and stalls the MMIO debug-ROM fetch in IfuUncacheUnit.
    li s11, 0
wait_done:
    beqz s11, wait_done

    # Read trigger[1] configuration written in Debug Mode.
    li t0, 1
    csrw tselect, t0
    nop
    nop
    csrr s2, tdata1
    csrr s3, tdata2

    # M-mode write to trigger[0]: type=Mcontrol6, dmode=0, chain=1, M=1, EXECUTE=1.
    # RISC-V Debug Spec requires chain to be forced to 0 when the next trigger
    # (trigger[1]) has dmode=1.
    li t0, 0
    csrw tselect, t0
    li t1, 0xDEAD0000
    csrw tdata2, t1
    li t2, 0x6000000000000844
    csrw tdata1, t2
    # Keep tselect/tdata stable so the delayed frontend trigger update latches
    # trigger[0]'s new tdata1/tdata2.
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
    csrr s4, tdata1
    csrr s5, tdata2

    # Extract chain bit (bit 11) from the trigger[0].tdata1 readback.
    srli s6, s4, 11
    andi s6, s6, 1
    li s7, 0
    li a6, 0
    beqz s6, print_result

    # chain=1 preserved: trigger[1] (action=1 execute breakpoint) is now chained
    # behind trigger[0] whose tdata2=0xDEAD0000 never matches. If trigger[1] were
    # still able to fire, executing target_func would enter Debug Mode and halt.
    jal ra, target_func
    li s7, 1
    li a6, 1

print_result:
    # BUG_REPRODUCED condition: chain readback == 1 AND CPU continued past target_func.
    la a0, msg_result
    jal ra, puts
    mv a0, s2
    jal ra, puthex64
    la a0, msg_t1_tdata2
    jal ra, puts
    mv a0, s3
    jal ra, puthex64
    la a0, msg_t0_tdata1
    jal ra, puts
    mv a0, s4
    jal ra, puthex64
    la a0, msg_t0_tdata2
    jal ra, puts
    mv a0, s5
    jal ra, puthex64
    la a0, msg_chain
    jal ra, puts
    mv a0, s6
    jal ra, puthex64
    la a0, msg_continued
    jal ra, puts
    mv a0, s7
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

# Target function watched by trigger[1] (execute breakpoint at its address).
.p2align 2
.globl target_func
target_func:
    addi a5, a5, 1
    ret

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
    # Configure trigger[1] in Debug Mode:
    #   tdata1 = type=Mcontrol6 | dmode=1 | action=1 (Debug Mode) | M=1 | EXECUTE=1
    #          = 0x6800000000001044
    #   tdata2 = &target_func
    #   match = EQ, chain = 0
    li a0, 1
    csrw tselect, a0
    la a1, target_func
    csrw tdata2, a1
    li a2, 0x6800000000001044
    csrw tdata1, a2
    # Keep tselect/tdata stable for the delayed frontend trigger update.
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

    # Publish completion so M-mode continues.
    la a5, done_flag
    li a3, 1
    sd a3, 0(a5)
    # Release the M-mode wait loop branch (s11 is not used elsewhere).
    li s11, 1

    # Signal JTAG driver that the debug routine completed.
    li a5, UART_TX
    li a3, 'D'
    sb a3, 0(a5)
    li a3, 10
    sb a3, 0(a5)

    # Return to the debug ROM entry (PROGBUF/DebugEntry) so the ROM FLAGS
    # polling loop is re-entered and the driver's resumereq can be serviced.
    # (With RTL 87d03b2c an ebreak taken while already in Debug Mode does not
    # redirect to DebugEntry, leaving the hart outside the ROM loop.)
    li t0, 0x38020800
    jr t0

.section .rodata, "a", @progbits
.p2align 2
msg_boot:
    .asciz "BOOT\n"
msg_ready:
    .asciz "READY\n"
msg_result:
    .asciz "RESULT: t1_tdata1="
msg_t1_tdata2:
    .asciz " t1_tdata2="
msg_t0_tdata1:
    .asciz " t0_tdata1="
msg_t0_tdata2:
    .asciz " t0_tdata2="
msg_chain:
    .asciz " chain="
msg_continued:
    .asciz " continued="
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

.option pop
