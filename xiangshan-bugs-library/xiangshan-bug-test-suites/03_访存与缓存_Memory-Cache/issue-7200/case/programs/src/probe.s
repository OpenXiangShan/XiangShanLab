/*
 * Rebuildable assembly reconstructed from the attached prebuilt probe.elf / probe.bin.
 * Every loadable instruction/data byte is emitted as .word/.byte directives
 * (no .incbin); section VMAs, sizes, and layout match the original image.
 * Original build: riscv64-unknown-elf-gcc (GCC 10.2.0) via original v3_repro/build.sh.
 */
.section .text.entry, "ax", @progbits
.globl _start
.type _start, @function
_start:
    .word 0x0001b117    # 80000000: auipc	sp,0x1b
    .word 0x04010113    # 80000004: addi	sp,sp,64 # 8001b040 <_image_end>
    .word 0xff010113    # 80000008: addi	sp,sp,-16
    .word 0x00002297    # 8000000c: auipc	t0,0x2
    .word 0xff428293    # 80000010: addi	t0,t0,-12 # 80002000 <platform_guest_bulk_context>
    .word 0x0000b317    # 80000014: auipc	t1,0xb
    .word 0x02c30313    # 80000018: addi	t1,t1,44 # 8000b040 <_bss_end>
    .word 0x00628863    # 8000001c: beq	t0,t1,8000002c <_start+0x2c>
    .word 0x0002b023    # 80000020: sd	zero,0(t0)
    .word 0x00828293    # 80000024: addi	t0,t0,8
    .word 0xff5ff06f    # 80000028: j	8000001c <_start+0x1c>
    .word 0x00001097    # 8000002c: auipc	ra,0x1
    .word 0x3b0080e7    # 80000030: jalr	944(ra) # 800013dc <main>
    .word 0x00050293    # 80000034: mv	t0,a0
    .word 0x00028513    # 80000038: mv	a0,t0
    .word 0x0005006b    # 8000003c: .insn	4, 0x0005006b
    .word 0x0000006f    # 80000040: j	80000040 <_start+0x40>
.size _start, .-_start

