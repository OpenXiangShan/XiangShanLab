/* Build-time macros fixed for vload-need-gpa-livelock (equivalent to the original -DGPF_ELEM=4 -DN_YOUNG=48 -DMUL_N=12). */
#define GPF_ELEM 4
#define N_YOUNG 48
#define MUL_N 12
.option norvc
.option norelax

#ifndef GPF_ELEM
#define GPF_ELEM 4
#endif
#ifndef N_YOUNG
#define N_YOUNG 48
#endif
#ifndef MUL_N
#define MUL_N 12
#endif

.equ UART_TX,     0x40600004
.equ G_ROOT,      0x80010000
.equ VS_ROOT,     0x80014000
.equ G_L1,        0x80015000
.equ G_L0,        0x80016000
.equ VS_L1,       0x80017000
.equ VS_L0,       0x80018000
.equ G_L0_Y,      0x80019000
.equ VS_L0_Y,     0x8001A000
.equ DATA_GPF_PA, 0x80020000
.equ G_THR_BASE,  0x80040000
.equ VS_THR_BASE, 0x80050000
.equ DATA_THR_PA, 0x80060000
.equ DATA_Y_PA,   0x80070000
.equ EVICT_OFF,   0x00100000

.equ VA_BASE,     0xC0000000
.equ THR_VA_BASE, 0xC0200000
.equ Y_VA_BASE,   0xC2008000
.equ Y_STRIDE,    0x8000
.equ Y_WAVE_STEP, (18 * Y_STRIDE)

.equ CSR_HGATP,      0x680
.equ CSR_VSATP,      0x280
.equ CSR_HSTATUS,    0x600
.equ CSR_VSSTATUS,   0x200
.equ CSR_HCOUNTEREN, 0x606
.equ CSR_SCOUNTEREN, 0x106
.equ CSR_MCOUNTEREN, 0x306
.equ CSR_MNSTATUS,   0x744
.equ CSR_MTVAL2,     0x34B
.equ CSR_MCYCLE,     0xB00
.equ CSR_CYCLE,      0xC00

.section .text.init, "ax"
.globl _start
_start:
    j       main

.section .text, "ax"
.globl main
main:
    la      t0, m_trap
    csrw    mtvec, t0
    csrw    mie, zero
    csrw    medeleg, zero
    csrw    mideleg, zero
    csrw    satp, zero
    csrw    CSR_HGATP, zero
    csrw    CSR_VSATP, zero
    csrw    CSR_HSTATUS, zero
    csrw    CSR_VSSTATUS, zero
    csrsi   CSR_MNSTATUS, 8
    li      t0, 1
    slli    t0, t0, 42
    csrc    mstatus, t0

    li      t0, -1
    csrw    pmpaddr0, t0
    li      t0, 0x1f
    csrw    pmpcfg0, t0

    li      t0, 1
    csrw    CSR_MCOUNTEREN, t0
    csrw    CSR_HCOUNTEREN, t0
    csrw    CSR_SCOUNTEREN, t0

    li      t0, (3 << 9)
    csrs    mstatus, t0
    csrs    CSR_VSSTATUS, t0

    li      t0, G_ROOT
    li      t1, 0x8001B000
1:  sd      zero, 0(t0)
    addi    t0, t0, 8
    bltu    t0, t1, 1b

    li      t0, G_THR_BASE
    li      t1, 0x8005A000
2:  sd      zero, 0(t0)
    addi    t0, t0, 8
    bltu    t0, t1, 2b

    li      t0, DATA_GPF_PA
    li      t1, 0x80028000
3:  sd      zero, 0(t0)
    addi    t0, t0, 8
    bltu    t0, t1, 3b

    li      t0, DATA_Y_PA
    li      t1, 0x800A0000
