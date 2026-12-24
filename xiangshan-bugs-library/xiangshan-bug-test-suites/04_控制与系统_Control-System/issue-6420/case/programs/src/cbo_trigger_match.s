# issue-6420 minimal self-check program
#
# Title: CBO store triggers drop mcontrol6.match (block-index EQ only;
#        GE/LT broken)
#
# On a cache-block operation (cbo.zero/cbo.clean/cbo.flush/cbo.inval),
# XiangShan's MemTrigger selects DcacheLineBitsEq(), which compares only
# (vaddr >> 6) == (tdata2 >> 6) and ignores mcontrol6.MATCH.  Ordinary
# scalar stores use TriggerCmp() and honour EQ/GE/LT.
#
# This bare-metal M-mode program programmes store triggers with
# mcontrol6 (type=6, dmode=0, action=0 breakpoint exception, M=1, STORE=1)
# and checks whether each probe instruction raises mcause=3 at its PC.
# mstatus.MIE=1 keeps triggerCanRaiseBpExp true in M-mode.
#
# Per-probe result bit (1 = breakpoint exception at the probe, 0 = no trap):
#   b00 cbo.zero   GE tdata2=B-0x40   @B : spec(option1) 1, RTL 0 (missed)
#   b01 cbo.flush  GE tdata2=B-0x40   @B : spec 1, RTL 0 (missed)
#   b02 cbo.inval  GE tdata2=B-0x40   @B : spec 1, RTL 0 (missed)
#   b03 cbo.clean  GE tdata2=B-0x40   @B : spec 1, RTL 0 (missed)
#   b04 cbo.zero   LT tdata2=B        @B : spec 0, RTL 1 (spurious hit)
#   b05 cbo.zero   LT tdata2=B+0x400  @B : spec 1, RTL 0 (missed)
#   b06 cbo.zero   LT tdata2=B-0x40   @B : spec 0, RTL 0 (conformant miss)
#   b07 cbo.zero   EQ tdata2=B+0x10   @B : spec(option1) 1, RTL 1 (same block)
#   b08 cbo.zero   EQ tdata2=B+0x1000 @B : spec 0, RTL 0 (different block)
#   b09 sd zero    GE tdata2=B-0x400  @B : spec 1, RTL 1 (scalar control)
#   b10 sd zero    LT tdata2=B+0x400  @B : spec 1, RTL 1 (scalar control)
#   b11 sd zero    LT tdata2=B        @B : spec 0, RTL 0 (scalar control)
#   b12 chain range cbo.zero          @B+0x40 : trigger0 GE B+0x20 chain=1,
#                                               trigger1 LT B+0x2000
#                                            : spec 1, RTL 0 (chain miss)
#   b13 chain range sd zero           @B+0x40 : same triggers, spec 1, RTL 1
#   b14 cbo.zero   GE tdata2=0        @B : spec 1, RTL 0 (issue example)
#   b15 cbo.zero   LT tdata2=0        @B : spec 0, RTL 0 (conformant miss)
#
# Expected spec mask: 1111 0101 0110 1110 = 0xF56E
# Buggy RTL mask    : 0000 1001 0110 0100 = 0x0964
# Program prints "RESULT:" followed by the 16 result bytes, then exits via
# XiangShan sim-trap word 0x0005006b with a0=1 (HIT BAD TRAP) when the
# observed mask differs from the spec mask, or a0=0 (HIT GOOD TRAP) when
# all probes match the specification.

.equ UART_TX, 0x40600004

# mcontrol6 tdata1 values:
#   type=6 (bits 63:60), dmode=0 (bit 59), action=0 (bits 15:12),
#   M=1 (bit 6), STORE=1 (bit 1), match at bits 10:7 (EQ=0, GE=2, LT=3),
#   chain=1 at bit 11.
.equ TD1_EQ,        0x6000000000000042
.equ TD1_GE,        0x6000000000000142
.equ TD1_LT,        0x60000000000001c2
.equ TD1_GE_CHAIN,  0x6000000000000942

# Disable trigger slots 0 and 1 and let the delayed mem-trigger update settle.
.macro disarm_all
    csrw tselect, zero
    csrw tdata1, zero
    li   t0, 1
    csrw tselect, t0
    csrw tdata1, zero
    csrw tselect, zero
    .rept 16
    nop
    .endr
.endm

# Arm trigger slot 0 with tdata1 immediate and tdata2 from register.
# \td2reg must not be t0/t1.  Slot 0 is left selected.
.macro arm_slot0 td1imm, td2reg
    disarm_all
    csrw tselect, zero
    csrw tdata2, \td2reg
    li   t0, \td1imm
    csrw tdata1, t0
    csrr t1, tdata1
    beq  t1, t0, 901f
    j    cfg_fail
