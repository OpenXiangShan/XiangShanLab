# Reconstructed from source/cross16b_deqptr_rdataptr.zip:cross16b_off44.bin.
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
    .half 0x6421  # 0x80001022: lui	s0,0x8
    .half 0x240d  # 0x80001024: addiw	s0,s0,3 # 0x8003
    .half 0x0442  # 0x80001026: slli	s0,s0,0x10
    .half 0x4a29  # 0x80001028: li	s4,10
    .half 0x4981  # 0x8000102a: li	s3,0
    .half 0x62b5  # 0x8000102c: lui	t0,0xd
    .word 0xccc2829b  # 0x8000102e: addiw	t0,t0,-820 # 0xcccc
    .word 0x00543623  # 0x80001032: sd	t0,12(s0)
    .word 0x00543e23  # 0x80001036: sd	t0,28(s0)
    .word 0x02543623  # 0x8000103a: sd	t0,44(s0)
    .half 0x6309  # 0x8000103e: lui	t1,0x2
    .half 0x2305  # 0x80001040: addiw	t1,t1,1 # 0x2001
    .half 0x034a  # 0x80001042: slli	t1,t1,0x12
    .word 0x00033023  # 0x80001044: sd	zero,0(t1)
    .word 0x04033023  # 0x80001048: sd	zero,64(t1)
    .word 0x08033023  # 0x8000104c: sd	zero,128(t1)
    .word 0x0c033023  # 0x80001050: sd	zero,192(t1)
    .word 0x10033023  # 0x80001054: sd	zero,256(t1)
    .word 0x14033023  # 0x80001058: sd	zero,320(t1)
    .word 0x18033023  # 0x8000105c: sd	zero,384(t1)
    .word 0x1c033023  # 0x80001060: sd	zero,448(t1)
    .word 0x20033023  # 0x80001064: sd	zero,512(t1)
    .word 0x24033023  # 0x80001068: sd	zero,576(t1)
    .word 0x28033023  # 0x8000106c: sd	zero,640(t1)
    .word 0x2c033023  # 0x80001070: sd	zero,704(t1)
    .word 0x30033023  # 0x80001074: sd	zero,768(t1)
    .word 0x34033023  # 0x80001078: sd	zero,832(t1)
    .word 0x38033023  # 0x8000107c: sd	zero,896(t1)
    .word 0x3c033023  # 0x80001080: sd	zero,960(t1)
    .half 0x0985  # 0x80001084: addi	s3,s3,1
    .word 0xfb49c3e3  # 0x80001086: blt	s3,s4,0x8000102c
    .half 0x4501  # 0x8000108a: li	a0,0
    .word 0x0000006b  # 0x8000108c: .insn	4, 0x006b
    .zero 2  # 0x80001090..0x80001091 trailing zero bytes

.option pop
