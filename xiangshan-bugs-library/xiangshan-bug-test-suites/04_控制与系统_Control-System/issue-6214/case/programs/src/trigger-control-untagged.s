# Issue #6214 control program: same M-mode trigger setup as
# pm-load-trigger-len16.s, but pointer masking is disabled (mseccfg.PMM=0)
# and a0 holds the untagged address of cell.  The load must match slot 0
# mcontrol6 (load=1, EQ, tdata2=&cell) and raise a breakpoint exception
# (mcause=3, mepc=test_load).  This proves the trigger programming and
# M-mode breakpoint-enable setup are correct at this RTL commit; it is the
# falsification control for the pointer-masking reproducer.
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

    # Pointer masking stays disabled: mseccfg.PMM = 0b00 (reset value).
    csrw 0x747, x0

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
    sd   t1, 24(t3)

    # Let the two-cycle trigger update pipeline settle before the load.
    li   t1, 16
1:  addi t1, t1, -1
    bnez t1, 1b

    la   a0, cell              # untagged address of cell

    .balign 4
    .globl test_load
test_load:
    ld   t0, 0(a0)
    # Reached only if the load did not raise the expected breakpoint.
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

.section .data
.align 6
.globl sig_out
sig_out:
    .dword 0, 0, 0, 0, 0, 0
.globl cell
cell:
    .dword 0x1122334455667788
