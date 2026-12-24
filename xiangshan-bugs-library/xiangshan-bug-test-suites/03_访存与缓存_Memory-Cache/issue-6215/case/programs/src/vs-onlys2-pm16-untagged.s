# Issue #6215 control program: identical VS-mode onlyStage2 + Sv48x4 G-stage
# + henvcfg.PMM=PMLEN16 setup as vs-onlys2-pm16-tag.s, but performs only the
# untagged load from cell and then ecall back to M-mode.  It verifies that
# the G-stage Sv48x4 mapping, VS-mode entry, and PMM CSR setup are all valid,
# so any fault in the main program is attributable to the tagged address.
#
# Expected on both buggy and fixed RTL: untagged load returns
# 0x1122334455667788, ecall from VS-mode (mcause=10, a7=1) -> spec_passed.
.option norvc
.option norelax

.section .text.init
.globl _start
_start:
    csrw mstatus, x0
    csrw medeleg, x0
    csrw mideleg, x0
    csrw hedeleg, x0
    csrw hideleg, x0
    csrw mie, x0
    csrw sie, x0

    li   t0, 0x3fffffff        # allow-all PMP (NAPOT 4 GiB)
    csrw pmpaddr0, t0
    li   t0, 0x1f
    csrw pmpcfg0, t0

    la   t0, trap_handler
    csrw mtvec, t0

    # G-stage root[0] = non-leaf PTE -> g_l2 (V=1, ppn=g_l2>>12).
    la   t0, g_l2
    srli t0, t0, 12
    slli t0, t0, 10
    ori  t0, t0, 1
    la   t1, g_root
    sd   t0, 0(t1)

    # G-stage l2[2] = 1 GiB identity leaf for 0x80000000..0xbfffffff.
    li   t0, 0x80000
    slli t0, t0, 10
    ori  t0, t0, 0xdf
    la   t1, g_l2
    sd   t0, 16(t1)

    la   t2, sig_out
    la   t1, g_root
    ld   t0, 0(t1)
    sd   t0, 56(t2)            # sig_out[7] = root[0]
    la   t1, g_l2
    ld   t0, 16(t1)
    sd   t0, 64(t2)            # sig_out[8] = l2[2]

    # henvcfg.PMM = PMLEN16 (bits 33:32 = 0b11).
    li   t0, 0x300000000
    csrw 0x60a, t0             # henvcfg
    csrr t1, 0x60a
    sd   t1, 32(t2)            # sig_out[4] = henvcfg readback
    bne  t1, t0, unexpected_trap

    # vsatp = Bare (0).
    csrw 0x280, x0
    csrr t1, 0x280
    sd   t1, 48(t2)            # sig_out[6] = vsatp readback
    bnez t1, unexpected_trap

    # hgatp = Sv48x4 (mode 9) | root PPN.
    la   t0, g_root
    srli t0, t0, 12
    li   t3, 9
    slli t3, t3, 60
    or   t0, t0, t3
    csrw 0x680, t0             # hgatp
    csrr t1, 0x680
    sd   t1, 40(t2)            # sig_out[5] = hgatp readback
    bne  t1, t0, unexpected_trap

    hfence.gvma zero, zero

    # Enter VS-mode: mstatus.MPV=1 (bit 39), mstatus.MPP=S (bits 12:11=01).
    li   t0, 0x8000000000
    li   t1, 0x800
    or   t0, t0, t1
    csrw mstatus, t0
    csrr t1, mstatus
    sd   t1, 80(t2)            # sig_out[10] = mstatus readback
    la   t0, vs_entry
    csrw mepc, t0
    mret

.balign 4
vs_entry:
    # Untagged load through the G-stage identity mapping.
    la   a0, cell
    ld   t0, 0(a0)
    li   t1, 0x1122334455667788
    bne  t0, t1, vs_fail
    la   t4, sig_out
    sd   t0, 72(t4)            # sig_out[9] = loaded value
    li   a7, 1
    ecall

vs_fail:
    li   a7, 0
    ecall

.balign 4
trap_handler:
    csrr s10, mcause
    csrr s11, mepc
    csrr a2, 0x343             # mtval
    csrr a3, 0x34b             # mtval2
    la   t3, sig_out
    sd   s10, 0(t3)            # sig_out[0] = mcause
    sd   s11, 8(t3)            # sig_out[1] = mepc
    sd   a2, 16(t3)            # sig_out[2] = mtval
    sd   a3, 24(t3)            # sig_out[3] = mtval2
    li   t4, 10                # environment call from VS-mode
    beq  s10, t4, handle_ecall
    j    unexpected_trap
handle_ecall:
    li   t4, 1
    beq  a7, t4, spec_passed
    j    unexpected_trap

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
    .dword 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
.globl cell
cell:
    .dword 0x1122334455667788

.balign 16384
.globl g_root
g_root:
    .space 16384
.balign 4096
.globl g_l2
g_l2:
    .space 4096
