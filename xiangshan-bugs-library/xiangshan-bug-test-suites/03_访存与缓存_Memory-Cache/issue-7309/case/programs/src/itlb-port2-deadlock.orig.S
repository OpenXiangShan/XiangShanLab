.option norvc
.option norelax

#ifndef D_DELAY
#define D_DELAY 0
#endif
#ifndef NUM_QS
#define NUM_QS 3
#endif
#ifndef DO_PREF_VSP
#define DO_PREF_VSP 1
#endif
#ifndef DO_HS_INIT
#define DO_HS_INIT 1
#endif
#ifndef DO_EVICT
#define DO_EVICT 1
#endif
#ifndef EVICT_PAIRS
#define EVICT_PAIRS 32
#endif
#ifndef REMOVE_Q_ADDS
#define REMOVE_Q_ADDS 0
#endif
#ifndef REMOVE_MASK
#define REMOVE_MASK 0
#endif
#ifndef PA_P_VALUE
#define PA_P_VALUE 0x80007000
#endif
#ifndef POST_PAD
#define POST_PAD 0
#endif
#ifndef VSP_EARLY
#define VSP_EARLY 0
#endif
#ifndef FETCH_BUBBLE
#define FETCH_BUBBLE 0
#endif

.equ UART_TX,       0x40600004
.equ HS_L2,         0x80020000
.equ HS_L1,         0x80021000
.equ HS_L0_0,       0x80022000
.equ HS_L0_1,       0x80023000
.equ G_ROOT,        0x80024000
.equ VS_L2,         0x80028000
.equ VS_L1_MAIN,    0x80029000
.equ VS_L0_0,       0x8002A000
.equ VS_L0_1,       0x8002B000
.equ VS_L1_QS,      0x8002C000
.equ VS_L0_QS_BASE, 0x80030000

.equ PA_TRIG,       0x80006000
.equ PA_P,          PA_P_VALUE
.equ PA_DUMMY,      0x80050000
.equ PA_FLUSH_BUF,  0x80100000
.equ PA_HOLD_CHAIN, 0x80108000

.equ VA_TRIG,       0x10000F000
.equ VA_P,          0x100010000  /* PBMT=IO (2<<61) */
.equ VA_EVICT_BASE, 0x100020000
.equ VA_EVICT2_BASE,0x100220000
.equ VA_QSLOW_BASE, 0x140000000

.macro make_pte reg, pa, flags
    li   \reg, \pa
    slli \reg, \reg, 32
    srli \reg, \reg, 44
    slli \reg, \reg, 10
    ori  \reg, \reg, \flags
.endm

.macro prefetch_i reg
    .insn i 0x13, 6, x0, \reg, 0
.endm

.macro xexit code
    li   a0, \code
    .word 0x0000006b
1:  j    1b
.endm

.section .text.init, "ax"
.globl _start
_start:
    li   t0, -1; csrw pmpaddr0, t0
    li   t0, 0x1f; csrw pmpcfg0, t0
    li   t0, 1; slli t0, t0, 62; csrs menvcfg, t0; csrs henvcfg, t0
    csrw medeleg, zero; csrw mideleg, zero; csrw hedeleg, zero; csrw hideleg, zero
    la   t0, mtrap_handler; csrw mtvec, t0

    li   t0, 0x80020000; li t1, 0x80038000
0:  sd   zero, 0(t0); addi t0, t0, 8; bltu t0, t1, 0b

    /* HS PT */
    li   s0, HS_L2
    make_pte t0, 0x40000000, 0xc7; sd t0, 8(s0)
    make_pte t0, 0x80000000, 0xcf; sd t0, 16(s0)
    make_pte t0, HS_L1, 0x01; sd t0, 32(s0)
    li   s0, HS_L1
    make_pte t0, HS_L0_0, 0x01; sd t0, 0(s0)
    make_pte t0, HS_L0_1, 0x01; sd t0, 8(s0)
    li   t0, HS_L0_0; li t1, HS_L0_0 + 0x2000
    make_pte t2, PA_DUMMY, 0xcf
