/* Minimal reproducer for issue #5779: HFENCE.GVMA must ignore reserved upper
 * bits of rs2 (VMID). The issue is a code-audit report with no runnable
 * attachment; this program exercises the architectural behavior on RTL.
 *
 * Context: onlyStage2 (vsatp=0, hgatp=Sv39x4, VMID=1), M-mode loads with
 * MPV=1 and MPRV=1 are translated through G-stage only.
 *
 * Phase 1 (control): fill G-stage TLB with page_old -> 0x1111..., rewrite the
 *   leaf PTE to page_new -> 0x2222..., execute hfence.gvma with rs2=1
 *   (reserved upper bits zero), reload -> expected 0x2222... (both models).
 * Phase 2 (bug): rewrite the leaf PTE to page_third -> 0x3333..., execute
 *   hfence.gvma with rs2=0x4001 (reserved bit 14 set, VMID field still 1),
 *   reload -> spec expects 0x3333... because bits XLEN-1:14 must be ignored;
 *   the RTL truncates rs2 to 16 bits without masking the reserved bits, so
 *   the specific-VMID TLB invalidation compares 0x4001 against entry vmid=1
 *   and leaves the stale page_new TLB entry, returning 0x2222....
 */
.section .text.init
.globl _start
_start:
        la      t0, trap
        csrw    mtvec, t0
        csrw    satp, zero
        csrw    0x280, zero
        li      t0, -1
        csrw    0x3b0, t0
        li      t0, 0x1f
        csrw    0x3a0, t0

        la      a0, page_old
        la      a1, page_old
        jal     ra, install_leaf

        la      t0, g_root
        srli    t0, t0, 12
        li      t1, 8
        slli    t1, t1, 60
        or      t0, t0, t1
        li      t1, 1
        slli    t1, t1, 44
        or      t0, t0, t1
        csrw    0x680, t0
        hfence.gvma zero, zero

        li      t1, (3 << 11)
        csrc    mstatus, t1
        li      t1, (1 << 39) | (1 << 17) | (1 << 11)
        csrs    mstatus, t1

        /* Phase 1: fill TLB with page_old mapping, then clean-VMID fence. */
        la      a0, page_old
        ld      s0, 0(a0)
        li      t1, (1 << 17)
        csrc    mstatus, t1

        la      a1, page_new
        jal     ra, update_leaf
        li      a1, 1
        hfence.gvma zero, a1
        li      t1, (1 << 17)
        csrs    mstatus, t1
        ld      s1, 0(a0)
        li      t1, (1 << 17)
        csrc    mstatus, t1

        /* Phase 2: same sequence, but rs2 has reserved bit 14 set. */
        la      a1, page_third
        jal     ra, update_leaf
        li      a1, 0x4001
        hfence.gvma zero, a1
        li      t1, (1 << 17)
        csrs    mstatus, t1
        ld      s2, 0(a0)
        li      t1, (1 << 17)
        csrc    mstatus, t1

        li      t0, 0
        li      t1, 0x1111111111111111
        bne     s0, t1, 1f
        ori     t0, t0, 1
1:
        li      t1, 0x2222222222222222
        bne     s1, t1, 2f
        ori     t0, t0, 2
2:
        li      t1, 0x3333333333333333
        bne     s2, t1, 3f
        ori     t0, t0, 4
3:
        slli    t0, t0, 3
        la      t1, exits
        add     t1, t1, t0
        jr      t1

install_leaf:
        srli    t0, a0, 12
        andi    t1, t0, 0x1ff
        srli    t2, t0, 9
        andi    t2, t2, 0x1ff
        srli    t3, t0, 18
        andi    t3, t3, 0x7ff
        la      t4, g_l1
        srli    t5, t4, 12
        slli    t5, t5, 10
        ori     t5, t5, 1
        la      t6, g_root
        slli    t3, t3, 3
        add     t6, t6, t3
        sd      t5, 0(t6)
        la      t4, g_l0
        srli    t5, t4, 12
        slli    t5, t5, 10
        ori     t5, t5, 1
        la      t6, g_l1
        slli    t2, t2, 3
        add     t6, t6, t2
        sd      t5, 0(t6)
        srli    t5, a1, 12
        slli    t5, t5, 10
        ori     t5, t5, 0xdf
        la      t6, g_l0
        slli    t1, t1, 3
        add     t6, t6, t1
        sd      t5, 0(t6)
        mv      s11, t6
        ret

update_leaf:
        srli    t5, a1, 12
        slli    t5, t5, 10
        ori     t5, t5, 0xdf
        sd      t5, 0(s11)
        ret

trap:
        csrr    t0, mcause
        andi    t0, t0, 31
        slli    t0, t0, 3
        la      t1, trap_exits
        add     t1, t1, t0
        jr      t1

        .option push
        .option norvc
.align 3
exits:
.rept 8
        li      a0, 0
        .word   0x0000006b
.endr
.align 3
trap_exits:
.rept 32
        li      a0, 0
        .word   0x0000006b
.endr
        .option pop

.section .data
.align 14
g_root:
        .zero 16384
.align 12
g_l1:
        .zero 4096
.align 12
g_l0:
        .zero 4096
.align 12
page_old:
        .dword 0x1111111111111111
        .zero 4088
.align 12
page_new:
        .dword 0x2222222222222222
        .zero 4088
.align 12
page_third:
        .dword 0x3333333333333333
        .zero 4088
