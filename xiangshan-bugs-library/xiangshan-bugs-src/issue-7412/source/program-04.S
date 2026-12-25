.section .text.init
.global _start
.option norvc

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw hedeleg, zero
    csrw mstatus, zero
    csrw hstatus, zero
    csrw vsstatus, zero

    # Zero page tables: 0x80010000 .. 0x80021000
    li   t0, 0x80010000
    li   t1, 0x80021000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # 1. G-stage (Sv39x4): g_root=0x80010000 (16KiB), g_l1=0x80014000, g_l0_denied=0x80020000
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80014000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    # g_l1[0]: 2 MiB leaf for code & VS tables (V|R|W|X|U|A|D = 0xDF)
    li   t0, 0x80014000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xDF
    sd   t1, 0(t0)

    # g_l1[1]: GPA 0x80200000 -> non-leaf g_l0_denied (0x80020000, PMP-denied)
    li   t0, 0x80014000 + (1 * 8)
    li   t1, ((0x80020000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    li   t0, 0x80020000
    li   t1, ((0x80200000 >> 12) << 10) | 0xDF
    sd   t1, 0(t0)

    # 2. VS-stage (Sv39): vs_root=0x80018000, vs_l1=0x80019000, vs_l0=0x8001A000
    li   t0, 0x80018000 + (2 * 8)
    li   t1, ((0x80019000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    li   t0, 0x80019000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xCF   # 2 MiB code leaf (V|R|W|X|A|D)
    sd   t1, 0(t0)

    li   t0, 0x80019000 + (1 * 8)
    li   t1, ((0x8001A000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    # vs_l0[0]: 4 KiB READ-ONLY leaf (V|R|A|D = 0xC3, W=0, A=1, D=1) -> GPA 0x80200000
    li   t0, 0x8001A000 + (0 * 8)
    li   t1, ((0x80200000 >> 12) << 10) | 0xC3
    sd   t1, 0(t0)

    fence rw, rw

    # 3. PMP: pmp0 denies [0x80020000, 0x80021000) (4KiB NAPOT); pmp1 allows rest
    li   t0, (0x80020000 >> 2) | 0x1FF
    csrw pmpaddr0, t0
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr1, t0
    li   t0, (0x1F << 8) | 0x18
    csrw pmpcfg0, t0

    # 4. Enable hgatp (Sv39x4) + vsatp (Sv39) and enter VS-mode
    li   t0, (8 << 60) | (0x80010000 >> 12)
    csrw hgatp, t0
    li   t0, (8 << 60) | (0x80018000 >> 12)
    csrw vsatp, t0
    hfence.gvma zero, zero      # older binutils fallback: .word 0x62000073
    hfence.vvma zero, zero      # older binutils fallback: .word 0x22000073

    li   t0, (1 << 11) | (1 << 39)  # MPP=S, MPV=1 -> VS-mode
    csrw mstatus, t0
    la   t0, vs_entry
    csrw mepc, t0
    mret

vs_entry:
    li   a0, 0x80200000
    sd   zero, 0(a0)
    li   a0, 2
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    li   t1, 15                 # Expected: 15 (Store/AMO PF); buggy XS: 7 (Store/AMO AF)
    bne  t0, t1, test_fail
    li   a0, 0                  # HIT GOOD TRAP
    j    test_done

test_fail:
    li   a0, 1                  # HIT BAD TRAP (t0 holds observed mcause)

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
