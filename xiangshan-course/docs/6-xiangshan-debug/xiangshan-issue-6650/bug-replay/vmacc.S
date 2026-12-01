/* The default inputs and 64 NOPs follow t29 in Issue #6650. */
    .option norelax
    .section .text.init
    .globl _start
_start:
    la       t0, unexpected_trap
    csrw     mtvec, t0
    li       t0, 0x200                 /* mstatus.VS = Initial */
    csrs     mstatus, t0
    la       a0, old_vd
    la       a1, multiplicand1
    la       a2, multiplicand2
    la       a3, output

#ifdef SET_VLMAX
    vsetvli  t6, zero, e8, m1, TAIL_POLICY, ma
#else
    vsetivli zero, AVL, e8, m1, TAIL_POLICY, ma
#endif
    vle8.v   v1, (a1)
    vle8.v   v2, (a2)
    vle8.v   v3, (a0)
#ifdef LATE_VL
    /* Feed the second vset from a scalar load before dispatching the vmacc. */
    la       t0, late_avl
    ld       t6, (t0)
    vsetvli  s1, t6, e8, m1, ta, ma
#endif
    .rept NOPS
    nop
    .endr
    .globl tested_instruction
tested_instruction:
    TEST_OP  v3, v1, v2
    vse8.v   v3, (a3)

    /* Compare only active lanes. Print their exact values via SimTop UARTLite. */
    li       t0, 0x40600004
    la       t1, result_label
1:
    lbu      t2, 0(t1)
    beqz     t2, 2f
    sw       t2, 0(t0)
    addi     t1, t1, 1
    j        1b
2:
    la       t1, hex_digits
    li       t3, 1
    li       t4, AVL
    li       a0, 0
3:
    lbu      t2, 0(a3)
    li       t5, EXPECTED_FACTOR
    mul      t5, t5, t3
    andi     t5, t5, 0xff
    xor      t5, t2, t5
    snez     t5, t5
    or       a0, a0, t5
    li       t5, ' '
    sw       t5, 0(t0)
    srli     t5, t2, 4
    add      t5, t1, t5
    lbu      t5, 0(t5)
    sw       t5, 0(t0)
    andi     t5, t2, 0xf
    add      t5, t1, t5
    lbu      t5, 0(t5)
    sw       t5, 0(t0)
    addi     a3, a3, 1
    addi     t3, t3, 1
    bgeu     t4, t3, 3b
    li       t5, 10
    sw       t5, 0(t0)
    fence    iorw, iorw
    j        finish

    .balign 4
unexpected_trap:
    li       a0, 2
finish:
    .word    0x0005006b                /* XiangShan trap, a0 = status */
4:
    j        4b

    .section .rodata
    .balign 16
old_vd:
    .byte 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16
multiplicand1:
    .fill 16, 1, 2
multiplicand2:
    .byte 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16
result_label:
    .asciz "RESULT:"
hex_digits:
    .ascii "0123456789abcdef"
#ifdef LATE_VL
    .balign 4096
late_avl:
    .dword AVL
#endif

    .section .bss
    .balign 16
output:
    .space 16