2:  sd   t2, 0(t0); addi t0, t0, 8; bltu t0, t1, 2b
    li   s0, HS_L0_0
    make_pte t0, PA_TRIG, 0xcf; sd t0, 15*8(s0)
    make_pte t0, PA_P, 0xcf; li t1, 2; slli t1, t1, 61; or t0, t0, t1; sd t0, 16*8(s0)

    /* G-stage PT */
    li   s0, G_ROOT
    make_pte t0, 0x40000000, 0xd7; sd t0, 8(s0)
    make_pte t0, 0x80000000, 0xdf; sd t0, 16(s0)

    /* VS PT */
    li   s0, VS_L2
    make_pte t0, 0x40000000, 0xc7; sd t0, 8(s0)
    make_pte t0, 0x80000000, 0xcf; sd t0, 16(s0)
    make_pte t0, VS_L1_MAIN, 0x01; sd t0, 32(s0)
    make_pte t0, VS_L1_QS, 0x01; sd t0, 40(s0)
    li   s0, VS_L1_MAIN
    make_pte t0, VS_L0_0, 0x01; sd t0, 0(s0)
    make_pte t0, VS_L0_1, 0x01; sd t0, 8(s0)
    li   t0, VS_L0_0; li t1, VS_L0_0 + 0x2000
    make_pte t2, PA_DUMMY, 0xcf
3:  sd   t2, 0(t0); addi t0, t0, 8; bltu t0, t1, 3b
    li   s0, VS_L0_0
    make_pte t0, PA_TRIG, 0xcf; sd t0, 15*8(s0)
    make_pte t0, PA_P, 0xcf; li t1, 2; slli t1, t1, 61; or t0, t0, t1; sd t0, 16*8(s0)

    li   t4, 0; li t5, 6; li s0, VS_L1_QS; li s1, VS_L0_QS_BASE
    make_pte t2, PA_DUMMY, 0xcf
4:  slli t0, s1, 32; srli t0, t0, 44; slli t0, t0, 10; ori t0, t0, 0x01
    sd   t0, 0(s0); sd t2, 0(s1)
    addi s0, s0, 8; li t6, 0x1000; add s1, s1, t6; addi t4, t4, 1; bltu t4, t5, 4b

    li   t0, PA_FLUSH_BUF; li t5, 0x1000; li t4, 7
5:  add  t1, t0, t5; sd t1, 0(t0); mv t0, t1; addi t4, t4, -1; bnez t4, 5b
    sd   zero, 0(t0)

    li   t0, PA_HOLD_CHAIN
    add  t1, t0, t5; sd t1, 0(t0)
    add  t2, t1, t5; sd t2, 0(t1)
    sd   zero, 0(t2)

    fence rw, rw; fence.i
    li   t0, HS_L2; slli t0, t0, 32; srli t0, t0, 44; li t1, 8; slli t1, t1, 60; or t0, t0, t1; csrw satp, t0
    li   t0, G_ROOT; slli t0, t0, 32; srli t0, t0, 44; li t1, 8; slli t1, t1, 60; or t0, t0, t1; csrw hgatp, t0
    li   t0, VS_L2; slli t0, t0, 32; srli t0, t0, 44; li t1, 8; slli t1, t1, 60; or t0, t0, t1; csrw vsatp, t0
    sfence.vma zero, zero; hfence.gvma zero, zero; hfence.vvma zero, zero

#if DO_HS_INIT
    li   t0, 0x0800; csrw mstatus, t0; la t0, hs_phase; csrw mepc, t0; mret
#else
    j    enter_vs
#endif

.section .text
hs_phase:
    sfence.vma zero, zero
    li   t0, VA_EVICT_BASE + 0x7FE0; li t1, EVICT_PAIRS; li t2, 0x10000; li t3, 1; li t4, 0