.section .text, "ax", @progbits
    .word 0xee010113    # 80000044: addi	sp,sp,-288
    .word 0x00113023    # 80000048: sd	ra,0(sp)
    .word 0x02513023    # 8000004c: sd	t0,32(sp)
    .word 0x02613423    # 80000050: sd	t1,40(sp)
    .word 0x02713823    # 80000054: sd	t2,48(sp)
    .word 0x12010293    # 80000058: addi	t0,sp,288
    .word 0x00513423    # 8000005c: sd	t0,8(sp)
    .word 0x00313823    # 80000060: sd	gp,16(sp)
    .word 0x00413c23    # 80000064: sd	tp,24(sp)
    .word 0x02813c23    # 80000068: sd	s0,56(sp)
    .word 0x04913023    # 8000006c: sd	s1,64(sp)
    .word 0x04a13423    # 80000070: sd	a0,72(sp)
    .word 0x04b13823    # 80000074: sd	a1,80(sp)
    .word 0x04c13c23    # 80000078: sd	a2,88(sp)
    .word 0x06d13023    # 8000007c: sd	a3,96(sp)
    .word 0x06e13423    # 80000080: sd	a4,104(sp)
    .word 0x06f13823    # 80000084: sd	a5,112(sp)
    .word 0x07013c23    # 80000088: sd	a6,120(sp)
    .word 0x09113023    # 8000008c: sd	a7,128(sp)
    .word 0x09213423    # 80000090: sd	s2,136(sp)
    .word 0x09313823    # 80000094: sd	s3,144(sp)
    .word 0x09413c23    # 80000098: sd	s4,152(sp)
    .word 0x0b513023    # 8000009c: sd	s5,160(sp)
    .word 0x0b613423    # 800000a0: sd	s6,168(sp)
    .word 0x0b713823    # 800000a4: sd	s7,176(sp)
    .word 0x0b813c23    # 800000a8: sd	s8,184(sp)
    .word 0x0d913023    # 800000ac: sd	s9,192(sp)
    .word 0x0da13423    # 800000b0: sd	s10,200(sp)
    .word 0x0db13823    # 800000b4: sd	s11,208(sp)
    .word 0x0dc13c23    # 800000b8: sd	t3,216(sp)
    .word 0x0fd13023    # 800000bc: sd	t4,224(sp)
    .word 0x0fe13423    # 800000c0: sd	t5,232(sp)
    .word 0x0ff13823    # 800000c4: sd	t6,240(sp)
    .word 0x342022f3    # 800000c8: csrr	t0,mcause
    .word 0x0e513c23    # 800000cc: sd	t0,248(sp)
    .word 0x341022f3    # 800000d0: csrr	t0,mepc
    .word 0x10513023    # 800000d4: sd	t0,256(sp)
    .word 0x343022f3    # 800000d8: csrr	t0,mtval
    .word 0x10513423    # 800000dc: sd	t0,264(sp)
    .word 0x300022f3    # 800000e0: csrr	t0,mstatus
    .word 0x10513823    # 800000e4: sd	t0,272(sp)
    .word 0x00010513    # 800000e8: mv	a0,sp
    .word 0x00000097    # 800000ec: auipc	ra,0x0
    .word 0x454080e7    # 800000f0: jalr	1108(ra) # 80000540 <platform_trap_dispatch>
    .word 0x00013083    # 800000f4: ld	ra,0(sp)
    .word 0x01013183    # 800000f8: ld	gp,16(sp)
    .word 0x01813203    # 800000fc: ld	tp,24(sp)
    .word 0x02013283    # 80000100: ld	t0,32(sp)
    .word 0x02813303    # 80000104: ld	t1,40(sp)
    .word 0x03013383    # 80000108: ld	t2,48(sp)
    .word 0x03813403    # 8000010c: ld	s0,56(sp)
    .word 0x04013483    # 80000110: ld	s1,64(sp)
    .word 0x04813503    # 80000114: ld	a0,72(sp)
    .word 0x05013583    # 80000118: ld	a1,80(sp)
    .word 0x05813603    # 8000011c: ld	a2,88(sp)
    .word 0x06013683    # 80000120: ld	a3,96(sp)
    .word 0x06813703    # 80000124: ld	a4,104(sp)
    .word 0x07013783    # 80000128: ld	a5,112(sp)
    .word 0x07813803    # 8000012c: ld	a6,120(sp)
    .word 0x08013883    # 80000130: ld	a7,128(sp)
    .word 0x08813903    # 80000134: ld	s2,136(sp)
    .word 0x09013983    # 80000138: ld	s3,144(sp)
    .word 0x09813a03    # 8000013c: ld	s4,152(sp)
    .word 0x0a013a83    # 80000140: ld	s5,160(sp)
    .word 0x0a813b03    # 80000144: ld	s6,168(sp)
    .word 0x0b013b83    # 80000148: ld	s7,176(sp)
    .word 0x0b813c03    # 8000014c: ld	s8,184(sp)
    .word 0x0c013c83    # 80000150: ld	s9,192(sp)
    .word 0x0c813d03    # 80000154: ld	s10,200(sp)
    .word 0x0d013d83    # 80000158: ld	s11,208(sp)
    .word 0x0d813e03    # 8000015c: ld	t3,216(sp)
    .word 0x0e013e83    # 80000160: ld	t4,224(sp)
    .word 0x0e813f03    # 80000164: ld	t5,232(sp)
    .word 0x0f013f83    # 80000168: ld	t6,240(sp)
    .word 0x00813103    # 8000016c: ld	sp,8(sp)
    .word 0x30200073    # 80000170: mret
    .word 0x406007b7    # 80000174: lui	a5,0x40600
    .word 0x00300713    # 80000178: li	a4,3
    .word 0x00e78623    # 8000017c: sb	a4,12(a5) # 4060000c <_start-0x3f9ffff4>
    .word 0x00008067    # 80000180: ret
    .word 0x00054683    # 80000184: lbu	a3,0(a0)
    .word 0x02068863    # 80000188: beqz	a3,800001b8 <platform_puts+0x34>
    .word 0x00a00613    # 8000018c: li	a2,10
    .word 0x40600737    # 80000190: lui	a4,0x40600
    .word 0x00d00593    # 80000194: li	a1,13
    .word 0x00150513    # 80000198: addi	a0,a0,1
    .word 0x02c68063    # 8000019c: beq	a3,a2,800001bc <platform_puts+0x38>
    .word 0x00874783    # 800001a0: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 800001a4: andi	a5,a5,8
    .word 0xfe079ce3    # 800001a8: bnez	a5,800001a0 <platform_puts+0x1c>
    .word 0x00d70223    # 800001ac: sb	a3,4(a4)
    .word 0x00054683    # 800001b0: lbu	a3,0(a0)
    .word 0xfe0692e3    # 800001b4: bnez	a3,80000198 <platform_puts+0x14>
    .word 0x00008067    # 800001b8: ret
    .word 0x00874783    # 800001bc: lbu	a5,8(a4)
    .word 0x0087f793    # 800001c0: andi	a5,a5,8
    .word 0xfe079ce3    # 800001c4: bnez	a5,800001bc <platform_puts+0x38>
    .word 0x00b70223    # 800001c8: sb	a1,4(a4)
    .word 0xfd5ff06f    # 800001cc: j	800001a0 <platform_puts+0x1c>
    .word 0x03c00693    # 800001d0: li	a3,60
    .word 0x00d557b3    # 800001d4: srl	a5,a0,a3
    .word 0x00001817    # 800001d8: auipc	a6,0x1
    .word 0x62880813    # 800001dc: addi	a6,a6,1576 # 80001800 <digits.0>
    .word 0x00f7f793    # 800001e0: andi	a5,a5,15
    .word 0x00f807b3    # 800001e4: add	a5,a6,a5
    .word 0x0007c603    # 800001e8: lbu	a2,0(a5)
    .word 0x00a00593    # 800001ec: li	a1,10
    .word 0x40600737    # 800001f0: lui	a4,0x40600
    .word 0x00d00893    # 800001f4: li	a7,13
    .word 0x02b60863    # 800001f8: beq	a2,a1,80000228 <platform_put_hex+0x58>
    .word 0x00874783    # 800001fc: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 80000200: andi	a5,a5,8
    .word 0xfe079ce3    # 80000204: bnez	a5,800001fc <platform_put_hex+0x2c>
    .word 0x00c70223    # 80000208: sb	a2,4(a4)
    .word 0x02068863    # 8000020c: beqz	a3,8000023c <platform_put_hex+0x6c>
    .word 0xffc6869b    # 80000210: addiw	a3,a3,-4
    .word 0x00d557b3    # 80000214: srl	a5,a0,a3
    .word 0x00f7f793    # 80000218: andi	a5,a5,15
    .word 0x00f807b3    # 8000021c: add	a5,a6,a5
    .word 0x0007c603    # 80000220: lbu	a2,0(a5)
    .word 0xfcb61ce3    # 80000224: bne	a2,a1,800001fc <platform_put_hex+0x2c>
    .word 0x00874783    # 80000228: lbu	a5,8(a4)
    .word 0x0087f793    # 8000022c: andi	a5,a5,8
    .word 0xfe079ce3    # 80000230: bnez	a5,80000228 <platform_put_hex+0x58>
    .word 0x01170223    # 80000234: sb	a7,4(a4)
    .word 0xfc5ff06f    # 80000238: j	800001fc <platform_put_hex+0x2c>
    .word 0x00008067    # 8000023c: ret
    .word 0xff010113    # 80000240: addi	sp,sp,-16
    .word 0x00113423    # 80000244: sd	ra,8(sp)
    .word 0x00054683    # 80000248: lbu	a3,0(a0)
    .word 0x00050613    # 8000024c: mv	a2,a0
    .word 0x00058513    # 80000250: mv	a0,a1
    .word 0x02068863    # 80000254: beqz	a3,80000284 <platform_put_label_hex+0x44>
    .word 0x00a00813    # 80000258: li	a6,10
    .word 0x40600737    # 8000025c: lui	a4,0x40600
    .word 0x00d00593    # 80000260: li	a1,13
    .word 0x00160613    # 80000264: addi	a2,a2,1
    .word 0x07068063    # 80000268: beq	a3,a6,800002c8 <platform_put_label_hex+0x88>
    .word 0x00874783    # 8000026c: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 80000270: andi	a5,a5,8
    .word 0xfe079ce3    # 80000274: bnez	a5,8000026c <platform_put_label_hex+0x2c>
    .word 0x00d70223    # 80000278: sb	a3,4(a4)
    .word 0x00064683    # 8000027c: lbu	a3,0(a2)
    .word 0xfe0692e3    # 80000280: bnez	a3,80000264 <platform_put_label_hex+0x24>
    .word 0x00000097    # 80000284: auipc	ra,0x0
    .word 0xf4c080e7    # 80000288: jalr	-180(ra) # 800001d0 <platform_put_hex>
    .word 0x40600737    # 8000028c: lui	a4,0x40600
    .word 0x00874783    # 80000290: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 80000294: andi	a5,a5,8
    .word 0xfe079ce3    # 80000298: bnez	a5,80000290 <platform_put_label_hex+0x50>
    .word 0x00d00793    # 8000029c: li	a5,13
    .word 0x00f70223    # 800002a0: sb	a5,4(a4)
    .word 0x40600737    # 800002a4: lui	a4,0x40600
    .word 0x00874783    # 800002a8: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 800002ac: andi	a5,a5,8
    .word 0xfe079ce3    # 800002b0: bnez	a5,800002a8 <platform_put_label_hex+0x68>
    .word 0x00a00793    # 800002b4: li	a5,10
    .word 0x00f70223    # 800002b8: sb	a5,4(a4)
    .word 0x00813083    # 800002bc: ld	ra,8(sp)
    .word 0x01010113    # 800002c0: addi	sp,sp,16
    .word 0x00008067    # 800002c4: ret
    .word 0x00874783    # 800002c8: lbu	a5,8(a4)
    .word 0x0087f793    # 800002cc: andi	a5,a5,8
    .word 0xfe079ce3    # 800002d0: bnez	a5,800002c8 <platform_put_label_hex+0x88>
    .word 0x00b70223    # 800002d4: sb	a1,4(a4)
    .word 0xf95ff06f    # 800002d8: j	8000026c <platform_put_label_hex+0x2c>
    .word 0x00050513    # 800002dc: mv	a0,a0
    .word 0x0005006b    # 800002e0: .insn	4, 0x0005006b
    .word 0x0000006f    # 800002e4: j	800002e4 <platform_halt+0x8>
    .word 0x04f00693    # 800002e8: li	a3,79
    .word 0x00001617    # 800002ec: auipc	a2,0x1
    .word 0x50d60613    # 800002f0: addi	a2,a2,1293 # 800017f9 <sfence_vma_allx+0x9>
    .word 0x40600737    # 800002f4: lui	a4,0x40600
    .word 0x00a00593    # 800002f8: li	a1,10
    .word 0x00d00813    # 800002fc: li	a6,13
    .word 0x00874783    # 80000300: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 80000304: andi	a5,a5,8
    .word 0xfe079ce3    # 80000308: bnez	a5,80000300 <obs_begin+0x18>
    .word 0x00d70223    # 8000030c: sb	a3,4(a4)
    .word 0x00064683    # 80000310: lbu	a3,0(a2)
    .word 0x02068063    # 80000314: beqz	a3,80000334 <obs_begin+0x4c>
    .word 0x00160613    # 80000318: addi	a2,a2,1
    .word 0xfeb692e3    # 8000031c: bne	a3,a1,80000300 <obs_begin+0x18>
    .word 0x00874783    # 80000320: lbu	a5,8(a4)
    .word 0x0087f793    # 80000324: andi	a5,a5,8
    .word 0xfe079ce3    # 80000328: bnez	a5,80000320 <obs_begin+0x38>
    .word 0x01070223    # 8000032c: sb	a6,4(a4)
    .word 0xfd1ff06f    # 80000330: j	80000300 <obs_begin+0x18>
    .word 0x00054683    # 80000334: lbu	a3,0(a0)
    .word 0x02068863    # 80000338: beqz	a3,80000368 <obs_begin+0x80>
    .word 0x00a00613    # 8000033c: li	a2,10
    .word 0x40600737    # 80000340: lui	a4,0x40600
    .word 0x00d00593    # 80000344: li	a1,13
    .word 0x00150513    # 80000348: addi	a0,a0,1
    .word 0x02c68063    # 8000034c: beq	a3,a2,8000036c <obs_begin+0x84>
    .word 0x00874783    # 80000350: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 80000354: andi	a5,a5,8
    .word 0xfe079ce3    # 80000358: bnez	a5,80000350 <obs_begin+0x68>
    .word 0x00d70223    # 8000035c: sb	a3,4(a4)
    .word 0x00054683    # 80000360: lbu	a3,0(a0)
    .word 0xfe0692e3    # 80000364: bnez	a3,80000348 <obs_begin+0x60>
    .word 0x00008067    # 80000368: ret
    .word 0x00874783    # 8000036c: lbu	a5,8(a4)
    .word 0x0087f793    # 80000370: andi	a5,a5,8
    .word 0xfe079ce3    # 80000374: bnez	a5,8000036c <obs_begin+0x84>
    .word 0x00b70223    # 80000378: sb	a1,4(a4)
    .word 0xfd5ff06f    # 8000037c: j	80000350 <obs_begin+0x68>
    .word 0x00050613    # 80000380: mv	a2,a0
    .word 0x40600737    # 80000384: lui	a4,0x40600
    .word 0x00058513    # 80000388: mv	a0,a1
    .word 0x00874783    # 8000038c: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 80000390: andi	a5,a5,8
    .word 0xfe079ce3    # 80000394: bnez	a5,8000038c <obs_kv+0xc>
    .word 0x02000793    # 80000398: li	a5,32
    .word 0x00f70223    # 8000039c: sb	a5,4(a4)
    .word 0x00064683    # 800003a0: lbu	a3,0(a2)
    .word 0x02068863    # 800003a4: beqz	a3,800003d4 <obs_kv+0x54>
    .word 0x00a00813    # 800003a8: li	a6,10
    .word 0x40600737    # 800003ac: lui	a4,0x40600
    .word 0x00d00593    # 800003b0: li	a1,13
    .word 0x00160613    # 800003b4: addi	a2,a2,1
    .word 0x07068463    # 800003b8: beq	a3,a6,80000420 <obs_kv+0xa0>
    .word 0x00874783    # 800003bc: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 800003c0: andi	a5,a5,8
    .word 0xfe079ce3    # 800003c4: bnez	a5,800003bc <obs_kv+0x3c>
    .word 0x00d70223    # 800003c8: sb	a3,4(a4)
    .word 0x00064683    # 800003cc: lbu	a3,0(a2)
    .word 0xfe0692e3    # 800003d0: bnez	a3,800003b4 <obs_kv+0x34>
    .word 0x03d00693    # 800003d4: li	a3,61
    .word 0x00001617    # 800003d8: auipc	a2,0x1
    .word 0x57160613    # 800003dc: addi	a2,a2,1393 # 80001949 <digits.0+0x149>
    .word 0x40600737    # 800003e0: lui	a4,0x40600
    .word 0x00a00813    # 800003e4: li	a6,10
    .word 0x00d00593    # 800003e8: li	a1,13
    .word 0x00874783    # 800003ec: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 800003f0: andi	a5,a5,8
    .word 0xfe079ce3    # 800003f4: bnez	a5,800003ec <obs_kv+0x6c>
    .word 0x00d70223    # 800003f8: sb	a3,4(a4)
    .word 0x00064683    # 800003fc: lbu	a3,0(a2)
    .word 0x02068a63    # 80000400: beqz	a3,80000434 <obs_kv+0xb4>
    .word 0x00160613    # 80000404: addi	a2,a2,1
    .word 0xff0692e3    # 80000408: bne	a3,a6,800003ec <obs_kv+0x6c>
    .word 0x00874783    # 8000040c: lbu	a5,8(a4)
    .word 0x0087f793    # 80000410: andi	a5,a5,8
    .word 0xfe079ce3    # 80000414: bnez	a5,8000040c <obs_kv+0x8c>
    .word 0x00b70223    # 80000418: sb	a1,4(a4)
    .word 0xfd1ff06f    # 8000041c: j	800003ec <obs_kv+0x6c>
    .word 0x00874783    # 80000420: lbu	a5,8(a4)
    .word 0x0087f793    # 80000424: andi	a5,a5,8
    .word 0xfe079ce3    # 80000428: bnez	a5,80000420 <obs_kv+0xa0>
    .word 0x00b70223    # 8000042c: sb	a1,4(a4)
    .word 0xf8dff06f    # 80000430: j	800003bc <obs_kv+0x3c>
    .word 0x00000317    # 80000434: auipc	t1,0x0
    .word 0xd9c30067    # 80000438: jr	-612(t1) # 800001d0 <platform_put_hex>
    .word 0x40600737    # 8000043c: lui	a4,0x40600
    .word 0x00874783    # 80000440: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 80000444: andi	a5,a5,8
    .word 0xfe079ce3    # 80000448: bnez	a5,80000440 <obs_end+0x4>
    .word 0x00d00793    # 8000044c: li	a5,13
    .word 0x00f70223    # 80000450: sb	a5,4(a4)
    .word 0x40600737    # 80000454: lui	a4,0x40600
    .word 0x00874783    # 80000458: lbu	a5,8(a4) # 40600008 <_start-0x3f9ffff8>
    .word 0x0087f793    # 8000045c: andi	a5,a5,8
    .word 0xfe079ce3    # 80000460: bnez	a5,80000458 <obs_end+0x1c>
    .word 0x00a00793    # 80000464: li	a5,10
    .word 0x00f70223    # 80000468: sb	a5,4(a4)
    .word 0x00008067    # 8000046c: ret
    .word 0x00000797    # 80000470: auipc	a5,0x0
    .word 0xbd478793    # 80000474: addi	a5,a5,-1068 # 80000044 <trap_entry>
    .word 0x30579073    # 80000478: csrw	mtvec,a5
    .word 0x00008067    # 8000047c: ret
    .word 0xfe010113    # 80000480: addi	sp,sp,-32
    .word 0x00813823    # 80000484: sd	s0,16(sp)
    .word 0x00050413    # 80000488: mv	s0,a0
    .word 0x01213023    # 8000048c: sd	s2,0(sp)
    .word 0x00001517    # 80000490: auipc	a0,0x1
    .word 0x38850513    # 80000494: addi	a0,a0,904 # 80001818 <digits.0+0x18>
    .word 0x00058913    # 80000498: mv	s2,a1
    .word 0x00040593    # 8000049c: mv	a1,s0
    .word 0x00113c23    # 800004a0: sd	ra,24(sp)
    .word 0x00913423    # 800004a4: sd	s1,8(sp)
    .word 0x00060493    # 800004a8: mv	s1,a2
    .word 0x00000097    # 800004ac: auipc	ra,0x0
    .word 0xd94080e7    # 800004b0: jalr	-620(ra) # 80000240 <platform_put_label_hex>
    .word 0x00090593    # 800004b4: mv	a1,s2
    .word 0x00001517    # 800004b8: auipc	a0,0x1
    .word 0x37050513    # 800004bc: addi	a0,a0,880 # 80001828 <digits.0+0x28>
    .word 0x00000097    # 800004c0: auipc	ra,0x0
    .word 0xd80080e7    # 800004c4: jalr	-640(ra) # 80000240 <platform_put_label_hex>
    .word 0x00048593    # 800004c8: mv	a1,s1
    .word 0x00001517    # 800004cc: auipc	a0,0x1
    .word 0x36c50513    # 800004d0: addi	a0,a0,876 # 80001838 <digits.0+0x38>
    .word 0x00000097    # 800004d4: auipc	ra,0x0
    .word 0xd6c080e7    # 800004d8: jalr	-660(ra) # 80000240 <platform_put_label_hex>
    .word 0x00001797    # 800004dc: auipc	a5,0x1
    .word 0x6e47b783    # 800004e0: ld	a5,1764(a5) # 80001bc0 <expected_trap_cause>
    .word 0x02879063    # 800004e4: bne	a5,s0,80000504 <platform_trap_report+0x84>
    .word 0x0000b617    # 800004e8: auipc	a2,0xb
    .word 0xb1863603    # 800004ec: ld	a2,-1256(a2) # 8000b000 <expected_trap_tval>
    .word 0x00c4c4b3    # 800004f0: xor	s1,s1,a2
    .word 0x0000b617    # 800004f4: auipc	a2,0xb
    .word 0xb1463603    # 800004f8: ld	a2,-1260(a2) # 8000b008 <expected_trap_tval_mask>
    .word 0x00c4f4b3    # 800004fc: and	s1,s1,a2
    .word 0x02048263    # 80000500: beqz	s1,80000524 <platform_trap_report+0xa4>
    .word 0x00001517    # 80000504: auipc	a0,0x1
    .word 0x35c50513    # 80000508: addi	a0,a0,860 # 80001860 <digits.0+0x60>
    .word 0x00000097    # 8000050c: auipc	ra,0x0
    .word 0xc78080e7    # 80000510: jalr	-904(ra) # 80000184 <platform_puts>
    .word 0x0ff47513    # 80000514: zext.b	a0,s0
    .word 0x08056513    # 80000518: ori	a0,a0,128
    .word 0x00000097    # 8000051c: auipc	ra,0x0
    .word 0xdc0080e7    # 80000520: jalr	-576(ra) # 800002dc <platform_halt>
    .word 0x00001517    # 80000524: auipc	a0,0x1
    .word 0x32450513    # 80000528: addi	a0,a0,804 # 80001848 <digits.0+0x48>
    .word 0x00000097    # 8000052c: auipc	ra,0x0
    .word 0xc58080e7    # 80000530: jalr	-936(ra) # 80000184 <platform_puts>
    .word 0x00000513    # 80000534: li	a0,0
    .word 0x00000097    # 80000538: auipc	ra,0x0
    .word 0xda4080e7    # 8000053c: jalr	-604(ra) # 800002dc <platform_halt>
    .word 0x0000b797    # 80000540: auipc	a5,0xb
    .word 0xad07b783    # 80000544: ld	a5,-1328(a5) # 8000b010 <platform_trap_canary_armed>
    .word 0x0f853e03    # 80000548: ld	t3,248(a0)
    .word 0x10053583    # 8000054c: ld	a1,256(a0)
    .word 0x10853603    # 80000550: ld	a2,264(a0)
    .word 0x0a079263    # 80000554: bnez	a5,800005f8 <platform_trap_dispatch+0xb8>
    .word 0x00002697    # 80000558: auipc	a3,0x2
    .word 0xaa868693    # 8000055c: addi	a3,a3,-1368 # 80002000 <platform_guest_bulk_context>
    .word 0x0006b703    # 80000560: ld	a4,0(a3)
    .word 0xff010113    # 80000564: addi	sp,sp,-16
    .word 0x00113423    # 80000568: sd	ra,8(sp)
    .word 0x00813023    # 8000056c: sd	s0,0(sp)
    .word 0x0c071663    # 80000570: bnez	a4,8000063c <platform_trap_dispatch+0xfc>
    .word 0x0000b797    # 80000574: auipc	a5,0xb
    .word 0xac47b783    # 80000578: ld	a5,-1340(a5) # 8000b038 <platform_guest_active_result>
    .word 0x2e078a63    # 8000057c: beqz	a5,80000870 <platform_trap_dispatch+0x330>
    .word 0x11053883    # 80000580: ld	a7,272(a0)
    .word 0x04853803    # 80000584: ld	a6,72(a0)
    .word 0x08053683    # 80000588: ld	a3,128(a0)
    .word 0x02c7b423    # 8000058c: sd	a2,40(a5)
    .word 0x01c7bc23    # 80000590: sd	t3,24(a5)
    .word 0x02b7b023    # 80000594: sd	a1,32(a5)
    .word 0x0317b823    # 80000598: sd	a7,48(a5)
    .word 0x0107b823    # 8000059c: sd	a6,16(a5)
    .word 0x02d7bc23    # 800005a0: sd	a3,56(a5)
    .word 0x00001617    # 800005a4: auipc	a2,0x1
    .word 0x5f463603    # 800005a8: ld	a2,1524(a2) # 80001b98 <digits.0+0x398>
    .word 0x08c68263    # 800005ac: beq	a3,a2,80000630 <platform_trap_dispatch+0xf0>
    .word 0x00e7b423    # 800005b0: sd	a4,8(a5)
    .word 0x0000b797    # 800005b4: auipc	a5,0xb
    .word 0xa807b223    # 800005b8: sd	zero,-1404(a5) # 8000b038 <platform_guest_active_result>
    .word 0x00000797    # 800005bc: auipc	a5,0x0
    .word 0x56c78793    # 800005c0: addi	a5,a5,1388 # 80000b28 <platform_guest_resume>
    .word 0x34179073    # 800005c4: csrw	mepc,a5
    .word 0x300027f3    # 800005c8: csrr	a5,mstatus
    .word 0x00001717    # 800005cc: auipc	a4,0x1
    .word 0x5d473703    # 800005d0: ld	a4,1492(a4) # 80001ba0 <digits.0+0x3a0>
    .word 0x00e7f7b3    # 800005d4: and	a5,a5,a4
    .word 0x00002737    # 800005d8: lui	a4,0x2
    .word 0x80070713    # 800005dc: addi	a4,a4,-2048 # 1800 <_start-0x7fffe800>
    .word 0x00e7e7b3    # 800005e0: or	a5,a5,a4
    .word 0x30079073    # 800005e4: csrw	mstatus,a5
    .word 0x00813083    # 800005e8: ld	ra,8(sp)
    .word 0x00013403    # 800005ec: ld	s0,0(sp)
    .word 0x01010113    # 800005f0: addi	sp,sp,16
    .word 0x00008067    # 800005f4: ret
    .word 0x0000b797    # 800005f8: auipc	a5,0xb
    .word 0xa007bc23    # 800005fc: sd	zero,-1512(a5) # 8000b010 <platform_trap_canary_armed>
    .word 0x00100793    # 80000600: li	a5,1
    .word 0x0000b717    # 80000604: auipc	a4,0xb
    .word 0xa0f73e23    # 80000608: sd	a5,-1508(a4) # 8000b020 <platform_trap_canary_hit>
    .word 0x0000b797    # 8000060c: auipc	a5,0xb
    .word 0xa1c7b623    # 80000610: sd	t3,-1524(a5) # 8000b018 <platform_trap_canary_cause>
    .word 0x0000b797    # 80000614: auipc	a5,0xb
    .word 0xa0b7ba23    # 80000618: sd	a1,-1516(a5) # 8000b028 <platform_trap_canary_mepc>
    .word 0x0000b797    # 8000061c: auipc	a5,0xb
    .word 0xa0c7ba23    # 80000620: sd	a2,-1516(a5) # 8000b030 <platform_trap_canary_mtval>
    .word 0x00458593    # 80000624: addi	a1,a1,4
    .word 0x34159073    # 80000628: csrw	mepc,a1
    .word 0x00008067    # 8000062c: ret
    .word 0xff8e0713    # 80000630: addi	a4,t3,-8
    .word 0x00373713    # 80000634: sltiu	a4,a4,3
    .word 0xf79ff06f    # 80000638: j	800005b0 <platform_trap_dispatch+0x70>
    .word 0x0406be83    # 8000063c: ld	t4,64(a3)
    .word 0x03853883    # 80000640: ld	a7,56(a0)
    .word 0x0386b303    # 80000644: ld	t1,56(a3)
    .word 0x0306b703    # 80000648: ld	a4,48(a3)
    .word 0x00030813    # 8000064c: mv	a6,t1
    .word 0x16688663    # 80000650: beq	a7,t1,800007bc <platform_trap_dispatch+0x27c>
    .word 0x0306b883    # 80000654: ld	a7,48(a3)
    .word 0x00200893    # 80000658: li	a7,2
    .word 0x11053f83    # 8000065c: ld	t6,272(a0)
    .word 0x0086b403    # 80000660: ld	s0,8(a3)
    .word 0x027fdf13    # 80000664: srli	t5,t6,0x27
    .word 0x001f7f13    # 80000668: andi	t5,t5,1
    .word 0x000f0863    # 8000066c: beqz	t5,8000067c <platform_trap_dispatch+0x13c>
    .word 0x00bfdf13    # 80000670: srli	t5,t6,0xb
    .word 0x003f7f13    # 80000674: andi	t5,t5,3
    .word 0x01e40463    # 80000678: beq	s0,t5,80000680 <platform_trap_dispatch+0x140>
    .word 0x0408e893    # 8000067c: ori	a7,a7,64
    .word 0x000e5463    # 80000680: bgez	t3,80000688 <platform_trap_dispatch+0x148>
    .word 0x2008e893    # 80000684: ori	a7,a7,512
    .word 0x08053383    # 80000688: ld	t2,128(a0)
    .word 0x00001297    # 8000068c: auipc	t0,0x1
    .word 0x50c2b283    # 80000690: ld	t0,1292(t0) # 80001b98 <digits.0+0x398>
    .word 0x04053f03    # 80000694: ld	t5,64(a0)
    .word 0x08538863    # 80000698: beq	t2,t0,80000728 <platform_trap_dispatch+0x1e8>
    .word 0x02ef6a63    # 8000069c: bltu	t5,a4,800006d0 <platform_trap_dispatch+0x190>
    .word 0x0048e893    # 800006a0: ori	a7,a7,4
    .word 0x018eb783    # 800006a4: ld	a5,24(t4)
    .word 0x05eeb423    # 800006a8: sd	t5,72(t4)
    .word 0x05ceb823    # 800006ac: sd	t3,80(t4)
    .word 0x0117e7b3    # 800006b0: or	a5,a5,a7
    .word 0x00febc23    # 800006b4: sd	a5,24(t4)
    .word 0x04bebc23    # 800006b8: sd	a1,88(t4)
    .word 0x06ceb023    # 800006bc: sd	a2,96(t4)
    .word 0x07feb423    # 800006c0: sd	t6,104(t4)
    .word 0x00002797    # 800006c4: auipc	a5,0x2
    .word 0x9207be23    # 800006c8: sd	zero,-1732(a5) # 80002000 <platform_guest_bulk_context>
    .word 0xef1ff06f    # 800006cc: j	800005bc <platform_trap_dispatch+0x7c>
    .word 0x006f1293    # 800006d0: slli	t0,t5,0x6
    .word 0x005307b3    # 800006d4: add	a5,t1,t0
    .word 0x0007b803    # 800006d8: ld	a6,0(a5)
    .word 0x00100713    # 800006dc: li	a4,1
    .word 0x02e80a63    # 800006e0: beq	a6,a4,80000714 <platform_trap_dispatch+0x1d4>
    .word 0x0088e893    # 800006e4: ori	a7,a7,8
    .word 0x0186b803    # 800006e8: ld	a6,24(a3)
    .word 0x0286b703    # 800006ec: ld	a4,40(a3)
    .word 0x003f1793    # 800006f0: slli	a5,t5,0x3
    .word 0x00053683    # 800006f4: ld	a3,0(a0)
    .word 0x00f707b3    # 800006f8: add	a5,a4,a5
    .word 0x0007b783    # 800006fc: ld	a5,0(a5)
    .word 0x12f58663    # 80000700: beq	a1,a5,8000082c <platform_trap_dispatch+0x2ec>
    .word 0x0108e893    # 80000704: ori	a7,a7,16
    .word 0xf8d80ee3    # 80000708: beq	a6,a3,800006a4 <platform_trap_dispatch+0x164>
    .word 0x0208e893    # 8000070c: ori	a7,a7,32
    .word 0xf95ff06f    # 80000710: j	800006a4 <platform_trap_dispatch+0x164>
    .word 0x0087b703    # 80000714: ld	a4,8(a5)
    .word 0xfc0716e3    # 80000718: bnez	a4,800006e4 <platform_trap_dispatch+0x1a4>
    .word 0x0107b783    # 8000071c: ld	a5,16(a5)
    .word 0xfc0784e3    # 80000720: beqz	a5,800006e8 <platform_trap_dispatch+0x1a8>
    .word 0xfc1ff06f    # 80000724: j	800006e4 <platform_trap_dispatch+0x1a4>
    .word 0x00100313    # 80000728: li	t1,1
    .word 0x00a00513    # 8000072c: li	a0,10
    .word 0x00640463    # 80000730: beq	s0,t1,80000738 <platform_trap_dispatch+0x1f8>
    .word 0x00800513    # 80000734: li	a0,8
    .word 0x07c50c63    # 80000738: beq	a0,t3,800007b0 <platform_trap_dispatch+0x270>
    .word 0x0808e893    # 8000073c: ori	a7,a7,128
    .word 0x00000297    # 80000740: auipc	t0,0x0
    .word 0x3e828293    # 80000744: addi	t0,t0,1000 # 80000b28 <platform_guest_resume>
    .word 0x0be70663    # 80000748: beq	a4,t5,800007f4 <platform_trap_dispatch+0x2b4>
    .word 0x0048e893    # 8000074c: ori	a7,a7,4
    .word 0x0a070663    # 80000750: beqz	a4,800007fc <platform_trap_dispatch+0x2bc>
    .word 0x00000693    # 80000754: li	a3,0
    .word 0x00100513    # 80000758: li	a0,1
    .word 0x00083303    # 8000075c: ld	t1,0(a6)
    .word 0x04a30263    # 80000760: beq	t1,a0,800007a4 <platform_trap_dispatch+0x264>
    .word 0x10000793    # 80000764: li	a5,256
    .word 0x00168693    # 80000768: addi	a3,a3,1
    .word 0x04080813    # 8000076c: addi	a6,a6,64
    .word 0xfee6e6e3    # 80000770: bltu	a3,a4,8000075c <platform_trap_dispatch+0x21c>
    .word 0x00f8e8b3    # 80000774: or	a7,a7,a5
    .word 0x08089263    # 80000778: bnez	a7,800007fc <platform_trap_dispatch+0x2bc>
    .word 0x00100793    # 8000077c: li	a5,1
    .word 0x00feb823    # 80000780: sd	a5,16(t4)
    .word 0x03ceb423    # 80000784: sd	t3,40(t4)
    .word 0x02beb823    # 80000788: sd	a1,48(t4)
    .word 0x02cebc23    # 8000078c: sd	a2,56(t4)
    .word 0x05feb023    # 80000790: sd	t6,64(t4)
    .word 0x00002797    # 80000794: auipc	a5,0x2
    .word 0x8607b623    # 80000798: sd	zero,-1940(a5) # 80002000 <platform_guest_bulk_context>
    .word 0x34129073    # 8000079c: csrw	mepc,t0
    .word 0xe29ff06f    # 800007a0: j	800005c8 <platform_trap_dispatch+0x88>
    .word 0x00883303    # 800007a4: ld	t1,8(a6)
    .word 0xfaa31ee3    # 800007a8: bne	t1,a0,80000764 <platform_trap_dispatch+0x224>
    .word 0xfbdff06f    # 800007ac: j	80000768 <platform_trap_dispatch+0x228>
    .word 0x0206b683    # 800007b0: ld	a3,32(a3)
    .word 0xf8b694e3    # 800007b4: bne	a3,a1,8000073c <platform_trap_dispatch+0x1fc>
    .word 0xf89ff06f    # 800007b8: j	80000740 <platform_trap_dispatch+0x200>
    .word 0x0306b283    # 800007bc: ld	t0,48(a3)
    .word 0x08853f03    # 800007c0: ld	t5,136(a0)
    .word 0x0286bf83    # 800007c4: ld	t6,40(a3)
    .word 0x00200893    # 800007c8: li	a7,2
    .word 0xe9ef98e3    # 800007cc: bne	t6,t5,8000065c <platform_trap_dispatch+0x11c>
    .word 0x09053f03    # 800007d0: ld	t5,144(a0)
    .word 0xe9e294e3    # 800007d4: bne	t0,t5,8000065c <platform_trap_dispatch+0x11c>
    .word 0x09853883    # 800007d8: ld	a7,152(a0)
    .word 0x00001f17    # 800007dc: auipc	t5,0x1
    .word 0x3b4f3f03    # 800007e0: ld	t5,948(t5) # 80001b90 <digits.0+0x390>
    .word 0x41e888b3    # 800007e4: sub	a7,a7,t5
    .word 0x011038b3    # 800007e8: snez	a7,a7
    .word 0x00189893    # 800007ec: slli	a7,a7,0x1
    .word 0xe6dff06f    # 800007f0: j	8000065c <platform_trap_dispatch+0x11c>
    .word 0xf60710e3    # 800007f4: bnez	a4,80000754 <platform_trap_dispatch+0x214>
    .word 0xf81ff06f    # 800007f8: j	80000778 <platform_trap_dispatch+0x238>
    .word 0x018eb783    # 800007fc: ld	a5,24(t4)
    .word 0x05eeb423    # 80000800: sd	t5,72(t4)
    .word 0x05ceb823    # 80000804: sd	t3,80(t4)
    .word 0x0117e7b3    # 80000808: or	a5,a5,a7
    .word 0x00febc23    # 8000080c: sd	a5,24(t4)
    .word 0x04bebc23    # 80000810: sd	a1,88(t4)
    .word 0x06ceb023    # 80000814: sd	a2,96(t4)
    .word 0x07feb423    # 80000818: sd	t6,104(t4)
    .word 0x00001797    # 8000081c: auipc	a5,0x1
    .word 0x7e07b223    # 80000820: sd	zero,2020(a5) # 80002000 <platform_guest_bulk_context>
    .word 0x34129073    # 80000824: csrw	mepc,t0
    .word 0xda1ff06f    # 80000828: j	800005c8 <platform_trap_dispatch+0x88>
    .word 0xeed810e3    # 8000082c: bne	a6,a3,8000070c <platform_trap_dispatch+0x1cc>
    .word 0xe6089ae3    # 80000830: bnez	a7,800006a4 <platform_trap_dispatch+0x164>
    .word 0x020eb783    # 80000834: ld	a5,32(t4)
    .word 0x00530333    # 80000838: add	t1,t1,t0
    .word 0x00100713    # 8000083c: li	a4,1
    .word 0x00e33823    # 80000840: sd	a4,16(t1)
    .word 0x03c33023    # 80000844: sd	t3,32(t1)
    .word 0x02b33423    # 80000848: sd	a1,40(t1)
    .word 0x02c33823    # 8000084c: sd	a2,48(t1)
    .word 0x03f33c23    # 80000850: sd	t6,56(t1)
    .word 0x00178793    # 80000854: addi	a5,a5,1
    .word 0x02feb023    # 80000858: sd	a5,32(t4)
    .word 0x34181073    # 8000085c: csrw	mepc,a6
    .word 0x11053783    # 80000860: ld	a5,272(a0)
    .word 0xf777f793    # 80000864: andi	a5,a5,-137
    .word 0x30079073    # 80000868: csrw	mstatus,a5
    .word 0xd7dff06f    # 8000086c: j	800005e8 <platform_trap_dispatch+0xa8>
    .word 0x000e0513    # 80000870: mv	a0,t3
    .word 0x00000097    # 80000874: auipc	ra,0x0
    .word 0xc0c080e7    # 80000878: jalr	-1012(ra) # 80000480 <platform_trap_report>
    .word 0xff010113    # 8000087c: addi	sp,sp,-16
    .word 0x00113423    # 80000880: sd	ra,8(sp)
    .word 0x00813023    # 80000884: sd	s0,0(sp)
    .word 0x30502473    # 80000888: csrr	s0,mtvec
    .word 0x00001517    # 8000088c: auipc	a0,0x1
    .word 0xfec50513    # 80000890: addi	a0,a0,-20 # 80001878 <digits.0+0x78>
    .word 0x00040593    # 80000894: mv	a1,s0
    .word 0x00000097    # 80000898: auipc	ra,0x0
    .word 0x9a8080e7    # 8000089c: jalr	-1624(ra) # 80000240 <platform_put_label_hex>
    .word 0x02040063    # 800008a0: beqz	s0,800008c0 <platform_trap_premise_check+0x44>
    .word 0x00013403    # 800008a4: ld	s0,0(sp)
    .word 0x00813083    # 800008a8: ld	ra,8(sp)
    .word 0x00001517    # 800008ac: auipc	a0,0x1
    .word 0x05c50513    # 800008b0: addi	a0,a0,92 # 80001908 <digits.0+0x108>
    .word 0x01010113    # 800008b4: addi	sp,sp,16
    .word 0x00000317    # 800008b8: auipc	t1,0x0
    .word 0x8cc30067    # 800008bc: jr	-1844(t1) # 80000184 <platform_puts>
    .word 0x00001517    # 800008c0: auipc	a0,0x1
    .word 0xfd050513    # 800008c4: addi	a0,a0,-48 # 80001890 <digits.0+0x90>
    .word 0x00000097    # 800008c8: auipc	ra,0x0
    .word 0x8bc080e7    # 800008cc: jalr	-1860(ra) # 80000184 <platform_puts>
    .word 0x0e100513    # 800008d0: li	a0,225
    .word 0x00000097    # 800008d4: auipc	ra,0x0
    .word 0xa08080e7    # 800008d8: jalr	-1528(ra) # 800002dc <platform_halt>
    .word 0x0000a797    # 800008dc: auipc	a5,0xa
    .word 0x7407b223    # 800008e0: sd	zero,1860(a5) # 8000b020 <platform_trap_canary_hit>
    .word 0x0000a797    # 800008e4: auipc	a5,0xa
    .word 0x7207ba23    # 800008e8: sd	zero,1844(a5) # 8000b018 <platform_trap_canary_cause>
    .word 0xfe010113    # 800008ec: addi	sp,sp,-32
    .word 0x0000a797    # 800008f0: auipc	a5,0xa
    .word 0x7207bc23    # 800008f4: sd	zero,1848(a5) # 8000b028 <platform_trap_canary_mepc>
    .word 0x00813823    # 800008f8: sd	s0,16(sp)
    .word 0x0000a797    # 800008fc: auipc	a5,0xa
    .word 0x7207ba23    # 80000900: sd	zero,1844(a5) # 8000b030 <platform_trap_canary_mtval>
    .word 0x00100413    # 80000904: li	s0,1
    .word 0x00913423    # 80000908: sd	s1,8(sp)
    .word 0x01213023    # 8000090c: sd	s2,0(sp)
    .word 0x00113c23    # 80000910: sd	ra,24(sp)
    .word 0x0000a917    # 80000914: auipc	s2,0xa
    .word 0x70c90913    # 80000918: addi	s2,s2,1804 # 8000b020 <platform_trap_canary_hit>
    .word 0x0000a497    # 8000091c: auipc	s1,0xa
    .word 0x6fc48493    # 80000920: addi	s1,s1,1788 # 8000b018 <platform_trap_canary_cause>
    .word 0x0000a797    # 80000924: auipc	a5,0xa
    .word 0x6e87b623    # 80000928: sd	s0,1772(a5) # 8000b010 <platform_trap_canary_armed>
    .word 0xc0001073    # 8000092c: unimp
    .word 0x0000a797    # 80000930: auipc	a5,0xa
    .word 0x6e07b023    # 80000934: sd	zero,1760(a5) # 8000b010 <platform_trap_canary_armed>
    .word 0x0004b583    # 80000938: ld	a1,0(s1)
    .word 0x00001517    # 8000093c: auipc	a0,0x1
    .word 0xfe450513    # 80000940: addi	a0,a0,-28 # 80001920 <digits.0+0x120>
    .word 0x00000097    # 80000944: auipc	ra,0x0
    .word 0x8fc080e7    # 80000948: jalr	-1796(ra) # 80000240 <platform_put_label_hex>
    .word 0x0000a597    # 8000094c: auipc	a1,0xa
    .word 0x6dc5b583    # 80000950: ld	a1,1756(a1) # 8000b028 <platform_trap_canary_mepc>
    .word 0x00001517    # 80000954: auipc	a0,0x1
    .word 0xfe450513    # 80000958: addi	a0,a0,-28 # 80001938 <digits.0+0x138>
    .word 0x00000097    # 8000095c: auipc	ra,0x0
    .word 0x8e4080e7    # 80000960: jalr	-1820(ra) # 80000240 <platform_put_label_hex>
    .word 0x0000a597    # 80000964: auipc	a1,0xa
    .word 0x6cc5b583    # 80000968: ld	a1,1740(a1) # 8000b030 <platform_trap_canary_mtval>
    .word 0x00001517    # 8000096c: auipc	a0,0x1
    .word 0xfe450513    # 80000970: addi	a0,a0,-28 # 80001950 <digits.0+0x150>
    .word 0x00000097    # 80000974: auipc	ra,0x0
    .word 0x8cc080e7    # 80000978: jalr	-1844(ra) # 80000240 <platform_put_label_hex>
    .word 0x00093783    # 8000097c: ld	a5,0(s2)
    .word 0x02879a63    # 80000980: bne	a5,s0,800009b4 <platform_trap_canary+0xd8>
    .word 0x0004b703    # 80000984: ld	a4,0(s1)
    .word 0x00200793    # 80000988: li	a5,2
    .word 0x02f71463    # 8000098c: bne	a4,a5,800009b4 <platform_trap_canary+0xd8>
    .word 0x01013403    # 80000990: ld	s0,16(sp)
    .word 0x01813083    # 80000994: ld	ra,24(sp)
    .word 0x00813483    # 80000998: ld	s1,8(sp)
    .word 0x00013903    # 8000099c: ld	s2,0(sp)
    .word 0x00001517    # 800009a0: auipc	a0,0x1
    .word 0xfc850513    # 800009a4: addi	a0,a0,-56 # 80001968 <digits.0+0x168>
    .word 0x02010113    # 800009a8: addi	sp,sp,32
    .word 0xfffff317    # 800009ac: auipc	t1,0xfffff
    .word 0x7d830067    # 800009b0: jr	2008(t1) # 80000184 <platform_puts>
    .word 0x00093783    # 800009b4: ld	a5,0(s2)
    .word 0x02079063    # 800009b8: bnez	a5,800009d8 <platform_trap_canary+0xfc>
    .word 0x00001517    # 800009bc: auipc	a0,0x1
    .word 0xfdc50513    # 800009c0: addi	a0,a0,-36 # 80001998 <digits.0+0x198>
    .word 0xfffff097    # 800009c4: auipc	ra,0xfffff
    .word 0x7c0080e7    # 800009c8: jalr	1984(ra) # 80000184 <platform_puts>
    .word 0x0e200513    # 800009cc: li	a0,226
    .word 0x00000097    # 800009d0: auipc	ra,0x0
    .word 0x90c080e7    # 800009d4: jalr	-1780(ra) # 800002dc <platform_halt>
    .word 0x00001517    # 800009d8: auipc	a0,0x1
    .word 0x03050513    # 800009dc: addi	a0,a0,48 # 80001a08 <digits.0+0x208>
    .word 0xfffff097    # 800009e0: auipc	ra,0xfffff
    .word 0x7a4080e7    # 800009e4: jalr	1956(ra) # 80000184 <platform_puts>
    .word 0xfe5ff06f    # 800009e8: j	800009cc <platform_trap_canary+0xf0>
    .word 0x00000793    # 800009ec: li	a5,0
    .word 0x30479073    # 800009f0: csrw	mie,a5
    .word 0x30379073    # 800009f4: csrw	mideleg,a5
    .word 0x30279073    # 800009f8: csrw	medeleg,a5
    .word 0x60379073    # 800009fc: csrw	hideleg,a5
    .word 0x60279073    # 80000a00: csrw	hedeleg,a5
    .word 0x68079073    # 80000a04: csrw	hgatp,a5
    .word 0x28079073    # 80000a08: csrw	vsatp,a5
    .word 0xfff00793    # 80000a0c: li	a5,-1
    .word 0x3b079073    # 80000a10: csrw	pmpaddr0,a5
    .word 0x01f00793    # 80000a14: li	a5,31
    .word 0x3a079073    # 80000a18: csrw	pmpcfg0,a5
    .word 0x04050663    # 80000a1c: beqz	a0,80000a68 <platform_guest_prepare_bare+0x7c>
    .word 0x304027f3    # 80000a20: csrr	a5,mie
    .word 0x02f53823    # 80000a24: sd	a5,48(a0)
    .word 0x303027f3    # 80000a28: csrr	a5,mideleg
    .word 0x00f53423    # 80000a2c: sd	a5,8(a0)
    .word 0x302027f3    # 80000a30: csrr	a5,medeleg
    .word 0x00f53023    # 80000a34: sd	a5,0(a0)
    .word 0x603027f3    # 80000a38: csrr	a5,hideleg
    .word 0x00f53c23    # 80000a3c: sd	a5,24(a0)
    .word 0x602027f3    # 80000a40: csrr	a5,hedeleg
    .word 0x00f53823    # 80000a44: sd	a5,16(a0)
    .word 0x680027f3    # 80000a48: csrr	a5,hgatp
    .word 0x02f53023    # 80000a4c: sd	a5,32(a0)
    .word 0x280027f3    # 80000a50: csrr	a5,vsatp
    .word 0x02f53423    # 80000a54: sd	a5,40(a0)
    .word 0x3b0027f3    # 80000a58: csrr	a5,pmpaddr0
    .word 0x02f53c23    # 80000a5c: sd	a5,56(a0)
    .word 0x3a0027f3    # 80000a60: csrr	a5,pmpcfg0
    .word 0x04f53023    # 80000a64: sd	a5,64(a0)
    .word 0x00008067    # 80000a68: ret
    .word 0xf9010113    # 80000a6c: addi	sp,sp,-112
    .word 0x00113023    # 80000a70: sd	ra,0(sp)
    .word 0x00813423    # 80000a74: sd	s0,8(sp)
    .word 0x00913823    # 80000a78: sd	s1,16(sp)
    .word 0x01213c23    # 80000a7c: sd	s2,24(sp)
    .word 0x03313023    # 80000a80: sd	s3,32(sp)
    .word 0x03413423    # 80000a84: sd	s4,40(sp)
    .word 0x03513823    # 80000a88: sd	s5,48(sp)
    .word 0x03613c23    # 80000a8c: sd	s6,56(sp)
    .word 0x05713023    # 80000a90: sd	s7,64(sp)
    .word 0x05813423    # 80000a94: sd	s8,72(sp)
    .word 0x05913823    # 80000a98: sd	s9,80(sp)
    .word 0x05a13c23    # 80000a9c: sd	s10,88(sp)
    .word 0x07b13023    # 80000aa0: sd	s11,96(sp)
    .word 0x300022f3    # 80000aa4: csrr	t0,mstatus
    .word 0x06513423    # 80000aa8: sd	t0,104(sp)
    .word 0x34159073    # 80000aac: csrw	mepc,a1
    .word 0x300022f3    # 80000ab0: csrr	t0,mstatus
    .word 0x00300313    # 80000ab4: li	t1,3
    .word 0x00b31313    # 80000ab8: slli	t1,t1,0xb
    .word 0x00100393    # 80000abc: li	t2,1
    .word 0x02739393    # 80000ac0: slli	t2,t2,0x27
    .word 0x00736333    # 80000ac4: or	t1,t1,t2
    .word 0x00100393    # 80000ac8: li	t2,1
    .word 0x01139393    # 80000acc: slli	t2,t2,0x11
    .word 0x00736333    # 80000ad0: or	t1,t1,t2
    .word 0x00100393    # 80000ad4: li	t2,1
    .word 0x00339393    # 80000ad8: slli	t2,t2,0x3
    .word 0x00736333    # 80000adc: or	t1,t1,t2
    .word 0x00100393    # 80000ae0: li	t2,1
    .word 0x00739393    # 80000ae4: slli	t2,t2,0x7
    .word 0x00736333    # 80000ae8: or	t1,t1,t2
    .word 0xfff34313    # 80000aec: not	t1,t1
    .word 0x0062f2b3    # 80000af0: and	t0,t0,t1
    .word 0x00100313    # 80000af4: li	t1,1
    .word 0x02731313    # 80000af8: slli	t1,t1,0x27
    .word 0x0062e2b3    # 80000afc: or	t0,t0,t1
    .word 0x00050863    # 80000b00: beqz	a0,80000b10 <platform_guest_enter+0xa4>
    .word 0x00100313    # 80000b04: li	t1,1
    .word 0x00b31313    # 80000b08: slli	t1,t1,0xb
    .word 0x0062e2b3    # 80000b0c: or	t0,t0,t1
    .word 0x30029073    # 80000b10: csrw	mstatus,t0
    .word 0x30401073    # 80000b14: csrw	mie,zero
    .word 0x00060513    # 80000b18: mv	a0,a2
    .word 0x00068593    # 80000b1c: mv	a1,a3
    .word 0x00000893    # 80000b20: li	a7,0
    .word 0x30200073    # 80000b24: mret
    .word 0x06813283    # 80000b28: ld	t0,104(sp)
    .word 0x30029073    # 80000b2c: csrw	mstatus,t0
    .word 0x00013083    # 80000b30: ld	ra,0(sp)
    .word 0x00813403    # 80000b34: ld	s0,8(sp)
    .word 0x01013483    # 80000b38: ld	s1,16(sp)
    .word 0x01813903    # 80000b3c: ld	s2,24(sp)
    .word 0x02013983    # 80000b40: ld	s3,32(sp)
    .word 0x02813a03    # 80000b44: ld	s4,40(sp)
    .word 0x03013a83    # 80000b48: ld	s5,48(sp)
    .word 0x03813b03    # 80000b4c: ld	s6,56(sp)
    .word 0x04013b83    # 80000b50: ld	s7,64(sp)
    .word 0x04813c03    # 80000b54: ld	s8,72(sp)
    .word 0x05013c83    # 80000b58: ld	s9,80(sp)
    .word 0x05813d03    # 80000b5c: ld	s10,88(sp)
    .word 0x06013d83    # 80000b60: ld	s11,96(sp)
    .word 0x07010113    # 80000b64: addi	sp,sp,112
    .word 0x00008067    # 80000b68: ret
    .word 0x00007597    # 80000b6c: auipc	a1,0x7
    .word 0x49458593    # 80000b70: addi	a1,a1,1172 # 80008000 <l1_id>
    .word 0x00c5d793    # 80000b74: srli	a5,a1,0xc
    .word 0x00a79793    # 80000b78: slli	a5,a5,0xa
    .word 0x0017e793    # 80000b7c: ori	a5,a5,1
    .word 0x00100613    # 80000b80: li	a2,1
    .word 0x00f53823    # 80000b84: sd	a5,16(a0)
    .word 0x01f61613    # 80000b88: slli	a2,a2,0x1f
    .word 0x00000713    # 80000b8c: li	a4,0
    .word 0x00200837    # 80000b90: lui	a6,0x200
    .word 0x00800513    # 80000b94: li	a0,8
    .word 0x00c65793    # 80000b98: srli	a5,a2,0xc
    .word 0x00371693    # 80000b9c: slli	a3,a4,0x3
    .word 0x00a79793    # 80000ba0: slli	a5,a5,0xa
    .word 0x0cf7e793    # 80000ba4: ori	a5,a5,207
    .word 0x00d586b3    # 80000ba8: add	a3,a1,a3
    .word 0x00f6b023    # 80000bac: sd	a5,0(a3)
    .word 0x0017071b    # 80000bb0: addiw	a4,a4,1
    .word 0x01060633    # 80000bb4: add	a2,a2,a6
    .word 0xfea710e3    # 80000bb8: bne	a4,a0,80000b98 <map_identity+0x2c>
    .word 0x00008067    # 80000bbc: ret
    .word 0x00002717    # 80000bc0: auipc	a4,0x2
    .word 0x44070713    # 80000bc4: addi	a4,a4,1088 # 80003000 <buf>
    .word 0xe9010113    # 80000bc8: addi	sp,sp,-368
    .word 0x00c037b3    # 80000bcc: snez	a5,a2
    .word 0x00c75713    # 80000bd0: srli	a4,a4,0xc
    .word 0x00a71713    # 80000bd4: slli	a4,a4,0xa
    .word 0x16813023    # 80000bd8: sd	s0,352(sp)
    .word 0x14913c23    # 80000bdc: sd	s1,344(sp)
    .word 0x15213823    # 80000be0: sd	s2,336(sp)
    .word 0x15313423    # 80000be4: sd	s3,328(sp)
    .word 0x13513c23    # 80000be8: sd	s5,312(sp)
    .word 0x00579793    # 80000bec: slli	a5,a5,0x5
    .word 0x16113423    # 80000bf0: sd	ra,360(sp)
    .word 0x15413023    # 80000bf4: sd	s4,320(sp)
    .word 0x13613823    # 80000bf8: sd	s6,304(sp)
    .word 0x13713423    # 80000bfc: sd	s7,296(sp)
    .word 0x13813023    # 80000c00: sd	s8,288(sp)
    .word 0x11913c23    # 80000c04: sd	s9,280(sp)
    .word 0x11a13823    # 80000c08: sd	s10,272(sp)
    .word 0x00060913    # 80000c0c: mv	s2,a2
    .word 0x00058413    # 80000c10: mv	s0,a1
    .word 0x00050a93    # 80000c14: mv	s5,a0
    .word 0x00068993    # 80000c18: mv	s3,a3
    .word 0x0c776493    # 80000c1c: ori	s1,a4,199
    .word 0x00e7e7b3    # 80000c20: or	a5,a5,a4
    .word 0x42058c63    # 80000c24: beqz	a1,8000105c <trial+0x49c>
    .word 0x00100713    # 80000c28: li	a4,1
    .word 0x00003a17    # 80000c2c: auipc	s4,0x3
    .word 0x3d4a0a13    # 80000c30: addi	s4,s4,980 # 80004000 <l0_a>
    .word 0x5ee58863    # 80000c34: beq	a1,a4,80001224 <trial+0x664>
    .word 0x009a3023    # 80000c38: sd	s1,0(s4)
    .word 0x00200713    # 80000c3c: li	a4,2
    .word 0x4437eb93    # 80000c40: ori	s7,a5,1091
    .word 0x3ee59a63    # 80000c44: bne	a1,a4,80001038 <trial+0x478>
    .word 0x00005b17    # 80000c48: auipc	s6,0x5
    .word 0x3b8b0b13    # 80000c4c: addi	s6,s6,952 # 80006000 <l1_a>
    .word 0x017b3023    # 80000c50: sd	s7,0(s6)
    .word 0x00008797    # 80000c54: auipc	a5,0x8
    .word 0x3ac78793    # 80000c58: addi	a5,a5,940 # 80009000 <root1>
    .word 0x80001737    # 80000c5c: lui	a4,0x80001
    .word 0x02071713    # 80000c60: slli	a4,a4,0x20
    .word 0x00c7d793    # 80000c64: srli	a5,a5,0xc
    .word 0x00e7e7b3    # 80000c68: or	a5,a5,a4
    .word 0x18079073    # 80000c6c: csrw	satp,a5
    .word 0x0330000f    # 80000c70: fence	rw,rw
    .word 0x00001097    # 80000c74: auipc	ra,0x1
    .word 0xb7c080e7    # 80000c78: jalr	-1156(ra) # 800017f0 <sfence_vma_allx>
    .word 0x00200793    # 80000c7c: li	a5,2
    .word 0x50f40663    # 80000c80: beq	s0,a5,8000118c <trial+0x5cc>
    .word 0x00100793    # 80000c84: li	a5,1
    .word 0x02079593    # 80000c88: slli	a1,a5,0x20
    .word 0x00f13423    # 80000c8c: sd	a5,8(sp)
    .word 0xfff00793    # 80000c90: li	a5,-1
    .word 0x02f13023    # 80000c94: sd	a5,32(sp)
    .word 0x0000ac97    # 80000c98: auipc	s9,0xa
    .word 0x3a0c8c93    # 80000c9c: addi	s9,s9,928 # 8000b038 <platform_guest_active_result>
    .word 0x00810793    # 80000ca0: addi	a5,sp,8
    .word 0x00000613    # 80000ca4: li	a2,0
    .word 0x00001517    # 80000ca8: auipc	a0,0x1
    .word 0xb1450513    # 80000cac: addi	a0,a0,-1260 # 800017bc <hs_ld_leaf>
    .word 0x00fcb023    # 80000cb0: sd	a5,0(s9)
    .word 0x00013823    # 80000cb4: sd	zero,16(sp)
    .word 0x00013c23    # 80000cb8: sd	zero,24(sp)
    .word 0x02013423    # 80000cbc: sd	zero,40(sp)
    .word 0x02013823    # 80000cc0: sd	zero,48(sp)
    .word 0x02013c23    # 80000cc4: sd	zero,56(sp)
    .word 0x04013023    # 80000cc8: sd	zero,64(sp)
    .word 0x00001097    # 80000ccc: auipc	ra,0x1
    .word 0xa38080e7    # 80000cd0: jalr	-1480(ra) # 80001704 <hs_enter>
    .word 0x0000a797    # 80000cd4: auipc	a5,0xa
    .word 0x3607b223    # 80000cd8: sd	zero,868(a5) # 8000b038 <platform_guest_active_result>
    .word 0x50098863    # 80000cdc: beqz	s3,800011ec <trial+0x62c>
    .word 0x00009797    # 80000ce0: auipc	a5,0x9
    .word 0x32078793    # 80000ce4: addi	a5,a5,800 # 8000a000 <root2>
    .word 0xc0001737    # 80000ce8: lui	a4,0xc0001
    .word 0x02171713    # 80000cec: slli	a4,a4,0x21
    .word 0x00c7d793    # 80000cf0: srli	a5,a5,0xc
    .word 0x00e7e7b3    # 80000cf4: or	a5,a5,a4
    .word 0x18079073    # 80000cf8: csrw	satp,a5
    .word 0x00100493    # 80000cfc: li	s1,1
    .word 0x04810793    # 80000d00: addi	a5,sp,72
    .word 0xfff00d13    # 80000d04: li	s10,-1
    .word 0x00000613    # 80000d08: li	a2,0
    .word 0x02049593    # 80000d0c: slli	a1,s1,0x20
    .word 0x00001517    # 80000d10: auipc	a0,0x1
    .word 0xaac50513    # 80000d14: addi	a0,a0,-1364 # 800017bc <hs_ld_leaf>
    .word 0x00fcb023    # 80000d18: sd	a5,0(s9)
    .word 0x04913423    # 80000d1c: sd	s1,72(sp)
    .word 0x04013823    # 80000d20: sd	zero,80(sp)
    .word 0x04013c23    # 80000d24: sd	zero,88(sp)
    .word 0x07a13023    # 80000d28: sd	s10,96(sp)
    .word 0x06013423    # 80000d2c: sd	zero,104(sp)
    .word 0x06013823    # 80000d30: sd	zero,112(sp)
    .word 0x06013c23    # 80000d34: sd	zero,120(sp)
    .word 0x08013023    # 80000d38: sd	zero,128(sp)
    .word 0x00001097    # 80000d3c: auipc	ra,0x1
    .word 0x9c8080e7    # 80000d40: jalr	-1592(ra) # 80001704 <hs_enter>
    .word 0x0000a797    # 80000d44: auipc	a5,0xa
    .word 0x2e07ba23    # 80000d48: sd	zero,756(a5) # 8000b038 <platform_guest_active_result>
    .word 0x18002c73    # 80000d4c: csrr	s8,satp
    .word 0x00001097    # 80000d50: auipc	ra,0x1
    .word 0xaa0080e7    # 80000d54: jalr	-1376(ra) # 800017f0 <sfence_vma_allx>
    .word 0x08810793    # 80000d58: addi	a5,sp,136
    .word 0x00000613    # 80000d5c: li	a2,0
    .word 0x02049593    # 80000d60: slli	a1,s1,0x20
    .word 0x00001517    # 80000d64: auipc	a0,0x1
    .word 0xa5850513    # 80000d68: addi	a0,a0,-1448 # 800017bc <hs_ld_leaf>
    .word 0x00fcb023    # 80000d6c: sd	a5,0(s9)
    .word 0x08913423    # 80000d70: sd	s1,136(sp)
    .word 0x08013823    # 80000d74: sd	zero,144(sp)
    .word 0x08013c23    # 80000d78: sd	zero,152(sp)
    .word 0x0ba13023    # 80000d7c: sd	s10,160(sp)
    .word 0x0a013423    # 80000d80: sd	zero,168(sp)
    .word 0x0a013823    # 80000d84: sd	zero,176(sp)
    .word 0x0a013c23    # 80000d88: sd	zero,184(sp)
    .word 0x0c013023    # 80000d8c: sd	zero,192(sp)
    .word 0x00001097    # 80000d90: auipc	ra,0x1
    .word 0x974080e7    # 80000d94: jalr	-1676(ra) # 80001704 <hs_enter>
    .word 0x0000a797    # 80000d98: auipc	a5,0xa
    .word 0x2a07b023    # 80000d9c: sd	zero,672(a5) # 8000b038 <platform_guest_active_result>
    .word 0x00200793    # 80000da0: li	a5,2
    .word 0x30f40263    # 80000da4: beq	s0,a5,800010a8 <trial+0x4e8>
    .word 0x02013703    # 80000da8: ld	a4,32(sp)
    .word 0x00d00793    # 80000dac: li	a5,13
    .word 0x00100493    # 80000db0: li	s1,1
    .word 0x2cf70e63    # 80000db4: beq	a4,a5,80001090 <trial+0x4d0>
    .word 0x05013783    # 80000db8: ld	a5,80(sp)
    .word 0x00078c63    # 80000dbc: beqz	a5,80000dd4 <trial+0x214>
    .word 0x05813683    # 80000dc0: ld	a3,88(sp)
    .word 0x00001717    # 80000dc4: auipc	a4,0x1
    .word 0xdec73703    # 80000dc8: ld	a4,-532(a4) # 80001bb0 <digits.0+0x3b0>
    .word 0x00100c93    # 80000dcc: li	s9,1
    .word 0x00e68e63    # 80000dd0: beq	a3,a4,80000dec <trial+0x22c>
    .word 0x06013683    # 80000dd4: ld	a3,96(sp)
    .word 0x00d00713    # 80000dd8: li	a4,13
    .word 0x22e68c63    # 80000ddc: beq	a3,a4,80001014 <trial+0x454>
    .word 0x0014849b    # 80000de0: addiw	s1,s1,1
    .word 0x00000c93    # 80000de4: li	s9,0
    .word 0x24090463    # 80000de8: beqz	s2,80001030 <trial+0x470>
    .word 0x09013783    # 80000dec: ld	a5,144(sp)
    .word 0x00078a63    # 80000df0: beqz	a5,80000e04 <trial+0x244>
    .word 0x09813703    # 80000df4: ld	a4,152(sp)
    .word 0x00001797    # 80000df8: auipc	a5,0x1
    .word 0xdb87b783    # 80000dfc: ld	a5,-584(a5) # 80001bb0 <digits.0+0x3b0>
    .word 0x00f70463    # 80000e00: beq	a4,a5,80000e08 <trial+0x248>
    .word 0x0014849b    # 80000e04: addiw	s1,s1,1
    .word 0x000a8513    # 80000e08: mv	a0,s5
    .word 0xfffff097    # 80000e0c: auipc	ra,0xfffff
    .word 0x4dc080e7    # 80000e10: jalr	1244(ra) # 800002e8 <obs_begin>
    .word 0x00300593    # 80000e14: li	a1,3
    .word 0x00040a63    # 80000e18: beqz	s0,80000e2c <trial+0x26c>
    .word 0x00100793    # 80000e1c: li	a5,1
    .word 0x00400593    # 80000e20: li	a1,4
    .word 0x00f40463    # 80000e24: beq	s0,a5,80000e2c <trial+0x26c>
    .word 0x00600593    # 80000e28: li	a1,6
    .word 0x00001517    # 80000e2c: auipc	a0,0x1
    .word 0xc3450513    # 80000e30: addi	a0,a0,-972 # 80001a60 <digits.0+0x260>
    .word 0xfffff097    # 80000e34: auipc	ra,0xfffff
    .word 0x54c080e7    # 80000e38: jalr	1356(ra) # 80000380 <obs_kv>
    .word 0x00090593    # 80000e3c: mv	a1,s2
    .word 0x00001517    # 80000e40: auipc	a0,0x1
    .word 0xc2850513    # 80000e44: addi	a0,a0,-984 # 80001a68 <digits.0+0x268>
    .word 0xfffff097    # 80000e48: auipc	ra,0xfffff
    .word 0x538080e7    # 80000e4c: jalr	1336(ra) # 80000380 <obs_kv>
    .word 0x00098593    # 80000e50: mv	a1,s3
    .word 0x00001517    # 80000e54: auipc	a0,0x1
    .word 0xc1c50513    # 80000e58: addi	a0,a0,-996 # 80001a70 <digits.0+0x270>
    .word 0xfffff097    # 80000e5c: auipc	ra,0xfffff
    .word 0x524080e7    # 80000e60: jalr	1316(ra) # 80000380 <obs_kv>
    .word 0x000b8593    # 80000e64: mv	a1,s7
    .word 0x00001517    # 80000e68: auipc	a0,0x1
    .word 0xc1050513    # 80000e6c: addi	a0,a0,-1008 # 80001a78 <digits.0+0x278>
    .word 0xfffff097    # 80000e70: auipc	ra,0xfffff
    .word 0x510080e7    # 80000e74: jalr	1296(ra) # 80000380 <obs_kv>
    .word 0x000b3583    # 80000e78: ld	a1,0(s6)
    .word 0x00001517    # 80000e7c: auipc	a0,0x1
    .word 0xc0450513    # 80000e80: addi	a0,a0,-1020 # 80001a80 <digits.0+0x280>
    .word 0xfffff097    # 80000e84: auipc	ra,0xfffff
    .word 0x4fc080e7    # 80000e88: jalr	1276(ra) # 80000380 <obs_kv>
    .word 0x000a3583    # 80000e8c: ld	a1,0(s4)
    .word 0x00001517    # 80000e90: auipc	a0,0x1
    .word 0xc0050513    # 80000e94: addi	a0,a0,-1024 # 80001a90 <digits.0+0x290>
    .word 0xfffff097    # 80000e98: auipc	ra,0xfffff
    .word 0x4e8080e7    # 80000e9c: jalr	1256(ra) # 80000380 <obs_kv>
    .word 0x00001517    # 80000ea0: auipc	a0,0x1
    .word 0xc0050513    # 80000ea4: addi	a0,a0,-1024 # 80001aa0 <digits.0+0x2a0>
    .word 0x00004597    # 80000ea8: auipc	a1,0x4
    .word 0x1585b583    # 80000eac: ld	a1,344(a1) # 80005000 <l0_b>
    .word 0xfffff097    # 80000eb0: auipc	ra,0xfffff
    .word 0x4d0080e7    # 80000eb4: jalr	1232(ra) # 80000380 <obs_kv>
    .word 0x000c0593    # 80000eb8: mv	a1,s8
    .word 0x00001517    # 80000ebc: auipc	a0,0x1
    .word 0xbf450513    # 80000ec0: addi	a0,a0,-1036 # 80001ab0 <digits.0+0x2b0>
    .word 0xfffff097    # 80000ec4: auipc	ra,0xfffff
    .word 0x4bc080e7    # 80000ec8: jalr	1212(ra) # 80000380 <obs_kv>
    .word 0x02013583    # 80000ecc: ld	a1,32(sp)
    .word 0x00001517    # 80000ed0: auipc	a0,0x1
    .word 0xbe850513    # 80000ed4: addi	a0,a0,-1048 # 80001ab8 <digits.0+0x2b8>
    .word 0xfffff097    # 80000ed8: auipc	ra,0xfffff
    .word 0x4a8080e7    # 80000edc: jalr	1192(ra) # 80000380 <obs_kv>
    .word 0x03013583    # 80000ee0: ld	a1,48(sp)
    .word 0x00001517    # 80000ee4: auipc	a0,0x1
    .word 0xbdc50513    # 80000ee8: addi	a0,a0,-1060 # 80001ac0 <digits.0+0x2c0>
    .word 0xfffff097    # 80000eec: auipc	ra,0xfffff
    .word 0x494080e7    # 80000ef0: jalr	1172(ra) # 80000380 <obs_kv>
    .word 0x01013583    # 80000ef4: ld	a1,16(sp)
    .word 0x00001517    # 80000ef8: auipc	a0,0x1
    .word 0xbd050513    # 80000efc: addi	a0,a0,-1072 # 80001ac8 <digits.0+0x2c8>
    .word 0xfffff097    # 80000f00: auipc	ra,0xfffff
    .word 0x480080e7    # 80000f04: jalr	1152(ra) # 80000380 <obs_kv>
    .word 0x06013583    # 80000f08: ld	a1,96(sp)
    .word 0x00001517    # 80000f0c: auipc	a0,0x1
    .word 0xbc450513    # 80000f10: addi	a0,a0,-1084 # 80001ad0 <digits.0+0x2d0>
    .word 0xfffff097    # 80000f14: auipc	ra,0xfffff
    .word 0x46c080e7    # 80000f18: jalr	1132(ra) # 80000380 <obs_kv>
    .word 0x07013583    # 80000f1c: ld	a1,112(sp)
    .word 0x00001517    # 80000f20: auipc	a0,0x1
    .word 0xbb850513    # 80000f24: addi	a0,a0,-1096 # 80001ad8 <digits.0+0x2d8>
    .word 0xfffff097    # 80000f28: auipc	ra,0xfffff
    .word 0x458080e7    # 80000f2c: jalr	1112(ra) # 80000380 <obs_kv>
    .word 0x05813583    # 80000f30: ld	a1,88(sp)
    .word 0x00001517    # 80000f34: auipc	a0,0x1
    .word 0xbac50513    # 80000f38: addi	a0,a0,-1108 # 80001ae0 <digits.0+0x2e0>
    .word 0xfffff097    # 80000f3c: auipc	ra,0xfffff
    .word 0x444080e7    # 80000f40: jalr	1092(ra) # 80000380 <obs_kv>
    .word 0x05013583    # 80000f44: ld	a1,80(sp)
    .word 0x00001517    # 80000f48: auipc	a0,0x1
    .word 0xba050513    # 80000f4c: addi	a0,a0,-1120 # 80001ae8 <digits.0+0x2e8>
    .word 0xfffff097    # 80000f50: auipc	ra,0xfffff
    .word 0x430080e7    # 80000f54: jalr	1072(ra) # 80000380 <obs_kv>
    .word 0x0a013583    # 80000f58: ld	a1,160(sp)
    .word 0x00001517    # 80000f5c: auipc	a0,0x1
    .word 0xb9450513    # 80000f60: addi	a0,a0,-1132 # 80001af0 <digits.0+0x2f0>
    .word 0xfffff097    # 80000f64: auipc	ra,0xfffff
    .word 0x41c080e7    # 80000f68: jalr	1052(ra) # 80000380 <obs_kv>
    .word 0x0b013583    # 80000f6c: ld	a1,176(sp)
    .word 0x00001517    # 80000f70: auipc	a0,0x1
    .word 0xb8850513    # 80000f74: addi	a0,a0,-1144 # 80001af8 <digits.0+0x2f8>
    .word 0xfffff097    # 80000f78: auipc	ra,0xfffff
    .word 0x408080e7    # 80000f7c: jalr	1032(ra) # 80000380 <obs_kv>
    .word 0x09813583    # 80000f80: ld	a1,152(sp)
    .word 0x00001517    # 80000f84: auipc	a0,0x1
    .word 0xb7c50513    # 80000f88: addi	a0,a0,-1156 # 80001b00 <digits.0+0x300>
    .word 0xfffff097    # 80000f8c: auipc	ra,0xfffff
    .word 0x3f4080e7    # 80000f90: jalr	1012(ra) # 80000380 <obs_kv>
    .word 0x09013583    # 80000f94: ld	a1,144(sp)
    .word 0x00001517    # 80000f98: auipc	a0,0x1
    .word 0xb7050513    # 80000f9c: addi	a0,a0,-1168 # 80001b08 <digits.0+0x308>
    .word 0xfffff097    # 80000fa0: auipc	ra,0xfffff
    .word 0x3e0080e7    # 80000fa4: jalr	992(ra) # 80000380 <obs_kv>
    .word 0x000c8593    # 80000fa8: mv	a1,s9
    .word 0x00001517    # 80000fac: auipc	a0,0x1
    .word 0xb6450513    # 80000fb0: addi	a0,a0,-1180 # 80001b10 <digits.0+0x310>
    .word 0xfffff097    # 80000fb4: auipc	ra,0xfffff
    .word 0x3cc080e7    # 80000fb8: jalr	972(ra) # 80000380 <obs_kv>
    .word 0x00048593    # 80000fbc: mv	a1,s1
    .word 0x00001517    # 80000fc0: auipc	a0,0x1
    .word 0xb5850513    # 80000fc4: addi	a0,a0,-1192 # 80001b18 <digits.0+0x318>
    .word 0xfffff097    # 80000fc8: auipc	ra,0xfffff
    .word 0x3b8080e7    # 80000fcc: jalr	952(ra) # 80000380 <obs_kv>
    .word 0xfffff097    # 80000fd0: auipc	ra,0xfffff
    .word 0x46c080e7    # 80000fd4: jalr	1132(ra) # 8000043c <obs_end>
    .word 0x16813083    # 80000fd8: ld	ra,360(sp)
    .word 0x16013403    # 80000fdc: ld	s0,352(sp)
    .word 0x15013903    # 80000fe0: ld	s2,336(sp)
    .word 0x14813983    # 80000fe4: ld	s3,328(sp)
    .word 0x14013a03    # 80000fe8: ld	s4,320(sp)
    .word 0x13813a83    # 80000fec: ld	s5,312(sp)
    .word 0x13013b03    # 80000ff0: ld	s6,304(sp)
    .word 0x12813b83    # 80000ff4: ld	s7,296(sp)
    .word 0x12013c03    # 80000ff8: ld	s8,288(sp)
    .word 0x11813c83    # 80000ffc: ld	s9,280(sp)
    .word 0x11013d03    # 80001000: ld	s10,272(sp)
    .word 0x00048513    # 80001004: mv	a0,s1
    .word 0x15813483    # 80001008: ld	s1,344(sp)
    .word 0x17010113    # 8000100c: addi	sp,sp,368
    .word 0x00008067    # 80001010: ret
    .word 0x07013683    # 80001014: ld	a3,112(sp)
    .word 0x00100713    # 80001018: li	a4,1
    .word 0x02071713    # 8000101c: slli	a4,a4,0x20
    .word 0xdce690e3    # 80001020: bne	a3,a4,80000de0 <trial+0x220>
    .word 0xda079ee3    # 80001024: bnez	a5,80000de0 <trial+0x220>
    .word 0x00200c93    # 80001028: li	s9,2
    .word 0xdc0910e3    # 8000102c: bnez	s2,80000dec <trial+0x22c>
    .word 0x0014849b    # 80001030: addiw	s1,s1,1
    .word 0xdb9ff06f    # 80001034: j	80000dec <trial+0x22c>
    .word 0x00ca5793    # 80001038: srli	a5,s4,0xc
    .word 0x00a79793    # 8000103c: slli	a5,a5,0xa
    .word 0x0017e793    # 80001040: ori	a5,a5,1
    .word 0x00005b17    # 80001044: auipc	s6,0x5
    .word 0xfbcb0b13    # 80001048: addi	s6,s6,-68 # 80006000 <l1_a>
    .word 0x00fb3023    # 8000104c: sd	a5,0(s6)
    .word 0x000b8793    # 80001050: mv	a5,s7
    .word 0x00fa3023    # 80001054: sd	a5,0(s4)
    .word 0xbfdff06f    # 80001058: j	80000c54 <trial+0x94>
    .word 0x00003a17    # 8000105c: auipc	s4,0x3
    .word 0xfa4a0a13    # 80001060: addi	s4,s4,-92 # 80004000 <l0_a>
    .word 0x00ca5713    # 80001064: srli	a4,s4,0xc
    .word 0x00a71713    # 80001068: slli	a4,a4,0xa
    .word 0x009a3023    # 8000106c: sd	s1,0(s4)
    .word 0x00176713    # 80001070: ori	a4,a4,1
    .word 0x00005b17    # 80001074: auipc	s6,0x5
    .word 0xf8cb0b13    # 80001078: addi	s6,s6,-116 # 80006000 <l1_a>
    .word 0x0057e793    # 8000107c: ori	a5,a5,5
    .word 0x00eb3023    # 80001080: sd	a4,0(s6)
    .word 0x00078b93    # 80001084: mv	s7,a5
    .word 0x00fa3023    # 80001088: sd	a5,0(s4)
    .word 0xbc9ff06f    # 8000108c: j	80000c54 <trial+0x94>
    .word 0x03013703    # 80001090: ld	a4,48(sp)
    .word 0x02049793    # 80001094: slli	a5,s1,0x20
    .word 0xd2f710e3    # 80001098: bne	a4,a5,80000db8 <trial+0x1f8>
    .word 0x01013483    # 8000109c: ld	s1,16(sp)
    .word 0x009034b3    # 800010a0: snez	s1,s1
    .word 0xd15ff06f    # 800010a4: j	80000db8 <trial+0x1f8>
    .word 0xd00900e3    # 800010a8: beqz	s2,80000da8 <trial+0x1e8>
    .word 0xce098ee3    # 800010ac: beqz	s3,80000da8 <trial+0x1e8>
    .word 0xb0002cf3    # 800010b0: csrr	s9,mcycle
    .word 0xb02024f3    # 800010b4: csrr	s1,minstret
    .word 0x2e6977b7    # 800010b8: lui	a5,0x2e697
    .word 0xf7278793    # 800010bc: addi	a5,a5,-142 # 2e696f72 <_start-0x5196908e>
    .word 0x0cf13423    # 800010c0: sd	a5,200(sp)
    .word 0x0c013823    # 800010c4: sd	zero,208(sp)
    .word 0x0c013c23    # 800010c8: sd	zero,216(sp)
    .word 0x0e013023    # 800010cc: sd	zero,224(sp)
    .word 0x0e013423    # 800010d0: sd	zero,232(sp)
    .word 0x0e013823    # 800010d4: sd	zero,240(sp)
    .word 0x0e013c23    # 800010d8: sd	zero,248(sp)
    .word 0x10013023    # 800010dc: sd	zero,256(sp)
    .word 0x10012423    # 800010e0: sw	zero,264(sp)
    .word 0x0cc10513    # 800010e4: addi	a0,sp,204
    .word 0x05f00713    # 800010e8: li	a4,95
    .word 0x06300593    # 800010ec: li	a1,99
    .word 0x00001617    # 800010f0: auipc	a2,0x1
    .word 0x95060613    # 800010f4: addi	a2,a2,-1712 # 80001a40 <digits.0+0x240>
    .word 0x00001817    # 800010f8: auipc	a6,0x1
    .word 0x98680813    # 800010fc: addi	a6,a6,-1658 # 80001a7e <digits.0+0x27e>
    .word 0x01900893    # 80001100: li	a7,25
    .word 0x03200e13    # 80001104: li	t3,50
    .word 0x00001317    # 80001108: auipc	t1,0x1
    .word 0xaa033303    # 8000110c: ld	t1,-1376(t1) # 80001ba8 <digits.0+0x3a8>
    .word 0xfdf77793    # 80001110: andi	a5,a4,-33
    .word 0xfbf7879b    # 80001114: addiw	a5,a5,-65
    .word 0xfd37069b    # 80001118: addiw	a3,a4,-45
    .word 0x00b50023    # 8000111c: sb	a1,0(a0)
    .word 0x0ff7f793    # 80001120: zext.b	a5,a5
    .word 0x00070593    # 80001124: mv	a1,a4
    .word 0x0ff6f693    # 80001128: zext.b	a3,a3
    .word 0x28070663    # 8000112c: beqz	a4,800013b8 <trial+0x7f8>
    .word 0x01060c63    # 80001130: beq	a2,a6,80001148 <trial+0x588>
    .word 0x00160613    # 80001134: addi	a2,a2,1
    .word 0x0ef8f063    # 80001138: bgeu	a7,a5,80001218 <trial+0x658>
    .word 0x00d357b3    # 8000113c: srl	a5,t1,a3
    .word 0x0017f793    # 80001140: andi	a5,a5,1
    .word 0x0cde7863    # 80001144: bgeu	t3,a3,80001214 <trial+0x654>
    .word 0x00001517    # 80001148: auipc	a0,0x1
    .word 0x9d850513    # 8000114c: addi	a0,a0,-1576 # 80001b20 <digits.0+0x320>
    .word 0xfffff097    # 80001150: auipc	ra,0xfffff
    .word 0x198080e7    # 80001154: jalr	408(ra) # 800002e8 <obs_begin>
    .word 0x000c8593    # 80001158: mv	a1,s9
    .word 0x00001517    # 8000115c: auipc	a0,0x1
    .word 0x8f450513    # 80001160: addi	a0,a0,-1804 # 80001a50 <digits.0+0x250>
    .word 0xfffff097    # 80001164: auipc	ra,0xfffff
    .word 0x21c080e7    # 80001168: jalr	540(ra) # 80000380 <obs_kv>
    .word 0x00048593    # 8000116c: mv	a1,s1
    .word 0x00001517    # 80001170: auipc	a0,0x1
    .word 0x8e850513    # 80001174: addi	a0,a0,-1816 # 80001a58 <digits.0+0x258>
    .word 0xfffff097    # 80001178: auipc	ra,0xfffff
    .word 0x208080e7    # 8000117c: jalr	520(ra) # 80000380 <obs_kv>
    .word 0xfffff097    # 80001180: auipc	ra,0xfffff
    .word 0x2bc080e7    # 80001184: jalr	700(ra) # 8000043c <obs_end>
    .word 0xc21ff06f    # 80001188: j	80000da8 <trial+0x1e8>
    .word 0xae090ce3    # 8000118c: beqz	s2,80000c84 <trial+0xc4>
    .word 0x0c099063    # 80001190: bnez	s3,80001250 <trial+0x690>
    .word 0x00100793    # 80001194: li	a5,1
    .word 0x02079593    # 80001198: slli	a1,a5,0x20
    .word 0x00f13423    # 8000119c: sd	a5,8(sp)
    .word 0xfff00793    # 800011a0: li	a5,-1
    .word 0x02f13023    # 800011a4: sd	a5,32(sp)
    .word 0x0000ac97    # 800011a8: auipc	s9,0xa
    .word 0xe90c8c93    # 800011ac: addi	s9,s9,-368 # 8000b038 <platform_guest_active_result>
    .word 0x00810793    # 800011b0: addi	a5,sp,8
    .word 0x00000613    # 800011b4: li	a2,0
    .word 0x00000517    # 800011b8: auipc	a0,0x0
    .word 0x60450513    # 800011bc: addi	a0,a0,1540 # 800017bc <hs_ld_leaf>
    .word 0x00fcb023    # 800011c0: sd	a5,0(s9)
    .word 0x00013823    # 800011c4: sd	zero,16(sp)
    .word 0x00013c23    # 800011c8: sd	zero,24(sp)
    .word 0x02013423    # 800011cc: sd	zero,40(sp)
    .word 0x02013823    # 800011d0: sd	zero,48(sp)
    .word 0x02013c23    # 800011d4: sd	zero,56(sp)
    .word 0x04013023    # 800011d8: sd	zero,64(sp)
    .word 0x00000097    # 800011dc: auipc	ra,0x0
    .word 0x528080e7    # 800011e0: jalr	1320(ra) # 80001704 <hs_enter>
    .word 0x0000a797    # 800011e4: auipc	a5,0xa
    .word 0xe407ba23    # 800011e8: sd	zero,-428(a5) # 8000b038 <platform_guest_active_result>
    .word 0x00ca5793    # 800011ec: srli	a5,s4,0xc
    .word 0x00a79793    # 800011f0: slli	a5,a5,0xa
    .word 0x009a3023    # 800011f4: sd	s1,0(s4)
    .word 0x0017e793    # 800011f8: ori	a5,a5,1
    .word 0x00fb3023    # 800011fc: sd	a5,0(s6)
    .word 0x0330000f    # 80001200: fence	rw,rw
    .word 0x00100513    # 80001204: li	a0,1
    .word 0x00000097    # 80001208: auipc	ra,0x0
    .word 0x5e0080e7    # 8000120c: jalr	1504(ra) # 800017e8 <sfence_vma_asid>
    .word 0xaedff06f    # 80001210: j	80000cfc <trial+0x13c>
    .word 0xf2078ae3    # 80001214: beqz	a5,80001148 <trial+0x588>
    .word 0x00164703    # 80001218: lbu	a4,1(a2)
    .word 0x00150513    # 8000121c: addi	a0,a0,1
    .word 0xef1ff06f    # 80001220: j	80001110 <trial+0x550>
    .word 0x00ca5713    # 80001224: srli	a4,s4,0xc
    .word 0x00a71713    # 80001228: slli	a4,a4,0xa
    .word 0x0017eb93    # 8000122c: ori	s7,a5,1
    .word 0x009a3023    # 80001230: sd	s1,0(s4)
    .word 0x00176793    # 80001234: ori	a5,a4,1
    .word 0x00005b17    # 80001238: auipc	s6,0x5
    .word 0xdc8b0b13    # 8000123c: addi	s6,s6,-568 # 80006000 <l1_a>
    .word 0x00fb3023    # 80001240: sd	a5,0(s6)
    .word 0x000b8793    # 80001244: mv	a5,s7
    .word 0x00fa3023    # 80001248: sd	a5,0(s4)
    .word 0xa09ff06f    # 8000124c: j	80000c54 <trial+0x94>
    .word 0xb0002c73    # 80001250: csrr	s8,mcycle
    .word 0xb02024f3    # 80001254: csrr	s1,minstret
    .word 0x2e6977b7    # 80001258: lui	a5,0x2e697
    .word 0xf7278793    # 8000125c: addi	a5,a5,-142 # 2e696f72 <_start-0x5196908e>
    .word 0x0cf13423    # 80001260: sd	a5,200(sp)
    .word 0x0c013823    # 80001264: sd	zero,208(sp)
    .word 0x0c013c23    # 80001268: sd	zero,216(sp)
    .word 0x0e013023    # 8000126c: sd	zero,224(sp)
    .word 0x0e013423    # 80001270: sd	zero,232(sp)
    .word 0x0e013823    # 80001274: sd	zero,240(sp)
    .word 0x0e013c23    # 80001278: sd	zero,248(sp)
    .word 0x10013023    # 8000127c: sd	zero,256(sp)
    .word 0x10012423    # 80001280: sw	zero,264(sp)
    .word 0x0cc10513    # 80001284: addi	a0,sp,204
    .word 0x05f00713    # 80001288: li	a4,95
    .word 0x06300593    # 8000128c: li	a1,99
    .word 0x00000617    # 80001290: auipc	a2,0x0
    .word 0x7b060613    # 80001294: addi	a2,a2,1968 # 80001a40 <digits.0+0x240>
    .word 0x00000817    # 80001298: auipc	a6,0x0
    .word 0x7e680813    # 8000129c: addi	a6,a6,2022 # 80001a7e <digits.0+0x27e>
    .word 0x01900893    # 800012a0: li	a7,25
    .word 0x03200e13    # 800012a4: li	t3,50
    .word 0x00001317    # 800012a8: auipc	t1,0x1
    .word 0x90033303    # 800012ac: ld	t1,-1792(t1) # 80001ba8 <digits.0+0x3a8>
    .word 0xfdf77793    # 800012b0: andi	a5,a4,-33
    .word 0xfbf7879b    # 800012b4: addiw	a5,a5,-65
    .word 0xfd37069b    # 800012b8: addiw	a3,a4,-45
    .word 0x00b50023    # 800012bc: sb	a1,0(a0)
    .word 0x0ff7f793    # 800012c0: zext.b	a5,a5
    .word 0x00070593    # 800012c4: mv	a1,a4
    .word 0x0ff6f693    # 800012c8: zext.b	a3,a3
    .word 0x0c070463    # 800012cc: beqz	a4,80001394 <trial+0x7d4>
    .word 0x01060c63    # 800012d0: beq	a2,a6,800012e8 <trial+0x728>
    .word 0x00160613    # 800012d4: addi	a2,a2,1
    .word 0x0af8f863    # 800012d8: bgeu	a7,a5,80001388 <trial+0x7c8>
    .word 0x00d357b3    # 800012dc: srl	a5,t1,a3
    .word 0x0017f793    # 800012e0: andi	a5,a5,1
    .word 0x0ade7063    # 800012e4: bgeu	t3,a3,80001384 <trial+0x7c4>
    .word 0x00001517    # 800012e8: auipc	a0,0x1
    .word 0x84050513    # 800012ec: addi	a0,a0,-1984 # 80001b28 <digits.0+0x328>
    .word 0xfffff097    # 800012f0: auipc	ra,0xfffff
    .word 0xff8080e7    # 800012f4: jalr	-8(ra) # 800002e8 <obs_begin>
    .word 0x00000517    # 800012f8: auipc	a0,0x0
    .word 0x75850513    # 800012fc: addi	a0,a0,1880 # 80001a50 <digits.0+0x250>
    .word 0x000c0593    # 80001300: mv	a1,s8
    .word 0xfffff097    # 80001304: auipc	ra,0xfffff
    .word 0x07c080e7    # 80001308: jalr	124(ra) # 80000380 <obs_kv>
    .word 0x00048593    # 8000130c: mv	a1,s1
    .word 0x00000517    # 80001310: auipc	a0,0x0
    .word 0x74850513    # 80001314: addi	a0,a0,1864 # 80001a58 <digits.0+0x258>
    .word 0xfffff097    # 80001318: auipc	ra,0xfffff
    .word 0x068080e7    # 8000131c: jalr	104(ra) # 80000380 <obs_kv>
    .word 0xfffff097    # 80001320: auipc	ra,0xfffff
    .word 0x11c080e7    # 80001324: jalr	284(ra) # 8000043c <obs_end>
    .word 0x00100793    # 80001328: li	a5,1
    .word 0x02079593    # 8000132c: slli	a1,a5,0x20
    .word 0x00f13423    # 80001330: sd	a5,8(sp)
    .word 0xfff00793    # 80001334: li	a5,-1
    .word 0x02f13023    # 80001338: sd	a5,32(sp)
    .word 0x0000ac97    # 8000133c: auipc	s9,0xa
    .word 0xcfcc8c93    # 80001340: addi	s9,s9,-772 # 8000b038 <platform_guest_active_result>
    .word 0x00810793    # 80001344: addi	a5,sp,8
    .word 0x00000613    # 80001348: li	a2,0
    .word 0x00000517    # 8000134c: auipc	a0,0x0
    .word 0x47050513    # 80001350: addi	a0,a0,1136 # 800017bc <hs_ld_leaf>
    .word 0x00fcb023    # 80001354: sd	a5,0(s9)
    .word 0x00013823    # 80001358: sd	zero,16(sp)
    .word 0x00013c23    # 8000135c: sd	zero,24(sp)
    .word 0x02013423    # 80001360: sd	zero,40(sp)
    .word 0x02013823    # 80001364: sd	zero,48(sp)
    .word 0x02013c23    # 80001368: sd	zero,56(sp)
    .word 0x04013023    # 8000136c: sd	zero,64(sp)
    .word 0x00000097    # 80001370: auipc	ra,0x0
    .word 0x394080e7    # 80001374: jalr	916(ra) # 80001704 <hs_enter>
    .word 0x0000a797    # 80001378: auipc	a5,0xa
    .word 0xcc07b023    # 8000137c: sd	zero,-832(a5) # 8000b038 <platform_guest_active_result>
    .word 0x961ff06f    # 80001380: j	80000ce0 <trial+0x120>
    .word 0xf60782e3    # 80001384: beqz	a5,800012e8 <trial+0x728>
    .word 0x00164703    # 80001388: lbu	a4,1(a2)
    .word 0x00150513    # 8000138c: addi	a0,a0,1
    .word 0xf21ff06f    # 80001390: j	800012b0 <trial+0x6f0>
    .word 0x00000517    # 80001394: auipc	a0,0x0
    .word 0x79450513    # 80001398: addi	a0,a0,1940 # 80001b28 <digits.0+0x328>
    .word 0xfffff097    # 8000139c: auipc	ra,0xfffff
    .word 0xf4c080e7    # 800013a0: jalr	-180(ra) # 800002e8 <obs_begin>
    .word 0x00100593    # 800013a4: li	a1,1
    .word 0x0c810513    # 800013a8: addi	a0,sp,200
    .word 0xfffff097    # 800013ac: auipc	ra,0xfffff
    .word 0xfd4080e7    # 800013b0: jalr	-44(ra) # 80000380 <obs_kv>
    .word 0xf45ff06f    # 800013b4: j	800012f8 <trial+0x738>
    .word 0x00000517    # 800013b8: auipc	a0,0x0
    .word 0x76850513    # 800013bc: addi	a0,a0,1896 # 80001b20 <digits.0+0x320>
    .word 0xfffff097    # 800013c0: auipc	ra,0xfffff
    .word 0xf28080e7    # 800013c4: jalr	-216(ra) # 800002e8 <obs_begin>
    .word 0x00100593    # 800013c8: li	a1,1
    .word 0x0c810513    # 800013cc: addi	a0,sp,200
    .word 0xfffff097    # 800013d0: auipc	ra,0xfffff
    .word 0xfb0080e7    # 800013d4: jalr	-80(ra) # 80000380 <obs_kv>
    .word 0xd81ff06f    # 800013d8: j	80001158 <trial+0x598>
    .word 0xf4010113    # 800013dc: addi	sp,sp,-192
    .word 0x0a113c23    # 800013e0: sd	ra,184(sp)
    .word 0x0a813823    # 800013e4: sd	s0,176(sp)
    .word 0x0a913423    # 800013e8: sd	s1,168(sp)
    .word 0x0b213023    # 800013ec: sd	s2,160(sp)
    .word 0x09313c23    # 800013f0: sd	s3,152(sp)
    .word 0x09413823    # 800013f4: sd	s4,144(sp)
    .word 0x09513423    # 800013f8: sd	s5,136(sp)
    .word 0x09613023    # 800013fc: sd	s6,128(sp)
    .word 0x07713c23    # 80001400: sd	s7,120(sp)
    .word 0x07813823    # 80001404: sd	s8,112(sp)
    .word 0x07913423    # 80001408: sd	s9,104(sp)
    .word 0xfffff097    # 8000140c: auipc	ra,0xfffff
    .word 0xd68080e7    # 80001410: jalr	-664(ra) # 80000174 <platform_init_uart>
    .word 0xfffff097    # 80001414: auipc	ra,0xfffff
    .word 0x05c080e7    # 80001418: jalr	92(ra) # 80000470 <platform_install_trap>
    .word 0xfffff097    # 8000141c: auipc	ra,0xfffff
    .word 0x460080e7    # 80001420: jalr	1120(ra) # 8000087c <platform_trap_premise_check>
    .word 0xfffff097    # 80001424: auipc	ra,0xfffff
    .word 0x4b8080e7    # 80001428: jalr	1208(ra) # 800008dc <platform_trap_canary>
    .word 0x00000513    # 8000142c: li	a0,0
    .word 0xfffff097    # 80001430: auipc	ra,0xfffff
    .word 0x5bc080e7    # 80001434: jalr	1468(ra) # 800009ec <platform_guest_prepare_bare>
    .word 0x00002417    # 80001438: auipc	s0,0x2
    .word 0xbc840413    # 8000143c: addi	s0,s0,-1080 # 80003000 <buf>
    .word 0x00000497    # 80001440: auipc	s1,0x0
    .word 0x7704b483    # 80001444: ld	s1,1904(s1) # 80001bb0 <digits.0+0x3b0>
    .word 0x00008517    # 80001448: auipc	a0,0x8
    .word 0xbb850513    # 8000144c: addi	a0,a0,-1096 # 80009000 <root1>
    .word 0x00943023    # 80001450: sd	s1,0(s0)
    .word 0xfffff097    # 80001454: auipc	ra,0xfffff
    .word 0x718080e7    # 80001458: jalr	1816(ra) # 80000b6c <map_identity>
    .word 0x00009517    # 8000145c: auipc	a0,0x9
    .word 0xba450513    # 80001460: addi	a0,a0,-1116 # 8000a000 <root2>
    .word 0xfffff097    # 80001464: auipc	ra,0xfffff
    .word 0x708080e7    # 80001468: jalr	1800(ra) # 80000b6c <map_identity>
    .word 0x00005797    # 8000146c: auipc	a5,0x5
    .word 0xb9478793    # 80001470: addi	a5,a5,-1132 # 80006000 <l1_a>
    .word 0x00006517    # 80001474: auipc	a0,0x6
    .word 0xb8c50513    # 80001478: addi	a0,a0,-1140 # 80007000 <l1_b>
    .word 0x00c7d793    # 8000147c: srli	a5,a5,0xc
    .word 0x00004597    # 80001480: auipc	a1,0x4
    .word 0xb8058593    # 80001484: addi	a1,a1,-1152 # 80005000 <l0_b>
    .word 0x00c55613    # 80001488: srli	a2,a0,0xc
    .word 0x00a79793    # 8000148c: slli	a5,a5,0xa
    .word 0x0017e793    # 80001490: ori	a5,a5,1
    .word 0x00008717    # 80001494: auipc	a4,0x8
    .word 0xb6c70713    # 80001498: addi	a4,a4,-1172 # 80009000 <root1>
    .word 0x00c5d693    # 8000149c: srli	a3,a1,0xc
    .word 0x00a61613    # 800014a0: slli	a2,a2,0xa
    .word 0x02f73023    # 800014a4: sd	a5,32(a4)
    .word 0x00166613    # 800014a8: ori	a2,a2,1
    .word 0x00c45793    # 800014ac: srli	a5,s0,0xc
    .word 0x00a69693    # 800014b0: slli	a3,a3,0xa
    .word 0x00009817    # 800014b4: auipc	a6,0x9
    .word 0xb6c83623    # 800014b8: sd	a2,-1172(a6) # 8000a020 <root2+0x20>
    .word 0x0016e693    # 800014bc: ori	a3,a3,1
    .word 0x00a79793    # 800014c0: slli	a5,a5,0xa
    .word 0x00d53023    # 800014c4: sd	a3,0(a0)
    .word 0x0c77e793    # 800014c8: ori	a5,a5,199
    .word 0x00f5b023    # 800014cc: sd	a5,0(a1)
    .word 0x800017b7    # 800014d0: lui	a5,0x80001
    .word 0x02079793    # 800014d4: slli	a5,a5,0x20
    .word 0x00c75713    # 800014d8: srli	a4,a4,0xc
    .word 0x00f76733    # 800014dc: or	a4,a4,a5
    .word 0x18071073    # 800014e0: csrw	satp,a4
    .word 0x00000097    # 800014e4: auipc	ra,0x0
    .word 0x30c080e7    # 800014e8: jalr	780(ra) # 800017f0 <sfence_vma_allx>
    .word 0x00100793    # 800014ec: li	a5,1
    .word 0x02f13023    # 800014f0: sd	a5,32(sp)
    .word 0xfff00793    # 800014f4: li	a5,-1
    .word 0x00000613    # 800014f8: li	a2,0
    .word 0x00040593    # 800014fc: mv	a1,s0
    .word 0x00000517    # 80001500: auipc	a0,0x0
    .word 0x2bc50513    # 80001504: addi	a0,a0,700 # 800017bc <hs_ld_leaf>
    .word 0x02f13c23    # 80001508: sd	a5,56(sp)
    .word 0x02010793    # 8000150c: addi	a5,sp,32
    .word 0x0000a717    # 80001510: auipc	a4,0xa
    .word 0xb2f73423    # 80001514: sd	a5,-1240(a4) # 8000b038 <platform_guest_active_result>
    .word 0x02013423    # 80001518: sd	zero,40(sp)
    .word 0x02013823    # 8000151c: sd	zero,48(sp)
    .word 0x04013023    # 80001520: sd	zero,64(sp)
    .word 0x04013423    # 80001524: sd	zero,72(sp)
    .word 0x04013823    # 80001528: sd	zero,80(sp)
    .word 0x04013c23    # 8000152c: sd	zero,88(sp)
    .word 0x00000097    # 80001530: auipc	ra,0x0
    .word 0x1d4080e7    # 80001534: jalr	468(ra) # 80001704 <hs_enter>
    .word 0x00000517    # 80001538: auipc	a0,0x0
    .word 0x60050513    # 8000153c: addi	a0,a0,1536 # 80001b38 <digits.0+0x338>
    .word 0x0000a797    # 80001540: auipc	a5,0xa
    .word 0xae07bc23    # 80001544: sd	zero,-1288(a5) # 8000b038 <platform_guest_active_result>
    .word 0xfffff097    # 80001548: auipc	ra,0xfffff
    .word 0xda0080e7    # 8000154c: jalr	-608(ra) # 800002e8 <obs_begin>
    .word 0x03813583    # 80001550: ld	a1,56(sp)
    .word 0x00000517    # 80001554: auipc	a0,0x0
    .word 0x5ec50513    # 80001558: addi	a0,a0,1516 # 80001b40 <digits.0+0x340>
    .word 0x00200913    # 8000155c: li	s2,2
    .word 0xfffff097    # 80001560: auipc	ra,0xfffff
    .word 0xe20080e7    # 80001564: jalr	-480(ra) # 80000380 <obs_kv>
    .word 0x04813583    # 80001568: ld	a1,72(sp)
    .word 0x00000517    # 8000156c: auipc	a0,0x0
    .word 0x5dc50513    # 80001570: addi	a0,a0,1500 # 80001b48 <digits.0+0x348>
    .word 0xfffff097    # 80001574: auipc	ra,0xfffff
    .word 0xe0c080e7    # 80001578: jalr	-500(ra) # 80000380 <obs_kv>
    .word 0x03013583    # 8000157c: ld	a1,48(sp)
    .word 0x00000517    # 80001580: auipc	a0,0x0
    .word 0x5d050513    # 80001584: addi	a0,a0,1488 # 80001b50 <digits.0+0x350>
    .word 0xfffff097    # 80001588: auipc	ra,0xfffff
    .word 0xdf8080e7    # 8000158c: jalr	-520(ra) # 80000380 <obs_kv>
    .word 0x02813583    # 80001590: ld	a1,40(sp)
    .word 0x00000517    # 80001594: auipc	a0,0x0
    .word 0x5c450513    # 80001598: addi	a0,a0,1476 # 80001b58 <digits.0+0x358>
    .word 0xfffff097    # 8000159c: auipc	ra,0xfffff
    .word 0xde4080e7    # 800015a0: jalr	-540(ra) # 80000380 <obs_kv>
    .word 0xfffff097    # 800015a4: auipc	ra,0xfffff
    .word 0xe98080e7    # 800015a8: jalr	-360(ra) # 8000043c <obs_end>
    .word 0x02813783    # 800015ac: ld	a5,40(sp)
    .word 0x10078a63    # 800015b0: beqz	a5,800016c4 <main+0x2e8>
    .word 0x03013783    # 800015b4: ld	a5,48(sp)
    .word 0x10979663    # 800015b8: bne	a5,s1,800016c4 <main+0x2e8>
    .word 0x2d736bb7    # 800015bc: lui	s7,0x2d736
    .word 0x2d766b37    # 800015c0: lui	s6,0x2d766
    .word 0x00000a97    # 800015c4: auipc	s5,0x0
    .word 0x5f4a8a93    # 800015c8: addi	s5,s5,1524 # 80001bb8 <groups.0>
    .word 0x00000913    # 800015cc: li	s2,0
    .word 0x00000493    # 800015d0: li	s1,0
    .word 0x178b8b93    # 800015d4: addi	s7,s7,376 # 2d736178 <_start-0x528c9e88>
    .word 0x02d00c93    # 800015d8: li	s9,45
    .word 0x06700a13    # 800015dc: li	s4,103
    .word 0x572b0b13    # 800015e0: addi	s6,s6,1394 # 2d766572 <_start-0x52899a8e>
    .word 0x00300c13    # 800015e4: li	s8,3
    .word 0x000ac983    # 800015e8: lbu	s3,0(s5)
    .word 0x00100413    # 800015ec: li	s0,1
    .word 0x03040793    # 800015f0: addi	a5,s0,48
    .word 0x00040613    # 800015f4: mv	a2,s0
    .word 0x00100693    # 800015f8: li	a3,1
    .word 0x00090593    # 800015fc: mv	a1,s2
    .word 0x00010513    # 80001600: mv	a0,sp
    .word 0x00f103a3    # 80001604: sb	a5,7(sp)
    .word 0x00f10ba3    # 80001608: sb	a5,23(sp)
    .word 0x01712023    # 8000160c: sw	s7,0(sp)
    .word 0x01310223    # 80001610: sb	s3,4(sp)
    .word 0x019102a3    # 80001614: sb	s9,5(sp)
    .word 0x01410323    # 80001618: sb	s4,6(sp)
    .word 0x00010423    # 8000161c: sb	zero,8(sp)
    .word 0x01612823    # 80001620: sw	s6,16(sp)
    .word 0x01310a23    # 80001624: sb	s3,20(sp)
    .word 0x01910aa3    # 80001628: sb	s9,21(sp)
    .word 0x01410b23    # 8000162c: sb	s4,22(sp)
    .word 0x00010c23    # 80001630: sb	zero,24(sp)
    .word 0xfffff097    # 80001634: auipc	ra,0xfffff
    .word 0x58c080e7    # 80001638: jalr	1420(ra) # 80000bc0 <trial>
    .word 0x00050793    # 8000163c: mv	a5,a0
    .word 0x00040613    # 80001640: mv	a2,s0
    .word 0x00000693    # 80001644: li	a3,0
    .word 0x00090593    # 80001648: mv	a1,s2
    .word 0x01010513    # 8000164c: addi	a0,sp,16
    .word 0x009784bb    # 80001650: addw	s1,a5,s1
    .word 0xfffff097    # 80001654: auipc	ra,0xfffff
    .word 0x56c080e7    # 80001658: jalr	1388(ra) # 80000bc0 <trial>
    .word 0x00a484bb    # 8000165c: addw	s1,s1,a0
    .word 0x08041e63    # 80001660: bnez	s0,800016fc <main+0x320>
    .word 0x0019091b    # 80001664: addiw	s2,s2,1
    .word 0x001a8a93    # 80001668: addi	s5,s5,1
    .word 0xf7891ee3    # 8000166c: bne	s2,s8,800015e8 <main+0x20c>
    .word 0x00000517    # 80001670: auipc	a0,0x0
    .word 0x4f050513    # 80001674: addi	a0,a0,1264 # 80001b60 <digits.0+0x360>
    .word 0xfffff097    # 80001678: auipc	ra,0xfffff
    .word 0xc70080e7    # 8000167c: jalr	-912(ra) # 800002e8 <obs_begin>
    .word 0x00048593    # 80001680: mv	a1,s1
    .word 0x00000517    # 80001684: auipc	a0,0x0
    .word 0x4e450513    # 80001688: addi	a0,a0,1252 # 80001b68 <digits.0+0x368>
    .word 0xfffff097    # 8000168c: auipc	ra,0xfffff
    .word 0xcf4080e7    # 80001690: jalr	-780(ra) # 80000380 <obs_kv>
    .word 0x00000593    # 80001694: li	a1,0
    .word 0x00000517    # 80001698: auipc	a0,0x0
    .word 0x4e050513    # 8000169c: addi	a0,a0,1248 # 80001b78 <digits.0+0x378>
    .word 0xfffff097    # 800016a0: auipc	ra,0xfffff
    .word 0xce0080e7    # 800016a4: jalr	-800(ra) # 80000380 <obs_kv>
    .word 0xfffff097    # 800016a8: auipc	ra,0xfffff
    .word 0xd94080e7    # 800016ac: jalr	-620(ra) # 8000043c <obs_end>
    .word 0x00100793    # 800016b0: li	a5,1
    .word 0x00000717    # 800016b4: auipc	a4,0x0
    .word 0x54f73623    # 800016b8: sd	a5,1356(a4) # 80001c00 <tohost>
    .word 0x00049463    # 800016bc: bnez	s1,800016c4 <main+0x2e8>
    .word 0x00000913    # 800016c0: li	s2,0
    .word 0x0b813083    # 800016c4: ld	ra,184(sp)
    .word 0x0b013403    # 800016c8: ld	s0,176(sp)
    .word 0x0a813483    # 800016cc: ld	s1,168(sp)
    .word 0x09813983    # 800016d0: ld	s3,152(sp)
    .word 0x09013a03    # 800016d4: ld	s4,144(sp)
    .word 0x08813a83    # 800016d8: ld	s5,136(sp)
    .word 0x08013b03    # 800016dc: ld	s6,128(sp)
    .word 0x07813b83    # 800016e0: ld	s7,120(sp)
    .word 0x07013c03    # 800016e4: ld	s8,112(sp)
    .word 0x06813c83    # 800016e8: ld	s9,104(sp)
    .word 0x00090513    # 800016ec: mv	a0,s2
    .word 0x0a013903    # 800016f0: ld	s2,160(sp)
    .word 0x0c010113    # 800016f4: addi	sp,sp,192
    .word 0x00008067    # 800016f8: ret
    .word 0x00000413    # 800016fc: li	s0,0
    .word 0xef1ff06f    # 80001700: j	800015f0 <main+0x214>
    .word 0xf9010113    # 80001704: addi	sp,sp,-112
    .word 0x00113023    # 80001708: sd	ra,0(sp)
    .word 0x00813423    # 8000170c: sd	s0,8(sp)
    .word 0x00913823    # 80001710: sd	s1,16(sp)
    .word 0x01213c23    # 80001714: sd	s2,24(sp)
    .word 0x03313023    # 80001718: sd	s3,32(sp)
    .word 0x03413423    # 8000171c: sd	s4,40(sp)
    .word 0x03513823    # 80001720: sd	s5,48(sp)
    .word 0x03613c23    # 80001724: sd	s6,56(sp)
    .word 0x05713023    # 80001728: sd	s7,64(sp)
    .word 0x05813423    # 8000172c: sd	s8,72(sp)
    .word 0x05913823    # 80001730: sd	s9,80(sp)
    .word 0x05a13c23    # 80001734: sd	s10,88(sp)
    .word 0x07b13023    # 80001738: sd	s11,96(sp)
    .word 0x300022f3    # 8000173c: csrr	t0,mstatus
    .word 0x06513423    # 80001740: sd	t0,104(sp)
    .word 0x34151073    # 80001744: csrw	mepc,a0
    .word 0x300022f3    # 80001748: csrr	t0,mstatus
    .word 0x00300313    # 8000174c: li	t1,3
    .word 0x00b31313    # 80001750: slli	t1,t1,0xb
    .word 0x00100393    # 80001754: li	t2,1
    .word 0x02739393    # 80001758: slli	t2,t2,0x27
    .word 0x00736333    # 8000175c: or	t1,t1,t2
    .word 0x00100393    # 80001760: li	t2,1
    .word 0x01139393    # 80001764: slli	t2,t2,0x11
    .word 0x00736333    # 80001768: or	t1,t1,t2
    .word 0x00100393    # 8000176c: li	t2,1
    .word 0x00739393    # 80001770: slli	t2,t2,0x7
    .word 0x00736333    # 80001774: or	t1,t1,t2
    .word 0x00100393    # 80001778: li	t2,1
    .word 0x00539393    # 8000177c: slli	t2,t2,0x5
    .word 0x00736333    # 80001780: or	t1,t1,t2
    .word 0x00100393    # 80001784: li	t2,1
    .word 0x00339393    # 80001788: slli	t2,t2,0x3
    .word 0x00736333    # 8000178c: or	t1,t1,t2
    .word 0xfff34313    # 80001790: not	t1,t1
    .word 0x0062f2b3    # 80001794: and	t0,t0,t1
    .word 0x00100313    # 80001798: li	t1,1
    .word 0x00b31313    # 8000179c: slli	t1,t1,0xb
    .word 0x0062e2b3    # 800017a0: or	t0,t0,t1
    .word 0x30029073    # 800017a4: csrw	mstatus,t0
    .word 0x30401073    # 800017a8: csrw	mie,zero
    .word 0x00058513    # 800017ac: mv	a0,a1
    .word 0x00060593    # 800017b0: mv	a1,a2
    .word 0x00000893    # 800017b4: li	a7,0
    .word 0x30200073    # 800017b8: mret
    .word 0x00053503    # 800017bc: ld	a0,0(a0)
    .word 0x011d58b7    # 800017c0: lui	a7,0x11d5
    .word 0x5158889b    # 800017c4: addiw	a7,a7,1301 # 11d5515 <_start-0x7ee2aaeb>
    .word 0x00c89893    # 800017c8: slli	a7,a7,0xc
    .word 0x4d588893    # 800017cc: addi	a7,a7,1237
    .word 0x00e89893    # 800017d0: slli	a7,a7,0xe
    .word 0x43588893    # 800017d4: addi	a7,a7,1077
    .word 0x00c89893    # 800017d8: slli	a7,a7,0xc
    .word 0xb3188893    # 800017dc: addi	a7,a7,-1231
    .word 0x00000073    # 800017e0: ecall
    .word 0x0000006f    # 800017e4: j	800017e4 <hs_ld_leaf+0x28>
    .word 0x12a00073    # 800017e8: sfence.vma	zero,a0
    .word 0x00008067    # 800017ec: ret
    .word 0x12000073    # 800017f0: sfence.vma
    .word 0x00008067    # 800017f4: ret

