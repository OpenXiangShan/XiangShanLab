# Reconstructed from source/cross16b_deqptr_rdataptr.zip:cross16b_off60.bin.
# The issue attached only raw BIN images (no ELF or original source); both images are
# loaded at 0x80000000. Per-instruction .half/.word directives reproduce the exact
# instruction cache lines; zero-filled regions use .zero so the rebuilt flat BIN is
# byte-identical to the retained original attachment.

.option push
.option norvc

    .section .text, "ax", @progbits
    .globl _start
_start:
    .half 0x4081  # 0x80000000: li	ra,0
    .half 0x4101  # 0x80000002: li	sp,0
    .half 0x4181  # 0x80000004: li	gp,0
    .half 0x4201  # 0x80000006: li	tp,0
    .half 0x4281  # 0x80000008: li	t0,0
    .half 0x4301  # 0x8000000a: li	t1,0
    .half 0x4381  # 0x8000000c: li	t2,0
    .half 0x4401  # 0x8000000e: li	s0,0
    .half 0x4481  # 0x80000010: li	s1,0
    .half 0x4501  # 0x80000012: li	a0,0
    .half 0x4581  # 0x80000014: li	a1,0
    .half 0x4601  # 0x80000016: li	a2,0
    .half 0x4681  # 0x80000018: li	a3,0
    .half 0x4701  # 0x8000001a: li	a4,0
    .half 0x4781  # 0x8000001c: li	a5,0
    .half 0x4801  # 0x8000001e: li	a6,0
    .half 0x4881  # 0x80000020: li	a7,0
    .half 0x4901  # 0x80000022: li	s2,0
    .half 0x4981  # 0x80000024: li	s3,0
    .half 0x4a01  # 0x80000026: li	s4,0
    .half 0x4a81  # 0x80000028: li	s5,0
    .half 0x4b01  # 0x8000002a: li	s6,0
    .half 0x4b81  # 0x8000002c: li	s7,0
    .half 0x4c01  # 0x8000002e: li	s8,0
    .half 0x4c81  # 0x80000030: li	s9,0
    .half 0x4d01  # 0x80000032: li	s10,0
    .half 0x4d81  # 0x80000034: li	s11,0
    .half 0x4e01  # 0x80000036: li	t3,0
    .half 0x4e81  # 0x80000038: li	t4,0
    .half 0x4f01  # 0x8000003a: li	t5,0
    .half 0x4f81  # 0x8000003c: li	t6,0
    .word 0x30401073  # 0x8000003e: csrw	mie,zero
    .half 0x42a1  # 0x80000042: li	t0,8
    .word 0x3002b073  # 0x80000044: csrc	mstatus,t0
    .word 0x020042b7  # 0x80000048: lui	t0,0x2004
    .half 0x537d  # 0x8000004c: li	t1,-1
    .word 0x0062b023  # 0x8000004e: sd	t1,0(t0) # 0x2004000
    .word 0x00001297  # 0x80000052: auipc	t0,0x1
    .word 0xfae28293  # 0x80000056: addi	t0,t0,-82 # 0x80001000
    .word 0x30529073  # 0x8000005a: csrw	mtvec,t0
    .word 0x00000117  # 0x8000005e: auipc	sp,0x0
    .word 0xfa210113  # 0x80000062: addi	sp,sp,-94 # 0x80000000
    .half 0x62c1  # 0x80000066: lui	t0,0x10
    .half 0x9116  # 0x80000068: add	sp,sp,t0
    .half 0x6289  # 0x8000006a: lui	t0,0x2
    .word 0x3002a073  # 0x8000006c: csrs	mstatus,t0
    .word 0x00305073  # 0x80000070: csrwi	fcsr,0
    .word 0x7af0006f  # 0x80000074: j	0x80001022
    .zero 3976  # 0x80000078..0x80000fff zero padding
    .word 0x342022f3  # 0x80001000: csrr	t0,mcause
    .word 0x0002c963  # 0x80001004: bltz	t0,0x80001016
    .word 0x341022f3  # 0x80001008: csrr	t0,mepc
    .half 0x0291  # 0x8000100c: addi	t0,t0,4 # 0x2004
    .word 0x34129073  # 0x8000100e: csrw	mepc,t0
    .word 0x30200073  # 0x80001012: mret
    .word 0x30047073  # 0x80001016: csrci	mstatus,8
    .word 0x30401073  # 0x8000101a: csrw	mie,zero
    .word 0x30200073  # 0x8000101e: mret
    .word 0x000404b7  # 0x80001022: lui	s1,0x40
    .half 0x24c5  # 0x80001026: addiw	s1,s1,17 # 0x40011
    .half 0x04b6  # 0x80001028: slli	s1,s1,0xd
    .word 0x0204b823  # 0x8000102a: sd	zero,48(s1)
    .word 0x0204bc23  # 0x8000102e: sd	zero,56(s1)
    .word 0x0404b023  # 0x80001032: sd	zero,64(s1)
    .word 0x0404b423  # 0x80001036: sd	zero,72(s1)
    .half 0x4601  # 0x8000103a: li	a2,0
    .half 0x46c9  # 0x8000103c: li	a3,18
    .half 0x0605  # 0x8000103e: addi	a2,a2,1
    .word 0x00661293  # 0x80001040: slli	t0,a2,0x6
    .half 0x92a6  # 0x80001044: add	t0,t0,s1
    .word 0x08028293  # 0x80001046: addi	t0,t0,128
    .word 0x0002b023  # 0x8000104a: sd	zero,0(t0)
    .word 0xfed648e3  # 0x8000104e: blt	a2,a3,0x8000103e
    .word 0x0ff0000f  # 0x80001052: fence
    .half 0x4515  # 0x80001056: li	a0,5
    .half 0x4581  # 0x80001058: li	a1,0
    .half 0x0585  # 0x8000105a: addi	a1,a1,1
    .word 0xfeaab2b7  # 0x8000105c: lui	t0,0xfeaab
    .word 0xaef2829b  # 0x80001060: addiw	t0,t0,-1297 # 0xfffffffffeaaaaef
    .half 0x02b2  # 0x80001064: slli	t0,t0,0xc
    .word 0xef328293  # 0x80001066: addi	t0,t0,-269
    .half 0x02b6  # 0x8000106a: slli	t0,t0,0xd
    .word 0x66728293  # 0x8000106c: addi	t0,t0,1639
    .half 0x02b6  # 0x80001070: slli	t0,t0,0xd
    .word 0xddd28293  # 0x80001072: addi	t0,t0,-547
    .word 0x0254be23  # 0x80001076: sd	t0,60(s1)
    .half 0x63bd  # 0x8000107a: lui	t2,0xf
    .word 0xeee3839b  # 0x8000107c: addiw	t2,t2,-274 # 0xeeee
    .word 0x0c74b023  # 0x80001080: sd	t2,192(s1)
    .word 0x1074b023  # 0x80001084: sd	t2,256(s1)
    .word 0x1474b023  # 0x80001088: sd	t2,320(s1)
    .word 0x1874b023  # 0x8000108c: sd	t2,384(s1)
    .word 0x1c74b023  # 0x80001090: sd	t2,448(s1)
    .word 0x2074b023  # 0x80001094: sd	t2,512(s1)
    .word 0x2474b023  # 0x80001098: sd	t2,576(s1)
    .word 0x2874b023  # 0x8000109c: sd	t2,640(s1)
    .word 0x2c74b023  # 0x800010a0: sd	t2,704(s1)
    .word 0x3074b023  # 0x800010a4: sd	t2,768(s1)
    .word 0x3474b023  # 0x800010a8: sd	t2,832(s1)
    .word 0x3874b023  # 0x800010ac: sd	t2,896(s1)
    .word 0x3c74b023  # 0x800010b0: sd	t2,960(s1)
    .word 0x4074b023  # 0x800010b4: sd	t2,1024(s1)
    .word 0x4474b023  # 0x800010b8: sd	t2,1088(s1)
    .word 0x4874b023  # 0x800010bc: sd	t2,1152(s1)
    .word 0x03c4b303  # 0x800010c0: ld	t1,60(s1)
    .word 0xf8a5cbe3  # 0x800010c4: blt	a1,a0,0x8000105a
    .half 0x4501  # 0x800010c8: li	a0,0
    .word 0x0000006b  # 0x800010ca: .insn	4, 0x006b

.option pop
