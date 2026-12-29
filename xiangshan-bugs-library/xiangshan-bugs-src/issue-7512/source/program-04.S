.section .text.init
.global _start
.option norvc

# Custom CSR mbmc = 0xBC2: BMA[63:6], KEYIDEN[3], BME[2], BCLEAR[1], CMODE[0]

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mstatus, zero
    csrw mscratch, zero         # state: 0=init, 1=expect ecall1, 2=expect ctrl AF, 3=expect CaseA SAF, 4=expect ecall2, 5=expect CaseB LAF

    # Zero page tables & data: 0x80010000 .. 0x80042000
    li   t0, 0x80010000
    li   t1, 0x80042000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # Zero bitmap table: 0x80100000 .. 0x80120000 (covers PA 0x0 .. 0x8FFFFFFF)
    li   t0, 0x80100000
    li   t1, 0x80120000
2:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 2b

    # Payload data @ PA_0 = 0x80040000, PA_CTRL = 0x80041000
    li   t0, 0x80040000
    li   t1, 0xCAFEBABE12345678
    sd   t1, 0(t0)
    li   t0, 0x80041000
    li   t1, 0x5555666677778888
    sd   t1, 0(t0)

    # Sv39 root @ 0x80010000
    # root[2] -> l1_code @ 0x80011000; l1_code[0] = 2MiB leaf 0x80000000 (0xEF)
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80011000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80011000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xEF
    sd   t1, 0(t0)

    # root[1] -> l1_data @ 0x80012000 -> l0_data @ 0x80013000
    li   t0, 0x80010000 + (1 * 8)
    li   t1, ((0x80012000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80012000 + (0 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    # VA_0 = 0x40000000 (L0 set 0, idx 0) -> PA_0 = 0x80040000 (V|R|W|X|A|D = 0xCF)
    li   t0, 0x80013000 + (0 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xCF
    sd   t1, 0(t0)
    # VA_1 = 0x40008000 (L0 set 1, idx 0) -> PA_0 = 0x80040000 (V|R|W|X|A|D = 0xCF)
    li   t0, 0x80013000 + (8 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xCF
    sd   t1, 0(t0)
    # VA_CTRL = 0x40010000 (L0 set 2, idx 0) -> PA_CTRL = 0x80041000 (V|R|W|A|D = 0xC7)
    li   t0, 0x80013000 + (16 * 8)
    li   t1, ((0x80041000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)

    fence rw, rw

    # PMP: allow all memory RWX so bitmap reads pass PMP
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr0, t0
    li   t0, 0x1F
    csrw pmpcfg0, t0

    # Enable mbmc: BMA = 0x80100000 >> 6, BME = 1, CMODE = 0 (write atomically before lock)
    li   t0, 0x80100004
    csrw 0xBC2, t0

    # Enter S-mode with Sv39
    li   t0, (8 << 60) | (0 << 44) | (0x80010000 >> 12)
    csrw satp, t0
    sfence.vma zero, zero

    li   t0, 1
    csrw mscratch, t0           # state 1: expect ecall1
    li   t0, (1 << 11)          # MPP = S
    csrw mstatus, t0
    la   t0, s_entry
    csrw mepc, t0
    mret

s_entry:
    li   s0, 0x40000000         # VA_0
    li   s1, 0x40008000         # VA_1
    li   s2, 0x40010000         # VA_CTRL

    # Step 1: Warm PtwCache.l0 sets 0 & 1 via loads only (dtlb_st stays cold)
    ld   t0, 0(s0)
    ld   t1, 0(s1)
    fence rw, rw

    # Step 2: Ask M-mode to set bitmap[PA_0]=1, bitmap[PA_CTRL]=1, and pulse BCLEAR=1
    ecall

    # Step 3 (Control): cold VA_CTRL MUST raise Load Access Fault (mcause = 5)
    ld   t2, 0(s2)

s_after_ctrl:
    # Step 4 (Case A): sd VA_0 misses dtlb_st, expected Store Access Fault (mcause = 7)
    li   t3, 0xDEADBEEF99999999
    sd   t3, 0(s0)              # Buggy XS: no fault! hits stale l0BitmapReg=1 in PtwCache.l0
    li   a0, 11                 # HIT BAD TRAP: Case A reproduced (sd VA_0 did not fault)
    j    test_done

s_after_caseA:
    # Step 5: Ask M-mode to run targeted `sfence.vma VA_0, x0` (evicts L1TLB VA_0 & VA_1)
    ecall

    # Case B: ld VA_1 misses dtlb_ld, expected Load Access Fault (mcause = 5)
    ld   t4, 0(s1)              # Buggy XS: no fault! hits stale l0BitmapReg=1 in PtwCache.l0 set 1
    li   a0, 12                 # HIT BAD TRAP: Case B reproduced (ld VA_1 did not fault)
    j    test_done

s_after_caseB:
    li   a0, 0                  # HIT GOOD TRAP: both Case A and Case B properly faulted
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    csrr t1, mscratch

    li   t2, 1
    beq  t1, t2, handle_ecall1
    li   t2, 2
    beq  t1, t2, handle_ctrl_af
    li   t2, 3
    beq  t1, t2, handle_caseA_saf
    li   t2, 4
    beq  t1, t2, handle_ecall2
    li   t2, 5
    beq  t1, t2, handle_caseB_laf
    j    unexpected_trap

handle_ecall1:
    li   t2, 9                  # Supervisor ecall
    bne  t0, t2, unexpected_trap
    # PA_0 = 0x80040000 -> ppn=0x80040 -> word offset (0x80040>>6)<<3 = 0x10008, bit 0
    # PA_CTRL = 0x80041000 -> ppn=0x80041 -> word offset 0x10008, bit 1
    li   t3, 0x80110008
    li   t4, 3                  # set bits 0 and 1
    sd   t4, 0(t3)
    fence rw, rw
    li   t4, 2                  # BCLEAR = bit 1
    csrs 0xBC2, t4
    li   t2, 2
    csrw mscratch, t2           # next: expect ctrl LAF
    csrr t3, mepc
    addi t3, t3, 4
    csrw mepc, t3
    mret

handle_ctrl_af:
    li   t2, 5                  # Expected Load Access Fault on VA_CTRL
    bne  t0, t2, unexpected_trap
    li   t2, 3
    csrw mscratch, t2           # next: expect Case A SAF
    la   t3, s_after_ctrl
    csrw mepc, t3
    mret

handle_caseA_saf:
    li   t2, 7                  # Expected Store Access Fault on VA_0
    bne  t0, t2, unexpected_trap
    li   t2, 4
    csrw mscratch, t2           # next: expect ecall2
    la   t3, s_after_caseA
    csrw mepc, t3
    mret

handle_ecall2:
    li   t2, 9
    bne  t0, t2, unexpected_trap
    li   t3, 0x40000000         # VA_0
    sfence.vma t3, zero         # L1TLB over-fences VA_0 & VA_1; PtwCache keeps VA_1 set 1
    li   t2, 5
    csrw mscratch, t2           # next: expect Case B LAF
    csrr t3, mepc
    addi t3, t3, 4
    csrw mepc, t3
    mret

handle_caseB_laf:
    li   t2, 5                  # Expected Load Access Fault on VA_1
    bne  t0, t2, unexpected_trap
    la   t3, s_after_caseB
    csrw mepc, t3
    mret

unexpected_trap:
    li   a0, 99

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
