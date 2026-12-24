# Minimal bare-metal self-check program for issue 6127:
#   HardwarePerfMonitor.scala HPerfCounter uses the 10-bit mhpmevent EVENT
#   selector fields directly as a dynamic index into Vec(numPCnt) with no
#   bounds check (HardwarePerfMonitor.scala lines 52-55; MhpmeventBundle
#   EVENT0..3 are plain RW(9,0)/RW(19,10)/RW(29,20)/RW(39,30) in
#   MachineLevel.scala; NewCSR.scala wires mhpmevents.slice(24,29) into
#   HPerfMonitor with hcEvents of length numPCntHc * L2NBanks).
#
# In DefaultConfig (1 core): numPCntHc = 17, L2CacheConfig banks = 4, so
# hcEvents has 68 entries (L2 perfEvents: slot 0 = noEvent, slot 14 =
# Slice0_l2_cache_access_rd, ...). Chisel/CIRCT dynamic Vec indexing truncates
# the 10-bit EVENT field to the low index bits and pads out-of-range slots
# with slot 0. This program therefore configures five counters at once and
# runs one identical workload (16 cold cache-line reads at stride 256 B, which
# map to L2 bank/slice 0 because BankBinder uses address bits [7:6]):
#
#   mhpmevent27 (0x33B) = 14   legal selector: Slice0 l2_cache_access_rd
#   mhpmevent28 (0x33C) = 142  out-of-range (128 + 14); claim: aliases to 14
#   mhpmevent29 (0x33D) = 100  out-of-range (68..127); claim: pads to slot 0
#   mhpmevent30 (0x33E) = 0    legal noEvent (slot 0)
#   mhpmevent31 (0x33E+1)=196  out-of-range (128 + 68); claim: pads to slot 0
#
# The program prints readbacks of all five mhpmevent CSRs, the five
# mhpmcounter27..31 values, and derived flags:
#   ALIAS=1           iff C28 == C27 != 0 (selector 142 counts the same as 14)
#   NOEVENT_ZERO=1    iff C29 == C30 == C31 == 0
#   READBACK_OK=1     iff each mhpmevent readback equals the written value
# STATUS=ALIAS_REPRODUCED when all three flags hold with no trap.
# The program terminates through the platform good-trap instruction
# (li a0, 0; .word 0x0005006b).

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
    la    t0, mtrap
    csrw  mtvec, t0
    csrw  mie, zero
    csrw  satp, zero
    li    s9, 0                   # unexpected trap flag
    li    s10, 0                  # last mcause
    li    s11, 0                  # trap count

    # Ensure all mhpmcounters are uninhibited.
    csrw  0x320, zero             # mcountinhibit = 0

    # Program mhpmevent27..31 EVENT0 selectors (upper fields 0).
    li    t0, 14                  # 0x00e legal Slice0 l2_cache_access_rd
    csrw  0x33b, t0               # mhpmevent27
    li    t0, 142                 # 0x08e out of range (128 + 14)
    csrw  0x33c, t0               # mhpmevent28
    li    t0, 100                 # 0x064 out of range (68..127)
    csrw  0x33d, t0               # mhpmevent29
    li    t0, 0                   # 0x000 legal noEvent
    csrw  0x33e, t0               # mhpmevent30
    li    t0, 196                 # 0x0c4 out of range (128 + 68)
    csrw  0x33f, t0               # mhpmevent31

    # Read back the five mhpmevent CSRs (plain RW fields, no WARL clamp).
    csrr  s0, 0x33b
    csrr  s1, 0x33c
    csrr  s2, 0x33d
    csrr  s3, 0x33e
    csrr  s4, 0x33f

    # READBACK_OK -> s5
    li    s5, 0
    li    t0, 14
    bne   s0, t0, rb_checked
    li    t0, 142
    bne   s1, t0, rb_checked
    li    t0, 100
    bne   s2, t0, rb_checked
    li    t0, 0
    bne   s3, t0, rb_checked
    li    t0, 196
    bne   s4, t0, rb_checked
    li    s5, 1
rb_checked:

    # Clear mhpmcounter27..31 right before the measured workload.
    csrw  0xb1b, zero             # mhpmcounter27
    csrw  0xb1c, zero             # mhpmcounter28
    csrw  0xb1d, zero             # mhpmcounter29
    csrw  0xb1e, zero             # mhpmcounter30
    csrw  0xb1f, zero             # mhpmcounter31

    # Workload: 16 cold 64-byte lines at stride 256 B inside testbuf
    # (0x80001000 + i*0x100); address bits [7:6] are 00 so BankBinder maps
    # every access to L2 bank/slice 0.
    la    a0, testbuf
    li    a1, 16
    li    a2, 0