4:  sd      zero, 0(t0)
    addi    t0, t0, 8
    bltu    t0, t1, 4b

    li      t0, G_ROOT
    li      t1, ((0x80000000 >> 12) << 10) | 0xDF
    sd      t1, 16(t0)

    li      t1, ((G_L1 >> 12) << 10) | 0x01
    sd      t1, 24(t0)

    li      t0, VS_ROOT
    li      t1, ((0x80000000 >> 12) << 10) | 0xCF
    sd      t1, 16(t0)

    li      t1, ((VS_L1 >> 12) << 10) | 0x01
    sd      t1, 24(t0)

    li      t0, G_L1
    li      t1, ((G_L0 >> 12) << 10) | 0x01
    sd      t1, 0(t0)
    li      t1, ((G_L0_Y >> 12) << 10) | 0x01
    sd      t1, 128(t0)

    li      t0, VS_L1
    li      t1, ((VS_L0 >> 12) << 10) | 0x01
    sd      t1, 0(t0)
    li      t1, ((VS_L0_Y >> 12) << 10) | 0x01
    sd      t1, 128(t0)

    li      t0, VS_L0
    li      t1, G_L0
    li      t2, (VA_BASE >> 12)
    li      t3, (DATA_GPF_PA >> 12)
    li      t4, 0
    li      t5, 8
    li      a0, GPF_ELEM
5:
    slli    a2, t2, 10
    ori     a2, a2, 0xCF
    sd      a2, 0(t0)
    slli    a2, t3, 10
    li      t6, 0xDF
    bne     t4, a0, 6f
    li      t6, 0xD9
6:
    or      a2, a2, t6
    sd      a2, 0(t1)
    addi    t0, t0, 8
    addi    t1, t1, 8
    addi    t2, t2, 1
    addi    t3, t3, 1
    addi    t4, t4, 1
    bltu    t4, t5, 5b

    li      t0, G_L1 + 8
    li      t1, VS_L1 + 8
    li      t2, G_THR_BASE
    li      t3, VS_THR_BASE
    li      t4, (THR_VA_BASE >> 12)
    li      t5, (DATA_THR_PA >> 12)
    li      t6, 10
7:
    srli    a2, t2, 12
    slli    a2, a2, 10
    ori     a2, a2, 0x01
    sd      a2, 0(t0)

    srli    a2, t3, 12
    slli    a2, a2, 10
    ori     a2, a2, 0x01
    sd      a2, 0(t1)

    slli    a2, t5, 10
    ori     a2, a2, 0xDF
    sd      a2, 0(t2)

    slli    a2, t4, 10
    ori     a2, a2, 0xCF
    sd      a2, 0(t3)

    addi    t0, t0, 8
    addi    t1, t1, 8
    li      a3, 0x1000
    add     t2, t2, a3
    add     t3, t3, a3
    li      a3, 0x200
    add     t4, t4, a3
    addi    t5, t5, 1
    addi    t6, t6, -1
    bnez    t6, 7b

    li      t0, VS_L0_Y + 64
    li      t1, G_L0_Y + 64
    li      t2, (Y_VA_BASE >> 12)
    li      t3, (DATA_Y_PA >> 12)
    li      t4, 48
    li      t6, 0xDF
8:
    slli    a2, t2, 10
    ori     a2, a2, 0xCF
    sd      a2, 0(t0)
    slli    a2, t3, 10
    or      a2, a2, t6
    sd      a2, 0(t1)
    addi    t0, t0, 64
    addi    t1, t1, 64
    addi    t2, t2, 8
    addi    t3, t3, 1
    addi    t4, t4, -1
    bnez    t4, 8b

    li      t0, (8 << 60) | (G_ROOT >> 12)
    csrw    CSR_HGATP, t0
    li      t0, (8 << 60) | (VS_ROOT >> 12)
    csrw    CSR_VSATP, t0
    sfence.vma zero, zero
    .word   0x22000073
    .word   0x62000073
    fence   rw, rw

    li      s0, 0
    li      s4, VA_BASE
    li      s8, UART_TX
    li      s9, 0x1000
    li      s10, 0
    li      s11, 0

    li      t0, (3 << 11)
    csrc    mstatus, t0
    li      t0, (1 << 11)
    csrs    mstatus, t0
    li      t0, (1 << 39)
    csrs    mstatus, t0
    la      t0, vs_warmup
    csrw    mepc, t0
    mret

.balign 64
vs_warmup:
    mv      t0, s4
    li      t1, 8
