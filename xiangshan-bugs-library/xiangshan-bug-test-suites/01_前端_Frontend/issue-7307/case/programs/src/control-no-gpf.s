#define CONTROL_NO_GPF 1
.option norvc
.option norelax

#ifndef FIN_SLED_INSNS
#define FIN_SLED_INSNS 900
#endif

.equ VA_PREP,       0x400c0000
.equ VA_PC_FINAL,   0x400d0000
.equ VA_CODE,       0x400f0000
.equ VA_NORM1,      0x400f0000
.equ VA_NORM2,      0x400f0040
.equ VA_VGPF,       0x400f1000

.equ GPA_PREP,      0x800c0000
.equ GPA_PC_FINAL,  0x800d0000
.equ GPA_CODE,      0x800f0000
.equ GPA_OLD,       0xa0000000
.equ HPA_OLD,       0x80040000

.equ UART_TX,       0x40600004

.equ VS_LEAF_RWX,   0xcf
.equ GS_LEAF_RWX,   0xdf
.equ GS_LEAF_NOX,   0xd7

.macro PREFETCH_I reg
    .insn i 0x13, 6, x0, \reg, 0
.endm

.macro MAKE_LEAF reg, pa, flags
    li   \reg, \pa
    srli \reg, \reg, 12
    slli \reg, \reg, 10
    li   t6, \flags
    or   \reg, \reg, t6
.endm

#ifdef CONTROL_NO_GPF
.equ GS_LEAF_VGPF,  GS_LEAF_RWX
#else
.equ GS_LEAF_VGPF,  GS_LEAF_NOX
#endif

.section .text.init, "ax"
.globl _start
_start:
    li   t0, -1
    csrw pmpaddr0, t0
    li   t0, 0x1f
    csrw pmpcfg0, t0

    la   t0, mtrap
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mideleg, zero
    csrw hedeleg, zero
    csrw hideleg, zero
    csrw mie, zero

    lla  t0, groot
    lla  t1, pt_end
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    lla  t0, groot
    lla  t1, gl1
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 1
    sd   t1, 16(t0)

    lla  t0, gl1
    MAKE_LEAF t1, 0x80000000, GS_LEAF_RWX
    sd   t1, 0(t0)
    MAKE_LEAF t1, 0x80200000, GS_LEAF_RWX
    sd   t1, 8(t0)
    lla  t1, gl0
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 1
    li   t2, 2048
    add  t2, t0, t2
    sd   t1, 0(t2)

    lla  t0, gl0
    MAKE_LEAF t1, HPA_OLD, GS_LEAF_VGPF
    sd   t1, 0(t0)

    lla  t0, vsroot
    MAKE_LEAF t1, 0x80000000, VS_LEAF_RWX
    sd   t1, 16(t0)
    lla  t1, vsl1
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 1
    sd   t1, 8(t0)

    lla  t0, vsl1
    lla  t1, vsl0
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 1
    sd   t1, 0(t0)

    lla  t0, vsl0
    MAKE_LEAF t1, GPA_PREP, VS_LEAF_RWX
    li   t2, 0xc0 * 8
    add  t2, t0, t2
    sd   t1, 0(t2)
    MAKE_LEAF t1, GPA_PC_FINAL, VS_LEAF_RWX
    li   t2, 0xd0 * 8
    add  t2, t0, t2
    sd   t1, 0(t2)
    MAKE_LEAF t1, GPA_CODE, VS_LEAF_RWX
    li   t2, 0xf0 * 8
    add  t2, t0, t2
    sd   t1, 0(t2)
    MAKE_LEAF t1, GPA_OLD, VS_LEAF_RWX
    li   t2, 0xf1 * 8
    add  t2, t0, t2
    sd   t1, 0(t2)
    fence rw, rw

    csrw satp, zero
    lla  t0, vsroot
    srli t0, t0, 12
    li   t1, 8
    slli t1, t1, 60
    or   t0, t0, t1
    csrw vsatp, t0
    lla  t0, groot
    srli t0, t0, 12
    li   t1, 8
    slli t1, t1, 60
    or   t0, t0, t1
    csrw hgatp, t0

    hfence.gvma x0, x0
    hfence.vvma x0, x0

    li   t0, 0xaa
    csrc mstatus, t0
    li   t0, (1 << 11) | (1 << 39)
    csrs mstatus, t0
    li   t0, VA_PREP
    csrw mepc, t0
    mret

