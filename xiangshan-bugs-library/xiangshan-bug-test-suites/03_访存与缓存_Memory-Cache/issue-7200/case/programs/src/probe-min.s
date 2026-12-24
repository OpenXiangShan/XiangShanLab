/*
 * Rebuildable assembly reconstructed from the constructed minimal probe-min.elf / probe-min.bin.
 * Every loadable instruction/data byte is emitted as .word/.byte directives
 * (no .incbin); section VMAs, sizes, and layout match the original image.
 * Constructed from v3_repro/probe.c (common framework unchanged): 3-trial minimal matrix with compact OBS done counters.
 */
.section .text.entry, "ax", @progbits
.globl _start
.type _start, @function
_start:
    .word 0x0001b117    # 80000000: auipc	sp,0x1b
    .word 0x06010113    # 80000004: addi	sp,sp,96 # 8001b060 <_image_end>
    .word 0xff010113    # 80000008: addi	sp,sp,-16
    .word 0x00002297    # 8000000c: auipc	t0,0x2
    .word 0xff428293    # 80000010: addi	t0,t0,-12 # 80002000 <platform_guest_bulk_context>
    .word 0x0000b317    # 80000014: auipc	t1,0xb
    .word 0x04430313    # 80000018: addi	t1,t1,68 # 8000b058 <_bss_end>
    .word 0x00628863    # 8000001c: beq	t0,t1,8000002c <_start+0x2c>
    .word 0x0002b023    # 80000020: sd	zero,0(t0)
    .word 0x00828293    # 80000024: addi	t0,t0,8
    .word 0xff5ff06f    # 80000028: j	8000001c <_start+0x1c>
    .word 0x00001097    # 8000002c: auipc	ra,0x1
    .word 0xdb0080e7    # 80000030: jalr	-592(ra) # 80000ddc <main>
    .word 0x00050293    # 80000034: mv	t0,a0
    .word 0x00028513    # 80000038: mv	a0,t0
    .word 0x0005006b    # 8000003c: .word	0x0005006b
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
    .word 0x348080e7    # 800000f0: jalr	840(ra) # 80000434 <platform_trap_dispatch>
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
    .word 0x00a00793    # 80000184: li	a5,10
    .word 0x02f50263    # 80000188: beq	a0,a5,800001ac <platform_putc+0x28>
    .word 0x40600737    # 8000018c: lui	a4,0x40600
    .word 0x00870713    # 80000190: addi	a4,a4,8 # 40600008 <_start-0x3f9ffff8>
    .word 0x00074783    # 80000194: lbu	a5,0(a4)
    .word 0x0087f793    # 80000198: andi	a5,a5,8
    .word 0xfe079ce3    # 8000019c: bnez	a5,80000194 <platform_putc+0x10>
    .word 0x406007b7    # 800001a0: lui	a5,0x40600
    .word 0x00a78223    # 800001a4: sb	a0,4(a5) # 40600004 <_start-0x3f9ffffc>
    .word 0x00008067    # 800001a8: ret
    .word 0x40600737    # 800001ac: lui	a4,0x40600
    .word 0x00870713    # 800001b0: addi	a4,a4,8 # 40600008 <_start-0x3f9ffff8>
    .word 0x00074783    # 800001b4: lbu	a5,0(a4)
    .word 0x0087f793    # 800001b8: andi	a5,a5,8
    .word 0xfe079ce3    # 800001bc: bnez	a5,800001b4 <platform_putc+0x30>
    .word 0x406007b7    # 800001c0: lui	a5,0x40600
    .word 0x00d00713    # 800001c4: li	a4,13
    .word 0x00e78223    # 800001c8: sb	a4,4(a5) # 40600004 <_start-0x3f9ffffc>
    .word 0xfc1ff06f    # 800001cc: j	8000018c <platform_putc+0x8>
    .word 0x00054683    # 800001d0: lbu	a3,0(a0)
    .word 0x02068e63    # 800001d4: beqz	a3,80000210 <platform_puts+0x40>
    .word 0x40600737    # 800001d8: lui	a4,0x40600
    .word 0x40600637    # 800001dc: lui	a2,0x40600
    .word 0x00870713    # 800001e0: addi	a4,a4,8 # 40600008 <_start-0x3f9ffff8>
    .word 0x00460613    # 800001e4: addi	a2,a2,4 # 40600004 <_start-0x3f9ffffc>
    .word 0x00a00593    # 800001e8: li	a1,10
    .word 0x00d00813    # 800001ec: li	a6,13
    .word 0x00150513    # 800001f0: addi	a0,a0,1
    .word 0x02b68063    # 800001f4: beq	a3,a1,80000214 <platform_puts+0x44>
    .word 0x00074783    # 800001f8: lbu	a5,0(a4)
    .word 0x0087f793    # 800001fc: andi	a5,a5,8
    .word 0xfe079ce3    # 80000200: bnez	a5,800001f8 <platform_puts+0x28>
    .word 0x00d60023    # 80000204: sb	a3,0(a2)
    .word 0x00054683    # 80000208: lbu	a3,0(a0)
    .word 0xfe0692e3    # 8000020c: bnez	a3,800001f0 <platform_puts+0x20>
    .word 0x00008067    # 80000210: ret
    .word 0x00074783    # 80000214: lbu	a5,0(a4)
    .word 0x0087f793    # 80000218: andi	a5,a5,8
    .word 0xfe079ce3    # 8000021c: bnez	a5,80000214 <platform_puts+0x44>
    .word 0x01060023    # 80000220: sb	a6,0(a2)
    .word 0xfd5ff06f    # 80000224: j	800001f8 <platform_puts+0x28>
    .word 0x03c00693    # 80000228: li	a3,60
    .word 0x00d557b3    # 8000022c: srl	a5,a0,a3
    .word 0x00001897    # 80000230: auipc	a7,0x1
    .word 0xf9088893    # 80000234: addi	a7,a7,-112 # 800011c0 <digits.0>
    .word 0x00f7f793    # 80000238: andi	a5,a5,15
    .word 0x00f887b3    # 8000023c: add	a5,a7,a5
    .word 0x0007c603    # 80000240: lbu	a2,0(a5)
    .word 0x40600737    # 80000244: lui	a4,0x40600
    .word 0x406005b7    # 80000248: lui	a1,0x40600
    .word 0x00a00813    # 8000024c: li	a6,10
    .word 0x00870713    # 80000250: addi	a4,a4,8 # 40600008 <_start-0x3f9ffff8>
    .word 0x00458593    # 80000254: addi	a1,a1,4 # 40600004 <_start-0x3f9ffffc>
    .word 0x00d00313    # 80000258: li	t1,13
    .word 0x03060863    # 8000025c: beq	a2,a6,8000028c <platform_put_hex+0x64>
    .word 0x00074783    # 80000260: lbu	a5,0(a4)
    .word 0x0087f793    # 80000264: andi	a5,a5,8
    .word 0xfe079ce3    # 80000268: bnez	a5,80000260 <platform_put_hex+0x38>
    .word 0x00c58023    # 8000026c: sb	a2,0(a1)
    .word 0x02068863    # 80000270: beqz	a3,800002a0 <platform_put_hex+0x78>
    .word 0xffc6869b    # 80000274: addiw	a3,a3,-4
    .word 0x00d557b3    # 80000278: srl	a5,a0,a3
    .word 0x00f7f793    # 8000027c: andi	a5,a5,15
    .word 0x00f887b3    # 80000280: add	a5,a7,a5
    .word 0x0007c603    # 80000284: lbu	a2,0(a5)
    .word 0xfd061ce3    # 80000288: bne	a2,a6,80000260 <platform_put_hex+0x38>
    .word 0x00074783    # 8000028c: lbu	a5,0(a4)
    .word 0x0087f793    # 80000290: andi	a5,a5,8
    .word 0xfe079ce3    # 80000294: bnez	a5,8000028c <platform_put_hex+0x64>
    .word 0x00658023    # 80000298: sb	t1,0(a1)
    .word 0xfc5ff06f    # 8000029c: j	80000260 <platform_put_hex+0x38>
    .word 0x00008067    # 800002a0: ret
    .word 0xff010113    # 800002a4: addi	sp,sp,-16
    .word 0x00113423    # 800002a8: sd	ra,8(sp)
    .word 0x00054683    # 800002ac: lbu	a3,0(a0)
    .word 0x04068063    # 800002b0: beqz	a3,800002f0 <platform_put_label_hex+0x4c>
    .word 0x40600737    # 800002b4: lui	a4,0x40600
    .word 0x40600837    # 800002b8: lui	a6,0x40600
    .word 0x00050613    # 800002bc: mv	a2,a0
    .word 0x00870713    # 800002c0: addi	a4,a4,8 # 40600008 <_start-0x3f9ffff8>
    .word 0x00480813    # 800002c4: addi	a6,a6,4 # 40600004 <_start-0x3f9ffffc>
    .word 0x00a00893    # 800002c8: li	a7,10
    .word 0x00d00313    # 800002cc: li	t1,13
    .word 0x00160613    # 800002d0: addi	a2,a2,1
    .word 0x07168863    # 800002d4: beq	a3,a7,80000344 <platform_put_label_hex+0xa0>
    .word 0x00074783    # 800002d8: lbu	a5,0(a4)
    .word 0x0087f793    # 800002dc: andi	a5,a5,8
    .word 0xfe079ce3    # 800002e0: bnez	a5,800002d8 <platform_put_label_hex+0x34>
    .word 0x00d80023    # 800002e4: sb	a3,0(a6)
    .word 0x00064683    # 800002e8: lbu	a3,0(a2)
    .word 0xfe0692e3    # 800002ec: bnez	a3,800002d0 <platform_put_label_hex+0x2c>
    .word 0x00058513    # 800002f0: mv	a0,a1
    .word 0x00000097    # 800002f4: auipc	ra,0x0
    .word 0xf34080e7    # 800002f8: jalr	-204(ra) # 80000228 <platform_put_hex>
    .word 0x40600737    # 800002fc: lui	a4,0x40600
    .word 0x00870713    # 80000300: addi	a4,a4,8 # 40600008 <_start-0x3f9ffff8>
    .word 0x00074783    # 80000304: lbu	a5,0(a4)
    .word 0x0087f793    # 80000308: andi	a5,a5,8
    .word 0xfe079ce3    # 8000030c: bnez	a5,80000304 <platform_put_label_hex+0x60>
    .word 0x406007b7    # 80000310: lui	a5,0x40600
    .word 0x00d00693    # 80000314: li	a3,13
    .word 0x00d78223    # 80000318: sb	a3,4(a5) # 40600004 <_start-0x3f9ffffc>
    .word 0x00878713    # 8000031c: addi	a4,a5,8
    .word 0x00074783    # 80000320: lbu	a5,0(a4)
    .word 0x0087f793    # 80000324: andi	a5,a5,8
    .word 0xfe079ce3    # 80000328: bnez	a5,80000320 <platform_put_label_hex+0x7c>
    .word 0x406007b7    # 8000032c: lui	a5,0x40600
    .word 0x00a00713    # 80000330: li	a4,10
    .word 0x00e78223    # 80000334: sb	a4,4(a5) # 40600004 <_start-0x3f9ffffc>
    .word 0x00813083    # 80000338: ld	ra,8(sp)
    .word 0x01010113    # 8000033c: addi	sp,sp,16
    .word 0x00008067    # 80000340: ret
    .word 0x00074783    # 80000344: lbu	a5,0(a4)
    .word 0x0087f793    # 80000348: andi	a5,a5,8
    .word 0xfe079ce3    # 8000034c: bnez	a5,80000344 <platform_put_label_hex+0xa0>
    .word 0x00680023    # 80000350: sb	t1,0(a6)
    .word 0xf85ff06f    # 80000354: j	800002d8 <platform_put_label_hex+0x34>
    .word 0x00050513    # 80000358: mv	a0,a0
    .word 0x0005006b    # 8000035c: .word	0x0005006b
    .word 0x0000006f    # 80000360: j	80000360 <platform_halt+0x8>
    .word 0x00000797    # 80000364: auipc	a5,0x0
    .word 0xce078793    # 80000368: addi	a5,a5,-800 # 80000044 <trap_entry>
    .word 0x30579073    # 8000036c: csrw	mtvec,a5
    .word 0x00008067    # 80000370: ret
    .word 0xfe010113    # 80000374: addi	sp,sp,-32
    .word 0x00813823    # 80000378: sd	s0,16(sp)
    .word 0x00050413    # 8000037c: mv	s0,a0
    .word 0x01213023    # 80000380: sd	s2,0(sp)
    .word 0x00001517    # 80000384: auipc	a0,0x1
    .word 0xe5450513    # 80000388: addi	a0,a0,-428 # 800011d8 <digits.0+0x18>
    .word 0x00058913    # 8000038c: mv	s2,a1
    .word 0x00040593    # 80000390: mv	a1,s0
    .word 0x00113c23    # 80000394: sd	ra,24(sp)
    .word 0x00913423    # 80000398: sd	s1,8(sp)
    .word 0x00060493    # 8000039c: mv	s1,a2
    .word 0x00000097    # 800003a0: auipc	ra,0x0
    .word 0xf04080e7    # 800003a4: jalr	-252(ra) # 800002a4 <platform_put_label_hex>
    .word 0x00090593    # 800003a8: mv	a1,s2
    .word 0x00001517    # 800003ac: auipc	a0,0x1
    .word 0xe4450513    # 800003b0: addi	a0,a0,-444 # 800011f0 <digits.0+0x30>
    .word 0x00000097    # 800003b4: auipc	ra,0x0
    .word 0xef0080e7    # 800003b8: jalr	-272(ra) # 800002a4 <platform_put_label_hex>
    .word 0x00048593    # 800003bc: mv	a1,s1
    .word 0x00001517    # 800003c0: auipc	a0,0x1
    .word 0xe4050513    # 800003c4: addi	a0,a0,-448 # 80001200 <digits.0+0x40>
    .word 0x00000097    # 800003c8: auipc	ra,0x0
    .word 0xedc080e7    # 800003cc: jalr	-292(ra) # 800002a4 <platform_put_label_hex>
    .word 0x00001797    # 800003d0: auipc	a5,0x1
    .word 0xea87b783    # 800003d4: ld	a5,-344(a5) # 80001278 <expected_trap_cause>
    .word 0x02879063    # 800003d8: bne	a5,s0,800003f8 <platform_trap_report+0x84>
    .word 0x0000b717    # 800003dc: auipc	a4,0xb
    .word 0xc5473703    # 800003e0: ld	a4,-940(a4) # 8000b030 <expected_trap_tval>
    .word 0x0000b797    # 800003e4: auipc	a5,0xb
    .word 0xc447b783    # 800003e8: ld	a5,-956(a5) # 8000b028 <expected_trap_tval_mask>
    .word 0x00e4c4b3    # 800003ec: xor	s1,s1,a4
    .word 0x00f4f4b3    # 800003f0: and	s1,s1,a5
    .word 0x02048263    # 800003f4: beqz	s1,80000418 <platform_trap_report+0xa4>
    .word 0x00001517    # 800003f8: auipc	a0,0x1
    .word 0xe3050513    # 800003fc: addi	a0,a0,-464 # 80001228 <digits.0+0x68>
    .word 0x00000097    # 80000400: auipc	ra,0x0
    .word 0xdd0080e7    # 80000404: jalr	-560(ra) # 800001d0 <platform_puts>
    .word 0x0ff47513    # 80000408: zext.b	a0,s0
    .word 0x08056513    # 8000040c: ori	a0,a0,128
    .word 0x00000097    # 80000410: auipc	ra,0x0
    .word 0xf48080e7    # 80000414: jalr	-184(ra) # 80000358 <platform_halt>
    .word 0x00001517    # 80000418: auipc	a0,0x1
    .word 0xdf850513    # 8000041c: addi	a0,a0,-520 # 80001210 <digits.0+0x50>
    .word 0x00000097    # 80000420: auipc	ra,0x0
    .word 0xdb0080e7    # 80000424: jalr	-592(ra) # 800001d0 <platform_puts>
    .word 0x00000513    # 80000428: li	a0,0
    .word 0x00000097    # 8000042c: auipc	ra,0x0
    .word 0xf2c080e7    # 80000430: jalr	-212(ra) # 80000358 <platform_halt>
    .word 0x0000b797    # 80000434: auipc	a5,0xb
    .word 0xbec7b783    # 80000438: ld	a5,-1044(a5) # 8000b020 <platform_trap_canary_armed>
    .word 0x0f853803    # 8000043c: ld	a6,248(a0)
    .word 0x0a079663    # 80000440: bnez	a5,800004ec <platform_trap_dispatch+0xb8>
    .word 0x00002717    # 80000444: auipc	a4,0x2
    .word 0xbbc70713    # 80000448: addi	a4,a4,-1092 # 80002000 <platform_guest_bulk_context>
    .word 0x00073683    # 8000044c: ld	a3,0(a4)
    .word 0x0e069463    # 80000450: bnez	a3,80000538 <platform_trap_dispatch+0x104>
    .word 0x0000b797    # 80000454: auipc	a5,0xb
    .word 0xbe47b783    # 80000458: ld	a5,-1052(a5) # 8000b038 <platform_guest_active_result>
    .word 0x10053583    # 8000045c: ld	a1,256(a0)
    .word 0x10853603    # 80000460: ld	a2,264(a0)
    .word 0x34078463    # 80000464: beqz	a5,800007ac <platform_trap_dispatch+0x378>
    .word 0x11053e03    # 80000468: ld	t3,272(a0)
    .word 0x04853303    # 8000046c: ld	t1,72(a0)
    .word 0x08053883    # 80000470: ld	a7,128(a0)
    .word 0x47554737    # 80000474: lui	a4,0x47554
    .word 0x55370713    # 80000478: addi	a4,a4,1363 # 47554553 <_start-0x38aabaad>
    .word 0x54435537    # 8000047c: lui	a0,0x54435
    .word 0x02071713    # 80000480: slli	a4,a4,0x20
    .word 0xb3150513    # 80000484: addi	a0,a0,-1231 # 54434b31 <_start-0x2bbcb4cf>
    .word 0x0107bc23    # 80000488: sd	a6,24(a5)
    .word 0x02b7b023    # 8000048c: sd	a1,32(a5)
    .word 0x02c7b423    # 80000490: sd	a2,40(a5)
    .word 0x00a70733    # 80000494: add	a4,a4,a0
    .word 0x03c7b823    # 80000498: sd	t3,48(a5)
    .word 0x0067b823    # 8000049c: sd	t1,16(a5)
    .word 0x0317bc23    # 800004a0: sd	a7,56(a5)
    .word 0x08e88463    # 800004a4: beq	a7,a4,8000052c <platform_trap_dispatch+0xf8>
    .word 0x00d7b423    # 800004a8: sd	a3,8(a5)
    .word 0x0000b797    # 800004ac: auipc	a5,0xb
    .word 0xb807b623    # 800004b0: sd	zero,-1140(a5) # 8000b038 <platform_guest_active_result>
    .word 0x00000797    # 800004b4: auipc	a5,0x0
    .word 0x44878793    # 800004b8: addi	a5,a5,1096 # 800008fc <platform_guest_resume>
    .word 0x34179073    # 800004bc: csrw	mepc,a5
    .word 0x30002773    # 800004c0: csrr	a4,mstatus
    .word 0xfc0007b7    # 800004c4: lui	a5,0xfc000
    .word 0xfef78793    # 800004c8: addi	a5,a5,-17 # fffffffffbffffef <_image_end+0xffffffff7bfe4f8f>
    .word 0x00d79793    # 800004cc: slli	a5,a5,0xd
    .word 0x77778793    # 800004d0: addi	a5,a5,1911
    .word 0x00f777b3    # 800004d4: and	a5,a4,a5
    .word 0x00002737    # 800004d8: lui	a4,0x2
    .word 0x80070713    # 800004dc: addi	a4,a4,-2048 # 1800 <_start-0x7fffe800>
    .word 0x00e7e7b3    # 800004e0: or	a5,a5,a4
    .word 0x30079073    # 800004e4: csrw	mstatus,a5
    .word 0x00008067    # 800004e8: ret
    .word 0x0000b797    # 800004ec: auipc	a5,0xb
    .word 0xb207ba23    # 800004f0: sd	zero,-1228(a5) # 8000b020 <platform_trap_canary_armed>
    .word 0x10053783    # 800004f4: ld	a5,256(a0)
    .word 0x00100713    # 800004f8: li	a4,1
    .word 0x0000b697    # 800004fc: auipc	a3,0xb
    .word 0xb0e6be23    # 80000500: sd	a4,-1252(a3) # 8000b018 <platform_trap_canary_hit>
    .word 0x10853703    # 80000504: ld	a4,264(a0)
    .word 0x0000b697    # 80000508: auipc	a3,0xb
    .word 0xb106b423    # 8000050c: sd	a6,-1272(a3) # 8000b010 <platform_trap_canary_cause>
    .word 0x0000b697    # 80000510: auipc	a3,0xb
    .word 0xaef6bc23    # 80000514: sd	a5,-1288(a3) # 8000b008 <platform_trap_canary_mepc>
    .word 0x0000b697    # 80000518: auipc	a3,0xb
    .word 0xaee6b423    # 8000051c: sd	a4,-1304(a3) # 8000b000 <platform_trap_canary_mtval>
    .word 0x00478793    # 80000520: addi	a5,a5,4
    .word 0x34179073    # 80000524: csrw	mepc,a5
    .word 0x00008067    # 80000528: ret
    .word 0xff880693    # 8000052c: addi	a3,a6,-8
    .word 0x0036b693    # 80000530: sltiu	a3,a3,3
    .word 0xf75ff06f    # 80000534: j	800004a8 <platform_trap_dispatch+0x74>
    .word 0x04073883    # 80000538: ld	a7,64(a4)
    .word 0x03853603    # 8000053c: ld	a2,56(a0)
    .word 0x03873e03    # 80000540: ld	t3,56(a4)
    .word 0x03073303    # 80000544: ld	t1,48(a4)
    .word 0x000e0693    # 80000548: mv	a3,t3
    .word 0x15c60263    # 8000054c: beq	a2,t3,80000690 <platform_trap_dispatch+0x25c>
    .word 0x03073603    # 80000550: ld	a2,48(a4)
    .word 0x00200593    # 80000554: li	a1,2
    .word 0x11053e83    # 80000558: ld	t4,272(a0)
    .word 0x00873f83    # 8000055c: ld	t6,8(a4)
    .word 0x00bed613    # 80000560: srli	a2,t4,0xb
    .word 0x00367613    # 80000564: andi	a2,a2,3
    .word 0x41f60633    # 80000568: sub	a2,a2,t6
    .word 0x00163613    # 8000056c: seqz	a2,a2
    .word 0x027edf13    # 80000570: srli	t5,t4,0x27
    .word 0x00cf7633    # 80000574: and	a2,t5,a2
    .word 0x00061463    # 80000578: bnez	a2,80000580 <platform_trap_dispatch+0x14c>
    .word 0x0405e593    # 8000057c: ori	a1,a1,64
    .word 0x47554637    # 80000580: lui	a2,0x47554
    .word 0x55360613    # 80000584: addi	a2,a2,1363 # 47554553 <_start-0x38aabaad>
    .word 0x54435f37    # 80000588: lui	t5,0x54435
    .word 0x02061613    # 8000058c: slli	a2,a2,0x20
    .word 0xb31f0f13    # 80000590: addi	t5,t5,-1231 # 54434b31 <_start-0x2bbcb4cf>
    .word 0x08053283    # 80000594: ld	t0,128(a0)
    .word 0x01e60633    # 80000598: add	a2,a2,t5
    .word 0x08084263    # 8000059c: bltz	a6,80000620 <platform_trap_dispatch+0x1ec>
    .word 0x1ac28263    # 800005a0: beq	t0,a2,80000744 <platform_trap_dispatch+0x310>
    .word 0x04053783    # 800005a4: ld	a5,64(a0)
    .word 0x10053683    # 800005a8: ld	a3,256(a0)
    .word 0x1867f863    # 800005ac: bgeu	a5,t1,8000073c <platform_trap_dispatch+0x308>
    .word 0x00679313    # 800005b0: slli	t1,a5,0x6
    .word 0x006e0633    # 800005b4: add	a2,t3,t1
    .word 0x00063f83    # 800005b8: ld	t6,0(a2)
    .word 0x00100f13    # 800005bc: li	t5,1
    .word 0x15ef8e63    # 800005c0: beq	t6,t5,8000071c <platform_trap_dispatch+0x2e8>
    .word 0x0085e593    # 800005c4: ori	a1,a1,8
    .word 0x01873f83    # 800005c8: ld	t6,24(a4)
    .word 0x02873703    # 800005cc: ld	a4,40(a4)
    .word 0x00379613    # 800005d0: slli	a2,a5,0x3
    .word 0x00053f03    # 800005d4: ld	t5,0(a0)
    .word 0x00c70733    # 800005d8: add	a4,a4,a2
    .word 0x00073703    # 800005dc: ld	a4,0(a4)
    .word 0x0ed70a63    # 800005e0: beq	a4,a3,800006d4 <platform_trap_dispatch+0x2a0>
    .word 0x0105e593    # 800005e4: ori	a1,a1,16
    .word 0x01ff0463    # 800005e8: beq	t5,t6,800005f0 <platform_trap_dispatch+0x1bc>
    .word 0x0205e593    # 800005ec: ori	a1,a1,32
    .word 0x0188b703    # 800005f0: ld	a4,24(a7)
    .word 0x10853603    # 800005f4: ld	a2,264(a0)
    .word 0x04f8b423    # 800005f8: sd	a5,72(a7)
    .word 0x00b76733    # 800005fc: or	a4,a4,a1
    .word 0x06c8b023    # 80000600: sd	a2,96(a7)
    .word 0x0508b823    # 80000604: sd	a6,80(a7)
    .word 0x04d8bc23    # 80000608: sd	a3,88(a7)
    .word 0x07d8b423    # 8000060c: sd	t4,104(a7)
    .word 0x00002797    # 80000610: auipc	a5,0x2
    .word 0x9e07b823    # 80000614: sd	zero,-1552(a5) # 80002000 <platform_guest_bulk_context>
    .word 0x00e8bc23    # 80000618: sd	a4,24(a7)
    .word 0xe99ff06f    # 8000061c: j	800004b4 <platform_trap_dispatch+0x80>
    .word 0x2005e593    # 80000620: ori	a1,a1,512
    .word 0xf8c290e3    # 80000624: bne	t0,a2,800005a4 <platform_trap_dispatch+0x170>
    .word 0x10053f83    # 80000628: ld	t6,256(a0)
    .word 0x04053f03    # 8000062c: ld	t5,64(a0)
    .word 0x0805e593    # 80000630: ori	a1,a1,128
    .word 0x006f0463    # 80000634: beq	t5,t1,8000063c <platform_trap_dispatch+0x208>
    .word 0x0045e593    # 80000638: ori	a1,a1,4
    .word 0x14030063    # 8000063c: beqz	t1,8000077c <platform_trap_dispatch+0x348>
    .word 0x00000713    # 80000640: li	a4,0
    .word 0x00100e13    # 80000644: li	t3,1
    .word 0x0006b603    # 80000648: ld	a2,0(a3)
    .word 0x0fc60263    # 8000064c: beq	a2,t3,80000730 <platform_trap_dispatch+0x2fc>
    .word 0x10000793    # 80000650: li	a5,256
    .word 0x00170713    # 80000654: addi	a4,a4,1
    .word 0x04068693    # 80000658: addi	a3,a3,64
    .word 0xfe6766e3    # 8000065c: bltu	a4,t1,80000648 <platform_trap_dispatch+0x214>
    .word 0x00f5e5b3    # 80000660: or	a1,a1,a5
    .word 0x10059c63    # 80000664: bnez	a1,8000077c <platform_trap_dispatch+0x348>
    .word 0x10853703    # 80000668: ld	a4,264(a0)
    .word 0x00100793    # 8000066c: li	a5,1
    .word 0x0308b423    # 80000670: sd	a6,40(a7)
    .word 0x02e8bc23    # 80000674: sd	a4,56(a7)
    .word 0x03f8b823    # 80000678: sd	t6,48(a7)
    .word 0x05d8b023    # 8000067c: sd	t4,64(a7)
    .word 0x00002717    # 80000680: auipc	a4,0x2
    .word 0x98073023    # 80000684: sd	zero,-1664(a4) # 80002000 <platform_guest_bulk_context>
    .word 0x00f8b823    # 80000688: sd	a5,16(a7)
    .word 0xe29ff06f    # 8000068c: j	800004b4 <platform_trap_dispatch+0x80>
    .word 0x03073e83    # 80000690: ld	t4,48(a4)
    .word 0x08853603    # 80000694: ld	a2,136(a0)
    .word 0x02873583    # 80000698: ld	a1,40(a4)
    .word 0xeac59ae3    # 8000069c: bne	a1,a2,80000550 <platform_trap_dispatch+0x11c>
    .word 0x09053603    # 800006a0: ld	a2,144(a0)
    .word 0xebd618e3    # 800006a4: bne	a2,t4,80000554 <platform_trap_dispatch+0x120>
    .word 0x42555637    # 800006a8: lui	a2,0x42555
    .word 0x09853583    # 800006ac: ld	a1,152(a0)
    .word 0xc4b60613    # 800006b0: addi	a2,a2,-949 # 42554c4b <_start-0x3daab3b5>
    .word 0x50525eb7    # 800006b4: lui	t4,0x50525
    .word 0x02061613    # 800006b8: slli	a2,a2,0x20
    .word 0xf31e8e93    # 800006bc: addi	t4,t4,-207 # 50524f31 <_start-0x2fadb0cf>
    .word 0x01d60633    # 800006c0: add	a2,a2,t4
    .word 0x40c585b3    # 800006c4: sub	a1,a1,a2
    .word 0x00b035b3    # 800006c8: snez	a1,a1
    .word 0x00159593    # 800006cc: slli	a1,a1,0x1
    .word 0xe89ff06f    # 800006d0: j	80000558 <platform_trap_dispatch+0x124>
    .word 0xf1ff1ce3    # 800006d4: bne	t5,t6,800005ec <platform_trap_dispatch+0x1b8>
    .word 0xf0059ce3    # 800006d8: bnez	a1,800005f0 <platform_trap_dispatch+0x1bc>
    .word 0x0208b783    # 800006dc: ld	a5,32(a7)
    .word 0x10853603    # 800006e0: ld	a2,264(a0)
    .word 0x006e0e33    # 800006e4: add	t3,t3,t1
    .word 0x00100713    # 800006e8: li	a4,1
    .word 0x030e3023    # 800006ec: sd	a6,32(t3)
    .word 0x02de3423    # 800006f0: sd	a3,40(t3)
    .word 0x02ce3823    # 800006f4: sd	a2,48(t3)
    .word 0x03de3c23    # 800006f8: sd	t4,56(t3)
    .word 0x00ee3823    # 800006fc: sd	a4,16(t3)
    .word 0x00e787b3    # 80000700: add	a5,a5,a4
    .word 0x02f8b023    # 80000704: sd	a5,32(a7)
    .word 0x341f1073    # 80000708: csrw	mepc,t5
    .word 0x11053783    # 8000070c: ld	a5,272(a0)
    .word 0xf777f793    # 80000710: andi	a5,a5,-137
    .word 0x30079073    # 80000714: csrw	mstatus,a5
    .word 0x00008067    # 80000718: ret
    .word 0x00863f03    # 8000071c: ld	t5,8(a2)
    .word 0xea0f12e3    # 80000720: bnez	t5,800005c4 <platform_trap_dispatch+0x190>
    .word 0x01063603    # 80000724: ld	a2,16(a2)
    .word 0xea0600e3    # 80000728: beqz	a2,800005c8 <platform_trap_dispatch+0x194>
    .word 0xe99ff06f    # 8000072c: j	800005c4 <platform_trap_dispatch+0x190>
    .word 0x0086b603    # 80000730: ld	a2,8(a3)
    .word 0xf1c61ee3    # 80000734: bne	a2,t3,80000650 <platform_trap_dispatch+0x21c>
    .word 0xf1dff06f    # 80000738: j	80000654 <platform_trap_dispatch+0x220>
    .word 0x0045e593    # 8000073c: ori	a1,a1,4
    .word 0xeb1ff06f    # 80000740: j	800005f0 <platform_trap_dispatch+0x1bc>
    .word 0x00100e13    # 80000744: li	t3,1
    .word 0x00800613    # 80000748: li	a2,8
    .word 0x03cf8463    # 8000074c: beq	t6,t3,80000774 <platform_trap_dispatch+0x340>
    .word 0xed061ce3    # 80000750: bne	a2,a6,80000628 <platform_trap_dispatch+0x1f4>
    .word 0x02073703    # 80000754: ld	a4,32(a4)
    .word 0x10053f83    # 80000758: ld	t6,256(a0)
    .word 0xecef98e3    # 8000075c: bne	t6,a4,8000062c <platform_trap_dispatch+0x1f8>
    .word 0x04053f03    # 80000760: ld	t5,64(a0)
    .word 0xec6f1ae3    # 80000764: bne	t5,t1,80000638 <platform_trap_dispatch+0x204>
    .word 0xec031ce3    # 80000768: bnez	t1,80000640 <platform_trap_dispatch+0x20c>
    .word 0x00000793    # 8000076c: li	a5,0
    .word 0xef1ff06f    # 80000770: j	80000660 <platform_trap_dispatch+0x22c>
    .word 0x00a00613    # 80000774: li	a2,10
    .word 0xfd9ff06f    # 80000778: j	80000750 <platform_trap_dispatch+0x31c>
    .word 0x0188b783    # 8000077c: ld	a5,24(a7)
    .word 0x10853703    # 80000780: ld	a4,264(a0)
    .word 0x05e8b423    # 80000784: sd	t5,72(a7)
    .word 0x00b7e7b3    # 80000788: or	a5,a5,a1
    .word 0x06e8b023    # 8000078c: sd	a4,96(a7)
    .word 0x0508b823    # 80000790: sd	a6,80(a7)
    .word 0x05f8bc23    # 80000794: sd	t6,88(a7)
    .word 0x07d8b423    # 80000798: sd	t4,104(a7)
    .word 0x00002717    # 8000079c: auipc	a4,0x2
    .word 0x86073223    # 800007a0: sd	zero,-1948(a4) # 80002000 <platform_guest_bulk_context>
    .word 0x00f8bc23    # 800007a4: sd	a5,24(a7)
    .word 0xd0dff06f    # 800007a8: j	800004b4 <platform_trap_dispatch+0x80>
    .word 0xff010113    # 800007ac: addi	sp,sp,-16
    .word 0x00080513    # 800007b0: mv	a0,a6
    .word 0x00113423    # 800007b4: sd	ra,8(sp)
    .word 0x00000097    # 800007b8: auipc	ra,0x0
    .word 0xbbc080e7    # 800007bc: jalr	-1092(ra) # 80000374 <platform_trap_report>
    .word 0x00000793    # 800007c0: li	a5,0
    .word 0x30479073    # 800007c4: csrw	mie,a5
    .word 0x30379073    # 800007c8: csrw	mideleg,a5
    .word 0x30279073    # 800007cc: csrw	medeleg,a5
    .word 0x60379073    # 800007d0: csrw	hideleg,a5
    .word 0x60279073    # 800007d4: csrw	hedeleg,a5
    .word 0x68079073    # 800007d8: csrw	hgatp,a5
    .word 0x28079073    # 800007dc: csrw	vsatp,a5
    .word 0xfff00793    # 800007e0: li	a5,-1
    .word 0x3b079073    # 800007e4: csrw	pmpaddr0,a5
    .word 0x01f00793    # 800007e8: li	a5,31
    .word 0x3a079073    # 800007ec: csrw	pmpcfg0,a5
    .word 0x04050663    # 800007f0: beqz	a0,8000083c <platform_guest_prepare_bare+0x7c>
    .word 0x304027f3    # 800007f4: csrr	a5,mie
    .word 0x02f53823    # 800007f8: sd	a5,48(a0)
    .word 0x303027f3    # 800007fc: csrr	a5,mideleg
    .word 0x00f53423    # 80000800: sd	a5,8(a0)
    .word 0x302027f3    # 80000804: csrr	a5,medeleg
    .word 0x00f53023    # 80000808: sd	a5,0(a0)
    .word 0x603027f3    # 8000080c: csrr	a5,hideleg
    .word 0x00f53c23    # 80000810: sd	a5,24(a0)
    .word 0x602027f3    # 80000814: csrr	a5,hedeleg
    .word 0x00f53823    # 80000818: sd	a5,16(a0)
    .word 0x680027f3    # 8000081c: csrr	a5,hgatp
    .word 0x02f53023    # 80000820: sd	a5,32(a0)
    .word 0x280027f3    # 80000824: csrr	a5,vsatp
    .word 0x02f53423    # 80000828: sd	a5,40(a0)
    .word 0x3b0027f3    # 8000082c: csrr	a5,pmpaddr0
    .word 0x02f53c23    # 80000830: sd	a5,56(a0)
    .word 0x3a0027f3    # 80000834: csrr	a5,pmpcfg0
    .word 0x04f53023    # 80000838: sd	a5,64(a0)
    .word 0x00008067    # 8000083c: ret
    .word 0xf9010113    # 80000840: addi	sp,sp,-112
    .word 0x00113023    # 80000844: sd	ra,0(sp)
    .word 0x00813423    # 80000848: sd	s0,8(sp)
    .word 0x00913823    # 8000084c: sd	s1,16(sp)
    .word 0x01213c23    # 80000850: sd	s2,24(sp)
    .word 0x03313023    # 80000854: sd	s3,32(sp)
    .word 0x03413423    # 80000858: sd	s4,40(sp)
    .word 0x03513823    # 8000085c: sd	s5,48(sp)
    .word 0x03613c23    # 80000860: sd	s6,56(sp)
    .word 0x05713023    # 80000864: sd	s7,64(sp)
    .word 0x05813423    # 80000868: sd	s8,72(sp)
    .word 0x05913823    # 8000086c: sd	s9,80(sp)
    .word 0x05a13c23    # 80000870: sd	s10,88(sp)
    .word 0x07b13023    # 80000874: sd	s11,96(sp)
    .word 0x300022f3    # 80000878: csrr	t0,mstatus
    .word 0x06513423    # 8000087c: sd	t0,104(sp)
    .word 0x34159073    # 80000880: csrw	mepc,a1
    .word 0x300022f3    # 80000884: csrr	t0,mstatus
    .word 0x00300313    # 80000888: li	t1,3
    .word 0x00b31313    # 8000088c: slli	t1,t1,0xb
    .word 0x00100393    # 80000890: li	t2,1
    .word 0x02739393    # 80000894: slli	t2,t2,0x27
    .word 0x00736333    # 80000898: or	t1,t1,t2
    .word 0x00100393    # 8000089c: li	t2,1
    .word 0x01139393    # 800008a0: slli	t2,t2,0x11
    .word 0x00736333    # 800008a4: or	t1,t1,t2
    .word 0x00100393    # 800008a8: li	t2,1
    .word 0x00339393    # 800008ac: slli	t2,t2,0x3
    .word 0x00736333    # 800008b0: or	t1,t1,t2
    .word 0x00100393    # 800008b4: li	t2,1
    .word 0x00739393    # 800008b8: slli	t2,t2,0x7
    .word 0x00736333    # 800008bc: or	t1,t1,t2
    .word 0xfff34313    # 800008c0: not	t1,t1
    .word 0x0062f2b3    # 800008c4: and	t0,t0,t1
    .word 0x00100313    # 800008c8: li	t1,1
    .word 0x02731313    # 800008cc: slli	t1,t1,0x27
    .word 0x0062e2b3    # 800008d0: or	t0,t0,t1
    .word 0x00050863    # 800008d4: beqz	a0,800008e4 <platform_guest_enter+0xa4>
    .word 0x00100313    # 800008d8: li	t1,1
    .word 0x00b31313    # 800008dc: slli	t1,t1,0xb
    .word 0x0062e2b3    # 800008e0: or	t0,t0,t1
    .word 0x30029073    # 800008e4: csrw	mstatus,t0
    .word 0x30401073    # 800008e8: csrw	mie,zero
    .word 0x00060513    # 800008ec: mv	a0,a2
    .word 0x00068593    # 800008f0: mv	a1,a3
    .word 0x00000893    # 800008f4: li	a7,0
    .word 0x30200073    # 800008f8: mret
    .word 0x06813283    # 800008fc: ld	t0,104(sp)
    .word 0x30029073    # 80000900: csrw	mstatus,t0
    .word 0x00013083    # 80000904: ld	ra,0(sp)
    .word 0x00813403    # 80000908: ld	s0,8(sp)
    .word 0x01013483    # 8000090c: ld	s1,16(sp)
    .word 0x01813903    # 80000910: ld	s2,24(sp)
    .word 0x02013983    # 80000914: ld	s3,32(sp)
    .word 0x02813a03    # 80000918: ld	s4,40(sp)
    .word 0x03013a83    # 8000091c: ld	s5,48(sp)
    .word 0x03813b03    # 80000920: ld	s6,56(sp)
    .word 0x04013b83    # 80000924: ld	s7,64(sp)
    .word 0x04813c03    # 80000928: ld	s8,72(sp)
    .word 0x05013c83    # 8000092c: ld	s9,80(sp)
    .word 0x05813d03    # 80000930: ld	s10,88(sp)
    .word 0x06013d83    # 80000934: ld	s11,96(sp)
    .word 0x07010113    # 80000938: addi	sp,sp,112
    .word 0x00008067    # 8000093c: ret
    .word 0x00007617    # 80000940: auipc	a2,0x7
    .word 0x6c060613    # 80000944: addi	a2,a2,1728 # 80008000 <l1_id>
    .word 0x00c65793    # 80000948: srli	a5,a2,0xc
    .word 0x00a79793    # 8000094c: slli	a5,a5,0xa
    .word 0x0017e793    # 80000950: ori	a5,a5,1
    .word 0x00f53823    # 80000954: sd	a5,16(a0)
    .word 0x00000693    # 80000958: li	a3,0
    .word 0x00080537    # 8000095c: lui	a0,0x80
    .word 0x00800593    # 80000960: li	a1,8
    .word 0x01569793    # 80000964: slli	a5,a3,0x15
    .word 0x00c7d793    # 80000968: srli	a5,a5,0xc
    .word 0x0006871b    # 8000096c: sext.w	a4,a3
    .word 0x00a787b3    # 80000970: add	a5,a5,a0
    .word 0x00a79793    # 80000974: slli	a5,a5,0xa
    .word 0x00371713    # 80000978: slli	a4,a4,0x3
    .word 0x0cf7e793    # 8000097c: ori	a5,a5,207
    .word 0x00e60733    # 80000980: add	a4,a2,a4
    .word 0x00f73023    # 80000984: sd	a5,0(a4)
    .word 0x00168693    # 80000988: addi	a3,a3,1
    .word 0xfcb69ce3    # 8000098c: bne	a3,a1,80000964 <map_identity+0x24>
    .word 0x00008067    # 80000990: ret
    .word 0xccccd7b7    # 80000994: lui	a5,0xccccd
    .word 0xccd78793    # 80000998: addi	a5,a5,-819 # ffffffffcccccccd <_image_end+0xffffffff4ccb1c6d>
    .word 0x02079813    # 8000099c: slli	a6,a5,0x20
    .word 0x00f80833    # 800009a0: add	a6,a6,a5
    .word 0x08050663    # 800009a4: beqz	a0,80000a30 <put_dec+0x9c>
    .word 0xfc010113    # 800009a8: addi	sp,sp,-64
    .word 0x02113c23    # 800009ac: sd	ra,56(sp)
    .word 0x02813823    # 800009b0: sd	s0,48(sp)
    .word 0x02913423    # 800009b4: sd	s1,40(sp)
    .word 0x00810613    # 800009b8: addi	a2,sp,8
    .word 0x00000693    # 800009bc: li	a3,0
    .word 0x00900893    # 800009c0: li	a7,9
    .word 0x030537b3    # 800009c4: mulhu	a5,a0,a6
    .word 0x00050593    # 800009c8: mv	a1,a0
    .word 0x00068413    # 800009cc: mv	s0,a3
    .word 0x00160613    # 800009d0: addi	a2,a2,1
    .word 0x0016869b    # 800009d4: addiw	a3,a3,1
    .word 0x0037d793    # 800009d8: srli	a5,a5,0x3
    .word 0x00279713    # 800009dc: slli	a4,a5,0x2
    .word 0x00f70733    # 800009e0: add	a4,a4,a5
    .word 0x00171713    # 800009e4: slli	a4,a4,0x1
    .word 0x40e50533    # 800009e8: sub	a0,a0,a4
    .word 0x0305051b    # 800009ec: addiw	a0,a0,48 # 80030 <_start-0x7ff7ffd0>
    .word 0xfea60fa3    # 800009f0: sb	a0,-1(a2)
    .word 0x00078513    # 800009f4: mv	a0,a5
    .word 0xfcb8e6e3    # 800009f8: bltu	a7,a1,800009c4 <put_dec+0x30>
    .word 0x00810793    # 800009fc: addi	a5,sp,8
    .word 0x00f40433    # 80000a00: add	s0,s0,a5
    .word 0xfff78493    # 80000a04: addi	s1,a5,-1
    .word 0x00044503    # 80000a08: lbu	a0,0(s0)
    .word 0xfff40413    # 80000a0c: addi	s0,s0,-1
    .word 0xfffff097    # 80000a10: auipc	ra,0xfffff
    .word 0x774080e7    # 80000a14: jalr	1908(ra) # 80000184 <platform_putc>
    .word 0xfe9418e3    # 80000a18: bne	s0,s1,80000a08 <put_dec+0x74>
    .word 0x03813083    # 80000a1c: ld	ra,56(sp)
    .word 0x03013403    # 80000a20: ld	s0,48(sp)
    .word 0x02813483    # 80000a24: ld	s1,40(sp)
    .word 0x04010113    # 80000a28: addi	sp,sp,64
    .word 0x00008067    # 80000a2c: ret
    .word 0x03000513    # 80000a30: li	a0,48
    .word 0xfffff317    # 80000a34: auipc	t1,0xfffff
    .word 0x75030067    # 80000a38: jr	1872(t1) # 80000184 <platform_putc>
    .word 0xf0010113    # 80000a3c: addi	sp,sp,-256
    .word 0x00002797    # 80000a40: auipc	a5,0x2
    .word 0x5c078793    # 80000a44: addi	a5,a5,1472 # 80003000 <buf>
    .word 0x0f213023    # 80000a48: sd	s2,224(sp)
    .word 0x00c7d793    # 80000a4c: srli	a5,a5,0xc
    .word 0x00005917    # 80000a50: auipc	s2,0x5
    .word 0x5b090913    # 80000a54: addi	s2,s2,1456 # 80006000 <l0_a>
    .word 0x0e813823    # 80000a58: sd	s0,240(sp)
    .word 0x00a79793    # 80000a5c: slli	a5,a5,0xa
    .word 0x00c95413    # 80000a60: srli	s0,s2,0xc
    .word 0x0e913423    # 80000a64: sd	s1,232(sp)
    .word 0x0d413823    # 80000a68: sd	s4,208(sp)
    .word 0x0d513423    # 80000a6c: sd	s5,200(sp)
    .word 0x0e113c23    # 80000a70: sd	ra,248(sp)
    .word 0x0d313c23    # 80000a74: sd	s3,216(sp)
    .word 0x0c77ea13    # 80000a78: ori	s4,a5,199
    .word 0x00551713    # 80000a7c: slli	a4,a0,0x5
    .word 0x00a41413    # 80000a80: slli	s0,s0,0xa
    .word 0x01493023    # 80000a84: sd	s4,0(s2)
    .word 0x00f76733    # 80000a88: or	a4,a4,a5
    .word 0x00146413    # 80000a8c: ori	s0,s0,1
    .word 0x00576713    # 80000a90: ori	a4,a4,5
    .word 0x00006617    # 80000a94: auipc	a2,0x6
    .word 0x56863623    # 80000a98: sd	s0,1388(a2) # 80007000 <l1_a>
    .word 0x00e93023    # 80000a9c: sd	a4,0(s2)
    .word 0x00009797    # 80000aa0: auipc	a5,0x9
    .word 0x56078793    # 80000aa4: addi	a5,a5,1376 # 8000a000 <root1>
    .word 0x80001737    # 80000aa8: lui	a4,0x80001
    .word 0x02071713    # 80000aac: slli	a4,a4,0x20
    .word 0x00c7d793    # 80000ab0: srli	a5,a5,0xc
    .word 0x00050493    # 80000ab4: mv	s1,a0
    .word 0x00e7e7b3    # 80000ab8: or	a5,a5,a4
    .word 0x00058a93    # 80000abc: mv	s5,a1
    .word 0x18079073    # 80000ac0: csrw	satp,a5
    .word 0x0330000f    # 80000ac4: fence	rw,rw
    .word 0x00100993    # 80000ac8: li	s3,1
    .word 0x00000097    # 80000acc: auipc	ra,0x0
    .word 0x6e8080e7    # 80000ad0: jalr	1768(ra) # 800011b4 <sfence_vma_allx>
    .word 0xfff00793    # 80000ad4: li	a5,-1
    .word 0x02099593    # 80000ad8: slli	a1,s3,0x20
    .word 0x00000613    # 80000adc: li	a2,0
    .word 0x00000517    # 80000ae0: auipc	a0,0x0
    .word 0x6a050513    # 80000ae4: addi	a0,a0,1696 # 80001180 <hs_ld_leaf>
    .word 0x00f13c23    # 80000ae8: sd	a5,24(sp)
    .word 0x0000a717    # 80000aec: auipc	a4,0xa
    .word 0x54273623    # 80000af0: sd	sp,1356(a4) # 8000b038 <platform_guest_active_result>
    .word 0x00013423    # 80000af4: sd	zero,8(sp)
    .word 0x00013823    # 80000af8: sd	zero,16(sp)
    .word 0x02013023    # 80000afc: sd	zero,32(sp)
    .word 0x02013423    # 80000b00: sd	zero,40(sp)
    .word 0x02013823    # 80000b04: sd	zero,48(sp)
    .word 0x02013c23    # 80000b08: sd	zero,56(sp)
    .word 0x01313023    # 80000b0c: sd	s3,0(sp)
    .word 0x00000097    # 80000b10: auipc	ra,0x0
    .word 0x5b8080e7    # 80000b14: jalr	1464(ra) # 800010c8 <hs_enter>
    .word 0x0000a797    # 80000b18: auipc	a5,0xa
    .word 0x5207b023    # 80000b1c: sd	zero,1312(a5) # 8000b038 <platform_guest_active_result>
    .word 0x1e0a8a63    # 80000b20: beqz	s5,80000d14 <trial.constprop.0+0x2d8>
    .word 0x00008797    # 80000b24: auipc	a5,0x8
    .word 0x4dc78793    # 80000b28: addi	a5,a5,1244 # 80009000 <root2>
    .word 0xc0001737    # 80000b2c: lui	a4,0xc0001
    .word 0x02171713    # 80000b30: slli	a4,a4,0x21
    .word 0x00c7d793    # 80000b34: srli	a5,a5,0xc
    .word 0x00e7e7b3    # 80000b38: or	a5,a5,a4
    .word 0x18079073    # 80000b3c: csrw	satp,a5
    .word 0x00100413    # 80000b40: li	s0,1
    .word 0x04010793    # 80000b44: addi	a5,sp,64
    .word 0x02041593    # 80000b48: slli	a1,s0,0x20
    .word 0x00000613    # 80000b4c: li	a2,0
    .word 0x00000517    # 80000b50: auipc	a0,0x0
    .word 0x63050513    # 80000b54: addi	a0,a0,1584 # 80001180 <hs_ld_leaf>
    .word 0xfff00913    # 80000b58: li	s2,-1
    .word 0x0000a717    # 80000b5c: auipc	a4,0xa
    .word 0x4cf73e23    # 80000b60: sd	a5,1244(a4) # 8000b038 <platform_guest_active_result>
    .word 0x04013423    # 80000b64: sd	zero,72(sp)
    .word 0x04013823    # 80000b68: sd	zero,80(sp)
    .word 0x06013023    # 80000b6c: sd	zero,96(sp)
    .word 0x06013423    # 80000b70: sd	zero,104(sp)
    .word 0x06013823    # 80000b74: sd	zero,112(sp)
    .word 0x06013c23    # 80000b78: sd	zero,120(sp)
    .word 0x04813023    # 80000b7c: sd	s0,64(sp)
    .word 0x05213c23    # 80000b80: sd	s2,88(sp)
    .word 0x00000097    # 80000b84: auipc	ra,0x0
    .word 0x544080e7    # 80000b88: jalr	1348(ra) # 800010c8 <hs_enter>
    .word 0x0000a797    # 80000b8c: auipc	a5,0xa
    .word 0x4a07b623    # 80000b90: sd	zero,1196(a5) # 8000b038 <platform_guest_active_result>
    .word 0x00000097    # 80000b94: auipc	ra,0x0
    .word 0x620080e7    # 80000b98: jalr	1568(ra) # 800011b4 <sfence_vma_allx>
    .word 0x08010793    # 80000b9c: addi	a5,sp,128
    .word 0x02041593    # 80000ba0: slli	a1,s0,0x20
    .word 0x00000613    # 80000ba4: li	a2,0
    .word 0x00000517    # 80000ba8: auipc	a0,0x0
    .word 0x5d850513    # 80000bac: addi	a0,a0,1496 # 80001180 <hs_ld_leaf>
    .word 0x0000a717    # 80000bb0: auipc	a4,0xa
    .word 0x48f73423    # 80000bb4: sd	a5,1160(a4) # 8000b038 <platform_guest_active_result>
    .word 0x09213c23    # 80000bb8: sd	s2,152(sp)
    .word 0x08813023    # 80000bbc: sd	s0,128(sp)
    .word 0x08013423    # 80000bc0: sd	zero,136(sp)
    .word 0x08013823    # 80000bc4: sd	zero,144(sp)
    .word 0x0a013023    # 80000bc8: sd	zero,160(sp)
    .word 0x0a013423    # 80000bcc: sd	zero,168(sp)
    .word 0x0a013823    # 80000bd0: sd	zero,176(sp)
    .word 0x0a013c23    # 80000bd4: sd	zero,184(sp)
    .word 0x00000097    # 80000bd8: auipc	ra,0x0
    .word 0x4f0080e7    # 80000bdc: jalr	1264(ra) # 800010c8 <hs_enter>
    .word 0x01813703    # 80000be0: ld	a4,24(sp)
    .word 0x0000a797    # 80000be4: auipc	a5,0xa
    .word 0x4407ba23    # 80000be8: sd	zero,1108(a5) # 8000b038 <platform_guest_active_result>
    .word 0x00d00793    # 80000bec: li	a5,13
    .word 0x10f70063    # 80000bf0: beq	a4,a5,80000cf0 <trial.constprop.0+0x2b4>
    .word 0x00100513    # 80000bf4: li	a0,1
    .word 0x04813783    # 80000bf8: ld	a5,72(sp)
    .word 0x08813703    # 80000bfc: ld	a4,136(sp)
    .word 0x0a079863    # 80000c00: bnez	a5,80000cb0 <trial.constprop.0+0x274>
    .word 0x05813683    # 80000c04: ld	a3,88(sp)
    .word 0x00d00793    # 80000c08: li	a5,13
    .word 0x12f68463    # 80000c0c: beq	a3,a5,80000d34 <trial.constprop.0+0x2f8>
    .word 0x00100793    # 80000c10: li	a5,1
    .word 0x0015069b    # 80000c14: addiw	a3,a0,1
    .word 0x0ef48863    # 80000c18: beq	s1,a5,80000d08 <trial.constprop.0+0x2cc>
    .word 0x00068513    # 80000c1c: mv	a0,a3
    .word 0x00048693    # 80000c20: mv	a3,s1
    .word 0x0e070463    # 80000c24: beqz	a4,80000d0c <trial.constprop.0+0x2d0>
    .word 0x0015051b    # 80000c28: addiw	a0,a0,1
    .word 0x00100593    # 80000c2c: li	a1,1
    .word 0xe00237b7    # 80000c30: lui	a5,0xe0023
    .word 0xd7f78793    # 80000c34: addi	a5,a5,-641 # ffffffffe0022d7f <_image_end+0xffffffff60007d1f>
    .word 0x09013603    # 80000c38: ld	a2,144(sp)
    .word 0x02179793    # 80000c3c: slli	a5,a5,0x21
    .word 0x00178793    # 80000c40: addi	a5,a5,1
    .word 0x14f60263    # 80000c44: beq	a2,a5,80000d88 <trial.constprop.0+0x34c>
    .word 0xffe68793    # 80000c48: addi	a5,a3,-2
    .word 0x0015051b    # 80000c4c: addiw	a0,a0,1
    .word 0x14079863    # 80000c50: bnez	a5,80000da0 <trial.constprop.0+0x364>
    .word 0x0014f493    # 80000c54: andi	s1,s1,1
    .word 0x14048463    # 80000c58: beqz	s1,80000da0 <trial.constprop.0+0x364>
    .word 0x0000a797    # 80000c5c: auipc	a5,0xa
    .word 0x3f47b783    # 80000c60: ld	a5,1012(a5) # 8000b050 <g1_bug>
    .word 0x00178793    # 80000c64: addi	a5,a5,1
    .word 0x0000a697    # 80000c68: auipc	a3,0xa
    .word 0x3ef6b423    # 80000c6c: sd	a5,1000(a3) # 8000b050 <g1_bug>
    .word 0x00070e63    # 80000c70: beqz	a4,80000c8c <trial.constprop.0+0x250>
    .word 0x09013603    # 80000c74: ld	a2,144(sp)
    .word 0xe00237b7    # 80000c78: lui	a5,0xe0023
    .word 0xd7f78793    # 80000c7c: addi	a5,a5,-641 # ffffffffe0022d7f <_image_end+0xffffffff60007d1f>
    .word 0x02179793    # 80000c80: slli	a5,a5,0x21
    .word 0x00178793    # 80000c84: addi	a5,a5,1
    .word 0x0ef60463    # 80000c88: beq	a2,a5,80000d70 <trial.constprop.0+0x334>
    .word 0x0f813083    # 80000c8c: ld	ra,248(sp)
    .word 0x0f013403    # 80000c90: ld	s0,240(sp)
    .word 0x0e813483    # 80000c94: ld	s1,232(sp)
    .word 0x0e013903    # 80000c98: ld	s2,224(sp)
    .word 0x0d813983    # 80000c9c: ld	s3,216(sp)
    .word 0x0d013a03    # 80000ca0: ld	s4,208(sp)
    .word 0x0c813a83    # 80000ca4: ld	s5,200(sp)
    .word 0x10010113    # 80000ca8: addi	sp,sp,256
    .word 0x00008067    # 80000cac: ret
    .word 0xe00237b7    # 80000cb0: lui	a5,0xe0023
    .word 0xd7f78793    # 80000cb4: addi	a5,a5,-641 # ffffffffe0022d7f <_image_end+0xffffffff60007d1f>
    .word 0x05013683    # 80000cb8: ld	a3,80(sp)
    .word 0x02179793    # 80000cbc: slli	a5,a5,0x21
    .word 0x00178793    # 80000cc0: addi	a5,a5,1
    .word 0xf4f696e3    # 80000cc4: bne	a3,a5,80000c10 <trial.constprop.0+0x1d4>
    .word 0x0e071e63    # 80000cc8: bnez	a4,80000dc4 <trial.constprop.0+0x388>
    .word 0x00100793    # 80000ccc: li	a5,1
    .word 0x0015051b    # 80000cd0: addiw	a0,a0,1
    .word 0xfaf48ce3    # 80000cd4: beq	s1,a5,80000c8c <trial.constprop.0+0x250>
    .word 0x0000a797    # 80000cd8: auipc	a5,0xa
    .word 0x3707b783    # 80000cdc: ld	a5,880(a5) # 8000b048 <g0_ok>
    .word 0x00178793    # 80000ce0: addi	a5,a5,1
    .word 0x0000a717    # 80000ce4: auipc	a4,0xa
    .word 0x36f73223    # 80000ce8: sd	a5,868(a4) # 8000b048 <g0_ok>
    .word 0xfa1ff06f    # 80000cec: j	80000c8c <trial.constprop.0+0x250>
    .word 0x02813783    # 80000cf0: ld	a5,40(sp)
    .word 0x02041413    # 80000cf4: slli	s0,s0,0x20
    .word 0xee879ee3    # 80000cf8: bne	a5,s0,80000bf4 <trial.constprop.0+0x1b8>
    .word 0x00813503    # 80000cfc: ld	a0,8(sp)
    .word 0x00a03533    # 80000d00: snez	a0,a0
    .word 0xef5ff06f    # 80000d04: j	80000bf8 <trial.constprop.0+0x1bc>
    .word 0x04071863    # 80000d08: bnez	a4,80000d58 <trial.constprop.0+0x31c>
    .word 0x0025051b    # 80000d0c: addiw	a0,a0,2
    .word 0xf7dff06f    # 80000d10: j	80000c8c <trial.constprop.0+0x250>
    .word 0x01493023    # 80000d14: sd	s4,0(s2)
    .word 0x00006797    # 80000d18: auipc	a5,0x6
    .word 0x2e87b423    # 80000d1c: sd	s0,744(a5) # 80007000 <l1_a>
    .word 0x0330000f    # 80000d20: fence	rw,rw
    .word 0x00098513    # 80000d24: mv	a0,s3
    .word 0x00000097    # 80000d28: auipc	ra,0x0
    .word 0x484080e7    # 80000d2c: jalr	1156(ra) # 800011ac <sfence_vma_asid>
    .word 0xe11ff06f    # 80000d30: j	80000b40 <trial.constprop.0+0x104>
    .word 0x06813603    # 80000d34: ld	a2,104(sp)
    .word 0x00100793    # 80000d38: li	a5,1
    .word 0x02079693    # 80000d3c: slli	a3,a5,0x20
    .word 0xecd618e3    # 80000d40: bne	a2,a3,80000c10 <trial.constprop.0+0x1d4>
    .word 0x00200693    # 80000d44: li	a3,2
    .word 0xecf49ee3    # 80000d48: bne	s1,a5,80000c24 <trial.constprop.0+0x1e8>
    .word 0x00000593    # 80000d4c: li	a1,0
    .word 0xee070ce3    # 80000d50: beqz	a4,80000c48 <trial.constprop.0+0x20c>
    .word 0xeddff06f    # 80000d54: j	80000c30 <trial.constprop.0+0x1f4>
    .word 0x00068513    # 80000d58: mv	a0,a3
    .word 0x00000593    # 80000d5c: li	a1,0
    .word 0x00000693    # 80000d60: li	a3,0
    .word 0xecdff06f    # 80000d64: j	80000c30 <trial.constprop.0+0x1f4>
    .word 0x00100793    # 80000d68: li	a5,1
    .word 0x04f49063    # 80000d6c: bne	s1,a5,80000dac <trial.constprop.0+0x370>
    .word 0x0000a797    # 80000d70: auipc	a5,0xa
    .word 0x2d07b783    # 80000d74: ld	a5,720(a5) # 8000b040 <c3_ok>
    .word 0x00178793    # 80000d78: addi	a5,a5,1
    .word 0x0000a717    # 80000d7c: auipc	a4,0xa
    .word 0x2cf73223    # 80000d80: sd	a5,708(a4) # 8000b040 <c3_ok>
    .word 0xf09ff06f    # 80000d84: j	80000c8c <trial.constprop.0+0x250>
    .word 0x0016d693    # 80000d88: srli	a3,a3,0x1
    .word 0x0016f693    # 80000d8c: andi	a3,a3,1
    .word 0xee0684e3    # 80000d90: beqz	a3,80000c78 <trial.constprop.0+0x23c>
    .word 0x0014f493    # 80000d94: andi	s1,s1,1
    .word 0xec0492e3    # 80000d98: bnez	s1,80000c5c <trial.constprop.0+0x220>
    .word 0xeddff06f    # 80000d9c: j	80000c78 <trial.constprop.0+0x23c>
    .word 0xfff68693    # 80000da0: addi	a3,a3,-1
    .word 0xec0696e3    # 80000da4: bnez	a3,80000c70 <trial.constprop.0+0x234>
    .word 0xec0584e3    # 80000da8: beqz	a1,80000c70 <trial.constprop.0+0x234>
    .word 0x0000a797    # 80000dac: auipc	a5,0xa
    .word 0x29c7b783    # 80000db0: ld	a5,668(a5) # 8000b048 <g0_ok>
    .word 0x00178793    # 80000db4: addi	a5,a5,1
    .word 0x0000a697    # 80000db8: auipc	a3,0xa
    .word 0x28f6b823    # 80000dbc: sd	a5,656(a3) # 8000b048 <g0_ok>
    .word 0xeb1ff06f    # 80000dc0: j	80000c70 <trial.constprop.0+0x234>
    .word 0x09013603    # 80000dc4: ld	a2,144(sp)
    .word 0xfad600e3    # 80000dc8: beq	a2,a3,80000d68 <trial.constprop.0+0x32c>
    .word 0x0014c593    # 80000dcc: xori	a1,s1,1
    .word 0x0015f593    # 80000dd0: andi	a1,a1,1
    .word 0x00100693    # 80000dd4: li	a3,1
    .word 0xe71ff06f    # 80000dd8: j	80000c48 <trial.constprop.0+0x20c>
    .word 0xfa010113    # 80000ddc: addi	sp,sp,-96
    .word 0x04113c23    # 80000de0: sd	ra,88(sp)
    .word 0x04813823    # 80000de4: sd	s0,80(sp)
    .word 0x04913423    # 80000de8: sd	s1,72(sp)
    .word 0x05213023    # 80000dec: sd	s2,64(sp)
    .word 0xfffff097    # 80000df0: auipc	ra,0xfffff
    .word 0x384080e7    # 80000df4: jalr	900(ra) # 80000174 <platform_init_uart>
    .word 0xfffff097    # 80000df8: auipc	ra,0xfffff
    .word 0x56c080e7    # 80000dfc: jalr	1388(ra) # 80000364 <platform_install_trap>
    .word 0x305027f3    # 80000e00: csrr	a5,mtvec
    .word 0x2a078c63    # 80000e04: beqz	a5,800010bc <main+0x2e0>
    .word 0x0000a797    # 80000e08: auipc	a5,0xa
    .word 0x2007b823    # 80000e0c: sd	zero,528(a5) # 8000b018 <platform_trap_canary_hit>
    .word 0x0000a797    # 80000e10: auipc	a5,0xa
    .word 0x2007b023    # 80000e14: sd	zero,512(a5) # 8000b010 <platform_trap_canary_cause>
    .word 0x0000a797    # 80000e18: auipc	a5,0xa
    .word 0x1e07b823    # 80000e1c: sd	zero,496(a5) # 8000b008 <platform_trap_canary_mepc>
    .word 0x0000a797    # 80000e20: auipc	a5,0xa
    .word 0x1e07b023    # 80000e24: sd	zero,480(a5) # 8000b000 <platform_trap_canary_mtval>
    .word 0x00100793    # 80000e28: li	a5,1
    .word 0x0000a717    # 80000e2c: auipc	a4,0xa
    .word 0x1ef73a23    # 80000e30: sd	a5,500(a4) # 8000b020 <platform_trap_canary_armed>
    .word 0xc0001073    # 80000e34: unimp
    .word 0x0000a717    # 80000e38: auipc	a4,0xa
    .word 0x1e073423    # 80000e3c: sd	zero,488(a4) # 8000b020 <platform_trap_canary_armed>
    .word 0x0000a417    # 80000e40: auipc	s0,0xa
    .word 0x1d843403    # 80000e44: ld	s0,472(s0) # 8000b018 <platform_trap_canary_hit>
    .word 0x26f41463    # 80000e48: bne	s0,a5,800010b0 <main+0x2d4>
    .word 0x0000a717    # 80000e4c: auipc	a4,0xa
    .word 0x1c473703    # 80000e50: ld	a4,452(a4) # 8000b010 <platform_trap_canary_cause>
    .word 0x00200793    # 80000e54: li	a5,2
    .word 0x24f71c63    # 80000e58: bne	a4,a5,800010b0 <main+0x2d4>
    .word 0x00000513    # 80000e5c: li	a0,0
    .word 0x00000097    # 80000e60: auipc	ra,0x0
    .word 0x960080e7    # 80000e64: jalr	-1696(ra) # 800007c0 <platform_guest_prepare_bare>
    .word 0x00000917    # 80000e68: auipc	s2,0x0
    .word 0x40893903    # 80000e6c: ld	s2,1032(s2) # 80001270 <digits.0+0xb0>
    .word 0x00002497    # 80000e70: auipc	s1,0x2
    .word 0x19048493    # 80000e74: addi	s1,s1,400 # 80003000 <buf>
    .word 0x00009517    # 80000e78: auipc	a0,0x9
    .word 0x18850513    # 80000e7c: addi	a0,a0,392 # 8000a000 <root1>
    .word 0x0124b023    # 80000e80: sd	s2,0(s1)
    .word 0x00000097    # 80000e84: auipc	ra,0x0
    .word 0xabc080e7    # 80000e88: jalr	-1348(ra) # 80000940 <map_identity>
    .word 0x00008517    # 80000e8c: auipc	a0,0x8
    .word 0x17450513    # 80000e90: addi	a0,a0,372 # 80009000 <root2>
    .word 0x00000097    # 80000e94: auipc	ra,0x0
    .word 0xaac080e7    # 80000e98: jalr	-1364(ra) # 80000940 <map_identity>
    .word 0x00006797    # 80000e9c: auipc	a5,0x6
    .word 0x16478793    # 80000ea0: addi	a5,a5,356 # 80007000 <l1_a>
    .word 0x00004817    # 80000ea4: auipc	a6,0x4
    .word 0x15c80813    # 80000ea8: addi	a6,a6,348 # 80005000 <l1_b>
    .word 0x00c7d793    # 80000eac: srli	a5,a5,0xc
    .word 0x00003517    # 80000eb0: auipc	a0,0x3
    .word 0x15050513    # 80000eb4: addi	a0,a0,336 # 80004000 <l0_b>
    .word 0x00c85613    # 80000eb8: srli	a2,a6,0xc
    .word 0x00a79793    # 80000ebc: slli	a5,a5,0xa
    .word 0x0017e793    # 80000ec0: ori	a5,a5,1
    .word 0x00009717    # 80000ec4: auipc	a4,0x9
    .word 0x13c70713    # 80000ec8: addi	a4,a4,316 # 8000a000 <root1>
    .word 0x00c55693    # 80000ecc: srli	a3,a0,0xc
    .word 0x00a61613    # 80000ed0: slli	a2,a2,0xa
    .word 0x02f73023    # 80000ed4: sd	a5,32(a4)
    .word 0x00166613    # 80000ed8: ori	a2,a2,1
    .word 0x00c4d793    # 80000edc: srli	a5,s1,0xc
    .word 0x00a69693    # 80000ee0: slli	a3,a3,0xa
    .word 0x00008897    # 80000ee4: auipc	a7,0x8
    .word 0x12c8be23    # 80000ee8: sd	a2,316(a7) # 80009020 <root2+0x20>
    .word 0x0016e693    # 80000eec: ori	a3,a3,1
    .word 0x00a79793    # 80000ef0: slli	a5,a5,0xa
    .word 0x80001637    # 80000ef4: lui	a2,0x80001
    .word 0x02061613    # 80000ef8: slli	a2,a2,0x20
    .word 0x00d83023    # 80000efc: sd	a3,0(a6)
    .word 0x0c77e793    # 80000f00: ori	a5,a5,199
    .word 0x00c75713    # 80000f04: srli	a4,a4,0xc
    .word 0x00c76733    # 80000f08: or	a4,a4,a2
    .word 0x00f53023    # 80000f0c: sd	a5,0(a0)
    .word 0x18071073    # 80000f10: csrw	satp,a4
    .word 0x00000097    # 80000f14: auipc	ra,0x0
    .word 0x2a0080e7    # 80000f18: jalr	672(ra) # 800011b4 <sfence_vma_allx>
    .word 0xfff00793    # 80000f1c: li	a5,-1
    .word 0x00048593    # 80000f20: mv	a1,s1
    .word 0x00000613    # 80000f24: li	a2,0
    .word 0x00000517    # 80000f28: auipc	a0,0x0
    .word 0x25850513    # 80000f2c: addi	a0,a0,600 # 80001180 <hs_ld_leaf>
    .word 0x00f13c23    # 80000f30: sd	a5,24(sp)
    .word 0x0000a717    # 80000f34: auipc	a4,0xa
    .word 0x10273223    # 80000f38: sd	sp,260(a4) # 8000b038 <platform_guest_active_result>
    .word 0x00813023    # 80000f3c: sd	s0,0(sp)
    .word 0x00013423    # 80000f40: sd	zero,8(sp)
    .word 0x00013823    # 80000f44: sd	zero,16(sp)
    .word 0x02013023    # 80000f48: sd	zero,32(sp)
    .word 0x02013423    # 80000f4c: sd	zero,40(sp)
    .word 0x02013823    # 80000f50: sd	zero,48(sp)
    .word 0x02013c23    # 80000f54: sd	zero,56(sp)
    .word 0x00000097    # 80000f58: auipc	ra,0x0
    .word 0x170080e7    # 80000f5c: jalr	368(ra) # 800010c8 <hs_enter>
    .word 0x00813783    # 80000f60: ld	a5,8(sp)
    .word 0x0000a717    # 80000f64: auipc	a4,0xa
    .word 0x0c073a23    # 80000f68: sd	zero,212(a4) # 8000b038 <platform_guest_active_result>
    .word 0x00078663    # 80000f6c: beqz	a5,80000f78 <main+0x19c>
    .word 0x01013783    # 80000f70: ld	a5,16(sp)
    .word 0x03278263    # 80000f74: beq	a5,s2,80000f98 <main+0x1bc>
    .word 0x00200493    # 80000f78: li	s1,2
    .word 0x05813083    # 80000f7c: ld	ra,88(sp)
    .word 0x05013403    # 80000f80: ld	s0,80(sp)
    .word 0x04013903    # 80000f84: ld	s2,64(sp)
    .word 0x00048513    # 80000f88: mv	a0,s1
    .word 0x04813483    # 80000f8c: ld	s1,72(sp)
    .word 0x06010113    # 80000f90: addi	sp,sp,96
    .word 0x00008067    # 80000f94: ret
    .word 0x00040593    # 80000f98: mv	a1,s0
    .word 0x00040513    # 80000f9c: mv	a0,s0
    .word 0x00000097    # 80000fa0: auipc	ra,0x0
    .word 0xa9c080e7    # 80000fa4: jalr	-1380(ra) # 80000a3c <trial.constprop.0>
    .word 0x00050493    # 80000fa8: mv	s1,a0
    .word 0x00000593    # 80000fac: li	a1,0
    .word 0x00040513    # 80000fb0: mv	a0,s0
    .word 0x00000097    # 80000fb4: auipc	ra,0x0
    .word 0xa88080e7    # 80000fb8: jalr	-1400(ra) # 80000a3c <trial.constprop.0>
    .word 0x00040593    # 80000fbc: mv	a1,s0
    .word 0x00a484bb    # 80000fc0: addw	s1,s1,a0
    .word 0x00000513    # 80000fc4: li	a0,0
    .word 0x00000097    # 80000fc8: auipc	ra,0x0
    .word 0xa74080e7    # 80000fcc: jalr	-1420(ra) # 80000a3c <trial.constprop.0>
    .word 0x00a484bb    # 80000fd0: addw	s1,s1,a0
    .word 0x00000517    # 80000fd4: auipc	a0,0x0
    .word 0x26c50513    # 80000fd8: addi	a0,a0,620 # 80001240 <digits.0+0x80>
    .word 0xfffff097    # 80000fdc: auipc	ra,0xfffff
    .word 0x1f4080e7    # 80000fe0: jalr	500(ra) # 800001d0 <platform_puts>
    .word 0x00000517    # 80000fe4: auipc	a0,0x0
    .word 0x26c50513    # 80000fe8: addi	a0,a0,620 # 80001250 <digits.0+0x90>
    .word 0xfffff097    # 80000fec: auipc	ra,0xfffff
    .word 0x1e4080e7    # 80000ff0: jalr	484(ra) # 800001d0 <platform_puts>
    .word 0x00048513    # 80000ff4: mv	a0,s1
    .word 0x00000097    # 80000ff8: auipc	ra,0x0
    .word 0x99c080e7    # 80000ffc: jalr	-1636(ra) # 80000994 <put_dec>
    .word 0x02000513    # 80001000: li	a0,32
    .word 0xfffff097    # 80001004: auipc	ra,0xfffff
    .word 0x180080e7    # 80001008: jalr	384(ra) # 80000184 <platform_putc>
    .word 0x0000a917    # 8000100c: auipc	s2,0xa
    .word 0x04493903    # 80001010: ld	s2,68(s2) # 8000b050 <g1_bug>
    .word 0x00000517    # 80001014: auipc	a0,0x0
    .word 0x24450513    # 80001018: addi	a0,a0,580 # 80001258 <digits.0+0x98>
    .word 0xfffff097    # 8000101c: auipc	ra,0xfffff
    .word 0x1b4080e7    # 80001020: jalr	436(ra) # 800001d0 <platform_puts>
    .word 0x00090513    # 80001024: mv	a0,s2
    .word 0x00000097    # 80001028: auipc	ra,0x0
    .word 0x96c080e7    # 8000102c: jalr	-1684(ra) # 80000994 <put_dec>
    .word 0x02000513    # 80001030: li	a0,32
    .word 0xfffff097    # 80001034: auipc	ra,0xfffff
    .word 0x150080e7    # 80001038: jalr	336(ra) # 80000184 <platform_putc>
    .word 0x0000a917    # 8000103c: auipc	s2,0xa
    .word 0x00c93903    # 80001040: ld	s2,12(s2) # 8000b048 <g0_ok>
    .word 0x00000517    # 80001044: auipc	a0,0x0
    .word 0x21c50513    # 80001048: addi	a0,a0,540 # 80001260 <digits.0+0xa0>
    .word 0xfffff097    # 8000104c: auipc	ra,0xfffff
    .word 0x184080e7    # 80001050: jalr	388(ra) # 800001d0 <platform_puts>
    .word 0x00090513    # 80001054: mv	a0,s2
    .word 0x00000097    # 80001058: auipc	ra,0x0
    .word 0x93c080e7    # 8000105c: jalr	-1732(ra) # 80000994 <put_dec>
    .word 0x02000513    # 80001060: li	a0,32
    .word 0xfffff097    # 80001064: auipc	ra,0xfffff
    .word 0x120080e7    # 80001068: jalr	288(ra) # 80000184 <platform_putc>
    .word 0x0000a917    # 8000106c: auipc	s2,0xa
    .word 0xfd493903    # 80001070: ld	s2,-44(s2) # 8000b040 <c3_ok>
    .word 0x00000517    # 80001074: auipc	a0,0x0
    .word 0x1f450513    # 80001078: addi	a0,a0,500 # 80001268 <digits.0+0xa8>
    .word 0xfffff097    # 8000107c: auipc	ra,0xfffff
    .word 0x154080e7    # 80001080: jalr	340(ra) # 800001d0 <platform_puts>
    .word 0x00090513    # 80001084: mv	a0,s2
    .word 0x00000097    # 80001088: auipc	ra,0x0
    .word 0x90c080e7    # 8000108c: jalr	-1780(ra) # 80000994 <put_dec>
    .word 0x00a00513    # 80001090: li	a0,10
    .word 0xfffff097    # 80001094: auipc	ra,0xfffff
    .word 0x0f0080e7    # 80001098: jalr	240(ra) # 80000184 <platform_putc>
    .word 0x00000797    # 8000109c: auipc	a5,0x0
    .word 0x2287b223    # 800010a0: sd	s0,548(a5) # 800012c0 <tohost>
    .word 0xec048ce3    # 800010a4: beqz	s1,80000f7c <main+0x1a0>
    .word 0x00300493    # 800010a8: li	s1,3
    .word 0xed1ff06f    # 800010ac: j	80000f7c <main+0x1a0>
    .word 0x0e200513    # 800010b0: li	a0,226
    .word 0xfffff097    # 800010b4: auipc	ra,0xfffff
    .word 0x2a4080e7    # 800010b8: jalr	676(ra) # 80000358 <platform_halt>
    .word 0x0e100513    # 800010bc: li	a0,225
    .word 0xfffff097    # 800010c0: auipc	ra,0xfffff
    .word 0x298080e7    # 800010c4: jalr	664(ra) # 80000358 <platform_halt>
    .word 0xf9010113    # 800010c8: addi	sp,sp,-112
    .word 0x00113023    # 800010cc: sd	ra,0(sp)
    .word 0x00813423    # 800010d0: sd	s0,8(sp)
    .word 0x00913823    # 800010d4: sd	s1,16(sp)
    .word 0x01213c23    # 800010d8: sd	s2,24(sp)
    .word 0x03313023    # 800010dc: sd	s3,32(sp)
    .word 0x03413423    # 800010e0: sd	s4,40(sp)
    .word 0x03513823    # 800010e4: sd	s5,48(sp)
    .word 0x03613c23    # 800010e8: sd	s6,56(sp)
    .word 0x05713023    # 800010ec: sd	s7,64(sp)
    .word 0x05813423    # 800010f0: sd	s8,72(sp)
    .word 0x05913823    # 800010f4: sd	s9,80(sp)
    .word 0x05a13c23    # 800010f8: sd	s10,88(sp)
    .word 0x07b13023    # 800010fc: sd	s11,96(sp)
    .word 0x300022f3    # 80001100: csrr	t0,mstatus
    .word 0x06513423    # 80001104: sd	t0,104(sp)
    .word 0x34151073    # 80001108: csrw	mepc,a0
    .word 0x300022f3    # 8000110c: csrr	t0,mstatus
    .word 0x00300313    # 80001110: li	t1,3
    .word 0x00b31313    # 80001114: slli	t1,t1,0xb
    .word 0x00100393    # 80001118: li	t2,1
    .word 0x02739393    # 8000111c: slli	t2,t2,0x27
    .word 0x00736333    # 80001120: or	t1,t1,t2
    .word 0x00100393    # 80001124: li	t2,1
    .word 0x01139393    # 80001128: slli	t2,t2,0x11
    .word 0x00736333    # 8000112c: or	t1,t1,t2
    .word 0x00100393    # 80001130: li	t2,1
    .word 0x00739393    # 80001134: slli	t2,t2,0x7
    .word 0x00736333    # 80001138: or	t1,t1,t2
    .word 0x00100393    # 8000113c: li	t2,1
    .word 0x00539393    # 80001140: slli	t2,t2,0x5
    .word 0x00736333    # 80001144: or	t1,t1,t2
    .word 0x00100393    # 80001148: li	t2,1
    .word 0x00339393    # 8000114c: slli	t2,t2,0x3
    .word 0x00736333    # 80001150: or	t1,t1,t2
    .word 0xfff34313    # 80001154: not	t1,t1
    .word 0x0062f2b3    # 80001158: and	t0,t0,t1
    .word 0x00100313    # 8000115c: li	t1,1
    .word 0x00b31313    # 80001160: slli	t1,t1,0xb
    .word 0x0062e2b3    # 80001164: or	t0,t0,t1
    .word 0x30029073    # 80001168: csrw	mstatus,t0
    .word 0x30401073    # 8000116c: csrw	mie,zero
    .word 0x00058513    # 80001170: mv	a0,a1
    .word 0x00060593    # 80001174: mv	a1,a2
    .word 0x00000893    # 80001178: li	a7,0
    .word 0x30200073    # 8000117c: mret
    .word 0x00053503    # 80001180: ld	a0,0(a0)
    .word 0x011d58b7    # 80001184: lui	a7,0x11d5
    .word 0x5158889b    # 80001188: addiw	a7,a7,1301 # 11d5515 <_start-0x7ee2aaeb>
    .word 0x00c89893    # 8000118c: slli	a7,a7,0xc
    .word 0x4d588893    # 80001190: addi	a7,a7,1237
    .word 0x00e89893    # 80001194: slli	a7,a7,0xe
    .word 0x43588893    # 80001198: addi	a7,a7,1077
    .word 0x00c89893    # 8000119c: slli	a7,a7,0xc
    .word 0xb3188893    # 800011a0: addi	a7,a7,-1231
    .word 0x00000073    # 800011a4: ecall
    .word 0x0000006f    # 800011a8: j	800011a8 <hs_ld_leaf+0x28>
    .word 0x12a00073    # 800011ac: .word	0x12a00073
    .word 0x00008067    # 800011b0: ret
    .word 0x12000073    # 800011b4: .word	0x12000073
    .word 0x00008067    # 800011b8: ret