901:
    csrr t1, tdata2
    beq  t1, \td2reg, 902f
    j    cfg_fail
902:
    # Keep tselect/tdata stable for the two-cycle RegNext trigger update.
    .rept 32
    nop
    .endr
.endm

# Arm chained range watchpoint: slot0 GE B+0x20 chain=1, slot1 LT B+0x2000.
.macro arm_chain
    disarm_all
    li   t0, 1
    csrw tselect, t0
    li   a4, 0x2000
    add  a3, s0, a4
    csrw tdata2, a3
    li   t0, TD1_LT
    csrw tdata1, t0
    csrr t1, tdata1
    beq  t1, t0, 911f
    j    cfg_fail
911:
    csrr t1, tdata2
    beq  t1, a3, 912f
    j    cfg_fail
912:
    # Hold tselect=1 until slot1's mem-trigger update is delivered.
    .rept 16
    nop
    .endr
    csrw tselect, zero
    li   a4, 0x20
    add  a3, s0, a4
    csrw tdata2, a3
    li   t0, TD1_GE_CHAIN
    csrw tdata1, t0
    csrr t1, tdata1
    beq  t1, t0, 913f
    j    cfg_fail
913:
    csrr t1, tdata2
    beq  t1, a3, 914f
    j    cfg_fail
914:
    .rept 32
    nop
    .endr
.endm

.macro run_probe lbl, insn
    la   s9, \lbl
    li   s10, 0
    .balign 4
\lbl:
    \insn
    slli s11, s11, 1
    or   s11, s11, s10
.endm

# CBO probe: tdata2 = B + td2off, probe at B.
.macro probe_co lbl, insn, td1imm, td2off
    li   a4, \td2off
    add  a3, s0, a4
    arm_slot0 \td1imm, a3
    la   s9, \lbl
    li   s10, 0
    .balign 4
\lbl:
    \insn (s0)
    slli s11, s11, 1
    or   s11, s11, s10
.endm

# CBO probe with absolute tdata2 (used for tdata2=0).
.macro probe_co_abs lbl, insn, td1imm
    li   a3, 0
    arm_slot0 \td1imm, a3
    la   s9, \lbl
    li   s10, 0
    .balign 4
\lbl:
    \insn (s0)
    slli s11, s11, 1
    or   s11, s11, s10
.endm

# Scalar store probe: tdata2 = B + td2off, probe at B.
.macro probe_sd lbl, td1imm, td2off
    li   a4, \td2off
    add  a3, s0, a4
    arm_slot0 \td1imm, a3
    la   s9, \lbl
    li   s10, 0
    .balign 4
\lbl:
    sd   zero, 0(s0)
    slli s11, s11, 1
    or   s11, s11, s10
.endm

.option norvc
.option norelax

.section .text.init, "ax", @progbits
.globl _start
_start:
    la   t0, trap_handler
    csrw mtvec, t0
    csrw mie, zero
    csrw satp, zero
    csrsi mstatus, 8              # mstatus.MIE=1: allows trigger BpExp in M-mode

    la   s0, cbo_buf              # 64-byte aligned runtime buffer base B
    li   s11, 0                   # 16-bit result mask accumulator

    # b00: cbo.zero GE tdata2=B-0x40 @B
    probe_co probe_00, cbo.zero, TD1_GE, -0x40
    # b01: cbo.flush GE tdata2=B-0x40 @B
    probe_co probe_01, cbo.flush, TD1_GE, -0x40
    # b02: cbo.inval GE tdata2=B-0x40 @B
    probe_co probe_02, cbo.inval, TD1_GE, -0x40
    # b03: cbo.clean GE tdata2=B-0x40 @B
    probe_co probe_03, cbo.clean, TD1_GE, -0x40

    # b04: cbo.zero LT tdata2=B @B (spec: no byte < B -> miss)
    probe_co probe_04, cbo.zero, TD1_LT, 0
    # b05: cbo.zero LT tdata2=B+0x400 @B (spec: hit)
    probe_co probe_05, cbo.zero, TD1_LT, 0x400
    # b06: cbo.zero LT tdata2=B-0x40 @B (spec: miss)
    probe_co probe_06, cbo.zero, TD1_LT, -0x40
    # b07: cbo.zero EQ tdata2=B+0x10 @B (option1: hit)
    probe_co probe_07, cbo.zero, TD1_EQ, 0x10
    # b08: cbo.zero EQ tdata2=B+0x1000 @B (miss)
    probe_co probe_08, cbo.zero, TD1_EQ, 0x1000

    # b09..b11: scalar store controls (TriggerCmp honours GE/LT)
    probe_sd probe_09, TD1_GE, -0x400
    probe_sd probe_10, TD1_LT, 0x400
    probe_sd probe_11, TD1_LT, 0

    # b12: chained range watchpoint, cbo.zero at B+0x40
    arm_chain
    la   s9, probe_12
    li   s10, 0
    addi a0, s0, 0x40
    .balign 4