.section .text
.option norvc
.balign 4
mtrap:
    csrr s0, mcause
    csrr s1, mepc
    csrr s2, mtval
    csrr s3, mtval2
    csrr s4, htval

    li   t0, 10
    bne  s0, t0, trap_report
    li   t0, 2
    bne  s7, t0, trap_report
    la   a0, msg_pass
    jal  puts
    li   a0, 0
    j    trap_exit

trap_report:
    la   a0, msg_trap
    jal  puts
    mv   a0, s0
    jal  puthex64
    la   a0, msg_epc
    jal  puts
    mv   a0, s1
    jal  puthex64
    la   a0, msg_tval
    jal  puts
    mv   a0, s2
    jal  puthex64
    la   a0, msg_tval2
    jal  puts
    mv   a0, s3
    jal  puthex64
    la   a0, msg_htval
    jal  puts
    mv   a0, s4
    jal  puthex64
    la   a0, msg_nl
    jal  puts
    li   a0, 1

trap_exit:
    .insn r 0x6b, 0, 0, x0, a0, x0
1:
    j    1b

putc:
    li   t0, UART_TX
    sb   a0, 0(t0)
    ret

puts:
    mv   t1, ra
    mv   t2, a0
2:
    lbu  a0, 0(t2)
    beqz a0, 3f
    jal  putc
    addi t2, t2, 1
    j    2b
3:
    jr   t1

puthex64:
    mv   t3, ra
    mv   t4, a0
    li   t5, 60
4:
    srl  a0, t4, t5
    andi a0, a0, 0xf
    li   t6, 10
    blt  a0, t6, 5f
    addi a0, a0, ('a' - 10)
    j    6f
5:
    addi a0, a0, '0'
6:
    jal  putc
    addi t5, t5, -4
    bge  t5, zero, 4b
    jr   t3

.section .rodata
msg_pass:  .asciz "PASS\n"
msg_trap:  .asciz "TRAP cause="
msg_epc:   .asciz " mepc="
msg_tval:  .asciz " mtval="
msg_tval2: .asciz " mtval2="
msg_htval: .asciz " htval="
msg_nl:    .asciz "\n"

.section .data
.balign 16384
groot:  .space 16384
gl1:    .space 4096
gl0:    .space 4096
.balign 4096
vsroot: .space 4096
vsl1:   .space 4096
vsl0:   .space 4096
pt_end:

.section .vs_prep, "ax"
.option norvc
vs_start:
    li   s7, 0
    li   s8, 0

    li   a0, VA_VGPF
    PREFETCH_I a0
    .rept 128
    nop
    .endr

    lla  a0, gl0
    lla  a1, vsl0
    li   t3, 0x20000
    .rept 16
    ld   t4, 0(a0)
    ld   t5, 0(a1)
    add  a0, a0, t3
    add  a1, a1, t3
    .endr

    li   s7, 1
    j    critical_entry

.section .vs_pcode, "ax"
.option norvc
pc_final:
    sfence.inval.ir
    li   s7, 2
    ecall
1:
    j    1b
    nop

.section .vs_code, "ax"
.option norvc
critical_entry:
    li   a1, VA_NORM1
    li   t1, (VA_VGPF - VA_NORM1)
    li   t2, (VA_NORM2 - VA_VGPF)
    li   t3, 0

    sfence.w.inval

    divu t0, t2, t3
    addi t0, t0, 1

    add  a1, a1, t0
    PREFETCH_I a1
    add  a2, a1, t1
    PREFETCH_I a2
    add  a3, a2, t2
    PREFETCH_I a3

#ifdef CONTROL_SFENCE
    sfence.vma zero, zero
#else
    sinval.vma zero, zero
#endif

    .rept FIN_SLED_INSNS
    addi s8, s8, 1
    .endr
    j    VA_PC_FINAL
