# Minimal self-checking reproducer for XiangShan issue #6500.
#
# Sequence: arm a machine timer interrupt to fire while WFI is stalled, then
# execute `wfi ; c.ld a0, 0(s0) ; nop`.
#
# Expected per RISC-V Privileged ISA 3.3.3: the interrupt trap is taken on
# the instruction following WFI, so mepc - wfi == 4, the handler writes
# flag = 1, and the ld after mret observes flag = 1.
#
# XiangShan bug: the c.ld commits before the interrupt-safe nop, so the load
# observes stale flag = 0 and the trap is taken on the nop, giving
# mepc - wfi == 6.

.equ UART_TX,          0x40600004
.equ UART_STATUS,      0x40600008
.equ CLINT_MTIMECMP,   0x38004000
.equ CLINT_MTIME,      0x3800bff8
.equ MIE_MTIE,         0x80
.equ MSTATUS_MIE,      0x8

.option push
.option norvc

.section .text, "ax", @progbits
.p2align 2
.globl _start
_start:
    la t0, trap_handler
    csrw mtvec, t0

    la s0, flag
    sd zero, 0(s0)

    li t0, CLINT_MTIMECMP
    li t1, -1
    sd t1, 0(t0)

    li t0, MSTATUS_MIE
    csrs mstatus, t0

    li t0, CLINT_MTIME
    ld t1, 0(t0)
    addi t1, t1, 4
    li t2, CLINT_MTIMECMP
    sd t1, 0(t2)

    li t2, MIE_MTIE
    csrs mie, t2

wfi_insn:
    wfi
after_wfi:
    .option rvc
    ld a0, 0(s0)
    nop
    .option norvc
after_nop:
    csrci mstatus, MSTATUS_MIE

    mv s4, a0
    la t0, trap_mcause
    ld s2, 0(t0)
    la t0, trap_mepc
    ld s3, 0(t0)
    la t0, wfi_insn
    sub s3, s3, t0
    la t0, trap_count
    ld t5, 0(t0)

    li s5, 0
    li t0, 1
    bne t5, t0, bug_detected
    li t0, 4
    bne s3, t0, bug_detected
    beqz s4, bug_detected
    j print_result

bug_detected:
    li s5, 1

print_result:
    la a0, msg_result
    jal ra, puts
    mv a0, s2
    jal ra, puthex64
    la a0, msg_offset
    jal ra, puts
    mv a0, s3
    jal ra, puthex4
    la a0, msg_flag
    jal ra, puts
    mv a0, s4
    jal ra, puthex4
    la a0, msg_status
    jal ra, puts
    beqz s5, print_ok
    la a0, msg_bug
    j print_status
print_ok:
    la a0, msg_ok
print_status:
    jal ra, puts
    li a0, 10
    jal ra, putc

    mv a0, s5
    .word 0x0005006b
1:
    j 1b

.p2align 2
trap_handler:
    csrr t0, mepc
    la t1, trap_mepc
    sd t0, 0(t1)
    csrr t0, mcause
    la t1, trap_mcause
    sd t0, 0(t1)
    la t1, trap_count
    ld t0, 0(t1)
    addi t0, t0, 1
    sd t0, 0(t1)

    li t0, 1
    sd t0, 0(s0)
    li t0, MIE_MTIE
    csrc mie, t0
    li t0, CLINT_MTIMECMP
    li t1, -1
    sd t1, 0(t0)
    mret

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

puthex4:
    andi a0, a0, 0xf
    li t0, 10
    blt a0, t0, 1f
    addi a0, a0, 55
    j putc
1:
    addi a0, a0, 48
    j putc

.section .rodata, "a", @progbits
msg_result:
    .asciz "RESULT: mcause=0x"
msg_offset:
    .asciz " mepc_wfi="
msg_flag:
    .asciz " ld_flag="
msg_status:
    .asciz " "
msg_bug:
    .asciz "BUG_REPRODUCED"
msg_ok:
    .asciz "OK"

.section .data, "aw", @progbits
.p2align 3
flag:
    .dword 0
trap_mepc:
    .dword 0
trap_mcause:
    .dword 0
trap_count:
    .dword 0

.option pop
