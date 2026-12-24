# Derived from description.md Minimal Reproducer 3 (Sv39 cross-page) for the load variant:
# vle32.v at 0x80200ffc (elem 0 mapped, elem 1 @ 0x80201000 unmapped -> Load Page Fault, elem 2 @ 0x80201004 hits EQ trigger)
.option norvc
.section .text.init
.globl _start
_start:
    li t0, -1
    csrw 0x3b0, t0          # pmpaddr0
    li t0, 0x1f
    csrw 0x3a0, t0          # pmpcfg0

    li t0, 0x6600           # FS=Dirty, VS=Dirty
    csrw mstatus, t0
    csrw medeleg, zero
    csrw mie, zero
    csrw sie, zero
    la t0, trap_handler
    csrw mtvec, t0

    # Static 3-level Sv39 page tables at 0x80080000 / 0x80081000 / 0x80082000
    li t0, 0x80080000
    li t1, 0x20020401       # L2[2] -> 0x80081000
    sd t1, 16(t0)

    li t0, 0x80081000
    li t1, 0x200000cf       # L1[0] -> 2MB RWX leaf PA 0x80000000 (code/S-mode)
    sd t1, 0(t0)
    li t1, 0x20020801       # L1[1] -> 0x80082000
    sd t1, 8(t0)

    li t0, 0x80082000
    li t1, 0x200800c7       # L0[0] -> 4KB RW leaf PA 0x80200000 (elem 0 @ 0x80200ffc valid)
    sd t1, 0(t0)
    sd zero, 8(t0)          # L0[1] -> 0 (0x80201000 unmapped -> Load Page Fault)

    li t0, 0x8000000000080080 # Sv39 mode=8, PPN=0x80080
    csrw satp, t0
    sfence.vma

    vsetivli x0, 4, e32, m1, ta, ma
    csrw vstart, zero

    # Trigger slot 0: Load EQ(0x80201004) = element 2
    csrw tselect, zero
    li t0, 0x80201004
    csrw tdata2, t0
    li t0, 0x6000000000000059 # mcontrol6: m=1, s=1, u=1, load=1, match=EQ(0), action=0
    csrw tdata1, t0

    # Enter S-mode at s_payload with MIE/MPIE=1, SIE=1, VS=Dirty
    la t0, s_payload
    csrw mepc, t0
    csrr t0, mstatus
    li t1, -6145
    and t0, t0, t1          # clear MPP[12:11]
    li t1, 0x88a            # MPP=1 (S-mode), MPIE=1, MIE=1, SIE=1
    or t0, t0, t1
    csrw mstatus, t0
    nop
    nop
    nop
    nop
    mret

s_payload:
    li s0, 0x80200ffc
test_insn:
    # Element 0 valid, Element 1 (0x80201000) page-faults before Element 2 (0x80201004) trigger
    # Expected: mcause=13 (Load Page Fault), mtval=0x80201000, vstart=1
    vle32.v v8, (s0)

bad:
    li a0, 1
    .4byte 0x0005006b       # HIT BAD TRAP
1:  j 1b

.align 2
trap_handler:
    csrr t0, mcause
    li t1, 13               # Load Page Fault
    bne t0, t1, bad
    csrr t0, mtval
    li t1, 0x80201000
    bne t0, t1, bad
    csrr t0, vstart
    li t1, 1
    bne t0, t1, bad
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, bad
    li a0, 0
    .4byte 0x0005006b       # HIT GOOD TRAP
2:  j 2b