1:  prefetch_i t0; rem t4, t4, t3; add t0, t0, t4; add t0, t0, t2; addi t1, t1, -1; bnez t1, 1b
    li   t0, VA_EVICT2_BASE + 0x7FE0; li t1, 28; li t2, 0x10000; li t3, 1; li t4, 0
11: prefetch_i t0; rem t4, t4, t3; add t0, t0, t4; add t0, t0, t2; addi t1, t1, -1; bnez t1, 11b
    li   t0, VA_TRIG; li t1, VA_TRIG + 0x1000
2:  prefetch_i t0; addi t0, t0, 64; bltu t0, t1, 2b
    li   t0, PA_FLUSH_BUF + 0x10000; li t1, PA_FLUSH_BUF + 0x30000; li t2, 0
3:  ld   t3, 0(t0); add t2, t2, t3; addi t0, t0, 64; bltu t0, t1, 3b
    li   a0, PA_FLUSH_BUF; li a1, VA_EVICT_BASE + 0x7FE0; li a2, 0x10000; li a3, 1
    li   a4, PA_HOLD_CHAIN; li a5, VA_EVICT_BASE; li a6, VA_EVICT_BASE; li a7, 0x200000
    li   s9, VA_TRIG; la ra, hs_done; fence rw, rw
    jalr zero, s9, 0
.balign 64
hs_done:
    ecall

enter_vs:
    li   t0, (1 << 11) | (1 << 39); csrw mstatus, t0; la t0, vs_phase; csrw mepc, t0; mret

.balign 64
vs_phase:
    sfence.vma zero, zero
    li   t0, VA_EVICT_BASE + 0x7FE0; li t1, EVICT_PAIRS; li t2, 0x10000; li t3, 1; li t4, 0
1:  prefetch_i t0; rem t4, t4, t3; add t0, t0, t4; add t0, t0, t2; addi t1, t1, -1; bnez t1, 1b
    li   t0, VA_EVICT2_BASE + 0x7FE0; li t1, 28; li t2, 0x10000; li t3, 1; li t4, 0
11: prefetch_i t0; rem t4, t4, t3; add t0, t0, t4; add t0, t0, t2; addi t1, t1, -1; bnez t1, 11b
    li   t0, VA_TRIG; li t1, VA_TRIG + 0x1000
2:  prefetch_i t0; addi t0, t0, 64; bltu t0, t1, 2b
    li   t0, PA_FLUSH_BUF + 0x10000; li t1, PA_FLUSH_BUF + 0x30000; li t2, 0
3:  ld   t3, 0(t0); add t2, t2, t3; addi t0, t0, 64; bltu t0, t1, 3b

    li   a0, PA_FLUSH_BUF; li a1, VA_EVICT_BASE + 0x7FE0; li a2, 0x10000; li a3, 1
    li   a4, PA_HOLD_CHAIN; li a5, VA_P; li a6, VA_QSLOW_BASE; li a7, 0x200000
    li   s9, VA_TRIG; la ra, vs_done; fence rw, rw
    jalr zero, s9, 0

.balign 64
vs_done:
    li   t0, UART_TX
    li   t1, 'O'; sb t1, 0(t0)
    li   t1, 'K'; sb t1, 0(t0)
    li   t1, '\n'; sb t1, 0(t0)
    xexit 0

.balign 64
mtrap_handler:
    csrr s2, mcause
    li   t1, 9; beq s2, t1, enter_vs
    csrr s3, mepc; csrr s4, mtval
    li   a0, 'T'; jal putc
    mv   a0, s2; li t5, 4; jal puthex_n
    li   a0, '/'; jal putc
    mv   a0, s3; li t5, 36; jal puthex_n
    li   a0, '/'; jal putc
    mv   a0, s4; li t5, 36; jal puthex_n
    li   a0, '\n'; jal putc
    xexit 1

putc:
    li   t0, UART_TX; sb a0, 0(t0); ret

