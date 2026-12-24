# Minimal bare-metal reproducer for issue 7137:
#   [Bug][Trigger] Sdtrig mcontrol6 truncates PC/vaddr/tdata2 to VAddrBits
#   (50b) and zero-extends 46b vs 60b in MemTrigger.highBitsEq
#
# The bug: MemTrigger uses TriggerCmp(), which compares only the low
# VAddrBits (=50) bits of vaddr against the low 50 bits of tdata2
# (src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-242).
# With mcontrol6 address matching (select=0) the RISC-V Debug spec requires
# a full XLEN-bit (64-bit) comparison.  As a consequence:
#   - GE/LT with tdata2 >= 2^50 invert (low 50 bits of tdata2 truncate)
#   - EQ aliases whenever tdata2[63:50] != 0 and tdata2[49:0] equals the EA
#
# Four scalar-load mcontrol6 probes at EA 0x80001000 in M-mode
# (mcontrol6 M=1, LOAD=1, ACTION=0 breakpoint exception, mstatus.MIE=1):
#   T0: match=EQ, tdata2=0x0000000080001000 -> spec: trap;     RTL: trap
#   T1: match=GE, tdata2=0x0004000000000000 -> spec: no trap;  RTL: trap
#       (spurious: 0x80001000 >= (tdata2 & 2^50-1 = 0) is true)
#   T2: match=LT, tdata2=0x0004000000000000 -> spec: trap;     RTL: no trap
#       (0x80001000 < 0 is false on the truncated operands)
#   T3: match=EQ, tdata2=0x00f0000080001000 -> spec: no trap;  RTL: trap
#       (spurious alias: tdata2[49:0] == 0x80001000)
#
# Per-subtest result encoding (trap handler checks mcause=3 and mepc=probe):
#   1 = breakpoint exception at the probe instruction
#   0 = no trap
#   2 = unexpected trap (wrong cause/count/mepc)
#
# Expected on XiangShan 015cc225bb: T0=1 T1=1 T2=0 T3=1 -> BUG_REPRODUCED
# Expected on spec-compliant RTL:   T0=1 T1=0 T2=1 T3=0 -> SPEC_PASS

.option norvc
.option norelax

# One probe: retrigger-free trigger setup, probe load, and result decode.
# All instructions between the trigger write and the probe (and inside the
# classification) are non-memory instructions; the trap handler disables the
# trigger before resuming, so a spurious/real match cannot recurse.
.macro probe_case lbl, td1, td2, res
    csrw  tselect, zero
    csrw  tdata1, zero            # disable while updating tdata2/tdata1
    .rept 16
    nop
    .endr
    li    t0, \td2
    csrw  tdata2, t0
    li    t0, \td1
    csrw  tdata1, t0
    .rept 32
    nop
    .endr
    li    s0, 0                   # per-probe trap count
    li    s1, 0                   # per-probe mcause
    li    s2, 0                   # per-probe mepc
\lbl:
    ld    t2, 0(s8)               # probe load at EA 0x80001000
    li    t0, 2
    beqz  s0, 2f
    li    t1, 1
    bne   s0, t1, 3f
    li    t1, 3                   # breakpoint exception cause
    bne   s1, t1, 3f
    la    t1, \lbl
    bne   s2, t1, 3f
    li    t0, 1
    j     3f
2:
    li    t0, 0
3:
    mv    \res, t0
.endm

.section .text.init
.globl _start
_start:
    la    t0, mtrap
    csrw  mtvec, t0
    csrw  mie, zero
    csrw  satp, zero
    csrsi mstatus, 8              # mstatus.MIE = 1: allow trigger bp in M-mode

    li    s8, 0x80001000          # probe EA (backed by .data below)
    li    s9, 0                   # total trap count across all probes
    li    s3, 0
    li    s5, 0
    li    s6, 0
    li    s7, 0

    # tdata1 = (type=6 mcontrol6) << 60 | M(bit6) | LOAD(bit0) | match[10:7]
    #   EQUAL  = 0 -> 0x6000000000000041
    #   GE     = 2 -> 0x6000000000000141
    #   LT     = 3 -> 0x60000000000001c1
    probe_case probe_t0, 0x6000000000000041, 0x0000000080001000, s3
    probe_case probe_t1, 0x6000000000000141, 0x0004000000000000, s5
    probe_case probe_t2, 0x60000000000001c1, 0x0004000000000000, s6
    probe_case probe_t3, 0x6000000000000041, 0x00f0000080001000, s7

    # Disable trigger and let the decoded trigger state settle before any
    # load/store used by the UART printing code.
    csrw  tselect, zero
    csrw  tdata1, zero
    .rept 32
    nop
    .endr

    # Print: RESULT: T0=<d> T1=<d> T2=<d> T3=<d> TRAPS=<hex16> <VERDICT>
    la    a0, msg_t0
    jal   ra, puts
    addi  a0, s3, '0'
    jal   ra, putc
    la    a0, msg_t1
    jal   ra, puts
    addi  a0, s5, '0'
    jal   ra, putc
    la    a0, msg_t2
    jal   ra, puts
    addi  a0, s6, '0'
    jal   ra, putc
    la    a0, msg_t3
    jal   ra, puts
    addi  a0, s7, '0'
    jal   ra, putc
    la    a0, msg_traps
    jal   ra, puts
    mv    a0, s9
    jal   ra, puthex64

    li    t1, 1
    bne   s3, t1, check_spec
    bne   s5, t1, check_spec
    bnez  s6, check_spec
    bne   s7, t1, check_spec
    la    a0, msg_bug
    jal   ra, puts
    j     print_end

check_spec:
    li    t1, 1
    bne   s3, t1, print_other
    li    t1, 0
    bne   s5, t1, print_other
    li    t1, 1
    bne   s6, t1, print_other
    li    t1, 0
    bne   s7, t1, print_other
    la    a0, msg_spec
    jal   ra, puts
    j     print_end

print_other:
    la    a0, msg_other
    jal   ra, puts

print_end:
    li    a0, 10
    jal   ra, putc
    li    a0, 0
    .word 0x0005006b              # expect: platform.halt rs1=x10 (good trap)
1:
    j     1b

# Trap handler: CSR-only (no memory access) until the trigger is disabled.
.balign 64
mtrap:
    csrw  tselect, zero
    csrw  tdata1, zero            # disable trigger before any memory access
    csrr  a2, mcause
    csrr  a3, mepc
    addi  s0, s0, 1
    addi  s9, s9, 1
    mv    s1, a2
    mv    s2, a3
    addi  a3, a3, 4               # resume after the probe instruction
    csrw  mepc, a3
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
msg_t0:    .asciz "RESULT: T0="
msg_t1:    .asciz " T1="
msg_t2:    .asciz " T2="
msg_t3:    .asciz " T3="
msg_traps: .asciz " TRAPS="
msg_bug:   .asciz " BUG_REPRODUCED"
msg_spec:  .asciz " SPEC_PASS"
msg_other: .asciz " OTHER"

.section .data, "aw"
.align 3
probe_data:
    .dword 0x1122334455667788
