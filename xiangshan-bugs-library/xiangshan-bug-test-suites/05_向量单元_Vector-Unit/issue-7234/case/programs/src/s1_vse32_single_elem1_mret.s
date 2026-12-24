.section .text
.globl _start
_start:
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0
    csrw mie, x0
    csrw sie, x0
    csrw tselect, x0
    csrw tdata1, x0

    vsetivli x0, 4, e32, m1, tu, ma
    csrw vstart, x0
    la t0, src_vec
    vle32.v v8, (t0)
    la a5, target_buf

    # Single trigger: Store EQ(target_buf + 4), chain=0, M/S/U=1, action=0
    csrw tselect, x0
    la t0, target_buf
    addi t0, t0, 4
    csrw tdata2, t0
    li t0, 0x600000000000005a
    csrw tdata1, t0

    li t0, 0xa
    csrs mstatus, t0
    nop
    nop
    nop
    nop
test_insn:
    vse32.v v8, (a5)
    lwu t1, 0(a5)
    lwu t2, 4(a5)
    lwu t4, 8(a5)
    lwu t5, 12(a5)
    li t3, 0xaaaaaaaa
    bne t1, t3, bug_elem0_lost
    li t3, 0xbbbbbbbb
    bne t2, t3, bug_elem1_bad
    li t3, 0xcccccccc
    bne t4, t3, bug_elem2_bad
    li t3, 0xdddddddd
    bne t5, t3, bug_elem3_bad
# XSTrap word 0x0005006b encodes rs1=a0 so a0 becomes the trap exit code (0=good, nonzero=bad).
pass_all_stored:
    li a0, 0
    .4byte 0x0005006b
bug_elem0_lost:
    li a0, 1
    .4byte 0x0005006b
bug_elem1_bad:
    li a0, 2
    .4byte 0x0005006b
bug_elem2_bad:
    li a0, 3
    .4byte 0x0005006b
bug_elem3_bad:
    li a0, 4
    .4byte 0x0005006b

.align 2
trap_handler:
    csrw tselect, x0
    csrw tdata1, x0
    csrr s0, mcause
    csrr s1, mtval
    csrr s2, vstart
    mret

.section .data
.align 6
src_vec:
    .word 0xaaaaaaaa, 0xbbbbbbbb, 0xcccccccc, 0xdddddddd
.align 6
target_buf:
    .word 0x11111111, 0x22222222, 0x33333333, 0x44444444
