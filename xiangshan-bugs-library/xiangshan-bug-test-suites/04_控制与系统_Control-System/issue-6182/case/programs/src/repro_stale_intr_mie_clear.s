# Minimal bare-metal self-check program for issue 6182:
#   "Stale interrupt taken after mstatus.MIE/sstatus.SIE/vsstatus.SIE is cleared"
#   (InterruptFilter.scala:463-564 and Rob.scala:576-577 @ XiangShan 2acbf327cf)
#
# Mechanism claimed by the static analysis:
#   InterruptFilter samples the interrupt-pending vector gated by the *current*
#   mstatus.MIE (mIRVecTmp), latches it in intrVecReg, and delays it through
#   DelayN(..., 5) before asserting interruptVec.valid.  After MIE is cleared
#   1 -> 0, the already-latched vector keeps draining through the delay line and
#   asserts the interrupt request to the ROB several cycles later.  Rob.scala
#   (intrBitSetReg/intrEnable) does not re-check the live mstatus.MIE, so a
#   stale interrupt can be taken while MIE=0.
#
# RISC-V Privileged Architecture: an M-mode interrupt must only be taken when
# mstatus.MIE=1 (when executing in M-mode); with MIE=0 no M-mode interrupt may
# be taken.  When a trap is taken from M-mode, sstatus/mstatus MPIE is set to
# the value of MIE before the trap and MIE is cleared.  So a stale interrupt
# taken after MIE was cleared is observable as a trap with MPIE=0 and MIE=0.
#
# Program:
#   1. Set mideleg=0, satp=0, mtvec -> handler, MIE=0, mount M-mode.
#   2. Repeat N attempts:
#        mie=0x20 (STIE), mip=0x20 (STIP pending), MIE=0
#        csrsi mstatus, 8   # MIE=1: pending STIP enters the delay pipeline
#        csrci mstatus, 8   # MIE=0 before the delayed request can arrive
#        16 interrupt-safe ALU instructions (ROB head can take an interrupt)
#        clear mie/mip
#   3. Trap handler records mcause/mstatus/mepc of the first trap and counts
#      traps that occurred with MPIE=0 (i.e. while MIE was 0).
#   4. UART output reports ATTEMPTS / TRAPS / STALE / MCause / Mstatus / MEPC
#      and a RESULT line:
#        RESULT: STALE_INTERRUPT_TAKEN  (any trap with MPIE=0)
#        RESULT: CLEAN_NO_STALE_INTERRUPT (no stale trap observed)
#   5. Ends with platform good-trap instruction (li a0,0; .word 0x0005006b).
#
# Expected on a compliant implementation: no trap (stale trap count 0).
# Expected if issue 6182 is a real runtime RTL bug: at least one interrupt trap
# with mcause=0x8000000000000005 (supervisor timer interrupt) and MPIE=0.

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
    la    t0, mtrap
    csrw  mtvec, t0
    csrw  mideleg, zero
    csrw  mie, zero
    csrw  mip, zero
    csrw  satp, zero
    csrw  menvcfg, zero           # menvcfg.STCE resets to 1 (Sstc); clear it so
                                  # mip.STIP becomes software-writable in mip
    csrci mstatus, 8              # MIE=0

    li    s0, 0                   # total traps
    li    s1, 0                   # first mcause
    li    s2, 0                   # first mstatus (trap entry)
    li    s3, 0                   # first mepc
    li    s4, 0                   # attempts executed
    li    s5, 0                   # stale traps: interrupt with MPIE=0
    li    s6, 8                   # attempt count

attempt:
    csrci mstatus, 8              # MIE=0
    li    t0, 0x20                # STIE (bit 5)
    csrw  mie, t0
    li    t0, 0x20                # STIP (bit 5) pending, MIE still 0
    csrw  mip, t0
    nop
    nop
    nop
    nop
    csrsi mstatus, 8              # MIE=1: STIP enters InterruptFilter
    csrci mstatus, 8              # MIE=0 before the delayed request reaches ROB
    .rept 16
    addi  x0, x0, 0               # interrupt-safe ALU window
    .endr
    csrw  mie, zero
    csrw  mip, zero
    addi  s4, s4, 1
    blt   s4, s6, attempt

    csrci mstatus, 8
    csrw  mie, zero
    csrw  mip, zero
    .rept 16
    addi  x0, x0, 0
    .endr

    la    a0, msg_attempts
    jal   ra, puts
    mv    a0, s4
    jal   ra, puthex64
    la    a0, msg_traps
    jal   ra, puts
    mv    a0, s0
    jal   ra, puthex64
    la    a0, msg_stale
    jal   ra, puts
    mv    a0, s5
    jal   ra, puthex64
    la    a0, msg_mcause
    jal   ra, puts
    mv    a0, s1
    jal   ra, puthex64
    la    a0, msg_mstatus
    jal   ra, puts
    mv    a0, s2
    jal   ra, puthex64
    la    a0, msg_mepc
    jal   ra, puts
    mv    a0, s3
    jal   ra, puthex64
    la    a0, msg_result
    jal   ra, puts
    bnez  s5, stale
    la    a0, word_clean
    j     print_res
stale:
    la    a0, word_stale
print_res:
    jal   ra, puts
    li    a0, 10
    jal   ra, putc
    li    a0, 0
    .word 0x0005006b              # platform.halt rs1=x10 (good trap)
1:
    j     1b

# Trap handler: record first trap; count interrupts taken with MPIE=0.
.balign 64
mtrap:
    csrr  t5, mcause
    csrr  t6, mstatus
    csrr  t4, mepc
    beqz  s0, first_trap
    j     classify
first_trap:
    mv    s1, t5
    mv    s2, t6
    mv    s3, t4
classify:
    addi  s0, s0, 1
    bltz  t5, maybe_stale         # mcause[63]=1 -> interrupt
    j     handler_done
maybe_stale:
    li    t3, 0x80                # mstatus.MPIE
    and   t3, t6, t3
    bnez  t3, handler_done
    addi  s5, s5, 1
handler_done:
    csrw  mip, zero
    csrw  mie, zero
    mret

putc:
    li    t0, 0x40600004          # EMU UART TX
    sb    a0, 0(t0)
    ret

puts:
    mv    t6, ra
    mv    t5, a0
5:
    lbu   a0, 0(t5)
    beqz  a0, 6f
    jal   ra, putc
    addi  t5, t5, 1
    j     5b
6:
    mv    ra, t6
    ret

puthex64:
    mv    t3, ra
    mv    t4, a0
    li    t5, 60
7:
    srl   t6, t4, t5
    andi  t6, t6, 0xf
    li    t2, 10
    blt   t6, t2, 8f
    addi  a0, t6, 55
    j     9f
8:
    addi  a0, t6, 48
9:
    jal   ra, putc
    addi  t5, t5, -4
    bgez  t5, 7b
    mv    ra, t3
    ret

.section .rodata
msg_attempts: .asciz "ATTEMPTS="
msg_traps:    .asciz " TRAPS="
msg_stale:    .asciz " STALE="
msg_mcause:   .asciz " MCAUSE="
msg_mstatus:  .asciz " MSTATUS="
msg_mepc:     .asciz " MEPC="
msg_result:   .asciz "\nRESULT: "
word_clean:   .asciz "CLEAN_NO_STALE_INTERRUPT"
word_stale:   .asciz "STALE_INTERRUPT_TAKEN"
