# Reconstructed from IFUNCTV03.elf attachment.
# text0: RV64I/Zicsr/Zifencei (no compressed instructions).
# text1: mixed 16/32-bit instruction stream; kept as .half/.word to preserve exact encodings.
# data0: page tables and trap handler data (zero-filled padding preserved).

.option norvc
.section text0,"ax",@progbits
.L_80000000:
    li	t0,8
.L_80000004:
    csrw	mnstatus,t0
.L_80000008:
    li	t0,0
.L_8000000c:
    csrw	mstatus,t0
.L_80000010:
    li	t0,0
.L_80000014:
    csrw	medeleg,t0
.L_80000018:
    li	t0,0
.L_8000001c:
    csrw	mideleg,t0
.L_80000020:
    li	t0,0
.L_80000024:
    csrw	mie,t0
.L_80000028:
    li	t0,0
.L_8000002c:
    csrw	satp,t0
.L_80000030:
    li	t0,0
.L_80000034:
    csrw	vsatp,t0
.L_80000038:
    li	t0,0
.L_8000003c:
    csrw	hgatp,t0
.L_80000040:
    li	t0,0
.L_80000044:
    csrw	henvcfg,t0
.L_80000048:
    lui	t0,0x4000
.L_8000004c:
    slli	t0,t0,0xc
.L_80000050:
    slli	t0,t0,0xc
.L_80000054:
    slli	t0,t0,0xc
.L_80000058:
    csrw	menvcfg,t0
.L_8000005c:
    li	t0,0
.L_80000060:
    csrw	pmpcfg0,t0
.L_80000064:
    lui	t0,0x40000
.L_80000068:
    slli	t0,t0,0xc
.L_8000006c:
    slli	t0,t0,0xc
.L_80000070:
    addi	t0,t0,-1 # 0x3fffffff
.L_80000074:
    csrw	pmpaddr0,t0
.L_80000078:
    li	t0,31
.L_8000007c:
    csrw	pmpcfg0,t0
.L_80000080:
    csrr	t0,pmpcfg0
.L_80000084:
    li	t1,255
.L_80000088:
    and	t0,t0,t1
.L_8000008c:
    li	t1,31
.L_80000090:
    beq	t0,t1,.L_80000098
.L_80000094:
    j	.L_80000190
.L_80000098:
    lui	t0,0x80
.L_8000009c:
    slli	t0,t0,0xc
.L_800000a0:
    addi	t0,t0,320 # 0x80140
.L_800000a4:
    nop
.L_800000a8:
    nop
.L_800000ac:
    nop
.L_800000b0:
    nop
.L_800000b4:
    nop
.L_800000b8:
    csrw	mtvec,t0
.L_800000bc:
    lui	t0,0xf8000
.L_800000c0:
    slli	t0,t0,0xc
.L_800000c4:
    slli	t0,t0,0xc
.L_800000c8:
    addi	t0,t0,128 # 0xfffffffff8000080
.L_800000cc:
    slli	t0,t0,0xc
.L_800000d0:
    addi	t0,t0,32
.L_800000d4:
    csrw	satp,t0
.L_800000d8:
    sfence.vma
.L_800000dc:
    fence.i
.L_800000e0:
    li	t3,0
.L_800000e4:
    li	t4,0
.L_800000e8:
    li	t5,0
.L_800000ec:
    li	t6,0
.L_800000f0:
    lui	t0,0x1
.L_800000f4:
    addiw	t0,t0,-2048 # 0x800
.L_800000f8:
    csrw	mstatus,t0
.L_800000fc:
    lui	t1,0x40001
.L_80000100:
    addiw	t1,t1,-2 # 0x40000ffe
.L_80000104:
    csrw	mepc,t1
.L_80000108:
    mret
.L_8000010c:
    nop
.L_80000110:
    nop
.L_80000114:
    nop
.L_80000118:
    nop
.L_8000011c:
    nop
.L_80000120:
    nop
.L_80000124:
    nop
.L_80000128:
    nop
.L_8000012c:
    nop
.L_80000130:
    nop
.L_80000134:
    nop
.L_80000138:
    nop
.L_8000013c:
    nop
.L_80000140:
    addi	t3,t3,1
.L_80000144:
    csrr	t4,mcause
.L_80000148:
    csrr	t5,mepc
.L_8000014c:
    csrr	t6,mtval
.L_80000150:
    li	t1,1
.L_80000154:
    beq	t3,t1,.L_8000015c
.L_80000158:
    j	.L_80000194
.L_8000015c:
    li	t1,12
.L_80000160:
    beq	t4,t1,.L_80000168
.L_80000164:
    j	.L_80000198
.L_80000168:
    lui	t1,0x40001
.L_8000016c:
    addiw	t1,t1,-2 # 0x40000ffe
.L_80000170:
    beq	t5,t1,.L_80000178
.L_80000174:
    j	.L_8000019c
.L_80000178:
    lui	t1,0x40001
.L_8000017c:
    beq	t6,t1,.L_80000184
.L_80000180:
    j	.L_800001a0
.L_80000184:
    j	.L_80000188
.L_80000188:
    nop
.L_8000018c:
    j	.L_80000188
.L_80000190:
    j	.L_80000190
.L_80000194:
    j	.L_80000194
.L_80000198:
    j	.L_80000198
.L_8000019c:
    j	.L_8000019c
.L_800001a0:
    j	.L_800001a0
.L_800001a4:
    .word 0x0237948b   # .insn	4, 0x0237948b

.option rvc
.section text1,"ax",@progbits
.L_80300ff8:
    .half 0x5949   # li	s2,-14
.L_80300ffa:
    .half 0xa752   # fsd	fs4,392(sp)
.L_80300ffc:
    .half 0xc6ba   # sw	a4,76(sp)
.L_80300ffe:
    .word 0x001a8a93   # addi	s5,s5,1
.L_80301002:
    .word 0x999b8837   # lui	a6,0x999b8
.L_80301006:
    .half 0xe982   # sd	zero,208(sp)

.section data0,"wa",@progbits
    .zero 8
    .quad 0x0000000020008401   # offset 0x8
    .quad 0x00000000200000cf   # offset 0x10
    .zero 4072
    .quad 0x0000000020008801   # offset 0x1000
    .zero 4088
    .quad 0x20000000200c00cf   # offset 0x2000
    .quad 0x20000000200c04c7   # offset 0x2008
    .zero 4080

