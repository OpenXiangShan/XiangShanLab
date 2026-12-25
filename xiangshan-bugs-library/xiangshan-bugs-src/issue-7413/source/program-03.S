.section .text.init
.global _start
.option norvc

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mstatus, zero
    csrw mscratch, zero         # 0: expect 1st AF in ASID=1; 1: 2nd AF in ASID=2 => BUG

    # Zero page tables and data pages: 0x80010000 .. 0x80042000
    li   t0, 0x80010000
    li   t1, 0x80042000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # Payload data
    li   t0, 0x80040000
    li   t1, 0x1111222233334444
    sd   t1, 0(t0)
    li   t0, 0x80041000
    li   t1, 0x123456789ABCDEF0
    sd   t1, 0(t0)

    # Shared code L1 @ 0x80013000: 2 MiB global leaf for 0x80000000 (V|R|W|X|G|A|D = 0xEF)
    li   t0, 0x80013000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xEF
    sd   t1, 0(t0)

    # 1. ASID=0 tables (root=0x80010000, l1=0x80011000, l0_a=0x80012000)
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80010000 + (0 * 8)
    li   t1, ((0x80011000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80011000 + (0 * 8)
    li   t1, ((0x80012000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    # Fill ALL 512 entries of l0_a with V=1, G=1 leaves (immune to L2TlbPrefetch)
    li   t0, 0x80012000
    li   t1, 0x80013000
    li   t2, ((0x80040000 >> 12) << 10) | 0xE7   # V|R|W|G|A|D
2:
    sd   t2, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 2b

    # 2. ASID=1 tables (root=0x80014000, l1=0x80015000, l0_denied=0x80020000)
    li   t0, 0x80014000 + (2 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80014000 + (0 * 8)
    li   t1, ((0x80015000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80015000 + (1 * 8)
    li   t1, ((0x80020000 >> 12) << 10) | 0x01   # points to PMP-denied L0 table
    sd   t1, 0(t0)

    # 3. ASID=2 tables (root=0x80018000, l1=0x80019000, l0_b=0x8001A000)
    li   t0, 0x80018000 + (2 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80018000 + (0 * 8)
    li   t1, ((0x80019000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80019000 + (1 * 8)
    li   t1, ((0x8001A000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x8001A000 + (1 * 8)
    li   t1, ((0x80041000 >> 12) << 10) | 0xC7   # legal V|R|W|A|D (G=0) -> 0x80041000
    sd   t1, 0(t0)

    fence rw, rw

    # 4. PMP: pmp0 denies [0x80020000, 0x80021000) (4KiB NAPOT); pmp1 allows rest
    li   t0, (0x80020000 >> 2) | 0x1FF
    csrw pmpaddr0, t0
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr1, t0
    li   t0, (0x1F << 8) | 0x18
    csrw pmpcfg0, t0

    # Enter S-mode with ASID=0
    li   t0, (8 << 60) | (0 << 44) | (0x80010000 >> 12)
    csrw satp, t0
    sfence.vma zero, zero

    li   t0, (1 << 11)          # MPP=S
    csrw mstatus, t0
    la   t0, s_entry
    csrw mepc, t0
    mret

s_entry:
    # Step 1 (ASID=0): populate LLPTW slot 0 / resp_pte_sector(0) with V=1, G=1
    li   s0, 0x00001000
    ld   t0, 0(s0)
    fence rw, rw

    # Step 2 (ASID=1): trigger LLPTW PMP AF on VA_B = 0x00201000 (vpn[2:0] = 1)
    li   t0, (8 << 60) | (1 << 44) | (0x80014000 >> 12)
    csrw satp, t0
    li   s1, 0x00201000
    ld   t1, 0(s1)              # Expected 1st trap: mcause = 5

s_after_asid1_fault:
    # Step 3: ASID-scoped flush for ASID=1, then switch to ASID=2 and read legal VA_B
    li   t0, 1
    sfence.vma zero, t0

    li   t0, (8 << 60) | (2 << 44) | (0x80018000 >> 12)
    csrw satp, t0
    ld   t2, 0(s1)              # Buggy XS: spurious mcause = 5 here!

    li   t3, 0x123456789ABCDEF0
    bne  t2, t3, s_bad_value
    li   a0, 0                  # HIT GOOD TRAP
    j    test_done

s_bad_value:
    li   a0, 2
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    csrr t1, mscratch
    bnez t1, second_trap

    li   t2, 5                  # Expected 1st trap: Load Access Fault (5)
    bne  t0, t2, unexpected_trap
    li   t1, 1
    csrw mscratch, t1
    csrr t2, mepc
    addi t2, t2, 4              # Skip faulting 32-bit `ld t1, 0(s1)`
    csrw mepc, t2
    mret

second_trap:
    li   a0, 1                  # HIT BAD TRAP (bug reproduced; t0 holds mcause)
    j    test_done

unexpected_trap:
    li   a0, 3

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