.section .rodata, "a", @progbits
    .word 0x33323130    # 800011c0
    .word 0x37363534    # 800011c4
    .word 0x62613938    # 800011c8
    .word 0x66656463    # 800011cc
    .word 0x00000000    # 800011d0
    .word 0x00000000    # 800011d4
    .word 0x70617274    # 800011d8
    .word 0x61636d2e    # 800011dc
    .word 0x3d657375    # 800011e0
    .word 0x00007830    # 800011e4
    .word 0x00000000    # 800011e8
    .word 0x00000000    # 800011ec
    .word 0x70617274    # 800011f0
    .word 0x70656d2e    # 800011f4
    .word 0x78303d63    # 800011f8
    .word 0x00000000    # 800011fc
    .word 0x70617274    # 80001200
    .word 0x76746d2e    # 80001204
    .word 0x303d6c61    # 80001208
    .word 0x00000078    # 8000120c
    .word 0x70617274    # 80001210
    .word 0x7078652e    # 80001214
    .word 0x65746365    # 80001218
    .word 0x65793d64    # 8000121c
    .word 0x00000a73    # 80001220
    .word 0x00000000    # 80001224
    .word 0x70617274    # 80001228
    .word 0x7078652e    # 8000122c
    .word 0x65746365    # 80001230
    .word 0x6f6e3d64    # 80001234
    .word 0x0000000a    # 80001238
    .word 0x00000000    # 8000123c
    .word 0x2053424f    # 80001240
    .word 0x656e6f64    # 80001244
    .word 0x00000020    # 80001248
    .word 0x00000000    # 8000124c
    .word 0x6c696166    # 80001250
    .word 0x00003d73    # 80001254
    .word 0x75623167    # 80001258
    .word 0x00003d67    # 8000125c
    .word 0x6b6f3067    # 80001260
    .word 0x0000003d    # 80001264
    .word 0x6b6f3363    # 80001268
    .byte 0x3d, 0x00    # 8000126c

.section .srodata.cst8, "a", @progbits
    .word 0x00000001    # 80001270
    .word 0xc0045afe    # 80001274

.section .data, "aw", @progbits
    .word 0xffffffff    # 80001278
    .word 0xffffffff    # 8000127c

.section .tohost, "aw", @progbits
    .word 0x00000000    # 80001280
    .word 0x00000000    # 80001284
    .word 0x00000000    # 80001288
    .word 0x00000000    # 8000128c
    .word 0x00000000    # 80001290
    .word 0x00000000    # 80001294
    .word 0x00000000    # 80001298
    .word 0x00000000    # 8000129c
    .word 0x00000000    # 800012a0
    .word 0x00000000    # 800012a4
    .word 0x00000000    # 800012a8
    .word 0x00000000    # 800012ac
    .word 0x00000000    # 800012b0
    .word 0x00000000    # 800012b4
    .word 0x00000000    # 800012b8
    .word 0x00000000    # 800012bc
    .word 0x00000000    # 800012c0
    .word 0x00000000    # 800012c4

.section .bss, "aw", @nobits
    .zero 0x9058

.section .stack, "aw", @nobits
    .zero 0x10000