wloop:
    ld    t0, 0(a0)
    add   a2, a2, t0
    addi  a0, a0, 256
    addi  a1, a1, -1
    bnez  a1, wloop

    # Delay loop to flush HPerfCounter pipeline and counter updates.
    li    a1, 64
dloop:
    addi  a1, a1, -1
    bnez  a1, dloop

    # Read the five counters.
    csrr  a3, 0xb1b               # selector 14
    csrr  a4, 0xb1c               # selector 142
    csrr  a5, 0xb1d               # selector 100
    csrr  a6, 0xb1e               # selector 0
    csrr  a7, 0xb1f               # selector 196

    # ALIAS -> s6: (C14 != 0) && (C142 == C14)
    li    s6, 0
    beqz  a3, alias_checked
    bne   a3, a4, alias_checked
    li    s6, 1
alias_checked:

    # NOEVENT_ZERO -> s7: C100 == 0 && C0 == 0 && C196 == 0
    li    s7, 0
    bnez  a5, zero_checked
    bnez  a6, zero_checked
    bnez  a7, zero_checked
    li    s7, 1
zero_checked:

    # Print RESULT line: readbacks, counters, flags, status.
    la    a0, msg_res
    jal   ra, puts
    mv    a0, s0
    jal   ra, puthex64
    la    a0, msg_rb28
    jal   ra, puts
    mv    a0, s1
    jal   ra, puthex64
    la    a0, msg_rb29
    jal   ra, puts
    mv    a0, s2
    jal   ra, puthex64
    la    a0, msg_rb30
    jal   ra, puts
    mv    a0, s3
    jal   ra, puthex64
    la    a0, msg_rb31
    jal   ra, puts
    mv    a0, s4
    jal   ra, puthex64
    la    a0, msg_c27
    jal   ra, puts
    mv    a0, a3
    jal   ra, puthex64
    la    a0, msg_c28
    jal   ra, puts
    mv    a0, a4
    jal   ra, puthex64
    la    a0, msg_c29
    jal   ra, puts
    mv    a0, a5
    jal   ra, puthex64
    la    a0, msg_c30
    jal   ra, puts
    mv    a0, a6
    jal   ra, puthex64
    la    a0, msg_c31
    jal   ra, puts
    mv    a0, a7
    jal   ra, puthex64
    la    a0, msg_alias
    jal   ra, puts
    addi  a0, s6, 48
    jal   ra, putc
    la    a0, msg_zero
    jal   ra, puts
    addi  a0, s7, 48
    jal   ra, putc
    la    a0, msg_rbok
    jal   ra, puts
    addi  a0, s5, 48
    jal   ra, putc
    la    a0, msg_trap
    jal   ra, puts
    mv    a0, s9
    jal   ra, puthex64
    la    a0, msg_trapcnt
    jal   ra, puts
    mv    a0, s11
    jal   ra, puthex64
    la    a0, msg_status
    jal   ra, puts

    # Choose STATUS token.
    li    t0, 1
    bne   s5, t0, check_failed
    bne   s7, t0, check_failed
    bnez  s9, check_failed
    bnez  s11, check_failed
    beqz  s6, alias_not_observed
    la    a0, msg_alias_repro
    jal   ra, puts
    j     print_end
alias_not_observed:
    la    a0, msg_alias_not
    jal   ra, puts
    j     print_end
check_failed:
    la    a0, msg_check_failed
    jal   ra, puts
print_end:
    li    a0, 10
    jal   ra, putc
    li    a0, 0
    .word 0x0005006b              # platform halt a0 (good trap)
hang:
    j     hang

# Unexpected trap handler: record mcause, skip faulting instruction, return.
.balign 64
mtrap:
    csrr  s10, mcause
    csrr  t6, mepc
    addi  t6, t6, 4
    csrw  mepc, t6
    li    s9, 1
    addi  s11, s11, 1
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
msg_res:        .asciz "RESULT: RB27="
msg_rb28:       .asciz " RB28="
msg_rb29:       .asciz " RB29="
msg_rb30:       .asciz " RB30="
msg_rb31:       .asciz " RB31="
msg_c27:        .asciz " C27="
msg_c28:        .asciz " C28="
msg_c29:        .asciz " C29="
msg_c30:        .asciz " C30="
msg_c31:        .asciz " C31="
msg_alias:      .asciz " ALIAS="
msg_zero:       .asciz " NOEVENT_ZERO="
msg_rbok:       .asciz " READBACK_OK="
msg_trap:       .asciz " TRAP="
msg_trapcnt:    .asciz " TRAPCNT="
msg_status:     .asciz " STATUS="
msg_alias_repro: .asciz "ALIAS_REPRODUCED"
msg_alias_not:  .asciz "ALIAS_NOT_OBSERVED"
msg_check_failed: .asciz "CHECK_FAILED"

.section .data, "aw"
.align 8
testbuf:
    .space 4096