.section .rodata, "a", @progbits
    .word 0x2053424f    # 800017f8
    .word 0x00000000    # 800017fc
    .word 0x33323130    # 80001800
    .word 0x37363534    # 80001804
    .word 0x62613938    # 80001808
    .word 0x66656463    # 8000180c
    .word 0x00000000    # 80001810
    .word 0x00000000    # 80001814
    .word 0x70617274    # 80001818
    .word 0x61636d2e    # 8000181c
    .word 0x3d657375    # 80001820
    .word 0x00007830    # 80001824
    .word 0x70617274    # 80001828
    .word 0x70656d2e    # 8000182c
    .word 0x78303d63    # 80001830
    .word 0x00000000    # 80001834
    .word 0x70617274    # 80001838
    .word 0x76746d2e    # 8000183c
    .word 0x303d6c61    # 80001840
    .word 0x00000078    # 80001844
    .word 0x70617274    # 80001848
    .word 0x7078652e    # 8000184c
    .word 0x65746365    # 80001850
    .word 0x65793d64    # 80001854
    .word 0x00000a73    # 80001858
    .word 0x00000000    # 8000185c
    .word 0x70617274    # 80001860
    .word 0x7078652e    # 80001864
    .word 0x65746365    # 80001868
    .word 0x6f6e3d64    # 8000186c
    .word 0x0000000a    # 80001870
    .word 0x00000000    # 80001874
    .word 0x70617274    # 80001878
    .word 0x6572702e    # 8000187c
    .word 0x6573696d    # 80001880
    .word 0x76746d2e    # 80001884
    .word 0x303d6365    # 80001888
    .word 0x00000078    # 8000188c
    .word 0x70617274    # 80001890
    .word 0x6572702e    # 80001894
    .word 0x6573696d    # 80001898
    .word 0x4941463d    # 8000189c
    .word 0x746d204c    # 800018a0
    .word 0x20636576    # 800018a4
    .word 0x30207369    # 800018a8
    .word 0x7274203a    # 800018ac
    .word 0x702d7061    # 800018b0
    .word 0x6973736f    # 800018b4
    .word 0x20656c62    # 800018b8
    .word 0x626f7270    # 800018bc
    .word 0x72207365    # 800018c0
    .word 0x69757165    # 800018c4
    .word 0x61206572    # 800018c8
    .word 0x6e69206e    # 800018cc
    .word 0x6c617473    # 800018d0
    .word 0x2064656c    # 800018d4
    .word 0x70617274    # 800018d8
    .word 0x74617020    # 800018dc
    .word 0x69662068    # 800018e0
    .word 0x20747372    # 800018e4
    .word 0x616c7028    # 800018e8
    .word 0x726f6674    # 800018ec
    .word 0x6e695f6d    # 800018f0
    .word 0x6c617473    # 800018f4
    .word 0x72745f6c    # 800018f8
    .word 0x0a297061    # 800018fc
    .word 0x00000000    # 80001900
    .word 0x00000000    # 80001904
    .word 0x70617274    # 80001908
    .word 0x6572702e    # 8000190c
    .word 0x6573696d    # 80001910
    .word 0x5341503d    # 80001914
    .word 0x00000a53    # 80001918
    .word 0x00000000    # 8000191c
    .word 0x70617274    # 80001920
    .word 0x6e61632e    # 80001924
    .word 0x2e797261    # 80001928
    .word 0x73756163    # 8000192c
    .word 0x78303d65    # 80001930
    .word 0x00000000    # 80001934
    .word 0x70617274    # 80001938
    .word 0x6e61632e    # 8000193c
    .word 0x2e797261    # 80001940
    .word 0x6370656d    # 80001944
    .word 0x0078303d    # 80001948
    .word 0x00000000    # 8000194c
    .word 0x70617274    # 80001950
    .word 0x6e61632e    # 80001954
    .word 0x2e797261    # 80001958
    .word 0x6176746d    # 8000195c
    .word 0x78303d6c    # 80001960
    .word 0x00000000    # 80001964
    .word 0x70617274    # 80001968
    .word 0x6e61632e    # 8000196c
    .word 0x3d797261    # 80001970
    .word 0x53534150    # 80001974
    .word 0x6c756620    # 80001978
    .word 0x7274206c    # 8000197c
    .word 0x64207061    # 80001980
    .word 0x76696c65    # 80001984
    .word 0x20797265    # 80001988
    .word 0x6e756f72    # 8000198c
    .word 0x72742d64    # 80001990
    .word 0x000a7069    # 80001994
    .word 0x70617274    # 80001998
    .word 0x6e61632e    # 8000199c
    .word 0x3d797261    # 800019a0
    .word 0x4c494146    # 800019a4
    .word 0x6e616320    # 800019a8
    .word 0x20797261    # 800019ac
    .word 0x74736e69    # 800019b0
    .word 0x74637572    # 800019b4
    .word 0x206e6f69    # 800019b8
    .word 0x20646964    # 800019bc
    .word 0x20746f6e    # 800019c0
    .word 0x70617274    # 800019c4
    .word 0x79632820    # 800019c8
    .word 0x20656c63    # 800019cc
    .word 0x20525343    # 800019d0
    .word 0x74697277    # 800019d4
    .word 0x656c6261    # 800019d8
    .word 0x206e6f20    # 800019dc
    .word 0x73696874    # 800019e0
    .word 0x72616820    # 800019e4
    .word 0x70203f74    # 800019e8
    .word 0x206b6369    # 800019ec
    .word 0x746f6e61    # 800019f0
    .word 0x20726568    # 800019f4
    .word 0x43204f52    # 800019f8
    .word 0x0a295253    # 800019fc
    .word 0x00000000    # 80001a00
    .word 0x00000000    # 80001a04
    .word 0x70617274    # 80001a08
    .word 0x6e61632e    # 80001a0c
    .word 0x3d797261    # 80001a10
    .word 0x4c494146    # 80001a14
    .word 0x656e7520    # 80001a18
    .word 0x63657078    # 80001a1c
    .word 0x20646574    # 80001a20
    .word 0x73756163    # 80001a24
    .word 0x73282065    # 80001a28
    .word 0x66206565    # 80001a2c
    .word 0x646c6569    # 80001a30
    .word 0x62612073    # 80001a34
    .word 0x2965766f    # 80001a38
    .word 0x0000000a    # 80001a3c
    .word 0x61785f63    # 80001a40
    .word 0x31675f73    # 80001a44
    .word 0x00000000    # 80001a48
    .word 0x00000000    # 80001a4c
    .word 0x6c637963    # 80001a50
    .word 0x00000065    # 80001a54
    .word 0x74736e69    # 80001a58
    .word 0x00746572    # 80001a5c
    .word 0x756f7267    # 80001a60
    .word 0x00000070    # 80001a64
    .word 0x00000067    # 80001a68
    .word 0x00000000    # 80001a6c
    .word 0x736f7263    # 80001a70
    .word 0x00000073    # 80001a74
    .word 0x6c756166    # 80001a78
    .word 0x00000074    # 80001a7c
    .word 0x5f657470    # 80001a80
    .word 0x6e5f316c    # 80001a84
    .word 0x0000776f    # 80001a88
    .word 0x00000000    # 80001a8c
    .word 0x5f657470    # 80001a90
    .word 0x6e5f306c    # 80001a94
    .word 0x0000776f    # 80001a98
    .word 0x00000000    # 80001a9c
    .word 0x64697361    # 80001aa0
    .word 0x74705f32    # 80001aa4
    .word 0x00000065    # 80001aa8
    .word 0x00000000    # 80001aac
    .word 0x70746173    # 80001ab0
    .word 0x00000000    # 80001ab4
    .word 0x00003163    # 80001ab8
    .word 0x00000000    # 80001abc
    .word 0x00003174    # 80001ac0
    .word 0x00000000    # 80001ac4
    .word 0x00316b6f    # 80001ac8
    .word 0x00000000    # 80001acc
    .word 0x00003263    # 80001ad0
    .word 0x00000000    # 80001ad4
    .word 0x00003274    # 80001ad8
    .word 0x00000000    # 80001adc
    .word 0x00003276    # 80001ae0
    .word 0x00000000    # 80001ae4
    .word 0x00326b6f    # 80001ae8
    .word 0x00000000    # 80001aec
    .word 0x00003363    # 80001af0
    .word 0x00000000    # 80001af4
    .word 0x00003374    # 80001af8
    .word 0x00000000    # 80001afc
    .word 0x00003376    # 80001b00
    .word 0x00000000    # 80001b04
    .word 0x00336b6f    # 80001b08
    .word 0x00000000    # 80001b0c
    .word 0x73616c6b    # 80001b10
    .word 0x00000073    # 80001b14
    .word 0x6c696166    # 80001b18
    .word 0x00000073    # 80001b1c
    .word 0x5f696f72    # 80001b20
    .word 0x00646e65    # 80001b24
    .word 0x5f696f72    # 80001b28
    .word 0x69676562    # 80001b2c
    .word 0x0000006e    # 80001b30
    .word 0x00000000    # 80001b34
    .word 0x2d6c7463    # 80001b38
    .word 0x00006469    # 80001b3c
    .word 0x00000063    # 80001b40
    .word 0x00000000    # 80001b44
    .word 0x00000074    # 80001b48
    .word 0x00000000    # 80001b4c
    .word 0x00000076    # 80001b50
    .word 0x00000000    # 80001b54
    .word 0x00006b6f    # 80001b58
    .word 0x00000000    # 80001b5c
    .word 0x656e6f64    # 80001b60
    .word 0x00000000    # 80001b64
    .word 0x75746573    # 80001b68
    .word 0x61665f70    # 80001b6c
    .word 0x00736c69    # 80001b70
    .word 0x00000000    # 80001b74
    .word 0x74737563    # 80001b78
    .word 0x635f6d6f    # 80001b7c
    .word 0x615f7273    # 80001b80
    .word 0x73656363    # 80001b84
    .word 0x00736573    # 80001b88