puthex_n:
    mv   t3, ra; mv t4, a0
8:  srl  a0, t4, t5; andi a0, a0, 0xf
    li   t6, 10; blt a0, t6, 9f; addi a0, a0, ('a' - 10); j 10f
9:  addi a0, a0, '0'
10: jal  putc; addi t5, t5, -4; bgez t5, 8b; jr t3

.section .stub_p1, "ax"
.globl trig_start
trig_start:
    ld   t0, 0(a0); ld t0, 0(t0); ld t0, 0(t0); ld t0, 0(t0)
    ld   t0, 0(t0); ld t0, 0(t0); ld t0, 0(t0); ld t0, 0(t0)
    add  t1, a1, t0

#if DO_EVICT
    .rept EVICT_PAIRS
    prefetch_i t1; div t1, t1, a3; add t1, t1, a2
    .endr
#endif

    /* Strict barrier: forces PA_HOLD_CHAIN / QSLOW / VA_P to wait until all 64 E sectors finish L1 iTLB refill! */
    rem  t0, t1, a3

    add  t3, a4, t0
    ld   t4, 0(t3); ld t4, 0(t4); ld t4, 0(t4)

    add  t5, a6, t4
    prefetch_i t5; mul t4, t4, a3
#if (REMOVE_Q_ADDS < 1) && ((REMOVE_MASK & 1) == 0)
    add  t5, t5, t4
#endif
    add  t5, t5, a7
    prefetch_i t5; mul t4, t4, a3
#if (REMOVE_Q_ADDS < 2) && ((REMOVE_MASK & 2) == 0)
    add  t5, t5, t4
#endif
    add  t5, t5, a7
    prefetch_i t5; mul t4, t4, a3
#if (REMOVE_Q_ADDS < 3) && ((REMOVE_MASK & 4) == 0)
    add  t5, t5, t4
#endif
#if VSP_EARLY >= 2
#if DO_PREF_VSP
    add  t6, a5, t4; prefetch_i t6
#endif
#endif
#if (REMOVE_Q_ADDS < 4) && ((REMOVE_MASK & 8) == 0)
    add  t5, t5, a7
#endif
#if VSP_EARLY == 1
#if DO_PREF_VSP
    add  t6, a5, t4; prefetch_i t6
#endif
#endif
#if VSP_EARLY == 0
#if DO_PREF_VSP
    add  t6, a5, t4; prefetch_i t6
#endif
#endif

    /* Shift frontend reach of trig_jal without moving the VA_P prefetch itself. */
    .rept POST_PAD
    nop
    .endr

#if (REMOVE_Q_ADDS >= 1) || ((REMOVE_MASK & 1) != 0)
    nop
#endif
#if (REMOVE_Q_ADDS >= 2) || ((REMOVE_MASK & 2) != 0)
    nop
#endif
#if (REMOVE_Q_ADDS >= 3) || ((REMOVE_MASK & 4) != 0)
    nop
#endif
#if (REMOVE_Q_ADDS >= 4) || ((REMOVE_MASK & 8) != 0)
    nop
#endif

#if FETCH_BUBBLE >= 1
    jal  zero, 1f
1:
#endif
#if FETCH_BUBBLE >= 2
    jal  zero, 2f
2:
#endif
#if FETCH_BUBBLE >= 3
    jal  zero, 3f
3:
#endif
#if D_DELAY > FETCH_BUBBLE
    .rept D_DELAY - FETCH_BUBBLE
    addi t4, t4, 1
    .endr
#endif

    j    trig_jal

    .org 0xFF8
    nop
.globl trig_jal
trig_jal:
    jal  zero, trig_jal + 10      /* -> 0x100010006 (8B-crossing RVI!) */

.section .stub_p2, "ax"
.balign 16
stub_p_nc_start:
    .hword 0x0001, 0x0001, 0x0001
    .hword 0x0013, 0x0000
    .hword 0x0001
    .word  0x00008067
    .word  0x00000013
