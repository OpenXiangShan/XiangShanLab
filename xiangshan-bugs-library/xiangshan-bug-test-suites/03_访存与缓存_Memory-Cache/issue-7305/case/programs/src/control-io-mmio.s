#define MODE_MMIO 1
#define CONTROL_PBMT_IO 1
.option norvc
.macro li32 reg, val
    lui \reg, %hi(\val)
    addi \reg, \reg, %lo(\val)
    slli \reg, \reg, 32
    srli \reg, \reg, 32
.endm

.macro PREFETCH_W_A0
    .word 0x00356013
.endm

.macro MEASURE_LD dst_reg, addr_reg
    fence rw, rw
    rdcycle \dst_reg
    ld   t1, 0(\addr_reg)
    rdcycle t2
    sub  \dst_reg, t2, \dst_reg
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

    li t0, 7
    csrw mcounteren, t0
    csrw scounteren, t0

    csrw medeleg, zero
    csrw mideleg, zero
    la t0, mtrap_handler
    csrw mtvec, t0

    li32 t0, 0x80060000
    sd zero, 0x100(t0)
    li32 t0, 0x80064000
    sd zero, 0x100(t0)
    li32 t0, 0x80068000
    sd zero, 0x100(t0)
    li32 t0, 0x8006c000
    sd zero, 0x100(t0)
    fence iorw, iorw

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

    # VA 0x100000000 -> PA 0x80030000 (PBMT=NC, or PBMT=IO under CONTROL_PBMT_IO)
    li32 t1, 0x80030000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
#ifdef CONTROL_PBMT_IO
    li   t3, 2
#else
    li   t3, 1
#endif
    slli t3, t3, 61
    or   t1, t1, t3
    sd   t1, 0(t2)

    # VA 0x100003000 -> PA 0x38000000 (CLINT MMIO, PBMT=NC or PBMT=IO)
    li32 t1, 0x38000000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
#ifdef CONTROL_PBMT_IO
    li   t3, 2
#else
    li   t3, 1
#endif
    slli t3, t3, 61
    or   t1, t1, t3
    sd   t1, 24(t2)

    # VA 0x100004000 -> PA 0x80030000 (PBMT=PMA cacheable alias)
    li32 t1, 0x80030000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
    sd   t1, 32(t2)

    # VA 0x100008000..0x100014000 -> PA 0x80060000..0x8006c000 (4 L1D ways)
    li32 t1, 0x80060000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
    sd   t1, 64(t2)

    li32 t1, 0x80064000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
    sd   t1, 96(t2)

    li32 t1, 0x80068000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
    sd   t1, 128(t2)

    li32 t1, 0x8006c000
    srli t1, t1, 12
    slli t1, t1, 10
    ori  t1, t1, 0xc7
    sd   t1, 160(t2)

    srli t1, t0, 12
    li   t2, 8
    slli t2, t2, 60
    or   t1, t1, t2
    csrw satp, t1
    sfence.vma zero, zero

    li s8, 0
    li s9, 0

    li   t0, 0x0800
    csrw mstatus, t0
    la   t0, test_entry
    csrw mepc, t0
    mret

.section .text
test_entry:
    li   s1, 1
    slli s1, s1, 32

#ifdef MODE_MMIO
    li32 t0, 0x3000
    add  s2, s1, t0

    ld   t1, 0(s2)
    fence iorw, iorw
    .rept 64
    nop
    .endr

    la   a0, msg_mmio_before
    jal  puts
    fence iorw, iorw
    .rept 128
    nop
    .endr

    addi a0, s2, 0x100
    PREFETCH_W_A0
    .rept 512
    nop
    .endr

    la   a0, msg_traps
    jal  puts
    mv   a0, s8
    jal  puthex64
    li   a0, '\n'
    jal  putc
#else
    mv   s2, s1
    li32 t0, 0x4000
    add  s7, s1, t0

    li32 t0, 0x8000
    add  s3, s1, t0
    li32 t0, 0xc000
    add  s4, s1, t0
    li32 t0, 0x10000
    add  s5, s1, t0
    li32 t0, 0x14000
    add  s6, s1, t0

    ld   t1, 0(s2)
    ld   t1, 0(s7)
    li   t1, 0x1111222233334444
    sd   t1, 0x100(s2)
    fence iorw, iorw
    .rept 64
    nop
    .endr

    addi a1, s3, 0x100
    addi a2, s4, 0x100
    addi a3, s5, 0x100
    addi a4, s6, 0x100
    ld   t1, 0(a1)
    ld   t1, 0(a2)
    ld   t1, 0(a3)
    ld   t1, 0(a4)
    fence rw, rw
    .rept 64
    nop
    .endr

    MEASURE_LD t3, a1
    mv   a5, t3
    la   a0, msg_pre0
    jal  puts
    mv   a0, a5
    jal  puthex64
    li   a0, '\n'
    jal  putc

    addi a1, s3, 0x100
    addi a2, s4, 0x100
    addi a3, s5, 0x100
    addi a4, s6, 0x100
    ld   t1, 0(a1)
    ld   t1, 0(a2)
    ld   t1, 0(a3)
    ld   t1, 0(a4)
    fence rw, rw
    .rept 64
    nop
    .endr

    addi a0, s2, 0x100
    PREFETCH_W_A0
    .rept 256
    nop
    .endr

    addi a1, s3, 0x100
    MEASURE_LD a5, a1
    la   a0, msg_post0
    jal  puts
    mv   a0, a5
    jal  puthex64
    li   a0, '\n'
    jal  putc

    li   t1, 0xdeadbeefcafebabe
    sd   t1, 0x100(s2)
    fence iorw, iorw
    .rept 64
    nop
    .endr

    ld   a5, 0x100(s2)
    la   a0, msg_nc_val
    jal  puts
    mv   a0, a5
    jal  puthex64
    li   a0, '\n'
    jal  putc

    addi a1, s7, 0x100
    MEASURE_LD a5, a1
    mv   a6, t1
    la   a0, msg_alias_val
    jal  puts
    mv   a0, a6
    jal  puthex64
    li   a0, '\n'
    jal  putc

    la   a0, msg_alias_lat
    jal  puts
    mv   a0, a5
    jal  puthex64
    li   a0, '\n'
    jal  putc

    la   a0, msg_traps
    jal  puts
    mv   a0, s8
    jal  puthex64
    li   a0, '\n'
    jal  putc

    li   t0, 0xdeadbeefcafebabe
    sub  s9, a6, t0
    snez s9, s9
#endif

    ecall

mtrap_handler:
    csrr s10, mcause
    csrr s11, mepc
    li   t0, 9
    beq  s10, t0, finish_test

    addi s8, s8, 1
    addi s11, s11, 4
    csrw mepc, s11
    mret

finish_test:
    mv   a0, s9
    .insn r 0x6b, 0, 0, x0, a0, x0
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

.section .rodata
msg_mmio_before:
    .asciz "BEFORE_PREFETCH\n"
msg_pre0:
    .asciz "PRE0="
msg_post0:
    .asciz "POST0="
msg_nc_val:
    .asciz "NC_VAL="
msg_alias_val:
    .asciz "ALIAS_VAL="
msg_alias_lat:
    .asciz "ALIAS_LAT="
msg_traps:
    .asciz "TRAPS="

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