.section .srodata.cst8, "a", @progbits
    .word 0x50524f31    # 80001b90
    .word 0x42554c4b    # 80001b94
    .word 0x54434b31    # 80001b98
    .word 0x47554553    # 80001b9c
    .word 0xfffde777    # 80001ba0
    .word 0xffffff7f    # 80001ba4
    .word 0x00001ffb    # 80001ba8
    .word 0x00040000    # 80001bac
    .word 0x00000001    # 80001bb0
    .word 0xc0045afe    # 80001bb4

.section .srodata.groups.0, "a", @progbits
    .byte 0x61, 0x62, 0x63    # 80001bb8

.section .data, "aw", @progbits
    .word 0xffffffff    # 80001bc0
    .word 0xffffffff    # 80001bc4

.section .tohost, "aw", @progbits
    .word 0x00000000    # 80001c00
    .word 0x00000000    # 80001c04
    .word 0x00000000    # 80001c08
    .word 0x00000000    # 80001c0c
    .word 0x00000000    # 80001c10
    .word 0x00000000    # 80001c14
    .word 0x00000000    # 80001c18
    .word 0x00000000    # 80001c1c
    .word 0x00000000    # 80001c20
    .word 0x00000000    # 80001c24
    .word 0x00000000    # 80001c28
    .word 0x00000000    # 80001c2c
    .word 0x00000000    # 80001c30
    .word 0x00000000    # 80001c34
    .word 0x00000000    # 80001c38
    .word 0x00000000    # 80001c3c
    .word 0x00000000    # 80001c40
    .word 0x00000000    # 80001c44

.section .bss, "aw", @nobits
    .zero 0x9040

.section .stack, "aw", @nobits
    .zero 0x10000