9:  ld      t2, 0(t0)
    add     t0, t0, s9
    addi    t1, t1, -1
    bnez    t1, 9b

    li      a0, 8
    vsetvli t0, a0, e16, m1, ta, ma

    li      s11, 1

    li      t0, THR_VA_BASE
    li      t1, 10
    li      t2, 0x200000
    li      t3, 0x55AA
10: sd      t3, 0(t0)
    add     t0, t0, t2
    addi    t1, t1, -1
    bnez    t1, 10b

    li      t0, G_L0 + EVICT_OFF
    li      t4, VS_L0 + EVICT_OFF
    li      t1, 12
    li      t2, 0x10000
11: sd      t3, 0(t0)
    sd      t3, 0(t4)
    add     t0, t0, t2
    add     t4, t4, t2
    addi    t1, t1, -1
    bnez    t1, 11b

    li      t0, G_L0_Y + EVICT_OFF
    li      t4, VS_L0_Y + EVICT_OFF
    li      t1, 12
    li      t2, 0x10000
12: sd      t3, 0(t0)
    sd      t3, 0(t4)
    add     t0, t0, t2
    add     t4, t4, t2
    addi    t1, t1, -1
    bnez    t1, 12b

    li      s5, Y_VA_BASE +  0 * Y_STRIDE
    li      s6, Y_VA_BASE +  1 * Y_STRIDE
    li      s7, Y_VA_BASE +  2 * Y_STRIDE
    li      a0, Y_VA_BASE +  3 * Y_STRIDE
    li      a1, Y_VA_BASE +  4 * Y_STRIDE
    li      a2, Y_VA_BASE +  5 * Y_STRIDE
    li      a3, Y_VA_BASE +  6 * Y_STRIDE
    li      a4, Y_VA_BASE +  7 * Y_STRIDE
    li      a5, Y_VA_BASE +  8 * Y_STRIDE
    li      a6, Y_VA_BASE +  9 * Y_STRIDE
    li      a7, Y_VA_BASE + 10 * Y_STRIDE
    li      t0, Y_VA_BASE + 11 * Y_STRIDE
    li      t1, Y_VA_BASE + 12 * Y_STRIDE
    li      t2, Y_VA_BASE + 13 * Y_STRIDE
    li      t3, Y_VA_BASE + 14 * Y_STRIDE
    li      t4, Y_VA_BASE + 15 * Y_STRIDE
    li      s2, Y_VA_BASE + 16 * Y_STRIDE
    li      s3, Y_VA_BASE + 17 * Y_STRIDE
    li      s1, Y_WAVE_STEP
    li      t5, 3
    fence   rw, rw

    csrr    zero, CSR_CYCLE
.balign 64
vs_trigger:
    .rept MUL_N
    mul     t5, t5, s9
    .endr
    xor     t6, t5, t5
    add     t6, s4, t6
target_vld_head:
    vlse16.v v4, (t6), s9

#if N_YOUNG >= 18
    ld      zero, 0(s5)
    ld      zero, 0(s6)
    ld      zero, 0(s7)
    ld      zero, 0(a0)
    ld      zero, 0(a1)
    ld      zero, 0(a2)
    ld      zero, 0(a3)
    ld      zero, 0(a4)
    ld      zero, 0(a5)
    ld      zero, 0(a6)
    ld      zero, 0(a7)
    ld      zero, 0(t0)
    ld      zero, 0(t1)
    ld      zero, 0(t2)
    ld      zero, 0(t3)
    ld      zero, 0(t4)
    ld      zero, 0(s2)
    ld      zero, 0(s3)
#endif

#if N_YOUNG >= 36
    add     s5, s5, s1
    add     s6, s6, s1
    add     s7, s7, s1
    add     a0, a0, s1
    add     a1, a1, s1
    add     a2, a2, s1
    add     a3, a3, s1
    add     a4, a4, s1
    add     a5, a5, s1
    add     a6, a6, s1
    add     a7, a7, s1
    add     t0, t0, s1
    add     t1, t1, s1
    add     t2, t2, s1
    add     t3, t3, s1
    add     t4, t4, s1
    add     s2, s2, s1
    add     s3, s3, s1
    ld      zero, 0(s5)
    ld      zero, 0(s6)
    ld      zero, 0(s7)
    ld      zero, 0(a0)
    ld      zero, 0(a1)
    ld      zero, 0(a2)
    ld      zero, 0(a3)
    ld      zero, 0(a4)
    ld      zero, 0(a5)
    ld      zero, 0(a6)
    ld      zero, 0(a7)
    ld      zero, 0(t0)
    ld      zero, 0(t1)
    ld      zero, 0(t2)
    ld      zero, 0(t3)
    ld      zero, 0(t4)
    ld      zero, 0(s2)
    ld      zero, 0(s3)