probe_12:
    cbo.zero (a0)
    slli s11, s11, 1
    or   s11, s11, s10

    # b13: chained range watchpoint, scalar store at B+0x40 (control)
    arm_chain
    la   s9, probe_13
    li   s10, 0
    addi a0, s0, 0x40
    .balign 4
probe_13:
    sd   zero, 0(a0)
    slli s11, s11, 1
    or   s11, s11, s10

    # b14: cbo.zero GE tdata2=0 @B (issue example)
    probe_co_abs probe_14, cbo.zero, TD1_GE

    # b15: cbo.zero LT tdata2=0 @B (spec: miss)
    probe_co_abs probe_15, cbo.zero, TD1_LT

    # Disable triggers before any store in the printing code.
    disarm_all

    # Print "RESULT:" + 16 result bytes.
    la   a0, msg_result
    jal  ra, puts
    li   s5, 15
print_loop:
    srl  t6, s11, s5
    andi a0, t6, 1
    jal  ra, puthex
    addi s5, s5, -1
    bgez s5, print_loop
    li   a0, '\n'
    jal  ra, putc

    # Compare observed mask with spec mask (option 1) 0xF56E.
    li   t0, 0xF56E
    beq  s11, t0, spec_pass
    la   a0, msg_bug
    jal  ra, puts
    li   a0, 1                    # mismatch -> HIT BAD TRAP (bug reproduced)
    .word 0x0005006b
bug_halt:
    j    bug_halt

spec_pass:
    la   a0, msg_spec
    jal  ra, puts
    li   a0, 0                    # match -> HIT GOOD TRAP
    .word 0x0005006b
spec_halt:
    j    spec_halt

# Trap handler.  CSR-only until triggers are disabled; no memory accesses.
    .balign 64
trap_handler:
    csrr t0, mcause
    li   t1, 3
    beq  t0, t1, 1f
    csrr s7, mcause
    csrr s8, mepc
    j    trap_unexpected
1:
    csrr t0, mepc
    beq  t0, s9, 2f
    csrr s7, mcause
    csrr s8, mepc
    j    trap_unexpected
2:
    addi t0, t0, 4
    csrw mepc, t0
    li   s10, 1
    # Disable both trigger slots before resuming.
    csrw tselect, zero
    csrw tdata1, zero
    li   t0, 1
    csrw tselect, t0
    csrw tdata1, zero
    csrw tselect, zero
    mret

trap_unexpected:
    disarm_all
    la   a0, msg_unexp
    jal  ra, puts
    mv   a0, s7
    jal  ra, puthex
    la   a0, msg_mepc
    jal  ra, puts
    mv   a0, s8
    jal  ra, puthex
    li   a0, '\n'
    jal  ra, putc
    li   a0, 1
    .word 0x0005006b
unexp_halt:
    j    unexp_halt

cfg_fail:
    disarm_all
    la   a0, msg_cfgfail
    jal  ra, puts
    li   a0, 1
    .word 0x0005006b
cfg_halt:
    j    cfg_halt

putc:
    li   t3, UART_TX
    sb   a0, 0(t3)
    ret

puts:
    mv   t4, ra
    mv   t5, a0
4:
    lbu  a0, 0(t5)
    beqz a0, 5f
    jal  ra, putc
    addi t5, t5, 1
    j    4b
5:
    mv   ra, t4
    ret

puthex:
    mv   t4, ra
    mv   t5, a0
    li   a0, ' '
    jal  ra, putc
    srli a0, t5, 4
    jal  ra, nib
    andi a0, t5, 15
    jal  ra, nib
    mv   ra, t4
    ret

nib:
    andi a0, a0, 15
    li   t6, 10
    blt  a0, t6, 6f
    addi a0, a0, ('a' - 10)
    j    putc
6:
    addi a0, a0, '0'
    j    putc

.section .rodata
msg_result:  .asciz "RESULT:"
msg_unexp:   .asciz "UNEXPECTED_TRAP mcause="
msg_mepc:    .asciz " mepc="
msg_cfgfail: .asciz "CFG_FAIL\n"
msg_bug:     .asciz " BUG_REPRODUCED\n"
msg_spec:    .asciz " SPEC_PASS\n"

.section .data, "aw", @progbits
.align 12
.globl cbo_buf
cbo_buf:
    .space 0x4000

