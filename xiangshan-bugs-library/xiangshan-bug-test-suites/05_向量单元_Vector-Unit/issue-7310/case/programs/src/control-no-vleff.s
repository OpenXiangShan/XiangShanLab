#define CONTROL_NO_VLEFF 1
#define UART_TX  0x40600004
#define GROOT    0x80010000
#define VSR      0x8001B000
#define VSL1     0x8001C000
#define VSL0     0x8001D000
#define PAGEA    0x8002E000

#define GLEAF    0xDF
#define VSLEAFX  0xCF
#define VLEAF    0xCF
#define PTE(pa, fl) ((((pa) >> 12) << 10) | (fl))

#define VA_V     0x40001000
#define OLDG     0xC0003000
#define NEWG     0x40005000
#define ROFF     0x238
#define R2VA     (VA_V + ROFF)
#define NEWX     ((NEWG + ROFF) >> 2)
#define OLDX     ((OLDG + ROFF) >> 2)
#define VSATP1   ((8 << 60) | (1 << 44) | (VSR >> 12))
#define HGATP1   ((8 << 60) | (1 << 44) | (GROOT >> 12))
#define PTEADDR  (VSL0 + 8)
#define NEWPTE   PTE(NEWG, VLEAF)

#ifdef CONTROL_NO_VLEFF
#define EXP_VL   32
#else
#define EXP_VL   16
#endif

    .macro xexit code
    li    a0, \code
    .insn r 0x6b, 0, 0, x0, a0, x0
1:  j     1b
    .endm

    .macro putc ch
    li    t5, UART_TX
    li    t6, \ch
    sb    t6, 0(t5)
    .endm

    .option norvc
    .option norelax
    .text
    .globl _start
_start:
    la    t0, mtrap
    csrw  mtvec, t0
    li    t0, -1
    csrw  pmpaddr0, t0
    li    t0, 0x1f
    csrw  pmpcfg0, t0
    csrsi 0x744, 8
    li    t0, 1
    slli  t0, t0, 42
    csrc  mstatus, t0
    csrci mstatus, 8
    csrw  mie, zero
    csrw  mideleg, zero
    csrw  medeleg, zero
    csrw  hedeleg, zero
    csrw  hideleg, zero
    csrw  satp, zero
    li    t0, 3 << 9
    csrs  mstatus, t0
    csrw  vsstatus, t0
    li    t0, HGATP1
    csrw  hgatp, t0
    li    t0, VSATP1
    csrw  vsatp, t0
    hfence.gvma x0, x0
    hfence.vvma x0, x0
    li    t0, 3 << 11
    csrc  mstatus, t0
    li    t0, (1 << 11) | (1 << 39)
    csrs  mstatus, t0
    la    t0, guest
    csrw  mepc, t0
    mret

    .balign 64
guest:
    li    s0, VA_V
    li    a1, VA_V - 16
    li    a0, 32
    li    s1, PTEADDR
    li    s2, NEWPTE
    li    s7, R2VA
    li    s10, -1
    ld    t0, -16(s0)
    vsetvli t1, a0, e8, m2, ta, ma
    .globl vleff_pc
vleff_pc:
#ifdef CONTROL_NO_VLEFF
    nop
#else
    vle8ff.v v8, (a1)
#endif
    csrr  s10, vl
    sd    s2, 0(s1)
    sfence.vma
    .globl r2_pc
r2_pc:
    ld    s11, 0(s7)
    ecall
1:  j     1b

    .balign 64
mtrap:
    csrr  s4, mcause
    csrr  s5, mepc
    csrr  s6, mtval
    csrr  s8, mtval2

    putc  'C'
    mv    a1, s4
    jal   puthex
    putc  ' '
    putc  'V'
    mv    a1, s6
    jal   puthex
    putc  ' '
    putc  'G'
    mv    a1, s8
    jal   puthex
    putc  ' '
    putc  'L'
    mv    a1, s10
    jal   puthex
    putc  '\n'

    la    t0, r2_pc
    bne   s5, t0, x_fail
    li    t0, EXP_VL
    bne   s10, t0, x_fail
    li    t0, 21
    bne   s4, t0, x_fail
    li    t0, R2VA
    bne   s6, t0, x_fail
    li    t0, NEWX
    beq   s8, t0, x_new
    li    t0, OLDX
    beq   s8, t0, x_old
    j     x_fail

puthex:
    putc  '='
    li    t1, 60
1:  srl   t2, a1, t1
    andi  t2, t2, 15
    li    t3, 10
    blt   t2, t3, 2f
    addi  t2, t2, 'a' - 10
    j     3f
2:  addi  t2, t2, '0'
3:  li    t5, UART_TX
    sb    t2, 0(t5)
    addi  t1, t1, -4
    bgez  t1, 1b
    ret

    .balign 16
x_new:  xexit 0
x_old:  xexit 1
x_fail: xexit 2

    .org  GROOT - 0x80000000
    .dword 0, 0, PTE(0x80000000, GLEAF)
    .org  VSR - 0x80000000
    .dword 0, PTE(VSL1, 1), PTE(0x80000000, VSLEAFX)
    .org  VSL1 - 0x80000000
    .dword PTE(VSL0, 1)
    .org  VSL0 - 0x80000000
    .dword PTE(PAGEA, VLEAF), PTE(OLDG, VLEAF)
    .org  PAGEA - 0x80000000
    .fill 1024, 4, 0x5a5a5a5a
