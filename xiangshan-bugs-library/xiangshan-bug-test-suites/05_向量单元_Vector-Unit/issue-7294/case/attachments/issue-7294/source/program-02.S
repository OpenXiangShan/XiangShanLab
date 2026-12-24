# Minimal M-mode reproducer: unit-stride vse32.v later-element trigger overrides earlier-element PMP Store Access Fault
.option norvc
.section .text.init
.globl _start
_start:
    # PMP entry 0: locked 4KB NAPOT [0x80201000, 0x80202000) with RWX=0 (L=1, A=NAPOT)
    li t0, 0x200805ff
    csrw 0x3b0, t0          # pmpaddr0
    # PMP entry 1: catch-all NAPOT with RWX=1
    li t0, -1
    csrw 0x3b1, t0          # pmpaddr1
    li t0, 0x1f98
    csrw 0x3a0, t0          # pmpcfg0
    sfence.vma

    li t0, 0x608            # mstatus.VS = Dirty (3), MIE = 1
    csrw mstatus, t0
    csrw mie, zero
    la t0, trap_handler
    csrw mtvec, t0

    vsetivli x0, 4, e32, m1, ta, ma
    csrw vstart, zero

    # Trigger slot 0: Store EQ(0x80201004) = element 1 of [0x80201000, 0x80201010)
    csrw tselect, zero
    li t0, 0x80201004
    csrw tdata2, t0
    li t0, 0x600000000000005a # mcontrol6: m=1, s=1, u=1, store=1, match=EQ(0), chain=0, action=0
    csrw tdata1, t0
    nop
    nop
    nop
    nop

    li s0, 0x80201000
test_insn:
    # Element 0 (0x80201000) hits locked PMP -> must raise mcause=7, mtval=0x80201000, vstart=0
    # Bug: DUT reports mcause=3, mtval=0x80201004, vstart=1 from element 1's trigger
    vse32.v v8, (s0)

bad:
    li a0, 1
    .4byte 0x0005006b       # HIT BAD TRAP
1:  j 1b

.align 2
trap_handler:
    csrr t0, mcause
    li t1, 7                # Store Access Fault
    bne t0, t1, bad
    csrr t0, mtval
    li t1, 0x80201000
    bne t0, t1, bad
    csrr t0, vstart
    bne t0, zero, bad
    csrr t0, mepc
    la t1, test_insn
    bne t0, t1, bad
    li a0, 0
    .4byte 0x0005006b       # HIT GOOD TRAP
2:  j 2b
