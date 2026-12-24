#define DELAY 59
#define MAX_DELAY 128
#define CONTROL_PMA 1
.option norvc
.option norelax

#ifndef DELAY
#define DELAY 59
#endif
#ifndef MAX_DELAY
#define MAX_DELAY 128
#endif
#ifdef CONTROL_PMA
#define TEST_PBMT 0
#else
#define TEST_PBMT 1
#endif

.equ VA_NC_PAGE0, 0x80020000
.equ VA_NC_PAGE1, 0x80021000
.equ VA_NC_XPAGE, 0x80020ffe
.equ UART_TX,     0x40600004

.macro MAKE_LEAF reg, pa, flags
    li   \reg, \pa
    srli \reg, \reg, 12
    slli \reg, \reg, 10
    li   t6, \flags
    or   \reg, \reg, t6
.endm

.section .text.init, "ax"
.globl _start
_start:
    li   t0, -1
    csrw pmpaddr0, t0
    li   t0, 0x1f
    csrw pmpcfg0, t0

    la   t0, mtrap
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mideleg, zero
    csrw mie, zero

    li   t0, 1
    slli t0, t0, 62
    csrs menvcfg, t0

    lla  t0, l2_pt
    lla  t1, pt_end
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    lla  t0, l2_pt
    MAKE_LEAF t1, 0x40000000, 0xc7
    sd   t1, 8(t0)

    lla  t1, l1_pt
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 1
    sd   t1, 16(t0)

    lla  t0, l1_pt
    lla  t1, l0_pt
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 1
    sd   t1, 0(t0)

    lla  t0, l0_pt
    li   t2, 0x80000000
    li   t3, 32
2:
    srli t1, t2, 12
    slli t1, t1, 10
    ori  t1, t1, 0xcf
    sd   t1, 0(t0)
    addi t0, t0, 8
    li   t4, 0x1000
    add  t2, t2, t4
    addi t3, t3, -1
    bnez t3, 2b

    lla  t0, l0_pt
    li   t4, TEST_PBMT
    slli t4, t4, 61
    MAKE_LEAF t1, VA_NC_PAGE0, 0xcf
    or   t1, t1, t4
    li   t2, 0x20 * 8
    add  t2, t0, t2
    sd   t1, 0(t2)
    MAKE_LEAF t1, VA_NC_PAGE1, 0xcf
    or   t1, t1, t4
    sd   t1, 8(t2)
    fence rw, rw

    li   t6, 4
mtrain:
    jal  x0, VA_NC_XPAGE

train_done:
    beqz t6, s_pass
    addi t6, t6, -1
    bnez t6, mtrain

    fence.i
    li   t6, 0
    lla  t0, l2_pt
    srli t0, t0, 12
    li   t1, 8
    slli t1, t1, 60
    or   t0, t0, t1
    csrw satp, t0
    sfence.vma zero, zero

    li   t0, 0x1800
    csrc mstatus, t0
    li   t0, 0x0800
    csrs mstatus, t0
    lla  t0, s_entry
    csrw mepc, t0
    mret

.section .text
.option norvc
s_entry:
    li   t0, VA_NC_PAGE1
    .rept (MAX_DELAY - DELAY)
    nop
    .endr
    .rept (DELAY - 16)
    addi t0, t0, 1
    .endr
    sinval.vma zero, zero
    .rept 16
    addi t0, t0, 1
    .endr
    sinval.vma t0, zero
    jal  x0, VA_NC_XPAGE
    j    s_pass

s_pass:
    la   a0, msg_pass
    jal  puts
    li   a0, 0
    .insn r 0x6b, 0, 0, x0, a0, x0
3:
    j    3b

    .balign 4
mtrap:
    csrr t0, mcause
    csrr t1, mepc
    csrr t2, mtval
    la   a0, msg_trap
    jal  puts
    mv   a0, t0
    jal  puthex64
    la   a0, msg_epc
    jal  puts
    mv   a0, t1
    jal  puthex64
    la   a0, msg_tval
    jal  puts
    mv   a0, t2
    jal  puthex64
    la   a0, msg_nl
    jal  puts
    li   a0, 1
    .insn r 0x6b, 0, 0, x0, a0, x0
4:
    j    4b

putc:
    li   t0, UART_TX
    sb   a0, 0(t0)
    ret

puts:
    mv   t1, ra
    mv   t2, a0
5:
    lbu  a0, 0(t2)
    beqz a0, 6f
    jal  putc
    addi t2, t2, 1
    j    5b
6:
    jr   t1

puthex64:
    mv   t3, ra
    mv   t4, a0
    li   t5, 60
7:
    srl  a0, t4, t5
    andi a0, a0, 0xf
    li   t6, 10
    blt  a0, t6, 8f
    addi a0, a0, ('a' - 10)
    j    9f
8:
    addi a0, a0, '0'
9:
    jal  putc
    addi t5, t5, -4
    bge  t5, zero, 7b
    jr   t3

.section .rodata
msg_pass: .asciz "PASS\n"
msg_trap: .asciz "TRAP cause="
msg_epc:  .asciz " mepc="
msg_tval: .asciz " mtval="
msg_nl:   .asciz "\n"

.section .data
.balign 4096
l2_pt:  .space 4096
.balign 4096
l1_pt:  .space 4096
.balign 4096
l0_pt:  .space 4096
pt_end:

.section .nc_pages, "ax"
.option norvc
.org 0x0ffe
target_pc:
    jal  x0, train_done