#endif

#if N_YOUNG >= 48
    add     a0, a0, s1
    add     a1, a1, s1
    add     a2, a2, s1
    add     a3, a3, s1
    add     a4, a4, s1
    add     a5, a5, s1
    add     a6, a6, s1
    add     a7, a7, s1
    add     t0, t0, s1
    add     t1, t1, s1
    add     t2, t2, s1
    add     t3, t3, s1
    ld      zero, 0(a0)
    ld      zero, 0(a1)
    ld      zero, 0(a2)
    ld      zero, 0(a3)
    ld      zero, 0(a4)
    ld      zero, 0(a5)
    ld      zero, 0(a6)
    ld      zero, 0(a7)
    ld      zero, 0(t0)
    ld      zero, 0(t1)
    ld      zero, 0(t2)
    ld      zero, 0(t3)
#endif

    ecall

uart_ch:
    sw      a0, 0(s8)
    ret

uart_hex64:
    mv      t6, ra
    li      t5, 60
13: srl     a0, a1, t5
    andi    a0, a0, 0xf
    li      t4, 10
    bltu    a0, t4, 14f
    addi    a0, a0, ('a' - 10)
    j       15f
14: addi    a0, a0, '0'
15: jal     ra, uart_ch
    addi    t5, t5, -4
    bgez    t5, 13b
    mv      ra, t6
    ret

.section .trap, "ax"
.balign 64
.globl m_trap
m_trap:
    beqz    s11, warmup_trap
    csrr    t0, mcause
    csrr    t1, mtval
    csrr    t2, CSR_MTVAL2
    csrr    t3, mepc

trigger_trap:
    mv      s2, t0
    mv      s4, t1
    mv      s5, t2
    mv      s6, t3

    li      a0, 'C'
    jal     ra, uart_ch
    li      a0, '='
    jal     ra, uart_ch
    mv      a1, s2
    jal     ra, uart_hex64

    li      a0, ' '
    jal     ra, uart_ch
    li      a0, 'V'
    jal     ra, uart_ch
    li      a0, '='
    jal     ra, uart_ch
    mv      a1, s4
    jal     ra, uart_hex64

    li      a0, ' '
    jal     ra, uart_ch
    li      a0, 'G'
    jal     ra, uart_ch
    li      a0, '='
    jal     ra, uart_ch
    mv      a1, s5
    jal     ra, uart_hex64

    li      a0, ' '
    jal     ra, uart_ch
    li      a0, 'W'
    jal     ra, uart_ch
    li      a0, '='
    jal     ra, uart_ch
    mv      a1, s0
    jal     ra, uart_hex64

    li      a0, '\n'
    jal     ra, uart_ch

    li      t0, 21
    bne     s2, t0, fail_bad_cause
pass_gpf_trapped:
    li      a0, 0
    .word   0x6b

warmup_trap:
    csrr    t5, mcause
    li      t6, 21
    bne     t5, t6, fail_warmup_cause
    addi    s0, s0, 1
    csrr    t5, mepc
    addi    t5, t5, 4
    csrw    mepc, t5
    mret

fail_warmup_cause:
    mv      s2, t5
    csrr    s4, mtval
    li      a0, '!'
    jal     ra, uart_ch
    li      a0, 'W'
    jal     ra, uart_ch
    mv      a1, s2
    jal     ra, uart_hex64
    li      a0, ' '
    jal     ra, uart_ch
    mv      a1, s4
    jal     ra, uart_hex64
    li      a0, '\n'
    jal     ra, uart_ch
    li      a0, 1
    .word   0x6b

fail_bad_cause:
    li      a0, 2
    .word   0x6b
