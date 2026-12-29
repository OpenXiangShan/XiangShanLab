.section .text.init
.global _start
.option norvc

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mstatus, zero

    # Zero page tables and data pages: 0x80010000 .. 0x80042000
    li   t0, 0x80010000
    li   t1, 0x80042000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # Payload data
    li   t0, 0x80040000
    li   t1, 0xAAAABBBBCCCCDDDD
    sd   t1, 0(t0)
    li   t0, 0x80041000
    li   t1, 0x1122334455667788
    sd   t1, 0(t0)

    # Sv39 root @ 0x80010000
    # root[2] (0x80000000 1GiB) -> l1_code @ 0x80011000
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80011000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    # l1_code[0] -> 2MiB leaf for 0x80000000 (V|R|W|X|G|A|D = 0xEF)
    li   t0, 0x80011000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xEF
    sd   t1, 0(t0)

    # root[1] (0x40000000 1GiB) -> l1_target @ 0x80012000 -> l0_target @ 0x80013000
    li   t0, 0x80010000 + (1 * 8)
    li   t1, ((0x80012000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80012000 + (0 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    # VA_T = 0x40000000 -> 0x80040000 (V|R|W|A|D = 0xC7)
    li   t0, 0x80013000 + (0 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)
    # VA_VALID = 0x40001000 -> 0x80041000 (V|R|W|A|D = 0xC7)
    li   t0, 0x80013000 + (1 * 8)
    li   t1, ((0x80041000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)

    # root[0] (0x00000000 1GiB) -> l1_blocker @ 0x80014000 (2MiB leaf -> 0x80040000)
    li   t0, 0x80010000 + (0 * 8)
    li   t1, ((0x80014000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80014000 + (0 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)

    fence rw, rw

    # PMP: pmp0 denies [0x0, 0x1000) (4KiB NAPOT); pmp1 allows rest
    li   t0, 0x1FF
    csrw pmpaddr0, t0
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr1, t0
    li   t0, (0x1F << 8) | 0x18
    csrw pmpcfg0, t0

    # Enter S-mode with Sv39, ASID = 0
    li   s2, (8 << 60) | (0 << 44) | (0x80010000 >> 12)
    csrw satp, s2
    sfence.vma zero, zero

    li   t0, (1 << 11)          # MPP = S
    csrw mstatus, t0
    la   t0, s_entry
    csrw mepc, t0
    mret

s_entry:
    li   s3, 0x40001000         # VA_VALID (never touched before restore)
    li   s4, 0x80000000         # warm addr during branch training
    li   s5, 0x80000000         # warm addr during branch training
    li   s6, 32                 # 32 iterations: 0..30 not-taken, 31 taken (mispredicted)
    li   s7, 0

train_loop:
    addi s7, s7, 1
    li   t0, 0
    bne  s7, s6, 2f
    # Final iteration: switch pointers to cold VA_BLOCKER & VA_T, delay branch resolution
    li   s5, 0x00000000         # VA_BLOCKER (occupies PTW)
    li   s4, 0x40000000         # VA_T (queued in L2TlbMissQueue)
    li   t1, 1000003
    li   t2, 7
    divu t1, t1, t2
    divu t1, t1, t2
    divu t1, t1, t2
    divu t1, t1, t2
    sltu t0, zero, t1           # t0 = 1 (taken -> jumps to skip_spec)
2:
    bnez t0, skip_spec
    ld   t5, 0(s5)              # Speculatively issued on final mispredicted iteration
    ld   t6, 0(s4)              # Queues VA_T walk right before redirect
    j    train_loop

skip_spec:
    # Switch Sv39 -> Bare with SAME ASID = 0 (satpASIDChanged == 0 -> no isMmuFlush!)
    csrw satp, zero

    # Wait for un-flushed VA_T walk to hit PMP AF on PA 0x0+8 and refill 1GiB af=1 entry
    li   t0, 80
3:
    addi t0, t0, -1
    bnez t0, 3b

    # Restore exact same Sv39 satp (same ASID = 0, unmodified page tables, no SFENCE.VMA needed)
    csrw satp, s2

    # Demand load to VA_VALID in same 1GiB range
    ld   t2, 0(s3)              # Buggy XS: spurious Load Access Fault (mcause = 5)
    li   t3, 0x1122334455667788
    bne  t2, t3, s_bad_value
    li   a0, 0                  # HIT GOOD TRAP
    j    test_done

s_bad_value:
    li   a0, 2
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    li   a0, 1                  # HIT BAD TRAP (bug reproduced; t0 = mcause, mtval = VA_VALID)

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
