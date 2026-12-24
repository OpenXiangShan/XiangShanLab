# Minimal bare-metal self-check program for issue 6276:
#   ChiselAIA IMSIC broadcast of the VS-mode claim (vstopei write) to all
#   guest interrupt files instead of only the hstatus.VGEIN-selected one.
#
# RTL at the matched EMU commit:
#   XiangShan src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:
#     imsic.fromCSR.vgein     := csrMod.toAIA.vgein
#     imsic.fromCSR.claims(0) := csrMod.toAIA.mClaim
#     imsic.fromCSR.claims(1) := csrMod.toAIA.sClaim
#     imsic.fromCSR.claims(2) := csrMod.toAIA.vsClaim
#   NewCSR.scala:
#     toAIA.vsClaim := vstopei.w.wen            (no vgein term)
#   ChiselAIA IMSIC.scala:
#     val pi = if (flati > 2) 2 else flati
#     intFile.fromCSR.claim := fromCSR.claims(pi)   (claims(2) fans out to
#                                                    every guest file)
#     when(fromCSR.claim) eips(index) := eips(index) & ~UIntToOH(offset)
#
# The program runs in M-mode, configures guest interrupt files G1 (VGEIN=1,
# file index flati=2) and G2 (VGEIN=2, flati=3) through vsiselect/vsireg
# (eidelivery=1, eies(0) bit5 for G1 and bit6 for G2), marks interrupt IDs
# 5 and 6 pending by writing their eip0 registers through vsiselect=0x80 /
# vsireg (AIA 1.0 Section 3.8.3 / Section 6.1.2 explicitly allows software
# writes to the eip array via the indirect CSRs), and waits until
# hgeip[2:1] == 0b11 (0x6). Using the indirect CSRs to make the MSI bits
# pending keeps the trigger independent of the platform's memory-mapped
# IMSIC write path.
#   - vstopei read with VGEIN=1 must return G1 topei = 0x00050005
#   - vstopei read with VGEIN=2 must return G2 topei = 0x00060006
# Then, with VGEIN=1, the program writes vstopei to claim G1's interrupt.
#   Buggy RTL  : the claim clears eips in BOTH G1 and G2 -> hgeip_after=0,
#                vstopei(VGEIN=2)_after=0
#   Correct RTL: only G1 is cleared -> hgeip_after=0x4,
#                vstopei(VGEIN=2)_after=0x00060006
# The program prints one RESULT line and terminates through the platform
# good-trap instruction (li a0, 0; .word 0x0005006b).

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
    la    t0, mtrap
    csrw  mtvec, t0
    csrw  mie, zero
    csrw  satp, zero
    li    s0, 0                   # trap count
    li    s1, 0                   # last mcause

    # Configure G1 selected by VGEIN=1.
    li    t1, 1
    jal   ra, set_vgein
    li    t0, 0x70                # eidelivery
    csrw  0x250, t0               # vsiselect
    li    t0, 1                   # eidelivery = 1 (enabled)
    csrw  0x251, t0               # vsireg
    li    t0, 0xc0                # eies(0)
    csrw  0x250, t0
    li    t0, 0x20                # enable EIP bit 5
    csrw  0x251, t0
    li    t0, 0x80                # eip0
    csrw  0x250, t0
    li    t0, 0x20                # make ID 5 pending
    csrw  0x251, t0

    # Configure G2 selected by VGEIN=2.
    li    t1, 2
    jal   ra, set_vgein
    li    t0, 0x70
    csrw  0x250, t0
    li    t0, 1
    csrw  0x251, t0
    li    t0, 0xc0
    csrw  0x250, t0
    li    t0, 0x40                # enable EIP bit 6
    csrw  0x251, t0
    li    t0, 0x80
    csrw  0x250, t0
    li    t0, 0x40                # make ID 6 pending
    csrw  0x251, t0
    nop
    nop
    nop
    nop

    # Poll hgeip until bits [2:1] are both set (expected 0x6).
    li    t2, 0
    li    t3, 2048
poll_loop:
    csrr  t0, 0xe12               # hgeip
    andi  t0, t0, 6
    li    t1, 6
    beq   t0, t1, pending_ok
    addi  t2, t2, 1
    blt   t2, t3, poll_loop
    li    s2, 0
    li    s3, 0
    li    s4, 0
    li    s5, 0
    li    s6, 0
    li    s7, 3                   # TIMEOUT
    j     print_result

