# Reconstructed from source/cross16b_double_deq.zip:cross16b_double_deq.bin.
# The issue attached only a raw BIN image (no ELF or original source). It is
# loaded at 0x80000000 (entry 0x80000000, main code at 0x80001022).
# Per-instruction .half/.word directives reproduce the exact encodings; zero
# regions use .zero so the rebuilt flat BIN is byte-identical to the retained
# original attachment.

.option push
.option norvc

    .section .text, "ax", @progbits
    .globl _start
_start:
    .half 0x4081  # 0x80000000: li ra,0
    .half 0x4101  # 0x80000002: li sp,0
    .half 0x4181  # 0x80000004: li gp,0
    .half 0x4201  # 0x80000006: li tp,0
    .half 0x4281  # 0x80000008: li t0,0
    .half 0x4301  # 0x8000000a: li t1,0
    .half 0x4381  # 0x8000000c: li t2,0
    .half 0x4401  # 0x8000000e: li s0,0
    .half 0x4481  # 0x80000010: li s1,0
    .half 0x4501  # 0x80000012: li a0,0
    .half 0x4581  # 0x80000014: li a1,0
    .half 0x4601  # 0x80000016: li a2,0
    .half 0x4681  # 0x80000018: li a3,0
    .half 0x4701  # 0x8000001a: li a4,0
    .half 0x4781  # 0x8000001c: li a5,0
    .half 0x4801  # 0x8000001e: li a6,0
    .half 0x4881  # 0x80000020: li a7,0
    .half 0x4901  # 0x80000022: li s2,0
    .half 0x4981  # 0x80000024: li s3,0
    .half 0x4a01  # 0x80000026: li s4,0
    .half 0x4a81  # 0x80000028: li s5,0
    .half 0x4b01  # 0x8000002a: li s6,0
    .half 0x4b81  # 0x8000002c: li s7,0
    .half 0x4c01  # 0x8000002e: li s8,0
    .half 0x4c81  # 0x80000030: li s9,0
    .half 0x4d01  # 0x80000032: li s10,0
    .half 0x4d81  # 0x80000034: li s11,0
    .half 0x4e01  # 0x80000036: li t3,0
    .half 0x4e81  # 0x80000038: li t4,0
    .half 0x4f01  # 0x8000003a: li t5,0
    .half 0x4f81  # 0x8000003c: li t6,0
    .word 0x30401073  # 0x8000003e: csrw mie,zero
    .half 0x42a1  # 0x80000042: li t0,8
    .word 0x3002b073  # 0x80000044: csrc mstatus,t0
    .word 0x020042b7  # 0x80000048: lui t0,0x2004
    .half 0x537d  # 0x8000004c: li t1,-1
    .word 0x0062b023  # 0x8000004e: sd t1,0(t0) # 0x2004000
    .word 0x00001297  # 0x80000052: auipc t0,0x1
    .word 0xfae28293  # 0x80000056: addi t0,t0,-82 # 0x80001000
    .word 0x30529073  # 0x8000005a: csrw mtvec,t0
    .word 0x00000117  # 0x8000005e: auipc sp,0x0
    .word 0xfa210113  # 0x80000062: addi sp,sp,-94 # 0x80000000
    .half 0x62c1  # 0x80000066: lui t0,0x10
    .half 0x9116  # 0x80000068: add sp,sp,t0
    .half 0x6289  # 0x8000006a: lui t0,0x2
    .word 0x3002a073  # 0x8000006c: csrs mstatus,t0
    .word 0x00305073  # 0x80000070: csrwi fcsr,0
    .word 0x7af0006f  # 0x80000074: j 0x80001022
    .zero 3976  # 0x80000078..0x80000fff zero padding
    .word 0x342022f3  # 0x80001000: csrr t0,mcause
    .word 0x0002c963  # 0x80001004: bltz t0,0x80001016
    .word 0x341022f3  # 0x80001008: csrr t0,mepc
    .half 0x0291  # 0x8000100c: addi t0,t0,4 # 0x2004
    .word 0x34129073  # 0x8000100e: csrw mepc,t0
    .word 0x30200073  # 0x80001012: mret
    .word 0x30047073  # 0x80001016: csrci mstatus,8
    .word 0x30401073  # 0x8000101a: csrw mie,zero
    .word 0x30200073  # 0x8000101e: mret
    .half 0x6411  # 0x80001022: lui s0,0x4
    .half 0x2405  # 0x80001024: addiw s0,s0,1 # 0x4001
    .half 0x0446  # 0x80001026: slli s0,s0,0x11
    .half 0x4b01  # 0x80001028: li s6,0
    .half 0x4b05  # 0x8000102a: li s6,1
    .word 0x00043023  # 0x8000102c: sd zero,0(s0)
    .word 0x00043423  # 0x80001030: sd zero,8(s0)
    .word 0x00043823  # 0x80001034: sd zero,16(s0)
    .word 0x00043c23  # 0x80001038: sd zero,24(s0)
    .word 0x02043023  # 0x8000103c: sd zero,32(s0)
    .word 0x0ff0000f  # 0x80001040: fence
    .word 0xffdeb2b7  # 0x80001044: lui t0,0xffdeb
    .word 0xdbf2829b  # 0x80001048: addiw t0,t0,-577 # 0xffffffffffdeadbf
    .half 0x02ba  # 0x8000104c: slli t0,t0,0xe
    .word 0xbf328293  # 0x8000104e: addi t0,t0,-1037
    .half 0x02b2  # 0x80001052: slli t0,t0,0xc
    .word 0xbfb28293  # 0x80001054: addi t0,t0,-1029
    .half 0x02ba  # 0x80001058: slli t0,t0,0xe
    .word 0xabe28293  # 0x8000105a: addi t0,t0,-1346
    .word 0x00543623  # 0x8000105e: sd t0,12(s0)
    .word 0x01442303  # 0x80001062: lw t1,20(s0)
    .word 0x16031d63  # 0x80001066: bnez t1,0x800011e0
    .half 0x4b09  # 0x8000106a: li s6,2
    .word 0x00043023  # 0x8000106c: sd zero,0(s0)
    .word 0x00043423  # 0x80001070: sd zero,8(s0)
    .word 0x00043823  # 0x80001074: sd zero,16(s0)
    .word 0x00043c23  # 0x80001078: sd zero,24(s0)
    .word 0x02043023  # 0x8000107c: sd zero,32(s0)
    .word 0x0ff0000f  # 0x80001080: fence
    .word 0x004492b7  # 0x80001084: lui t0,0x449
    .word 0x8cd2829b  # 0x80001088: addiw t0,t0,-1843 # 0x4488cd
    .half 0x02ba  # 0x8000108c: slli t0,t0,0xe
    .word 0x45528293  # 0x8000108e: addi t0,t0,1109
    .half 0x02b2  # 0x80001092: slli t0,t0,0xc
    .word 0x66728293  # 0x80001094: addi t0,t0,1639
    .half 0x02b2  # 0x80001098: slli t0,t0,0xc
    .word 0x78828293  # 0x8000109a: addi t0,t0,1928
    .word 0x00543623  # 0x8000109e: sd t0,12(s0)
    .word 0x01843303  # 0x800010a2: ld t1,24(s0)
    .word 0x12031d63  # 0x800010a6: bnez t1,0x800011e0
    .half 0xaa91  # 0x800010aa: j 0x800011fe
    .half 0x4b0d  # 0x800010ac: li s6,3
    .word 0x00043023  # 0x800010ae: sd zero,0(s0)
    .word 0x00043423  # 0x800010b2: sd zero,8(s0)
    .word 0x00043823  # 0x800010b6: sd zero,16(s0)
    .word 0x00043c23  # 0x800010ba: sd zero,24(s0)
    .word 0x02043023  # 0x800010be: sd zero,32(s0)
    .word 0x0ff0000f  # 0x800010c2: fence
    .word 0xfff6e2b7  # 0x800010c6: lui t0,0xfff6e
    .word 0x5d52829b  # 0x800010ca: addiw t0,t0,1493 # 0xfffffffffff6e5d5
    .half 0x02b2  # 0x800010ce: slli t0,t0,0xc
    .word 0xc3b28293  # 0x800010d0: addi t0,t0,-965
    .half 0x02b6  # 0x800010d4: slli t0,t0,0xd
    .word 0x54328293  # 0x800010d6: addi t0,t0,1347
    .half 0x02b2  # 0x800010da: slli t0,t0,0xc
    .word 0x21028293  # 0x800010dc: addi t0,t0,528
    .word 0x00543623  # 0x800010e0: sd t0,12(s0)
    .word 0x01042303  # 0x800010e4: lw t1,16(s0)
    .word 0xfedcc3b7  # 0x800010e8: lui t2,0xfedcc
    .word 0xa983839b  # 0x800010ec: addiw t2,t2,-1384 # 0xfffffffffedcba98
    .word 0x0e731863  # 0x800010f0: bne t1,t2,0x800011e0
    .half 0x4b11  # 0x800010f4: li s6,4
    .word 0x00043023  # 0x800010f6: sd zero,0(s0)
    .word 0x00043423  # 0x800010fa: sd zero,8(s0)
    .word 0x00043823  # 0x800010fe: sd zero,16(s0)
    .word 0x00043c23  # 0x80001102: sd zero,24(s0)
    .word 0x0ff0000f  # 0x80001106: fence
    .word 0xfeaab2b7  # 0x8000110a: lui t0,0xfeaab
    .word 0xaef2829b  # 0x8000110e: addiw t0,t0,-1297 # 0xfffffffffeaaaaef
    .half 0x02b2  # 0x80001112: slli t0,t0,0xc
    .word 0xef328293  # 0x80001114: addi t0,t0,-269
    .half 0x02b6  # 0x80001118: slli t0,t0,0xd
    .word 0x66728293  # 0x8000111a: addi t0,t0,1639
    .half 0x02b6  # 0x8000111e: slli t0,t0,0xd
    .word 0xddd28293  # 0x80001120: addi t0,t0,-547
    .word 0x00543623  # 0x80001124: sd t0,12(s0)
    .word 0x01441303  # 0x80001128: lh t1,20(s0)
    .word 0x0a031a63  # 0x8000112c: bnez t1,0x800011e0
    .half 0x4b15  # 0x80001130: li s6,5
    .word 0x00043023  # 0x80001132: sd zero,0(s0)
    .word 0x00043423  # 0x80001136: sd zero,8(s0)
    .word 0x00043823  # 0x8000113a: sd zero,16(s0)
    .word 0x00043c23  # 0x8000113e: sd zero,24(s0)
    .word 0x0ff0000f  # 0x80001142: fence
    .word 0x004442b7  # 0x80001146: lui t0,0x444
    .word 0x4892829b  # 0x8000114a: addiw t0,t0,1161 # 0x444489
    .half 0x02b2  # 0x8000114e: slli t0,t0,0xc
    .word 0x88d28293  # 0x80001150: addi t0,t0,-1907
    .half 0x02b2  # 0x80001154: slli t0,t0,0xc
    .word 0xccd28293  # 0x80001156: addi t0,t0,-819
    .half 0x02ba  # 0x8000115a: slli t0,t0,0xe
    .word 0x44428293  # 0x8000115c: addi t0,t0,1092
    .word 0x00543623  # 0x80001160: sd t0,12(s0)
    .word 0x01440303  # 0x80001164: lb t1,20(s0)
    .word 0x06031c63  # 0x80001168: bnez t1,0x800011e0
    .half 0x4b19  # 0x8000116c: li s6,6
    .half 0x4481  # 0x8000116e: li s1,0
    .word 0x12c00913  # 0x80001170: li s2,300
    .word 0xffef52b7  # 0x80001174: lui t0,0xffef5
    .word 0x6df2829b  # 0x80001178: addiw t0,t0,1759 # 0xffffffffffef56df
    .half 0x02b2  # 0x8000117c: slli t0,t0,0xc
    .word 0x77f28293  # 0x8000117e: addi t0,t0,1919
    .half 0x02be  # 0x80001182: slli t0,t0,0xf
    .word 0xab728293  # 0x80001184: addi t0,t0,-1353
    .half 0x02ba  # 0x80001188: slli t0,t0,0xe
    .word 0xeef28293  # 0x8000118a: addi t0,t0,-273
    .word 0x00543623  # 0x8000118e: sd t0,12(s0)
    .word 0x01442303  # 0x80001192: lw t1,20(s0)
    .word 0x04031563  # 0x80001196: bnez t1,0x800011e0
    .half 0x0485  # 0x8000119a: addi s1,s1,1
    .word 0xfd24cce3  # 0x8000119c: blt s1,s2,0x80001174
    .half 0x4b1d  # 0x800011a0: li s6,7
    .word 0x00043023  # 0x800011a2: sd zero,0(s0)
    .word 0x00043423  # 0x800011a6: sd zero,8(s0)
    .word 0x00043823  # 0x800011aa: sd zero,16(s0)
    .word 0x00043c23  # 0x800011ae: sd zero,24(s0)
    .word 0x02043023  # 0x800011b2: sd zero,32(s0)
    .word 0x0ff0000f  # 0x800011b6: fence
    .word 0xffcb02b7  # 0x800011ba: lui t0,0xffcb0
    .word 0xecb2829b  # 0x800011be: addiw t0,t0,-309 # 0xffffffffffcafecb
    .half 0x02c2  # 0x800011c2: slli t0,t0,0x10
    .word 0xecb28293  # 0x800011c4: addi t0,t0,-309
    .half 0x02b2  # 0x800011c8: slli t0,t0,0xc
    .half 0x12b5  # 0x800011ca: addi t0,t0,-19
    .half 0x02b2  # 0x800011cc: slli t0,t0,0xc
    .word 0xafe28293  # 0x800011ce: addi t0,t0,-1282
    .word 0x00543623  # 0x800011d2: sd t0,12(s0)
    .word 0x01c42303  # 0x800011d6: lw t1,28(s0)
    .word 0x00031363  # 0x800011da: bnez t1,0x800011e0
    .half 0xa005  # 0x800011de: j 0x800011fe
    .half 0x6e39  # 0x800011e0: lui t3,0xe
    .word 0xeade0e1b  # 0x800011e2: addiw t3,t3,-339 # 0xdead
    .half 0x0e42  # 0x800011e6: slli t3,t3,0x10
    .half 0x0e11  # 0x800011e8: addi t3,t3,4
    .word 0x01c43023  # 0x800011ea: sd t3,0(s0)
    .word 0x01643423  # 0x800011ee: sd s6,8(s0)
    .zero 12  # 0x800011f2..0x800011fd zero padding
    .half 0xa001  # 0x800011fe: j 0x800011fe
    .zero 2  # 0x80001200..0x80001201 trailing zero bytes

.option pop
