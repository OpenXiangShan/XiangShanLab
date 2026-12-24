.option norvc
.macro li32 reg, val
    lui \reg, %hi(\val)
    addi \reg, \reg, %lo(\val)
    slli \reg, \reg, 32
    srli \reg, \reg, 32
.endm

.macro li64 reg, hi32, lo32
    li32 \reg, \hi32
    slli \reg, \reg, 32
    li32 t6, \lo32
    or \reg, \reg, t6
.endm

.section .text.init, "ax"
.globl _start
_start:
    li t0, -1
    csrw pmpaddr0, t0
    li t0, 0x1f
    csrw pmpcfg0, t0

    li t0, 1
    slli t0, t0, 62
    csrrs zero, menvcfg, t0

    csrw medeleg, zero
    csrw mideleg, zero
    la t0, mtrap_handler
    csrw mtvec, t0

    la t0, l2_pt

    li32 t1, 0x40000000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
    sd   t1, 8(t0)

    li32 t1, 0x80000000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xcf
    sd   t1, 16(t0)

    la   t1, l1_va
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0x01
    sd   t1, 32(t0)

    la   t2, l1_va
    la   t1, l0_va
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0x01
    sd   t1, 0(t2)

    la   t2, l0_va
    li32 t3, 0x80020000
    li   t4, 1
    slli t4, t4, 61
    li   t5, 0
    li   a7, 8
1:
    srli t1, t3, 12
    slli t1, t1, 10
    ori  t1, t1, 0xcf
    or   t1, t1, t4
    sd   t1, 0(t2)
    addi t2, t2, 8
    li32 a6, 0x1000
    add  t3, t3, a6
    addi t5, t5, 1
    blt  t5, a7, 1b

    srli t1, t0, 12
    li   t2, 8
    slli t2, t2, 60
    or   t1, t1, t2
    csrw satp, t1
    sfence.vma zero, zero

    li s8, 0

    li t0, 0x0800
    csrw mstatus, t0
    la t0, s_entry
    csrw mepc, t0
    mret

.section .text
s_entry:
    li s1, 1
    slli s1, s1, 32

    li s2, 0
    li s3, 0xace1
    li s4, 16
hit_block_loop:
    li s5, 0
hit_iter_loop:
    andi t0, s3, 1
    srli s3, s3, 1
    beqz t0, 1f
    li   t1, 0x0b400
    xor  s3, s3, t1
1:
    andi a1, s3, 1
    slli t2, s2, 8
    addi t2, t2, 0x100
    ori  t2, t2, 6
    add  t2, s1, t2
    jalr ra, t2
    addi s5, s5, 1
    li   t3, 64
    blt  s5, t3, hit_iter_loop
    addi s2, s2, 1
    blt  s2, s4, hit_block_loop

    la   a0, msg_sub1
    jal  puts
    mv   a0, s8
    jal  puthex64
    li   a0, '\n'
    jal  putc

    li s2, 0
    li s4, 64
miss_iter_loop:
    andi t0, s3, 1
    srli s3, s3, 1
    beqz t0, 2f
    li   t1, 0x0b400
    xor  s3, s3, t1
2:
    andi a1, s3, 1
    andi a2, s3, 2
    andi a3, s3, 4
    li32 t0, 0x3000
    add  t0, s1, t0
    sfence.vma t0, zero
    li32 t2, 0x2ffe
    add  t2, s1, t2
    jalr ra, t2
    addi s2, s2, 1
    blt  s2, s4, miss_iter_loop

    la   a0, msg_sub2
    jal  puts
    mv   a0, s8
    jal  puthex64
    li   a0, '\n'
    jal  putc

    ecall

mtrap_handler:
    csrr s10, mcause
    csrr s11, mepc
    csrr s9,  mtval
    li   t0, 9
    beq  s10, t0, finish_test

    addi s8, s8, 1
    la   a0, msg_trap
    jal  puts
    mv   a0, s10
    jal  puthex64
    li   a0, ' '
    jal  putc
    mv   a0, s11
    jal  puthex64
    li   a0, ' '
    jal  putc
    mv   a0, s9
    jal  puthex64
    li   a0, '\n'
    jal  putc

finish_test:
    la   a0, msg_hits
    jal  puts
    mv   a0, s8
    jal  puthex64
    li   a0, '\n'
    jal  putc

    mv   a0, zero
    .word 0x0000006b
3:
    j 3b

putc:
    li32 t0, 0x40600004
    sb   a0, 0(t0)
    ret

puts:
    mv   t1, ra
    mv   t2, a0
4:
    lb   a0, 0(t2)
    beqz a0, 5f
    jal  putc
    addi t2, t2, 1
    j    4b
5:
    jr   t1

puthex64:
    mv   t3, ra
    mv   t4, a0
    li   t5, 60
6:
    srl  a0, t4, t5
    andi a0, a0, 0xf
    li   t6, 10
    blt  a0, t6, 7f
    addi a0, a0, ('a' - 10)
    j    8f
7:
    addi a0, a0, '0'
8:
    jal  putc
    addi t5, t5, -4
    bgez t5, 6b
    jr   t3

.section .nc_text, "ax"
.option norvc

.macro nc_sweep_block idx, nop_cnt
    .balign 256
    addi t0, t0, 1
    .hword 0x0001
    addi t0, t0, 1
    .rept \nop_cnt
    addi zero, zero, 0
    .endr
    bnez a1, 100f
    addi t0, t0, 2
    jalr zero, ra, 0
100:
    addi t0, t0, 4
    jalr zero, ra, 0
.endm

    .balign 256
    .space 256
    nc_sweep_block 0,  0
    nc_sweep_block 1,  1
    nc_sweep_block 2,  2
    nc_sweep_block 3,  3
    nc_sweep_block 4,  4
    nc_sweep_block 5,  5
    nc_sweep_block 6,  6
    nc_sweep_block 7,  7
    nc_sweep_block 8,  8
    nc_sweep_block 9,  9
    nc_sweep_block 10, 10
    nc_sweep_block 11, 11
    nc_sweep_block 12, 12
    nc_sweep_block 13, 13
    nc_sweep_block 14, 14
    nc_sweep_block 15, 15

    .org 0x2ff0
    .space 14
    addi t0, t0, 1
    addi t0, t0, 2
    bnez a1, 201f
    addi t0, t0, 1
    j    202f
201:
    addi t0, t0, 2
202:
    bnez a2, 203f
    addi t0, t0, 3
    j    204f
203:
    addi t0, t0, 4
204:
    bnez a3, 205f
    addi t0, t0, 5
    jalr zero, ra, 0
205:
    addi t0, t0, 6
    jalr zero, ra, 0

.section .rodata
msg_sub1:
    .asciz "SUB1_HITS="
msg_sub2:
    .asciz "SUB2_HITS="
msg_hits:
    .asciz "BUG_HITS="
msg_trap:
    .asciz "SPURIOUS_TRAP="

.section .data
.p2align 12
l2_pt:
    .zero 4096
.p2align 12
l1_va:
    .zero 4096
.p2align 12
l0_va:
    .zero 4096