pending_ok:
    csrr  s2, 0xe12               # hgeip before claim (expected 0x6)
    li    t1, 1
    jal   ra, set_vgein
    csrr  s3, 0x25c               # vstopei with VGEIN=1 (expected 0x00050005)
    li    t1, 2
    jal   ra, set_vgein
    csrr  s4, 0x25c               # vstopei with VGEIN=2 (expected 0x00060006)

    # Claim G1 only: VGEIN=1, write vstopei.
    li    t1, 1
    jal   ra, set_vgein
    csrw  0x25c, zero
    nop
    nop
    nop
    nop
    csrr  s5, 0xe12               # hgeip after claim: buggy 0, correct 0x4

    # Read G2 topei after the claim: buggy 0, correct 0x00060006.
    li    t1, 2
    jal   ra, set_vgein
    csrr  s6, 0x25c

    # Classify observed behavior.
    li    s7, 0                   # CHECK_FAILED
    bnez  s0, print_result
    li    t0, 6
    bne   s2, t0, print_result
    li    t0, 0x00050005
    bne   s3, t0, print_result
    li    t0, 0x00060006
    bne   s4, t0, print_result
    beqz  s5, check_buggy
    li    t0, 4
    bne   s5, t0, print_result
    li    t0, 0x00060006
    bne   s6, t0, print_result
    li    s7, 1                   # NO_BROADCAST (correct behavior)
    j     print_result
check_buggy:
    bnez  s6, print_result
    li    s7, 2                   # BROADCAST_REPRODUCED
    j     print_result

print_result:
    la    a0, msg_res
    jal   ra, puts
    mv    a0, s2
    jal   ra, puthex64
    la    a0, msg_vs1
    jal   ra, puts
    mv    a0, s3
    jal   ra, puthex64
    la    a0, msg_vs2
    jal   ra, puts
    mv    a0, s4
    jal   ra, puthex64
    la    a0, msg_hga
    jal   ra, puts
    mv    a0, s5
    jal   ra, puthex64
    la    a0, msg_vs2a
    jal   ra, puts
    mv    a0, s6
    jal   ra, puthex64
    la    a0, msg_traps
    jal   ra, puts
    mv    a0, s0
    jal   ra, puthex64
    la    a0, msg_status
    jal   ra, puts

    li    t0, 2
    beq   s7, t0, status_repro
    li    t0, 1
    beq   s7, t0, status_correct
    li    t0, 3
    beq   s7, t0, status_timeout
    la    a0, msg_check_failed
    jal   ra, puts
    j     print_end
status_repro:
    la    a0, msg_broadcast
    jal   ra, puts
    j     print_end
status_correct:
    la    a0, msg_no_broadcast
    jal   ra, puts
    j     print_end
status_timeout:
    la    a0, msg_timeout
    jal   ra, puts
print_end:
    li    a0, 10
    jal   ra, putc
    li    a0, 0
    .word 0x0005006b              # platform halt a0 (good trap)
hang:
    j     hang

# t1 = guest interrupt file index k (1..7); sets hstatus.VGEIN = k while
# preserving the other hstatus fields.
set_vgein:
    csrr  t4, 0x600               # hstatus
    li    t5, 0x3F000             # VGEIN occupies bits 17:12
    xori  t5, t5, -1
    and   t4, t4, t5
    slli  t6, t1, 12
    or    t4, t4, t6
    csrw  0x600, t4
    ret

# Unexpected trap handler: record mcause, skip faulting instruction, return.
.balign 64
mtrap:
    csrr  s1, mcause
    csrr  t6, mepc
    addi  t6, t6, 4
    csrw  mepc, t6
    addi  s0, s0, 1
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
    addi  a0, t6, 87              # 'a' - 10
    j     9f
8:
    addi  a0, t6, 48              # '0'
9:
    jal   ra, putc
    addi  t5, t5, -4
    bgez  t5, 7b
    mv    ra, t3
    ret

.section .rodata
msg_res:
    .asciz "RESULT: HGEIP_BEFORE="
msg_vs1:
    .asciz " VSTOPEI_G1_BEFORE="
msg_vs2:
    .asciz " VSTOPEI_G2_BEFORE="
msg_hga:
    .asciz " HGEIP_AFTER="
msg_vs2a:
    .asciz " VSTOPEI_G2_AFTER="
msg_traps:
    .asciz " TRAPS="
msg_status:
    .asciz " STATUS="
msg_broadcast:
    .asciz "BROADCAST_REPRODUCED"
msg_no_broadcast:
    .asciz "NO_BROADCAST"
msg_check_failed:
    .asciz "CHECK_FAILED"
msg_timeout:
    .asciz "TIMEOUT"
