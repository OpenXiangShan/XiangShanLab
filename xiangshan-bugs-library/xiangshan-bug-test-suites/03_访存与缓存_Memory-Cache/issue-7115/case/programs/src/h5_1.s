/* h5_1: original h5_l1hit.S with GVMA_FULL=1 */
#define GVMA_FULL 1
/* h5_l1hit.S -- cached VS-stage level-1 pointer whose guest physical address is outside the G-stage space.
 * M-mode, HLV.D with hstatus.SPVP = 1. VS-stage (Sv39): root[1] -> L1 table (GPA 0x8011_1000); L1[0] = pointer with
 * PPN 0x2000_0000 (GPA 2^41). VA under test: 0x4010_0000 (level-0 index 256).
 *   1. vsatp = Sv39, hgatp = Bare: HLV.D -> the level-0 PTE read at PA 2^41 + 0x800 fails (cause 13 on DUT and NEMU); the level-1
 *      pointer is now in the L2TLB page cache.
 *   2. hgatp = Sv39x4, VMID 0 (GPA 0 + 1 GiB -> HPA 0x8000_0000; GPA 0x8000_0000 + 1 GiB identity), then HFENCE.GVMA:
 *      GVMA_FULL = 1: hfence.gvma x0, x0;  GVMA_FULL = 2: hfence.gvma x0, t0 (VMID 0);  GVMA_FULL = 0: hfence.gvma for
 *      one unrelated guest page.
 *   3. HLV.D again: the G-stage cannot translate GPA 2^41 (Sv39x4 has 41 bits) -> load guest-page fault (21).
 *      If the walker drops the upper GPA bits it reads the "level-0 PTE" at GPA 0x800 = HPA 0x8000_0800, where this image
 *      holds a valid leaf to GPA 0x8020_0000, and the load returns 0x5A5A... without a trap.
 * a0 = 0: two traps, causes 13 and 21. a0 = 1: anything else.
 */
#include "xs_end.h"
#ifndef GVMA_FULL
#define GVMA_FULL 0
#endif
#define HLV_D(rd, rs1)        .word (0x6C004073 | ((rs1) << 15) | ((rd) << 7))
#define HFENCE_GVMA(rs1, rs2) .word (0x62000073 | ((rs2) << 20) | ((rs1) << 15))
    .section .text.init
    .globl _start
_start:
    j    start2
    .org 0x800
    .dword (0x80200000 >> 12 << 10) | 0xCF          /* what a wrapped walk would take as the level-0 PTE */
start2:
    la   t0, mtrap
    csrw mtvec, t0
    li   t0, -1
    csrw pmpaddr0, t0
    li   t0, 0x1F
    csrw pmpcfg0, t0
    li   s10, 0
    li   s9, 0
    li   t0, 0x80200000
    li   t1, 0x5A5A5A5A5A5A5A5A
    sd   t1, 0(t0)
    /* G-stage root (16 KiB) at 0x8010_0000 */
    li   s2, 0x80100000
    li   t1, (0x80000000 >> 12 << 10) | 0xDF
    sd   t1, 0(s2)                                  /* GPA 0 -> HPA 0x8000_0000 */
    sd   t1, 16(s2)                                 /* GPA 0x8000_0000 identity */
    /* VS-stage */
    li   s3, 0x80110000
    li   t1, (0x80111000 >> 12 << 10) | 0x01
    sd   t1, 8(s3)                                  /* root[1] -> L1 */
    li   s4, 0x80111000
    li   t1, (0x20000000 << 10) | 0x01
    sd   t1, 0(s4)                                  /* L1[0] -> "L0 table" at GPA 2^41 */
    li   t1, (8 << 60) | (0x80110000 >> 12)
    csrw vsatp, t1
    csrw hgatp, x0
    li   t1, (1 << 8)
    csrs hstatus, t1
    fence
    li   a2, 0x40100000
    li   a1, 0
    HLV_D(11, 12)                                   /* 1 */
    li   t1, (8 << 60) | (0x80100000 >> 12)
    csrw hgatp, t1
#if GVMA_FULL == 1
    HFENCE_GVMA(0, 0)
#elif GVMA_FULL == 2
    li   t0, 0
    HFENCE_GVMA(0, 5)                               /* all addresses of VMID 0 */
#else
    li   t0, (0x80300000 >> 2)
    HFENCE_GVMA(5, 0)
#endif
    HLV_D(11, 12)                                   /* 3 */
    fence
    li   t0, 2
    bne  s10, t0, bad
    li   t0, 34                                     /* 13 + 21 */
    bne  s9, t0, bad
    XS_PASS
bad:
    XS_END(1)
    .balign 4
mtrap:
    addi s10, s10, 1
    csrr t6, mcause
    add  s9, s9, t6
    csrr t6, mepc
    addi t6, t6, 4
    csrw mepc, t6
    mret
