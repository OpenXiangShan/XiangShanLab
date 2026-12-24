.section .text.init
.option norvc
.globl _start
_start:
    # Cold-boot CSR state for a standalone XiangShan emulator run.
    csrw mstatus, x0
    csrw mie, x0
    li   t0, 0x3fffffff
    csrw pmpaddr0, t0
    li   t0, 0x1f
    csrw pmpcfg0, t0

    la   t0, trap_handler
    csrw mtvec, t0

    # Reference trigger sequence from issue #6795:
    # enable DTE, set SDT through the sstatus/vsstatus aliases, then disable DTE.
    li   t0, 1 << 59
    csrw menvcfg, t0          # menvcfg.DTE = 1
    csrw henvcfg, t0          # henvcfg.DTE = 1
    li   t0, 1 << 24
    csrw sstatus, t0          # sstatus.SDT = 1; SIE is cleared
    csrw vsstatus, t0         # vsstatus.SDT = 1
    li   t0, 0
    csrw menvcfg, t0          # menvcfg.DTE = 0

    # Visible SDT fields and henvcfg.DTE must read as zero after DTE is disabled.
    csrr s1, sstatus
    csrr s2, vsstatus
    csrr s4, henvcfg
    li   t4, (1 << 24)
    and  t5, s1, t4
    bnez t5, unexpected_trap
    and  t5, s2, t4
    bnez t5, unexpected_trap
    li   t4, 1 << 59
    and  t5, s4, t4
    bnez t5, unexpected_trap

    # Redundant DTE-clear write present in the original ELF, then request SIE=1.
    li   t0, 0
    csrw menvcfg, t0
    csrsi sstatus, 2          # request sstatus.SIE = 1 with visible SDT == 0
    csrr s3, sstatus          # observed readback

    la   t0, sig_out
    sd   s1, 0(t0)            # sstatus before csrsi
    sd   s2, 8(t0)            # vsstatus before csrsi
    sd   s3, 16(t0)           # sstatus after csrsi
    sd   s4, 24(t0)           # henvcfg after DTE clear

    # Expected: (sstatus & (SDT | SIE)) == SIE == 2.
    # Issue bug: visible SDT is zero but SIE remains zero, so the masked value is 0.
    li   t4, (1 << 24) | 2
    and  t5, s1, t4
    bnez t5, unexpected_trap          # pre-write visible SDT/SIE must be zero
    and  t5, s3, t4
    li   t6, 2
    beq  t5, t6, spec_passed
    beqz t5, bug_triggered
    j    unexpected_trap

.align 4
trap_handler:
    csrr s10, mcause
    csrr s11, mepc
    la   t3, sig_out
    sd   s10, 32(t3)
    sd   s11, 40(t3)
    j    unexpected_trap

.balign 256
.globl spec_passed
spec_passed:
    .word 0x0000006b          # HIT GOOD TRAP: SIE was set as required
1:  j 1b

.balign 256
.globl bug_triggered
bug_triggered:
    .word 0x0000006b          # HIT GOOD TRAP at distinct PC: hidden SDT cleared SIE
    j 1b

.balign 256
.globl unexpected_trap
unexpected_trap:
    .word 0x0000006b          # HIT GOOD TRAP at distinct PC: unexpected behavior/trap
    j 1b

.section .data
.align 6
.globl begin_signature
begin_signature:
.globl sig_out
sig_out:
    .dword 0, 0, 0, 0, 0, 0
.globl end_signature
end_signature:
