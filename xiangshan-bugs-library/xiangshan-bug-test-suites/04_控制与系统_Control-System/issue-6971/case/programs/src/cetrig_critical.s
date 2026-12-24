# Issue 6971: clearing dcsr.CETRIG in critical-error Debug Mode
# blocks retirement before DRET (Kunminghu-v2).
#
# Flow:
#   1. M-mode boots, prints BOOT/READY and waits for JTAG haltreq.
#   2. Debug session 1 (haltreq, cause 3): verify dcsr.CAUSE==3, set
#      dcsr.CETRIG=1, set dpc=m_resume, set session_flag=1, print D1, ebreak.
#      JTAG driver resumes; ROM dret jumps to m_resume.
#   3. m_resume sets mepc/mcause/mtval and mstatus.MDT=1, then executes
#      ecall. The emulator boot ROM at 0x10000000 sets mnstatus.NMIE=1 before
#      entering the program, so the first ECALL takes the M-mode double-trap
#      path (TrapEntryMN): it clears NMIE to 0 and redirects to mtvec, which
#      is set to ecall_insn so the ECALL is re-executed.
#   4. The next ECALL (NMIE=0, MDT=1) has no valid Mn/M trap entry and sets
#      the sticky criticalErrorState. Because dcsr.CETRIG=1, the RTL then
#      enters critical-error Debug Mode (cause 7) with dpc=ecall_insn.
#   5. Debug session 2 (critical entry): verify dcsr/dpc/mstatus/mnstatus/
#      mepc/mcause/mtval, emit RESULT line, print CRIT_ENTRY, BEFORE_CLEAR,
#      then execute `csrrc x0, dcsr, t0` with t0=0x80000 at clear_cetrig_insn.
#      Buggy RTL clears CETRIG combinationally, which re-asserts
#      status.criticalErrorState and freezes retirement: AFTER_CLEAR and
#      DRET_OK never appear, and the simulator hits the cycle limit.
#      Fixed RTL would retire the clear, print AFTER_CLEAR, set dpc=post_dret,
#      dret, print DRET_OK and hit the good trap.

.equ UART_TX, 0x40600004

.option push
.option norvc

.section .text.init, "ax", @progbits
.globl _start
_start:
    la t0, ecall_insn
    csrw mtvec, t0

    la a0, msg_boot
    jal ra, puts
    la a0, msg_ready
    jal ra, puts

wait_halt:
    j wait_halt

# ---------------------------------------------------------------
# Resumed after the first debug session's dret.
# ---------------------------------------------------------------
m_resume:
    la a0, msg_trigger
    jal ra, puts

    la t0, trap_mepc_val
    ld t1, 0(t0)
    csrw mepc, t1
    li t1, 5
    csrw mcause, t1
    li t1, 0x55
    csrw mtval, t1
    li t0, 0x40000000000      # mstatus.MDT (bit 42)
    csrs mstatus, t0

.balign 4
ecall_insn:
    ecall

# Reached only if debug session 2 retires its dret (fixed RTL).
post_dret:
    la a0, msg_dret_ok
    jal ra, puts
    .word 0x0000006b          # good trap (rs1=x0)
post_dret_loop:
    j post_dret_loop

unexpected_trap:
    la a0, msg_mtrap
    jal ra, puts
    csrr a0, mcause
    jal ra, puthex64
    li a0, 10
    jal ra, putc
    csrr a0, mepc
    jal ra, puthex64
    li a0, 10
    jal ra, putc
    li a0, 1
    .word 0x0005006b          # bad trap (a0=1)
trap_loop:
    j trap_loop

# ---------------------------------------------------------------
# UART helpers (clobber t0-t6, a0, ra; preserve s registers)
# ---------------------------------------------------------------
putc:
    li t0, UART_TX
    sb a0, 0(t0)
    ret

puts:
    mv t6, ra
    mv t5, a0
1:
    lbu a0, 0(t5)
    beqz a0, 2f
    jal ra, putc
    addi t5, t5, 1
    j 1b
2:
    mv ra, t6
    ret

puthex64:
    mv t3, ra
    mv t4, a0
    li t5, 60
1:
    srl t6, t4, t5
    andi t6, t6, 0xf
    li t2, 10
    blt t6, t2, 2f
    addi a0, t6, 55
    j 3f
2:
    addi a0, t6, 48
3:
    jal ra, putc
    addi t5, t5, -4
    bgez t5, 1b
    mv ra, t3
    ret

# ---------------------------------------------------------------
# Code executed via JTAG abstract command at 0x80002000
# ---------------------------------------------------------------
.section .debug_code, "ax", @progbits
.option norvc
.globl debug_routine
debug_routine:
    la t0, session_flag
    ld t1, 0(t0)
    bnez t1, debug_session2

# ---- Session 1: normal Debug Mode entry from haltreq (cause 3) ----
debug_session1:
    la s2, vals
    csrr s3, dcsr
    sd s3, 0(s2)

    # Verify cause == 3 (haltreq); otherwise print S1_BAD.
    srli t0, s3, 6
    andi t0, t0, 7
    li t1, 3
    bne t0, t1, s1_bad

    # Set dcsr.CETRIG (bit 19) preserving other fields.
    li t0, 0x80000
    or t1, s3, t0
    csrw dcsr, t1
    csrr t2, dcsr
    sd t2, 8(s2)

    # dpc <- m_resume
    la t0, m_resume
    csrw dpc, t0

    # session_flag = 1
    la t0, session_flag
    li t1, 1
    sd t1, 0(t0)

    la a0, msg_d1
    jal ra, puts
    ebreak

s1_bad:
    la a0, msg_s1_bad
    jal ra, puts
    ebreak

# ---- Session 2: critical-error Debug Mode entry (cause 7) ----
debug_session2:
    csrr s2, dcsr
    csrr s3, dpc
    csrr s4, mstatus
    csrr s5, 0x744            # mnstatus
    csrr s6, mepc
    csrr s7, mcause
    csrr s8, mtval

    la t0, vals
    sd s2, 0(t0)
    sd s3, 8(t0)
    sd s4, 16(t0)
    sd s5, 24(t0)
    sd s6, 32(t0)
    sd s7, 40(t0)
    sd s8, 48(t0)

    # Self-check expected critical Debug entry state.
    li s9, 1
    li t0, 5
    bne s7, t0, mark_bad            # mcause == 5
    li t0, 0x80000
    and t1, s2, t0
    beqz t1, mark_bad               # dcsr.CETRIG == 1
    srli t1, s2, 6
    andi t1, t1, 7
    li t0, 7
    bne t1, t0, mark_bad            # dcsr.CAUSE == 7 (Other)
    la t0, ecall_insn
    bne s3, t0, mark_bad            # dpc == ecall_insn
    srli t1, s4, 42
    andi t1, t1, 1
    beqz t1, mark_bad               # mstatus.MDT == 1
    srli t1, s5, 3
    andi t1, t1, 1
    bnez t1, mark_bad               # mnstatus.NMIE == 0
    la t0, trap_mepc_val
    ld t0, 0(t0)
    bne s6, t0, mark_bad            # mepc == 0x80007a00
    li t0, 0x55
    bne s8, t0, mark_bad            # mtval == 0x55
    j state_done
mark_bad:
    li s9, 0
state_done:

    la a0, msg_result
    jal ra, puts
    mv a0, s2
    jal ra, puthex64
    la a0, msg_dpc
    jal ra, puts
    mv a0, s3
    jal ra, puthex64
    la a0, msg_mstatus
    jal ra, puts
    mv a0, s4
    jal ra, puthex64
    la a0, msg_mnstatus
    jal ra, puts
    mv a0, s5
    jal ra, puthex64
    la a0, msg_mepc
    jal ra, puts
    mv a0, s6
    jal ra, puthex64
    la a0, msg_mcause
    jal ra, puts
    mv a0, s7
    jal ra, puthex64
    la a0, msg_mtval
    jal ra, puts
    mv a0, s8
    jal ra, puthex64
    la a0, msg_state
    jal ra, puts
    la a0, msg_ok
    beqz s9, state_bad_print
    j state_print
state_bad_print:
    la a0, msg_bad
state_print:
    jal ra, puts
    li a0, 10
    jal ra, putc

    la a0, msg_crit_entry
    jal ra, puts
    la a0, msg_before_clear
    jal ra, puts

    # Clear dcsr.CETRIG: issue reports CSR write accepted, then retirement stops.
    li t0, 0x80000
clear_cetrig_insn:
    csrrc x0, dcsr, t0

    # Only reached if retirement continues after clearing CETRIG.
    csrr t1, dcsr
    la t0, vals
    sd t1, 56(t0)
    la a0, msg_after_clear
    jal ra, puts

    la t0, post_dret
    csrw dpc, t0
    la a0, msg_dret_attempt
    jal ra, puts
    dret

# ---------------------------------------------------------------
.section .rodata, "a", @progbits
msg_boot:
    .asciz "BOOT\n"
msg_ready:
    .asciz "READY\n"
msg_trigger:
    .asciz "TRIGGER\n"
msg_d1:
    .asciz "D1\n"
msg_s1_bad:
    .asciz "S1_BAD\n"
msg_mtrap:
    .asciz "MTRAP mcause="
msg_dret_ok:
    .asciz "DRET_OK\n"
msg_result:
    .asciz "RESULT: dcsr="
msg_dpc:
    .asciz " dpc="
msg_mstatus:
    .asciz " mstatus="
msg_mnstatus:
    .asciz " mnstatus="
msg_mepc:
    .asciz " mepc="
msg_mcause:
    .asciz " mcause="
msg_mtval:
    .asciz " mtval="
msg_state:
    .asciz " state="
msg_ok:
    .asciz "OK"
msg_bad:
    .asciz "BAD"
msg_crit_entry:
    .asciz "CRIT_ENTRY\n"
msg_before_clear:
    .asciz "BEFORE_CLEAR\n"
msg_after_clear:
    .asciz "AFTER_CLEAR\n"
msg_dret_attempt:
    .asciz "DRET_ATTEMPT\n"

.section .data, "aw", @progbits
.balign 8
session_flag:
    .dword 0
trap_mepc_val:
    .dword 0x80007a00
vals:
    .dword 0, 0, 0, 0, 0, 0, 0, 0

.option pop
