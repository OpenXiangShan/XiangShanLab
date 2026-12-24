# Issue #7226 positive control: identical to chain-spurious.s except slot 0
# execute address is test_load (PC_ld), so the same load matches both slots
# and the chain must raise a breakpoint at test_load.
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

    la   a0, cell              # a0 = &cell

    # Slot 0: mcontrol6 type=6, M=1, execute=1, chain=1 at PC_ld.
    csrw tselect, x0
    la   t0, test_load
    csrw tdata2, t0
    li   t0, 0x6000000000000844
    csrw tdata1, t0

    # Slot 1: mcontrol6 type=6, M=1, load=1, chain=0 at &cell.
    li   t0, 1
    csrw tselect, t0
    la   t0, cell
    csrw tdata2, t0
    li   t0, 0x6000000000000041
    csrw tdata1, t0

    # Read back both slots.
    csrw tselect, x0
    csrr t1, tdata2
    la   t2, test_load
    bne  t1, t2, unexpected_trap
    csrr t1, tdata1
    li   t2, 0x6000000000000844
    bne  t1, t2, unexpected_trap

    li   t0, 1
    csrw tselect, t0
    csrr t1, tdata2
    la   t2, cell
    bne  t1, t2, unexpected_trap
    csrr t1, tdata1
    li   t2, 0x6000000000000041
    bne  t1, t2, unexpected_trap

    # Let the two-cycle trigger update pipeline settle before the load.
    li   t1, 16
1:  addi t1, t1, -1
    bnez t1, 1b

    # Fixed test load PC_ld; it matches both chained triggers.
    .balign 4
    .globl test_load
test_load:
    ld   t0, 0(a0)
    # Positive control expects the chained breakpoint; reaching here is a miss.
    j    unexpected_trap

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

.balign 4
.globl pc_other
pc_other:
    .word 0x00000013
    .word 0x00000013

.section .data
.align 6
.globl sig_out
sig_out:
    .dword 0, 0
.globl cell
cell:
    .dword 0x1122334455667788
