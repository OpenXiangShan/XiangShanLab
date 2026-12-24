# Issue #6214 reproducer: pointer masking (Smnpm/Ssnpm PMLEN16) must be
# applied to the address compared by a debug address trigger.  In M-mode the
# PMM field lives in mseccfg[33:32]; PMLEN16 (0b11) strips bits 63:48 and
# zero-extends bits 47:0 (TLB EffectiveVa, M-mode).
#
# Setup: mseccfg.PMM=PMLEN16 (0b11), mstatus.MIE=1, allow-all PMP, slot 0
# mcontrol6: type=6, M=1, load=1, match=EQ, action=0 (breakpoint at
# tdata2=&cell).  a0 holds a tagged pointer (&cell | 0x0003_0000_0000_0000):
# its pointer-masked effective address is &cell, so the load must match the
# trigger and raise a breakpoint exception (mcause=3, mepc=test_load).
#
# Buggy XiangShan (LoadUnit.scala passes raw s1_vaddr to MemTrigger):
# TriggerCmp compares raw bits 49:0, which keep tag bits 49:48=0b11 and do
# not equal tdata2, so the breakpoint is missed.  If the load completes with
# the correct value (PM applied to the actual access) and no trap occurred,
# we branch to bug_triggered (0x80000300) to report the trigger miss.
.option norvc
.option norelax

.section .text.init
.globl _start
_start:
    csrw mstatus, x0
    li   t0, 8                 # mstatus.MIE = 1 so M-mode breakpoints are taken
    csrs mstatus, t0
    csrw mie, x0               # leave interrupts disabled

    li   t0, 0x3fffffff        # allow-all PMP (NAPOT 4 GiB)
    csrw pmpaddr0, t0
    li   t0, 0x1f
    csrw pmpcfg0, t0

    la   t0, trap_handler
    csrw mtvec, t0

    # Enable pointer masking PMLEN16 in M-mode: mseccfg.PMM (bits 33:32) = 0b11.
    li   t0, 0x300000000
    csrw 0x747, t0             # mseccfg = 0x747
    csrr t1, 0x747
    la   t2, sig_out
    sd   t1, 16(t2)            # record mseccfg readback
    li   t3, 0x300000000
    bne  t1, t3, unexpected_trap

    # Slot 0: mcontrol6 type=6, M=1, load=1, match=EQ, action=0 at &cell.
    csrw tselect, x0
    la   t0, cell
    csrw tdata2, t0
    li   t0, 0x6000000000000041
    csrw tdata1, t0

    # Read back slot 0.
    csrr t1, tdata2
    la   t2, cell
    bne  t1, t2, unexpected_trap
    csrr t1, tdata1
    li   t2, 0x6000000000000041
    bne  t1, t2, unexpected_trap
    la   t3, sig_out
    sd   t1, 24(t3)            # record tdata1 readback

    # Let the two-cycle trigger update pipeline settle before the load.
    li   t1, 16
1:  addi t1, t1, -1
    bnez t1, 1b

    # Tagged pointer: &cell | 0x0003_0000_0000_0000.  Bit 49 and bit 48 are
    # inside VAddrBits=50, so the raw low-50-bit comparison sees 0b11 in
    # bits 49:48 while the PMLEN16-masked effective address is &cell.
    la   a0, cell
    li   t0, 0x0003000000000000
    or   a0, a0, t0

    .balign 4
    .globl test_load
test_load:
    ld   t0, 0(a0)

    # Reached only if the load did not raise the expected breakpoint.
    # Confirm the pointer-masked access still returned the cell value.
    li   t2, 0x1122334455667788
    bne  t0, t2, unexpected_trap
    la   t3, sig_out
    sd   t0, 32(t3)            # record loaded value
    j    bug_triggered

.balign 4
trap_handler:
    csrr s10, mcause
    csrr s11, mepc
    la   t3, sig_out
    sd   s10, 0(t3)
    sd   s11, 8(t3)
    li   t4, 3
    bne  s10, t4, unexpected_trap
    la   t4, test_load
    bne  s11, t4, unexpected_trap
    # Breakpoint at test_load = pointer-masked address matched the trigger.
    j    spec_passed

.balign 256
.globl spec_passed
spec_passed:
    .word 0x0000006b
1:  j 1b

.balign 256
.globl bug_triggered
bug_triggered:
    .word 0x0000006b
1:  j 1b

.balign 256
.globl unexpected_trap
unexpected_trap:
    .word 0x0000006b
1:  j 1b

.section .data
.align 6
.globl sig_out
sig_out:
    .dword 0, 0, 0, 0, 0, 0
.globl cell
cell:
    .dword 0x1122334455667788
