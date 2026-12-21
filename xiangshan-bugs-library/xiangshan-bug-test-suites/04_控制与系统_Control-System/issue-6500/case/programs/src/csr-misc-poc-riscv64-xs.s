# Rebuildable reconstruction of case/programs/bin/csr-misc-poc-riscv64-xs.bin.
# Generated from the prebuilt raw RV64 image disassembly (entry 0x80000000).
# Per-instruction .half/.word directives preserve every instruction/data byte;
# trailing and skipped zero runs are emitted as .zero.
.option norvc
.section .text, "ax", @progbits
.globl _start
_start:
    .word 0x00000093  # 80000000: li	ra,0
    .word 0x00000113  # 80000004: li	sp,0
    .word 0x00000193  # 80000008: li	gp,0
    .word 0x00000213  # 8000000c: li	tp,0
    .word 0x00000293  # 80000010: li	t0,0
    .word 0x00000313  # 80000014: li	t1,0
    .word 0x00000393  # 80000018: li	t2,0
    .word 0x00000413  # 8000001c: li	s0,0
    .word 0x00000493  # 80000020: li	s1,0
    .word 0x00000513  # 80000024: li	a0,0
    .word 0x00000593  # 80000028: li	a1,0
    .word 0x00000613  # 8000002c: li	a2,0
    .word 0x00000693  # 80000030: li	a3,0
    .word 0x00000713  # 80000034: li	a4,0
    .word 0x00000793  # 80000038: li	a5,0
    .word 0x00000813  # 8000003c: li	a6,0
    .word 0x00000893  # 80000040: li	a7,0
    .word 0x00000913  # 80000044: li	s2,0
    .word 0x00000993  # 80000048: li	s3,0
    .word 0x00000a13  # 8000004c: li	s4,0
    .word 0x00000a93  # 80000050: li	s5,0
    .word 0x00000b13  # 80000054: li	s6,0
    .word 0x00000b93  # 80000058: li	s7,0
    .word 0x00000c13  # 8000005c: li	s8,0
    .word 0x00000c93  # 80000060: li	s9,0
    .word 0x00000d13  # 80000064: li	s10,0
    .word 0x00000d93  # 80000068: li	s11,0
    .word 0x00000e13  # 8000006c: li	t3,0
    .word 0x00000e93  # 80000070: li	t4,0
    .word 0x00000f13  # 80000074: li	t5,0
    .word 0x00000f93  # 80000078: li	t6,0
    .half 0x6509  # 8000007c: lui	a0,0x2
    .word 0x30052073  # 8000007e: csrs	mstatus,a0
    .word 0x00305073  # 80000082: csrwi	fcsr,0
    .word 0xf0000053  # 80000086: fmv.w.x	ft0,zero
    .word 0xf00000d3  # 8000008a: fmv.w.x	ft1,zero
    .word 0xf0000153  # 8000008e: fmv.w.x	ft2,zero
    .word 0xf00001d3  # 80000092: fmv.w.x	ft3,zero
    .word 0xf0000253  # 80000096: fmv.w.x	ft4,zero
    .word 0xf00002d3  # 8000009a: fmv.w.x	ft5,zero
    .word 0xf0000353  # 8000009e: fmv.w.x	ft6,zero
    .word 0xf00003d3  # 800000a2: fmv.w.x	ft7,zero
    .word 0xf0000453  # 800000a6: fmv.w.x	fs0,zero
    .word 0xf00004d3  # 800000aa: fmv.w.x	fs1,zero
    .word 0xf0000553  # 800000ae: fmv.w.x	fa0,zero
    .word 0xf00005d3  # 800000b2: fmv.w.x	fa1,zero
    .word 0xf0000653  # 800000b6: fmv.w.x	fa2,zero
    .word 0xf00006d3  # 800000ba: fmv.w.x	fa3,zero
    .word 0xf0000753  # 800000be: fmv.w.x	fa4,zero
    .word 0xf00007d3  # 800000c2: fmv.w.x	fa5,zero
    .word 0xf0000853  # 800000c6: fmv.w.x	fa6,zero
    .word 0xf00008d3  # 800000ca: fmv.w.x	fa7,zero
    .word 0xf0000953  # 800000ce: fmv.w.x	fs2,zero
    .word 0xf00009d3  # 800000d2: fmv.w.x	fs3,zero
    .word 0xf0000a53  # 800000d6: fmv.w.x	fs4,zero
    .word 0xf0000ad3  # 800000da: fmv.w.x	fs5,zero
    .word 0xf0000b53  # 800000de: fmv.w.x	fs6,zero
    .word 0xf0000bd3  # 800000e2: fmv.w.x	fs7,zero
    .word 0xf0000c53  # 800000e6: fmv.w.x	fs8,zero
    .word 0xf0000cd3  # 800000ea: fmv.w.x	fs9,zero
    .word 0xf0000d53  # 800000ee: fmv.w.x	fs10,zero
    .word 0xf0000dd3  # 800000f2: fmv.w.x	fs11,zero
    .word 0xf0000e53  # 800000f6: fmv.w.x	ft8,zero
    .word 0xf0000ed3  # 800000fa: fmv.w.x	ft9,zero
    .word 0xf0000f53  # 800000fe: fmv.w.x	ft10,zero
    .word 0xf0000fd3  # 80000102: fmv.w.x	ft11,zero
    .word 0x00003297  # 80000106: auipc	t0,0x3
    .word 0xefa28293  # 8000010a: addi	t0,t0,-262 # 0x80003000
    .word 0x0000b317  # 8000010e: auipc	t1,0xb
    .word 0xef230313  # 80000112: addi	t1,t1,-270 # 0x8000b000
    .word 0x40530e33  # 80000116: sub	t3,t1,t0
    .word 0xf1402ef3  # 8000011a: csrr	t4,mhartid
    .word 0x03de0f33  # 8000011e: mul	t5,t3,t4
    .word 0x006f0133  # 80000122: add	sp,t5,t1
    .word 0x0d3000ef  # 80000126: jal	0x800009f8
    .half 0x0000  # 8000012a: unimp
    .half 0x0000  # 8000012c: unimp
    .half 0x0000  # 8000012e: unimp
    .word 0x340292f3  # 80000130: csrrw	t0,mscratch,t0
    .word 0x0062b023  # 80000134: sd	t1,0(t0)
    .word 0x0072b423  # 80000138: sd	t2,8(t0)
    .word 0x34102373  # 8000013c: csrr	t1,mepc
    .word 0x0062b823  # 80000140: sd	t1,16(t0)
    .word 0x34202373  # 80000144: csrr	t1,mcause
    .word 0x0062bc23  # 80000148: sd	t1,24(t0)
    .half 0x4305  # 8000014c: li	t1,1
    .word 0x0262b023  # 8000014e: sd	t1,32(t0)
    .word 0x0282b303  # 80000152: ld	t1,40(t0)
    .half 0x0305  # 80000156: addi	t1,t1,1
    .word 0x0262b423  # 80000158: sd	t1,40(t0)
    .word 0x08000313  # 8000015c: li	t1,128
    .word 0x30433073  # 80000160: csrc	mie,t1
    .word 0x0002b303  # 80000164: ld	t1,0(t0)
    .word 0x0082b383  # 80000168: ld	t2,8(t0)
    .word 0x340292f3  # 8000016c: csrrw	t0,mscratch,t0
    .word 0x30200073  # 80000170: mret
    .half 0x1141  # 80000174: addi	sp,sp,-16
    .half 0xe022  # 80000176: sd	s0,0(sp)
    .half 0xe406  # 80000178: sd	ra,8(sp)
    .half 0x0800  # 8000017a: addi	s0,sp,16
    .word 0x00002797  # 8000017c: auipc	a5,0x2
    .word 0x28478793  # 80000180: addi	a5,a5,644 # 0x80002400
    .word 0x0007b823  # 80000184: sd	zero,16(a5)
    .word 0x0007bc23  # 80000188: sd	zero,24(a5)
    .word 0x0207b023  # 8000018c: sd	zero,32(a5)
    .word 0x0207b423  # 80000190: sd	zero,40(a5)
    .word 0x3800c737  # 80000194: lui	a4,0x3800c
    .word 0xff873683  # 80000198: ld	a3,-8(a4) # 0x3800bff8
    .word 0x38004637  # 8000019c: lui	a2,0x38004
    .half 0x6739  # 800001a0: lui	a4,0xe
    .half 0x96ae  # 800001a2: add	a3,a3,a1
    .half 0xe214  # 800001a4: sd	a3,0(a2)
    .word 0xead70713  # 800001a6: addi	a4,a4,-339 # 0xdead
    .word 0x08000693  # 800001aa: li	a3,128
    .word 0x3046a073  # 800001ae: csrs	mie,a3
    .word 0x10500073  # 800001b2: wfi
    .half 0x0001  # 800001b6: nop
    .half 0x0001  # 800001b8: nop
    .half 0x0001  # 800001ba: nop
    .half 0x0001  # 800001bc: nop
    .half 0x0001  # 800001be: nop
    .half 0x0001  # 800001c0: nop
    .half 0x0001  # 800001c2: nop
    .half 0x0001  # 800001c4: nop
    .half 0x0001  # 800001c6: nop
    .word 0x00000817  # 800001c8: auipc	a6,0x0
    .word 0xfea80813  # 800001cc: addi	a6,a6,-22 # 0x800001b2
    .word 0x3046b073  # 800001d0: csrc	mie,a3
    .half 0x56fd  # 800001d4: li	a3,-1
    .half 0xe214  # 800001d6: sd	a3,0(a2)
    .half 0x6b94  # 800001d8: ld	a3,16(a5)
    .half 0x6f8c  # 800001da: ld	a1,24(a5)
    .half 0x7790  # 800001dc: ld	a2,40(a5)
    .half 0x60a2  # 800001de: ld	ra,8(sp)
    .half 0x6402  # 800001e0: ld	s0,0(sp)
    .word 0x410687b3  # 800001e2: sub	a5,a3,a6
    .half 0xe918  # 800001e6: sd	a4,16(a0)
    .half 0xe11c  # 800001e8: sd	a5,0(a0)
    .half 0xe50c  # 800001ea: sd	a1,8(a0)
    .half 0xed10  # 800001ec: sd	a2,24(a0)
    .half 0x0141  # 800001ee: addi	sp,sp,16
    .half 0x8082  # 800001f0: ret
    .half 0x1141  # 800001f2: addi	sp,sp,-16
    .half 0xe022  # 800001f4: sd	s0,0(sp)
    .half 0xe406  # 800001f6: sd	ra,8(sp)
    .half 0x0800  # 800001f8: addi	s0,sp,16
    .word 0x00002797  # 800001fa: auipc	a5,0x2
    .word 0x20678793  # 800001fe: addi	a5,a5,518 # 0x80002400
    .word 0x0007b823  # 80000202: sd	zero,16(a5)
    .word 0x0007bc23  # 80000206: sd	zero,24(a5)
    .word 0x0207b023  # 8000020a: sd	zero,32(a5)
    .word 0x0207b423  # 8000020e: sd	zero,40(a5)
    .word 0x3800c737  # 80000212: lui	a4,0x3800c
    .word 0xff873683  # 80000216: ld	a3,-8(a4) # 0x3800bff8
    .word 0x38004637  # 8000021a: lui	a2,0x38004
    .half 0x6739  # 8000021e: lui	a4,0xe
    .half 0x96ae  # 80000220: add	a3,a3,a1
    .half 0xe214  # 80000222: sd	a3,0(a2)
    .word 0xead70713  # 80000224: addi	a4,a4,-339 # 0xdead
    .word 0x08000693  # 80000228: li	a3,128
    .word 0x3046a073  # 8000022c: csrs	mie,a3
    .word 0x10500073  # 80000230: wfi
    .half 0x7398  # 80000234: ld	a4,32(a5)
    .half 0x0001  # 80000236: nop
    .half 0x0001  # 80000238: nop
    .half 0x0001  # 8000023a: nop
    .half 0x0001  # 8000023c: nop
    .half 0x0001  # 8000023e: nop
    .half 0x0001  # 80000240: nop
    .half 0x0001  # 80000242: nop
    .half 0x0001  # 80000244: nop
    .word 0x00000817  # 80000246: auipc	a6,0x0
    .word 0xfea80813  # 8000024a: addi	a6,a6,-22 # 0x80000230
    .word 0x3046b073  # 8000024e: csrc	mie,a3
    .half 0x56fd  # 80000252: li	a3,-1
    .half 0xe214  # 80000254: sd	a3,0(a2)
    .half 0x6b94  # 80000256: ld	a3,16(a5)
    .half 0x6f8c  # 80000258: ld	a1,24(a5)
    .half 0x7790  # 8000025a: ld	a2,40(a5)
    .half 0x60a2  # 8000025c: ld	ra,8(sp)
    .half 0x6402  # 8000025e: ld	s0,0(sp)
    .word 0x410687b3  # 80000260: sub	a5,a3,a6
    .half 0xe918  # 80000264: sd	a4,16(a0)
    .half 0xe11c  # 80000266: sd	a5,0(a0)
    .half 0xe50c  # 80000268: sd	a1,8(a0)
    .half 0xed10  # 8000026a: sd	a2,24(a0)
    .half 0x0141  # 8000026c: addi	sp,sp,16
    .half 0x8082  # 8000026e: ret
    .half 0x1141  # 80000270: addi	sp,sp,-16
    .half 0xe022  # 80000272: sd	s0,0(sp)
    .half 0xe406  # 80000274: sd	ra,8(sp)
    .half 0x0800  # 80000276: addi	s0,sp,16
    .word 0x00002797  # 80000278: auipc	a5,0x2
    .word 0x18878793  # 8000027c: addi	a5,a5,392 # 0x80002400
    .word 0x0007b823  # 80000280: sd	zero,16(a5)
    .word 0x0007bc23  # 80000284: sd	zero,24(a5)
    .word 0x0207b023  # 80000288: sd	zero,32(a5)
    .word 0x0207b423  # 8000028c: sd	zero,40(a5)
    .word 0x3800c737  # 80000290: lui	a4,0x3800c
    .word 0xff873683  # 80000294: ld	a3,-8(a4) # 0x3800bff8
    .word 0x38004637  # 80000298: lui	a2,0x38004
    .half 0x6739  # 8000029c: lui	a4,0xe
    .half 0x96ae  # 8000029e: add	a3,a3,a1
    .half 0xe214  # 800002a0: sd	a3,0(a2)
    .word 0xead70713  # 800002a2: addi	a4,a4,-339 # 0xdead
    .word 0x08000693  # 800002a6: li	a3,128
    .word 0x3046a073  # 800002aa: csrs	mie,a3
    .word 0x10500073  # 800002ae: wfi
    .half 0xfb98  # 800002b2: sd	a4,48(a5)
    .half 0x0001  # 800002b4: nop
    .half 0x0001  # 800002b6: nop
    .half 0x0001  # 800002b8: nop
    .half 0x0001  # 800002ba: nop
    .half 0x0001  # 800002bc: nop
    .half 0x0001  # 800002be: nop
    .half 0x0001  # 800002c0: nop
    .half 0x0001  # 800002c2: nop
    .word 0x00000817  # 800002c4: auipc	a6,0x0
    .word 0xfea80813  # 800002c8: addi	a6,a6,-22 # 0x800002ae
    .word 0x3046b073  # 800002cc: csrc	mie,a3
    .half 0x56fd  # 800002d0: li	a3,-1
    .half 0xe214  # 800002d2: sd	a3,0(a2)
    .half 0x6b94  # 800002d4: ld	a3,16(a5)
    .half 0x6f8c  # 800002d6: ld	a1,24(a5)
    .half 0x7790  # 800002d8: ld	a2,40(a5)
    .half 0x60a2  # 800002da: ld	ra,8(sp)
    .half 0x6402  # 800002dc: ld	s0,0(sp)
    .word 0x410687b3  # 800002de: sub	a5,a3,a6
    .half 0xe918  # 800002e2: sd	a4,16(a0)
    .half 0xe11c  # 800002e4: sd	a5,0(a0)
    .half 0xe50c  # 800002e6: sd	a1,8(a0)
    .half 0xed10  # 800002e8: sd	a2,24(a0)
    .half 0x0141  # 800002ea: addi	sp,sp,16
    .half 0x8082  # 800002ec: ret
    .half 0x1141  # 800002ee: addi	sp,sp,-16
    .half 0xe022  # 800002f0: sd	s0,0(sp)
    .half 0xe406  # 800002f2: sd	ra,8(sp)
    .half 0x0800  # 800002f4: addi	s0,sp,16
    .word 0x00002797  # 800002f6: auipc	a5,0x2
    .word 0x10a78793  # 800002fa: addi	a5,a5,266 # 0x80002400
    .word 0x0007b823  # 800002fe: sd	zero,16(a5)
    .word 0x0007bc23  # 80000302: sd	zero,24(a5)
    .word 0x0207b023  # 80000306: sd	zero,32(a5)
    .word 0x0207b423  # 8000030a: sd	zero,40(a5)
    .word 0x3800c737  # 8000030e: lui	a4,0x3800c
    .word 0xff873683  # 80000312: ld	a3,-8(a4) # 0x3800bff8
    .word 0x38004637  # 80000316: lui	a2,0x38004
    .half 0x6739  # 8000031a: lui	a4,0xe
    .half 0x96ae  # 8000031c: add	a3,a3,a1
    .half 0xe214  # 8000031e: sd	a3,0(a2)
    .word 0xead70713  # 80000320: addi	a4,a4,-339 # 0xdead
    .word 0x08000693  # 80000324: li	a3,128
    .word 0x3046a073  # 80000328: csrs	mie,a3
    .word 0x10500073  # 8000032c: wfi
    .word 0x340025f3  # 80000330: csrr	a1,mscratch
    .half 0x0001  # 80000334: nop
    .half 0x0001  # 80000336: nop
    .half 0x0001  # 80000338: nop
    .half 0x0001  # 8000033a: nop
    .half 0x0001  # 8000033c: nop
    .half 0x0001  # 8000033e: nop
    .half 0x0001  # 80000340: nop
    .half 0x0001  # 80000342: nop
    .word 0x00000817  # 80000344: auipc	a6,0x0
    .word 0xfe880813  # 80000348: addi	a6,a6,-24 # 0x8000032c
    .word 0x3046b073  # 8000034c: csrc	mie,a3
    .half 0x56fd  # 80000350: li	a3,-1
    .half 0xe214  # 80000352: sd	a3,0(a2)
    .half 0x6b94  # 80000354: ld	a3,16(a5)
    .half 0x6f8c  # 80000356: ld	a1,24(a5)
    .half 0x7790  # 80000358: ld	a2,40(a5)
    .half 0x60a2  # 8000035a: ld	ra,8(sp)
    .half 0x6402  # 8000035c: ld	s0,0(sp)
    .word 0x410687b3  # 8000035e: sub	a5,a3,a6
    .half 0xe918  # 80000362: sd	a4,16(a0)
    .half 0xe11c  # 80000364: sd	a5,0(a0)
    .half 0xe50c  # 80000366: sd	a1,8(a0)
    .half 0xed10  # 80000368: sd	a2,24(a0)
    .half 0x0141  # 8000036a: addi	sp,sp,16
    .half 0x8082  # 8000036c: ret
    .half 0x1141  # 8000036e: addi	sp,sp,-16
    .half 0xe022  # 80000370: sd	s0,0(sp)
    .half 0xe406  # 80000372: sd	ra,8(sp)
    .half 0x0800  # 80000374: addi	s0,sp,16
    .word 0x00002797  # 80000376: auipc	a5,0x2
    .word 0x08a78793  # 8000037a: addi	a5,a5,138 # 0x80002400
    .word 0x0007b823  # 8000037e: sd	zero,16(a5)
    .word 0x0007bc23  # 80000382: sd	zero,24(a5)
    .word 0x0207b023  # 80000386: sd	zero,32(a5)
    .word 0x0207b423  # 8000038a: sd	zero,40(a5)
    .word 0x3800c737  # 8000038e: lui	a4,0x3800c
    .word 0xff873683  # 80000392: ld	a3,-8(a4) # 0x3800bff8
    .word 0x38004637  # 80000396: lui	a2,0x38004
    .half 0x6739  # 8000039a: lui	a4,0xe
    .half 0x96ae  # 8000039c: add	a3,a3,a1
    .half 0xe214  # 8000039e: sd	a3,0(a2)
    .word 0xead70713  # 800003a0: addi	a4,a4,-339 # 0xdead
    .word 0x08000693  # 800003a4: li	a3,128
    .word 0x3046a073  # 800003a8: csrs	mie,a3
    .word 0x10500073  # 800003ac: wfi
    .word 0x0ff0000f  # 800003b0: fence
    .half 0x0001  # 800003b4: nop
    .half 0x0001  # 800003b6: nop
    .half 0x0001  # 800003b8: nop
    .half 0x0001  # 800003ba: nop
    .half 0x0001  # 800003bc: nop
    .half 0x0001  # 800003be: nop
    .half 0x0001  # 800003c0: nop
    .half 0x0001  # 800003c2: nop
    .word 0x00000817  # 800003c4: auipc	a6,0x0
    .word 0xfe880813  # 800003c8: addi	a6,a6,-24 # 0x800003ac
    .word 0x3046b073  # 800003cc: csrc	mie,a3
    .half 0x56fd  # 800003d0: li	a3,-1
    .half 0xe214  # 800003d2: sd	a3,0(a2)
    .half 0x6b94  # 800003d4: ld	a3,16(a5)
    .half 0x6f8c  # 800003d6: ld	a1,24(a5)
    .half 0x7790  # 800003d8: ld	a2,40(a5)
    .half 0x60a2  # 800003da: ld	ra,8(sp)
    .half 0x6402  # 800003dc: ld	s0,0(sp)
    .word 0x410687b3  # 800003de: sub	a5,a3,a6
    .half 0xe918  # 800003e2: sd	a4,16(a0)
    .half 0xe11c  # 800003e4: sd	a5,0(a0)
    .half 0xe50c  # 800003e6: sd	a1,8(a0)
    .half 0xed10  # 800003e8: sd	a2,24(a0)
    .half 0x0141  # 800003ea: addi	sp,sp,16
    .half 0x8082  # 800003ec: ret
    .half 0x1141  # 800003ee: addi	sp,sp,-16
    .half 0xe022  # 800003f0: sd	s0,0(sp)
    .half 0xe406  # 800003f2: sd	ra,8(sp)
    .half 0x0800  # 800003f4: addi	s0,sp,16
    .word 0x00002797  # 800003f6: auipc	a5,0x2
    .word 0x00a78793  # 800003fa: addi	a5,a5,10 # 0x80002400
    .word 0x0007b823  # 800003fe: sd	zero,16(a5)
    .word 0x0007bc23  # 80000402: sd	zero,24(a5)
    .word 0x0207b023  # 80000406: sd	zero,32(a5)
    .word 0x0207b423  # 8000040a: sd	zero,40(a5)
    .word 0x3800c737  # 8000040e: lui	a4,0x3800c
    .word 0xff873683  # 80000412: ld	a3,-8(a4) # 0x3800bff8
    .word 0x38004637  # 80000416: lui	a2,0x38004
    .half 0x6739  # 8000041a: lui	a4,0xe
    .half 0x96ae  # 8000041c: add	a3,a3,a1
    .half 0xe214  # 8000041e: sd	a3,0(a2)
    .word 0xead70713  # 80000420: addi	a4,a4,-339 # 0xdead
    .word 0x08000693  # 80000424: li	a3,128
    .word 0x3046a073  # 80000428: csrs	mie,a3
    .word 0x10500073  # 8000042c: wfi
    .half 0x7398  # 80000430: ld	a4,32(a5)
    .half 0x738c  # 80000432: ld	a1,32(a5)
    .half 0x738c  # 80000434: ld	a1,32(a5)
    .half 0x0001  # 80000436: nop
    .half 0x0001  # 80000438: nop
    .half 0x0001  # 8000043a: nop
    .half 0x0001  # 8000043c: nop
    .half 0x0001  # 8000043e: nop
    .half 0x0001  # 80000440: nop
    .half 0x0001  # 80000442: nop
    .half 0x0001  # 80000444: nop
    .word 0x00000817  # 80000446: auipc	a6,0x0
    .word 0xfe680813  # 8000044a: addi	a6,a6,-26 # 0x8000042c
    .word 0x3046b073  # 8000044e: csrc	mie,a3
    .half 0x56fd  # 80000452: li	a3,-1
    .half 0xe214  # 80000454: sd	a3,0(a2)
    .half 0x6b94  # 80000456: ld	a3,16(a5)
    .half 0x6f8c  # 80000458: ld	a1,24(a5)
    .half 0x7790  # 8000045a: ld	a2,40(a5)
    .half 0x60a2  # 8000045c: ld	ra,8(sp)
    .half 0x6402  # 8000045e: ld	s0,0(sp)
    .word 0x410687b3  # 80000460: sub	a5,a3,a6
    .half 0xe918  # 80000464: sd	a4,16(a0)
    .half 0xe11c  # 80000466: sd	a5,0(a0)
    .half 0xe50c  # 80000468: sd	a1,8(a0)
    .half 0xed10  # 8000046a: sd	a2,24(a0)
    .half 0x0141  # 8000046c: addi	sp,sp,16
    .half 0x8082  # 8000046e: ret
    .half 0x7155  # 80000470: addi	sp,sp,-208
    .word 0x00002797  # 80000472: auipc	a5,0x2
    .word 0xca678793  # 80000476: addi	a5,a5,-858 # 0x80002118
    .half 0xe1a2  # 8000047a: sd	s0,192(sp)
    .half 0xfd26  # 8000047c: sd	s1,184(sp)
    .half 0x0980  # 8000047e: addi	s0,sp,208
    .half 0xf152  # 80000480: sd	s4,160(sp)
    .half 0xed56  # 80000482: sd	s5,152(sp)
    .half 0xe95a  # 80000484: sd	s6,144(sp)
    .half 0xe55e  # 80000486: sd	s7,136(sp)
    .half 0xe162  # 80000488: sd	s8,128(sp)
    .half 0xfce6  # 8000048a: sd	s9,120(sp)
    .half 0xf8ea  # 8000048c: sd	s10,112(sp)
    .half 0xe586  # 8000048e: sd	ra,200(sp)
    .half 0xf94a  # 80000490: sd	s2,176(sp)
    .half 0xf54e  # 80000492: sd	s3,168(sp)
    .half 0x6b98  # 80000494: ld	a4,16(a5)
    .word 0x0007b883  # 80000496: ld	a7,0(a5)
    .word 0x0087b803  # 8000049a: ld	a6,8(a5)
    .word 0xf8e43423  # 8000049e: sd	a4,-120(s0)
    .half 0x6f98  # 800004a2: ld	a4,24(a5)
    .half 0x739c  # 800004a4: ld	a5,32(a5)
    .word 0xf7143c23  # 800004a6: sd	a7,-136(s0)
    .word 0xf9043023  # 800004aa: sd	a6,-128(s0)
    .word 0xf8e43823  # 800004ae: sd	a4,-112(s0)
    .word 0xf8f43c23  # 800004b2: sd	a5,-104(s0)
    .half 0x8a2e  # 800004b6: mv	s4,a1
    .half 0x8baa  # 800004b8: mv	s7,a0
    .half 0x8d32  # 800004ba: mv	s10,a2
    .half 0x8b36  # 800004bc: mv	s6,a3
    .word 0xf7840493  # 800004be: addi	s1,s0,-136
    .half 0x4c01  # 800004c2: li	s8,0
    .half 0x4a85  # 800004c4: li	s5,1
    .word 0x00001c97  # 800004c6: auipc	s9,0x1
    .word 0x7c2c8c93  # 800004ca: addi	s9,s9,1986 # 0x80001c88
    .word 0x0004b983  # 800004ce: ld	s3,0(s1)
    .word 0xf5840513  # 800004d2: addi	a0,s0,-168
    .half 0x85ce  # 800004d6: mv	a1,s3
    .half 0x9a02  # 800004d8: jalr	s4
    .word 0xf7043683  # 800004da: ld	a3,-144(s0)
    .word 0xf5843903  # 800004de: ld	s2,-168(s0)
    .word 0xf6043703  # 800004e2: ld	a4,-160(s0)
    .word 0x07568863  # 800004e6: beq	a3,s5,0x80000556
    .word 0x0a0b0963  # 800004ea: beqz	s6,0x8000059c
    .word 0xf6843783  # 800004ee: ld	a5,-152(s0)
    .word 0x10078c63  # 800004f2: beqz	a5,0x8000060a
    .word 0x00001797  # 800004f6: auipc	a5,0x1
    .word 0x79278793  # 800004fa: addi	a5,a5,1938 # 0x80001c88
    .word 0x00001897  # 800004fe: auipc	a7,0x1
    .word 0x7a288893  # 80000502: addi	a7,a7,1954 # 0x80001ca0
    .half 0xe03e  # 80000506: sd	a5,0(sp)
    .half 0x864e  # 80000508: mv	a2,s3
    .word 0x00002817  # 8000050a: auipc	a6,0x2
    .word 0x81680813  # 8000050e: addi	a6,a6,-2026 # 0x80001d20
    .half 0x87ca  # 80000512: mv	a5,s2
    .half 0x85de  # 80000514: mv	a1,s7
    .word 0x00002517  # 80000516: auipc	a0,0x2
    .word 0x82a50513  # 8000051a: addi	a0,a0,-2006 # 0x80001d40
    .word 0xf4d43423  # 8000051e: sd	a3,-184(s0)
    .word 0x6fa010ef  # 80000522: jal	0x80001c1c
    .word 0xf4843683  # 80000526: ld	a3,-184(s0)
    .word 0x0d568763  # 8000052a: beq	a3,s5,0x800005f8
    .half 0x04a1  # 8000052e: addi	s1,s1,8
    .word 0xfa040793  # 80000530: addi	a5,s0,-96
    .word 0xf8979de3  # 80000534: bne	a5,s1,0x800004ce
    .half 0x60ae  # 80000538: ld	ra,200(sp)
    .half 0x640e  # 8000053a: ld	s0,192(sp)
    .half 0x74ea  # 8000053c: ld	s1,184(sp)
    .half 0x794a  # 8000053e: ld	s2,176(sp)
    .half 0x79aa  # 80000540: ld	s3,168(sp)
    .half 0x7a0a  # 80000542: ld	s4,160(sp)
    .half 0x6aea  # 80000544: ld	s5,152(sp)
    .half 0x6b4a  # 80000546: ld	s6,144(sp)
    .half 0x6baa  # 80000548: ld	s7,136(sp)
    .half 0x7ce6  # 8000054a: ld	s9,120(sp)
    .half 0x7d46  # 8000054c: ld	s10,112(sp)
    .half 0x8562  # 8000054e: mv	a0,s8
    .half 0x6c0a  # 80000550: ld	s8,128(sp)
    .half 0x6169  # 80000552: addi	sp,sp,208
    .half 0x8082  # 80000554: ret
    .word 0x0e094163  # 80000556: bltz	s2,0x80000638
    .word 0x10090d63  # 8000055a: beqz	s2,0x80000674
    .half 0x4311  # 8000055e: li	t1,4
    .word 0x10690f63  # 80000560: beq	s2,t1,0x8000067e
    .word 0x040b1c63  # 80000564: bnez	s6,0x800005bc
    .word 0x00001797  # 80000568: auipc	a5,0x1
    .word 0x79878793  # 8000056c: addi	a5,a5,1944 # 0x80001d00
    .word 0x00002897  # 80000570: auipc	a7,0x2
    .word 0xa8888893  # 80000574: addi	a7,a7,-1400 # 0x80001ff8
    .half 0xe03e  # 80000578: sd	a5,0(sp)
    .half 0x864e  # 8000057a: mv	a2,s3
    .half 0x8846  # 8000057c: mv	a6,a7
    .half 0x87ca  # 8000057e: mv	a5,s2
    .half 0x86d6  # 80000580: mv	a3,s5
    .half 0x85de  # 80000582: mv	a1,s7
    .word 0x00001517  # 80000584: auipc	a0,0x1
    .word 0x7bc50513  # 80000588: addi	a0,a0,1980 # 0x80001d40
    .word 0x690010ef  # 8000058c: jal	0x80001c1c
    .half 0x4311  # 80000590: li	t1,4
    .word 0x07234663  # 80000592: blt	t1,s2,0x800005fe
    .word 0x004c6c13  # 80000596: ori	s8,s8,4
    .half 0xbf51  # 8000059a: j	0x8000052e
    .word 0x00002897  # 8000059c: auipc	a7,0x2
    .word 0xa5c88893  # 800005a0: addi	a7,a7,-1444 # 0x80001ff8
    .half 0xe066  # 800005a4: sd	s9,0(sp)
    .half 0x87ca  # 800005a6: mv	a5,s2
    .half 0x864e  # 800005a8: mv	a2,s3
    .half 0x8846  # 800005aa: mv	a6,a7
    .half 0x85de  # 800005ac: mv	a1,s7
    .word 0x00001517  # 800005ae: auipc	a0,0x1
    .word 0x79250513  # 800005b2: addi	a0,a0,1938 # 0x80001d40
    .word 0x666010ef  # 800005b6: jal	0x80001c1c
    .half 0xbf95  # 800005ba: j	0x8000052e
    .word 0x00001797  # 800005bc: auipc	a5,0x1
    .word 0x74478793  # 800005c0: addi	a5,a5,1860 # 0x80001d00
    .word 0xf6843603  # 800005c4: ld	a2,-152(s0)
    .word 0x00001897  # 800005c8: auipc	a7,0x1
    .word 0x69888893  # 800005cc: addi	a7,a7,1688 # 0x80001c60
    .half 0xda1d  # 800005d0: beqz	a2,0x80000506
    .half 0xe03e  # 800005d2: sd	a5,0(sp)
    .half 0x864e  # 800005d4: mv	a2,s3
    .word 0x00001897  # 800005d6: auipc	a7,0x1
    .word 0x6ca88893  # 800005da: addi	a7,a7,1738 # 0x80001ca0
    .word 0x00001817  # 800005de: auipc	a6,0x1
    .word 0x74280813  # 800005e2: addi	a6,a6,1858 # 0x80001d20
    .half 0x87ca  # 800005e6: mv	a5,s2
    .half 0x4685  # 800005e8: li	a3,1
    .half 0x85de  # 800005ea: mv	a1,s7
    .word 0x00001517  # 800005ec: auipc	a0,0x1
    .word 0x75450513  # 800005f0: addi	a0,a0,1876 # 0x80001d40
    .word 0x628010ef  # 800005f4: jal	0x80001c1c
    .half 0x4791  # 800005f8: li	a5,4
    .word 0x0727d563  # 800005fa: bge	a5,s2,0x80000664
    .half 0x4c05  # 800005fe: li	s8,1
    .word 0xf3a907e3  # 80000600: beq	s2,s10,0x8000052e
    .word 0x004c6c13  # 80000604: ori	s8,s8,4
    .half 0xb71d  # 80000608: j	0x8000052e
    .word 0x00001797  # 8000060a: auipc	a5,0x1
    .word 0x67e78793  # 8000060e: addi	a5,a5,1662 # 0x80001c88
    .half 0xe03e  # 80000612: sd	a5,0(sp)
    .half 0x864e  # 80000614: mv	a2,s3
    .half 0x87ca  # 80000616: mv	a5,s2
    .word 0x00001897  # 80000618: auipc	a7,0x1
    .word 0x64888893  # 8000061c: addi	a7,a7,1608 # 0x80001c60
    .word 0x00001817  # 80000620: auipc	a6,0x1
    .word 0x70080813  # 80000624: addi	a6,a6,1792 # 0x80001d20
    .half 0x85de  # 80000628: mv	a1,s7
    .word 0x00001517  # 8000062a: auipc	a0,0x1
    .word 0x71650513  # 8000062e: addi	a0,a0,1814 # 0x80001d40
    .word 0x5ea010ef  # 80000632: jal	0x80001c1c
    .half 0xbde5  # 80000636: j	0x8000052e
    .word 0x00001797  # 80000638: auipc	a5,0x1
    .word 0x6a078793  # 8000063c: addi	a5,a5,1696 # 0x80001cd8
    .word 0xf80b12e3  # 80000640: bnez	s6,0x800005c4
    .word 0x00002897  # 80000644: auipc	a7,0x2
    .word 0x9b488893  # 80000648: addi	a7,a7,-1612 # 0x80001ff8
    .half 0xe03e  # 8000064c: sd	a5,0(sp)
    .half 0x864e  # 8000064e: mv	a2,s3
    .half 0x8846  # 80000650: mv	a6,a7
    .half 0x87ca  # 80000652: mv	a5,s2
    .half 0x4685  # 80000654: li	a3,1
    .half 0x85de  # 80000656: mv	a1,s7
    .word 0x00001517  # 80000658: auipc	a0,0x1
    .word 0x6e850513  # 8000065c: addi	a0,a0,1768 # 0x80001d40
    .word 0x5bc010ef  # 80000660: jal	0x80001c1c
    .word 0xed2055e3  # 80000664: blez	s2,0x8000052e
    .half 0x1971  # 80000668: addi	s2,s2,-4
    .word 0xec0902e3  # 8000066a: beqz	s2,0x8000052e
    .word 0x004c6c13  # 8000066e: ori	s8,s8,4
    .half 0xbd75  # 80000672: j	0x8000052e
    .word 0x00001797  # 80000674: auipc	a5,0x1
    .word 0x64c78793  # 80000678: addi	a5,a5,1612 # 0x80001cc0
    .half 0xb7d1  # 8000067c: j	0x80000640
    .word 0x00001797  # 8000067e: auipc	a5,0x1
    .word 0x62a78793  # 80000682: addi	a5,a5,1578 # 0x80001ca8
    .half 0xbf6d  # 80000686: j	0x80000640
    .half 0x0001  # 80000688: nop
    .half 0x711d  # 8000068a: addi	sp,sp,-96
    .half 0xe8a2  # 8000068c: sd	s0,80(sp)
    .half 0xec86  # 8000068e: sd	ra,88(sp)
    .half 0xe4a6  # 80000690: sd	s1,72(sp)
    .half 0xe0ca  # 80000692: sd	s2,64(sp)
    .half 0xfc4e  # 80000694: sd	s3,56(sp)
    .half 0xf852  # 80000696: sd	s4,48(sp)
    .half 0xf456  # 80000698: sd	s5,40(sp)
    .half 0xf05a  # 8000069a: sd	s6,32(sp)
    .half 0xec5e  # 8000069c: sd	s7,24(sp)
    .half 0x1080  # 8000069e: addi	s0,sp,96
    .word 0x00001517  # 800006a0: auipc	a0,0x1
    .word 0x74850513  # 800006a4: addi	a0,a0,1864 # 0x80001de8
    .word 0x574010ef  # 800006a8: jal	0x80001c1c
    .word 0x30002b73  # 800006ac: csrr	s6,mstatus
    .word 0x48bb1a13  # 800006b0: .insn	4, 0x48bb1a13
    .half 0x4901  # 800006b4: li	s2,0
    .word 0x48ca1a13  # 800006b6: .insn	4, 0x48ca1a13
    .half 0x4481  # 800006ba: li	s1,0
    .half 0x4989  # 800006bc: li	s3,2
    .half 0x4a91  # 800006be: li	s5,4
    .word 0x00b91793  # 800006c0: slli	a5,s2,0xb
    .word 0x0147e7b3  # 800006c4: or	a5,a5,s4
    .word 0x0009059b  # 800006c8: sext.w	a1,s2
    .word 0x30079073  # 800006cc: csrw	mstatus,a5
    .word 0x30002673  # 800006d0: csrr	a2,mstatus
    .half 0x822d  # 800006d4: srli	a2,a2,0xb
    .word 0x00002697  # 800006d6: auipc	a3,0x2
    .word 0x92268693  # 800006da: addi	a3,a3,-1758 # 0x80001ff8
    .word 0x00001517  # 800006de: auipc	a0,0x1
    .word 0x74a50513  # 800006e2: addi	a0,a0,1866 # 0x80001e28
    .half 0x8a0d  # 800006e6: andi	a2,a2,3
    .word 0x2b390f63  # 800006e8: beq	s2,s3,0x800009a6
    .half 0x0905  # 800006ec: addi	s2,s2,1
    .word 0x52e010ef  # 800006ee: jal	0x80001c1c
    .word 0xfd5917e3  # 800006f2: bne	s2,s5,0x800006c0
    .word 0x300b1073  # 800006f6: csrw	mstatus,s6
    .word 0x74402b73  # 800006fa: csrr	s6,mnstatus
    .word 0x48bb1a13  # 800006fe: .insn	4, 0x48bb1a13
    .half 0x4901  # 80000702: li	s2,0
    .word 0x48ca1a13  # 80000704: .insn	4, 0x48ca1a13
    .half 0x4989  # 80000708: li	s3,2
    .half 0x4a91  # 8000070a: li	s5,4
    .word 0x00b91793  # 8000070c: slli	a5,s2,0xb
    .word 0x0147e7b3  # 80000710: or	a5,a5,s4
    .word 0x0009059b  # 80000714: sext.w	a1,s2
    .word 0x74479073  # 80000718: csrw	mnstatus,a5
    .word 0x74402673  # 8000071c: csrr	a2,mnstatus
    .half 0x822d  # 80000720: srli	a2,a2,0xb
    .word 0x00002697  # 80000722: auipc	a3,0x2
    .word 0x8d668693  # 80000726: addi	a3,a3,-1834 # 0x80001ff8
    .word 0x00001517  # 8000072a: auipc	a0,0x1
    .word 0x72e50513  # 8000072e: addi	a0,a0,1838 # 0x80001e58
    .half 0x8a0d  # 80000732: andi	a2,a2,3
    .word 0x23390e63  # 80000734: beq	s2,s3,0x80000970
    .half 0x0905  # 80000738: addi	s2,s2,1
    .word 0x4e2010ef  # 8000073a: jal	0x80001c1c
    .word 0xfd5917e3  # 8000073e: bne	s2,s5,0x8000070c
    .word 0x744b1073  # 80000742: csrw	mnstatus,s6
    .half 0x6a05  # 80000746: lui	s4,0x1
    .word 0xb02a1073  # 80000748: csrw	minstret,s4
    .word 0xb0202b73  # 8000074c: csrr	s6,minstret
    .word 0xb02a1073  # 80000750: csrw	minstret,s4
    .half 0x0001  # 80000754: nop
    .word 0xb02029f3  # 80000756: csrr	s3,minstret
    .word 0xb02a1073  # 8000075a: csrw	minstret,s4
    .half 0x0001  # 8000075e: nop
    .half 0x0001  # 80000760: nop
    .half 0x0001  # 80000762: nop
    .word 0xb0202af3  # 80000764: csrr	s5,minstret
    .word 0x32092073  # 80000768: csrs	mcountinhibit,s2
    .word 0xb02a1073  # 8000076c: csrw	minstret,s4
    .word 0xb0202bf3  # 80000770: csrr	s7,minstret
    .word 0x32093073  # 80000774: csrc	mcountinhibit,s2
    .word 0x800b0693  # 80000778: addi	a3,s6,-2048
    .word 0x80068693  # 8000077c: addi	a3,a3,-2048
    .half 0x865a  # 80000780: mv	a2,s6
    .half 0x85d2  # 80000782: mv	a1,s4
    .word 0x00001517  # 80000784: auipc	a0,0x1
    .word 0x70450513  # 80000788: addi	a0,a0,1796 # 0x80001e88
    .word 0x490010ef  # 8000078c: jal	0x80001c1c
    .word 0x80098693  # 80000790: addi	a3,s3,-2048
    .word 0x80068693  # 80000794: addi	a3,a3,-2048
    .half 0x864e  # 80000798: mv	a2,s3
    .half 0x85d2  # 8000079a: mv	a1,s4
    .word 0x00001517  # 8000079c: auipc	a0,0x1
    .word 0x73450513  # 800007a0: addi	a0,a0,1844 # 0x80001ed0
    .word 0x478010ef  # 800007a4: jal	0x80001c1c
    .word 0x800a8693  # 800007a8: addi	a3,s5,-2048
    .word 0x80068693  # 800007ac: addi	a3,a3,-2048
    .half 0x8656  # 800007b0: mv	a2,s5
    .half 0x85d2  # 800007b2: mv	a1,s4
    .word 0x00001517  # 800007b4: auipc	a0,0x1
    .word 0x76450513  # 800007b8: addi	a0,a0,1892 # 0x80001f18
    .word 0x460010ef  # 800007bc: jal	0x80001c1c
    .word 0x800b8693  # 800007c0: addi	a3,s7,-2048
    .word 0x80068693  # 800007c4: addi	a3,a3,-2048
    .half 0x865e  # 800007c8: mv	a2,s7
    .half 0x85d2  # 800007ca: mv	a1,s4
    .word 0x00001517  # 800007cc: auipc	a0,0x1
    .word 0x79450513  # 800007d0: addi	a0,a0,1940 # 0x80001f60
    .word 0x448010ef  # 800007d4: jal	0x80001c1c
    .half 0x4681  # 800007d8: li	a3,0
    .word 0x014b0963  # 800007da: beq	s6,s4,0x800007ec
    .word 0x00001517  # 800007de: auipc	a0,0x1
    .word 0x7ca50513  # 800007e2: addi	a0,a0,1994 # 0x80001fa8
    .word 0x436010ef  # 800007e6: jal	0x80001c1c
    .half 0x4685  # 800007ea: li	a3,1
    .half 0x77fd  # 800007ec: lui	a5,0xfffff
    .half 0x777d  # 800007ee: lui	a4,0xfffff
    .half 0x1775  # 800007f0: addi	a4,a4,-3 # 0xffffffffffffeffd
    .half 0x17fd  # 800007f2: addi	a5,a5,-1 # 0xffffffffffffefff
    .half 0x97ce  # 800007f4: add	a5,a5,s3
    .half 0x9aba  # 800007f6: add	s5,s5,a4
    .word 0x01503ab3  # 800007f8: snez	s5,s5
    .word 0x00f037b3  # 800007fc: snez	a5,a5
    .word 0x0157e7b3  # 80000800: or	a5,a5,s5
    .word 0x0017979b  # 80000804: slliw	a5,a5,0x1
    .word 0x00f6e9b3  # 80000808: or	s3,a3,a5
    .word 0x00002797  # 8000080c: auipc	a5,0x2
    .word 0xbf478793  # 80000810: addi	a5,a5,-1036 # 0x80002400
    .word 0x34079073  # 80000814: csrw	mscratch,a5
    .word 0x00000797  # 80000818: auipc	a5,0x0
    .word 0x91878793  # 8000081c: addi	a5,a5,-1768 # 0x80000130
    .word 0x30579073  # 80000820: csrw	mtvec,a5
    .half 0x4781  # 80000824: li	a5,0
    .word 0x30479073  # 80000826: csrw	mie,a5
    .word 0x380047b7  # 8000082a: lui	a5,0x38004
    .half 0x577d  # 8000082e: li	a4,-1
    .half 0xe398  # 80000830: sd	a4,0(a5)
    .half 0x4a21  # 80000832: li	s4,8
    .word 0x300a2073  # 80000834: csrs	mstatus,s4
    .word 0x3800c7b7  # 80000838: lui	a5,0x3800c
    .word 0xff87b583  # 8000083c: ld	a1,-8(a5) # 0x3800bff8
    .word 0x30402673  # 80000840: csrr	a2,mie
    .word 0x344026f3  # 80000844: csrr	a3,mip
    .word 0x30002773  # 80000848: csrr	a4,mstatus
    .word 0x00001517  # 8000084c: auipc	a0,0x1
    .word 0x7b450513  # 80000850: addi	a0,a0,1972 # 0x80002000
    .word 0x3c8010ef  # 80000854: jal	0x80001c1c
    .half 0x4681  # 80000858: li	a3,0
    .half 0x4611  # 8000085a: li	a2,4
    .word 0x00000597  # 8000085c: auipc	a1,0x0
    .word 0x91858593  # 80000860: addi	a1,a1,-1768 # 0x80000174
    .word 0x00001517  # 80000864: auipc	a0,0x1
    .word 0x7cc50513  # 80000868: addi	a0,a0,1996 # 0x80002030
    .word 0xc05ff0ef  # 8000086c: jal	0x80000470
    .half 0x8652  # 80000870: mv	a2,s4
    .half 0x892a  # 80000872: mv	s2,a0
    .half 0x4685  # 80000874: li	a3,1
    .word 0x00000597  # 80000876: auipc	a1,0x0
    .word 0x97c58593  # 8000087a: addi	a1,a1,-1668 # 0x800001f2
    .word 0x00001517  # 8000087e: auipc	a0,0x1
    .word 0x7ba50513  # 80000882: addi	a0,a0,1978 # 0x80002038
    .word 0xbebff0ef  # 80000886: jal	0x80000470
    .half 0x8652  # 8000088a: mv	a2,s4
    .word 0x00a96933  # 8000088c: or	s2,s2,a0
    .half 0x4681  # 80000890: li	a3,0
    .word 0x00000597  # 80000892: auipc	a1,0x0
    .word 0x9de58593  # 80000896: addi	a1,a1,-1570 # 0x80000270
    .word 0x00001517  # 8000089a: auipc	a0,0x1
    .word 0x7a650513  # 8000089e: addi	a0,a0,1958 # 0x80002040
    .word 0xbcfff0ef  # 800008a2: jal	0x80000470
    .half 0x8652  # 800008a6: mv	a2,s4
    .word 0x00a96933  # 800008a8: or	s2,s2,a0
    .half 0x4681  # 800008ac: li	a3,0
    .word 0x00000597  # 800008ae: auipc	a1,0x0
    .word 0xa4058593  # 800008b2: addi	a1,a1,-1472 # 0x800002ee
    .word 0x00001517  # 800008b6: auipc	a0,0x1
    .word 0x79250513  # 800008ba: addi	a0,a0,1938 # 0x80002048
    .word 0xbb3ff0ef  # 800008be: jal	0x80000470
    .half 0x8652  # 800008c2: mv	a2,s4
    .word 0x00a96933  # 800008c4: or	s2,s2,a0
    .half 0x4681  # 800008c8: li	a3,0
    .word 0x00000597  # 800008ca: auipc	a1,0x0
    .word 0xaa458593  # 800008ce: addi	a1,a1,-1372 # 0x8000036e
    .word 0x00001517  # 800008d2: auipc	a0,0x1
    .word 0x77e50513  # 800008d6: addi	a0,a0,1918 # 0x80002050
    .word 0xb97ff0ef  # 800008da: jal	0x80000470
    .word 0x00a96933  # 800008de: or	s2,s2,a0
    .half 0x4685  # 800008e2: li	a3,1
    .half 0x4641  # 800008e4: li	a2,16
    .word 0x00000597  # 800008e6: auipc	a1,0x0
    .word 0xb0858593  # 800008ea: addi	a1,a1,-1272 # 0x800003ee
    .word 0x00001517  # 800008ee: auipc	a0,0x1
    .word 0x76a50513  # 800008f2: addi	a0,a0,1898 # 0x80002058
    .word 0xb7bff0ef  # 800008f6: jal	0x80000470
    .word 0x00a96933  # 800008fa: or	s2,s2,a0
    .word 0x300a3073  # 800008fe: csrc	mstatus,s4
    .word 0x00001597  # 80000902: auipc	a1,0x1
    .word 0x49658593  # 80000906: addi	a1,a1,1174 # 0x80001d98
    .half 0xc489  # 8000090a: beqz	s1,0x80000914
    .word 0x00001597  # 8000090c: auipc	a1,0x1
    .word 0x47c58593  # 80000910: addi	a1,a1,1148 # 0x80001d88
    .word 0x0019f793  # 80000914: andi	a5,s3,1
    .word 0x00001617  # 80000918: auipc	a2,0x1
    .word 0x48060613  # 8000091c: addi	a2,a2,1152 # 0x80001d98
    .half 0xc789  # 80000920: beqz	a5,0x8000092a
    .word 0x00001617  # 80000922: auipc	a2,0x1
    .word 0x46660613  # 80000926: addi	a2,a2,1126 # 0x80001d88
    .word 0x00197793  # 8000092a: andi	a5,s2,1
    .word 0x00001697  # 8000092e: auipc	a3,0x1
    .word 0x46a68693  # 80000932: addi	a3,a3,1130 # 0x80001d98
    .half 0xc789  # 80000936: beqz	a5,0x80000940
    .word 0x00001697  # 80000938: auipc	a3,0x1
    .word 0x45068693  # 8000093c: addi	a3,a3,1104 # 0x80001d88
    .word 0x00001517  # 80000940: auipc	a0,0x1
    .word 0x72050513  # 80000944: addi	a0,a0,1824 # 0x80002060
    .word 0x2d4010ef  # 80000948: jal	0x80001c1c
    .word 0x0099e9b3  # 8000094c: or	s3,s3,s1
    .half 0x60e6  # 80000950: ld	ra,88(sp)
    .half 0x6446  # 80000952: ld	s0,80(sp)
    .word 0x01396533  # 80000954: or	a0,s2,s3
    .half 0x2501  # 80000958: sext.w	a0,a0
    .half 0x64a6  # 8000095a: ld	s1,72(sp)
    .half 0x6906  # 8000095c: ld	s2,64(sp)
    .half 0x79e2  # 8000095e: ld	s3,56(sp)
    .half 0x7a42  # 80000960: ld	s4,48(sp)
    .half 0x7aa2  # 80000962: ld	s5,40(sp)
    .half 0x7b02  # 80000964: ld	s6,32(sp)
    .half 0x6be2  # 80000966: ld	s7,24(sp)
    .word 0x00a03533  # 80000968: snez	a0,a0
    .half 0x6125  # 8000096c: addi	sp,sp,96
    .half 0x8082  # 8000096e: ret
    .word 0x00001697  # 80000970: auipc	a3,0x1
    .word 0x43068693  # 80000974: addi	a3,a3,1072 # 0x80001da0
    .word 0x01361663  # 80000978: bne	a2,s3,0x80000984
    .word 0x00001697  # 8000097c: auipc	a3,0x1
    .word 0x44468693  # 80000980: addi	a3,a3,1092 # 0x80001dc0
    .half 0x4589  # 80000984: li	a1,2
    .word 0x00001517  # 80000986: auipc	a0,0x1
    .word 0x4d250513  # 8000098a: addi	a0,a0,1234 # 0x80001e58
    .word 0xfac43423  # 8000098e: sd	a2,-88(s0)
    .word 0x28a010ef  # 80000992: jal	0x80001c1c
    .word 0xfa843603  # 80000996: ld	a2,-88(s0)
    .half 0x490d  # 8000099a: li	s2,3
    .half 0x1679  # 8000099c: addi	a2,a2,-2
    .word 0x00163613  # 8000099e: seqz	a2,a2
    .half 0x8cd1  # 800009a2: or	s1,s1,a2
    .half 0xb3a5  # 800009a4: j	0x8000070c
    .word 0x00001697  # 800009a6: auipc	a3,0x1
    .word 0x3fa68693  # 800009aa: addi	a3,a3,1018 # 0x80001da0
    .word 0x01361663  # 800009ae: bne	a2,s3,0x800009ba
    .word 0x00001697  # 800009b2: auipc	a3,0x1
    .word 0x40e68693  # 800009b6: addi	a3,a3,1038 # 0x80001dc0
    .half 0x4589  # 800009ba: li	a1,2
    .word 0x00001517  # 800009bc: auipc	a0,0x1
    .word 0x46c50513  # 800009c0: addi	a0,a0,1132 # 0x80001e28
    .word 0xfac43423  # 800009c4: sd	a2,-88(s0)
    .word 0x254010ef  # 800009c8: jal	0x80001c1c
    .word 0xfa843603  # 800009cc: ld	a2,-88(s0)
    .half 0x490d  # 800009d0: li	s2,3
    .half 0x1679  # 800009d2: addi	a2,a2,-2
    .word 0x00163613  # 800009d4: seqz	a2,a2
    .half 0x8cd1  # 800009d8: or	s1,s1,a2
    .half 0xb1dd  # 800009da: j	0x800006c0
    .half 0xa091  # 800009dc: j	0x80000a20
    .half 0x1141  # 800009de: addi	sp,sp,-16
    .half 0xe406  # 800009e0: sd	ra,8(sp)
    .half 0x85aa  # 800009e2: mv	a1,a0
    .half 0x852a  # 800009e4: mv	a0,a0
    .word 0x0005006b  # 800009e6: .insn	4, 0x0005006b
    .word 0x00001517  # 800009ea: auipc	a0,0x1
    .word 0x6f650513  # 800009ee: addi	a0,a0,1782 # 0x800020e0
    .word 0x22a010ef  # 800009f2: jal	0x80001c1c
    .half 0xa001  # 800009f6: j	0x800009f6
    .half 0x1141  # 800009f8: addi	sp,sp,-16
    .half 0xe406  # 800009fa: sd	ra,8(sp)
    .word 0x014000ef  # 800009fc: jal	0x80000a10
    .word 0x00001517  # 80000a00: auipc	a0,0x1
    .word 0x74050513  # 80000a04: addi	a0,a0,1856 # 0x80002140
    .word 0xc83ff0ef  # 80000a08: jal	0x8000068a
    .word 0xfd3ff0ef  # 80000a0c: jal	0x800009de
    .word 0x406007b7  # 80000a10: lui	a5,0x40600
    .half 0x470d  # 80000a14: li	a4,3
    .word 0x00e78623  # 80000a16: sb	a4,12(a5) # 0x4060000c
    .half 0x4701  # 80000a1a: li	a4,0
    .half 0x4781  # 80000a1c: li	a5,0
    .half 0x8082  # 80000a1e: ret
    .half 0x47a9  # 80000a20: li	a5,10
    .word 0x02f50163  # 80000a22: beq	a0,a5,0x80000a44
    .word 0x40600737  # 80000a26: lui	a4,0x40600
    .half 0x0721  # 80000a2a: addi	a4,a4,8 # 0x40600008
    .word 0x00074783  # 80000a2c: lbu	a5,0(a4)
    .half 0x8ba1  # 80000a30: andi	a5,a5,8
    .half 0xffed  # 80000a32: bnez	a5,0x80000a2c
    .word 0x406007b7  # 80000a34: lui	a5,0x40600
    .word 0x00a78223  # 80000a38: sb	a0,4(a5) # 0x40600004
    .half 0x4501  # 80000a3c: li	a0,0
    .half 0x4701  # 80000a3e: li	a4,0
    .half 0x4781  # 80000a40: li	a5,0
    .half 0x8082  # 80000a42: ret
    .word 0x40600737  # 80000a44: lui	a4,0x40600
    .half 0x0721  # 80000a48: addi	a4,a4,8 # 0x40600008
    .word 0x00074783  # 80000a4a: lbu	a5,0(a4)
    .half 0x8ba1  # 80000a4e: andi	a5,a5,8
    .half 0xffed  # 80000a50: bnez	a5,0x80000a4a
    .word 0x406007b7  # 80000a52: lui	a5,0x40600
    .half 0x4735  # 80000a56: li	a4,13
    .word 0x00e78223  # 80000a58: sb	a4,4(a5) # 0x40600004
    .half 0xb7e9  # 80000a5c: j	0x80000a26
    .half 0x8082  # 80000a5e: ret
    .half 0x711d  # 80000a60: addi	sp,sp,-96
    .half 0xe8a2  # 80000a62: sd	s0,80(sp)
    .half 0xfc4e  # 80000a64: sd	s3,56(sp)
    .half 0xf852  # 80000a66: sd	s4,48(sp)
    .half 0xf456  # 80000a68: sd	s5,40(sp)
    .half 0xf05a  # 80000a6a: sd	s6,32(sp)
    .half 0xec5e  # 80000a6c: sd	s7,24(sp)
    .half 0xe862  # 80000a6e: sd	s8,16(sp)
    .half 0xe466  # 80000a70: sd	s9,8(sp)
    .half 0xec86  # 80000a72: sd	ra,88(sp)
    .half 0x8cc6  # 80000a74: mv	s9,a7
    .half 0xe4a6  # 80000a76: sd	s1,72(sp)
    .half 0xe0ca  # 80000a78: sd	s2,64(sp)
    .word 0x0038f893  # 80000a7a: andi	a7,a7,3
    .half 0x89aa  # 80000a7e: mv	s3,a0
    .half 0x8a2e  # 80000a80: mv	s4,a1
    .half 0x8b32  # 80000a82: mv	s6,a2
    .half 0x8ab6  # 80000a84: mv	s5,a3
    .half 0x8bba  # 80000a86: mv	s7,a4
    .half 0x843e  # 80000a88: mv	s0,a5
    .half 0x8c42  # 80000a8a: mv	s8,a6
    .word 0x08089a63  # 80000a8c: bnez	a7,0x80000b20
    .word 0x080807bb  # 80000a90: .insn	4, 0x080807bb
    .word 0x40878933  # 80000a94: sub	s2,a5,s0
    .half 0x9932  # 80000a98: add	s2,s2,a2
    .half 0x84b2  # 80000a9a: mv	s1,a2
    .word 0x08f47663  # 80000a9c: bgeu	s0,a5,0x80000b28
    .half 0x8626  # 80000aa0: mv	a2,s1
    .half 0x86d6  # 80000aa2: mv	a3,s5
    .half 0x0485  # 80000aa4: addi	s1,s1,1
    .half 0x85d2  # 80000aa6: mv	a1,s4
    .word 0x02000513  # 80000aa8: li	a0,32
    .half 0x9982  # 80000aac: jalr	s3
    .word 0xff2499e3  # 80000aae: bne	s1,s2,0x80000aa0
    .half 0xc031  # 80000ab2: beqz	s0,0x80000af6
    .half 0x9922  # 80000ab4: add	s2,s2,s0
    .word 0x40890633  # 80000ab6: sub	a2,s2,s0
    .half 0x147d  # 80000aba: addi	s0,s0,-1
    .word 0x008b87b3  # 80000abc: add	a5,s7,s0
    .word 0x0007c503  # 80000ac0: lbu	a0,0(a5)
    .half 0x86d6  # 80000ac4: mv	a3,s5
    .half 0x85d2  # 80000ac6: mv	a1,s4
    .half 0x84ca  # 80000ac8: mv	s1,s2
    .half 0x9982  # 80000aca: jalr	s3
    .half 0xf46d  # 80000acc: bnez	s0,0x80000ab6
    .word 0x002cfc93  # 80000ace: andi	s9,s9,2
    .word 0x020c8263  # 80000ad2: beqz	s9,0x80000af6
    .word 0x41648b33  # 80000ad6: sub	s6,s1,s6
    .word 0x080c0c3b  # 80000ada: .insn	4, 0x080c0c3b
    .word 0x018b7c63  # 80000ade: bgeu	s6,s8,0x80000af6
    .half 0x8626  # 80000ae2: mv	a2,s1
    .half 0x86d6  # 80000ae4: mv	a3,s5
    .half 0x85d2  # 80000ae6: mv	a1,s4
    .word 0x02000513  # 80000ae8: li	a0,32
    .half 0x0b05  # 80000aec: addi	s6,s6,1
    .half 0x0485  # 80000aee: addi	s1,s1,1
    .half 0x9982  # 80000af0: jalr	s3
    .word 0xff8b68e3  # 80000af2: bltu	s6,s8,0x80000ae2
    .half 0x60e6  # 80000af6: ld	ra,88(sp)
    .half 0x6446  # 80000af8: ld	s0,80(sp)
    .half 0x6906  # 80000afa: ld	s2,64(sp)
    .half 0x79e2  # 80000afc: ld	s3,56(sp)
    .half 0x7a42  # 80000afe: ld	s4,48(sp)
    .half 0x7aa2  # 80000b00: ld	s5,40(sp)
    .half 0x7b02  # 80000b02: ld	s6,32(sp)
    .half 0x6be2  # 80000b04: ld	s7,24(sp)
    .half 0x6c42  # 80000b06: ld	s8,16(sp)
    .half 0x6ca2  # 80000b08: ld	s9,8(sp)
    .half 0x8526  # 80000b0a: mv	a0,s1
    .half 0x64a6  # 80000b0c: ld	s1,72(sp)
    .half 0x6125  # 80000b0e: addi	sp,sp,96
    .half 0x4581  # 80000b10: li	a1,0
    .half 0x4601  # 80000b12: li	a2,0
    .half 0x4681  # 80000b14: li	a3,0
    .half 0x4701  # 80000b16: li	a4,0
    .half 0x4781  # 80000b18: li	a5,0
    .half 0x4801  # 80000b1a: li	a6,0
    .half 0x4881  # 80000b1c: li	a7,0
    .half 0x8082  # 80000b1e: ret
    .half 0x8932  # 80000b20: mv	s2,a2
    .half 0x84b2  # 80000b22: mv	s1,a2
    .half 0xfbc1  # 80000b24: bnez	a5,0x80000ab4
    .half 0xb765  # 80000b26: j	0x80000ace
    .half 0x8932  # 80000b28: mv	s2,a2
    .half 0xf449  # 80000b2a: bnez	s0,0x80000ab4
    .half 0xb7e9  # 80000b2c: j	0x80000af6
    .half 0x711d  # 80000b2e: addi	sp,sp,-96
    .half 0xe4a6  # 80000b30: sd	s1,72(sp)
    .half 0x54a6  # 80000b32: lw	s1,104(sp)
    .half 0xe0ca  # 80000b34: sd	s2,64(sp)
    .half 0xfc4e  # 80000b36: sd	s3,56(sp)
    .half 0xf852  # 80000b38: sd	s4,48(sp)
    .half 0xf456  # 80000b3a: sd	s5,40(sp)
    .half 0xec86  # 80000b3c: sd	ra,88(sp)
    .half 0xe8a2  # 80000b3e: sd	s0,80(sp)
    .half 0x8ec2  # 80000b40: mv	t4,a6
    .half 0x8e3a  # 80000b42: mv	t3,a4
    .half 0x5806  # 80000b44: lw	a6,96(sp)
    .half 0x89be  # 80000b46: mv	s3,a5
    .half 0x8946  # 80000b48: mv	s2,a7
    .word 0x4004fa93  # 80000b4a: andi	s5,s1,1024
    .word 0x0104fa13  # 80000b4e: andi	s4,s1,16
    .half 0xeb01  # 80000b52: bnez	a4,0x80000b62
    .word 0xfef4f893  # 80000b54: andi	a7,s1,-17
    .half 0x2881  # 80000b58: sext.w	a7,a7
    .word 0x0a0a9163  # 80000b5a: bnez	s5,0x80000bfc
    .half 0x84c6  # 80000b5e: mv	s1,a7
    .half 0x4a01  # 80000b60: li	s4,0
    .word 0x4854d793  # 80000b62: .insn	4, 0x4854d793
    .word 0x06100293  # 80000b66: li	t0,97
    .half 0xe7d1  # 80000b6a: bnez	a5,0x80000bf6
    .half 0x32d9  # 80000b6c: addiw	t0,t0,-10
    .half 0x4781  # 80000b6e: li	a5,0
    .half 0x870a  # 80000b70: mv	a4,sp
    .half 0x43a5  # 80000b72: li	t2,9
    .word 0x02000413  # 80000b74: li	s0,32
    .half 0xa021  # 80000b78: j	0x80000b80
    .word 0x0c878b63  # 80000b7a: beq	a5,s0,0x80000c50
    .half 0x8e1a  # 80000b7e: mv	t3,t1
    .word 0x03de7f33  # 80000b80: remu	t5,t3,t4
    .word 0x604f1313  # 80000b84: .insn	4, 0x604f1313
    .word 0x03030f9b  # 80000b88: addiw	t6,t1,48
    .word 0x0062833b  # 80000b8c: addw	t1,t0,t1
    .word 0x60431313  # 80000b90: .insn	4, 0x60431313
    .word 0x01e3e463  # 80000b94: bltu	t2,t5,0x80000b9c
    .word 0x604f9313  # 80000b98: .insn	4, 0x604f9313
    .half 0x0785  # 80000b9c: addi	a5,a5,1
    .word 0x00f70f33  # 80000b9e: add	t5,a4,a5
    .word 0xfe6f0fa3  # 80000ba2: sb	t1,-1(t5)
    .word 0x03de5333  # 80000ba6: divu	t1,t3,t4
    .word 0xfdde78e3  # 80000baa: bgeu	t3,t4,0x80000b7a
    .word 0x0024f893  # 80000bae: andi	a7,s1,2
    .word 0x12088163  # 80000bb2: beqz	a7,0x80000cd4
    .word 0x160a1863  # 80000bb6: bnez	s4,0x80000d26
    .half 0x88a6  # 80000bba: mv	a7,s1
    .word 0x02000313  # 80000bbc: li	t1,32
    .word 0x06679a63  # 80000bc0: bne	a5,t1,0x80000c34
    .word 0xe9dff0ef  # 80000bc4: jal	0x80000a60
    .half 0x60e6  # 80000bc8: ld	ra,88(sp)
    .half 0x6446  # 80000bca: ld	s0,80(sp)
    .half 0x64a6  # 80000bcc: ld	s1,72(sp)
    .half 0x6906  # 80000bce: ld	s2,64(sp)
    .half 0x79e2  # 80000bd0: ld	s3,56(sp)
    .half 0x7a42  # 80000bd2: ld	s4,48(sp)
    .half 0x7aa2  # 80000bd4: ld	s5,40(sp)
    .half 0x6125  # 80000bd6: addi	sp,sp,96
    .half 0x4281  # 80000bd8: li	t0,0
    .half 0x4301  # 80000bda: li	t1,0
    .half 0x4381  # 80000bdc: li	t2,0
    .half 0x4581  # 80000bde: li	a1,0
    .half 0x4601  # 80000be0: li	a2,0
    .half 0x4681  # 80000be2: li	a3,0
    .half 0x4701  # 80000be4: li	a4,0
    .half 0x4781  # 80000be6: li	a5,0
    .half 0x4801  # 80000be8: li	a6,0
    .half 0x4881  # 80000bea: li	a7,0
    .half 0x4e01  # 80000bec: li	t3,0
    .half 0x4e81  # 80000bee: li	t4,0
    .half 0x4f01  # 80000bf0: li	t5,0
    .half 0x4f81  # 80000bf2: li	t6,0
    .half 0x8082  # 80000bf4: ret
    .word 0x04100293  # 80000bf6: li	t0,65
    .half 0xbf8d  # 80000bfa: j	0x80000b6c
    .half 0x87a6  # 80000bfc: mv	a5,s1
    .word 0x0027fa13  # 80000bfe: andi	s4,a5,2
    .word 0x020a1763  # 80000c02: bnez	s4,0x80000c30
    .word 0x08090e3b  # 80000c06: .insn	4, 0x08090e3b
    .word 0x1e080863  # 80000c0a: beqz	a6,0x80000dfa
    .word 0x0017ff93  # 80000c0e: andi	t6,a5,1
    .word 0x000f8d63  # 80000c12: beqz	t6,0x80000c2c
    .word 0x26098463  # 80000c16: beqz	s3,0x80000e7e
    .half 0x387d  # 80000c1a: addiw	a6,a6,-1
    .word 0x200e0e63  # 80000c1c: beqz	t3,0x80000e38
    .half 0x84c6  # 80000c20: mv	s1,a7
    .half 0x4781  # 80000c22: li	a5,0
    .word 0x40000a93  # 80000c24: li	s5,1024
    .half 0x870a  # 80000c28: mv	a4,sp
    .half 0xa081  # 80000c2a: j	0x80000c6a
    .word 0xfe0e1ae3  # 80000c2c: bnez	t3,0x80000c20
    .half 0x4781  # 80000c30: li	a5,0
    .half 0x870a  # 80000c32: mv	a4,sp
    .word 0x0c099663  # 80000c34: bnez	s3,0x80000d00
    .word 0x0048f313  # 80000c38: andi	t1,a7,4
    .word 0x16030463  # 80000c3c: beqz	t1,0x80000da4
    .word 0x00278333  # 80000c40: add	t1,a5,sp
    .word 0x02b00e13  # 80000c44: li	t3,43
    .word 0x01c30023  # 80000c48: sb	t3,0(t1)
    .half 0x0785  # 80000c4c: addi	a5,a5,1
    .half 0xbf9d  # 80000c4e: j	0x80000bc4
    .word 0x0024f893  # 80000c50: andi	a7,s1,2
    .word 0x0a089e63  # 80000c54: bnez	a7,0x80000d10
    .word 0x08090e3b  # 80000c58: .insn	4, 0x08090e3b
    .word 0x08081063  # 80000c5c: bnez	a6,0x80000cdc
    .word 0x27c7f663  # 80000c60: bgeu	a5,t3,0x80000ecc
    .word 0x0014ff93  # 80000c64: andi	t6,s1,1
    .half 0x4801  # 80000c68: li	a6,0
    .word 0x02000313  # 80000c6a: li	t1,32
    .word 0x03000f13  # 80000c6e: li	t5,48
    .word 0x00678963  # 80000c72: beq	a5,t1,0x80000c84
    .half 0x0785  # 80000c76: addi	a5,a5,1
    .word 0x00f708b3  # 80000c78: add	a7,a4,a5
    .word 0xffe88fa3  # 80000c7c: sb	t5,-1(a7)
    .word 0xffc7e9e3  # 80000c80: bltu	a5,t3,0x80000c72
    .word 0x0c0f8a63  # 80000c84: beqz	t6,0x80000d58
    .word 0x08080f3b  # 80000c88: .insn	4, 0x08080f3b
    .word 0x0de7f663  # 80000c8c: bgeu	a5,t5,0x80000d58
    .word 0x02000893  # 80000c90: li	a7,32
    .word 0x03000f93  # 80000c94: li	t6,48
    .word 0x0f178a63  # 80000c98: beq	a5,a7,0x80000d8c
    .half 0x0785  # 80000c9c: addi	a5,a5,1
    .word 0x00f70333  # 80000c9e: add	t1,a4,a5
    .word 0xfff30fa3  # 80000ca2: sb	t6,-1(t1)
    .word 0xffe799e3  # 80000ca6: bne	a5,t5,0x80000c98
    .word 0x0c0a0e63  # 80000caa: beqz	s4,0x80000d86
    .word 0x180a9363  # 80000cae: bnez	s5,0x80000e34
    .word 0x220f1463  # 80000cb2: bnez	t5,0x80000eda
    .half 0x47c1  # 80000cb6: li	a5,16
    .word 0x18fe8b63  # 80000cb8: beq	t4,a5,0x80000e4e
    .half 0x4789  # 80000cbc: li	a5,2
    .word 0x1afe8a63  # 80000cbe: beq	t4,a5,0x80000e72
    .word 0x03000793  # 80000cc2: li	a5,48
    .word 0x00f10023  # 80000cc6: sb	a5,0(sp)
    .half 0x88a6  # 80000cca: mv	a7,s1
    .half 0x4785  # 80000ccc: li	a5,1
    .word 0xf60985e3  # 80000cce: beqz	s3,0x80000c38
    .half 0xa03d  # 80000cd2: j	0x80000d00
    .word 0x08090e3b  # 80000cd4: .insn	4, 0x08090e3b
    .word 0x06080e63  # 80000cd8: beqz	a6,0x80000d54
    .word 0x0014ff93  # 80000cdc: andi	t6,s1,1
    .half 0x88a6  # 80000ce0: mv	a7,s1
    .word 0x0a0f8e63  # 80000ce2: beqz	t6,0x80000d9e
    .word 0x12098263  # 80000ce6: beqz	s3,0x80000e0a
    .half 0x387d  # 80000cea: addiw	a6,a6,-1
    .word 0xf7c7efe3  # 80000cec: bltu	a5,t3,0x80000c6a
    .word 0x08080f3b  # 80000cf0: .insn	4, 0x08080f3b
    .word 0xf9e7eee3  # 80000cf4: bltu	a5,t5,0x80000c90
    .half 0x8f3e  # 80000cf8: mv	t5,a5
    .word 0xfa0a1ae3  # 80000cfa: bnez	s4,0x80000cae
    .half 0xa061  # 80000cfe: j	0x80000d86
    .word 0x00278333  # 80000d00: add	t1,a5,sp
    .word 0x02d00e13  # 80000d04: li	t3,45
    .word 0x01c30023  # 80000d08: sb	t3,0(t1)
    .half 0x0785  # 80000d0c: addi	a5,a5,1
    .half 0xbd5d  # 80000d0e: j	0x80000bc4
    .half 0x88a6  # 80000d10: mv	a7,s1
    .word 0xea0a09e3  # 80000d12: beqz	s4,0x80000bc4
    .word 0xea0a97e3  # 80000d16: bnez	s5,0x80000bc4
    .word 0x00f90463  # 80000d1a: beq	s2,a5,0x80000d22
    .word 0x04f81263  # 80000d1e: bne	a6,a5,0x80000d62
    .half 0x437d  # 80000d22: li	t1,31
    .half 0xa005  # 80000d24: j	0x80000d44
    .word 0x08090e3b  # 80000d26: .insn	4, 0x08090e3b
    .word 0x020a9b63  # 80000d2a: bnez	s5,0x80000d60
    .word 0x00fe0763  # 80000d2e: beq	t3,a5,0x80000d3c
    .word 0x0808033b  # 80000d32: .insn	4, 0x0808033b
    .half 0x88a6  # 80000d36: mv	a7,s1
    .word 0x02f31563  # 80000d38: bne	t1,a5,0x80000d62
    .word 0xfff78313  # 80000d3c: addi	t1,a5,-1
    .word 0xf6030be3  # 80000d40: beqz	t1,0x80000cb6
    .half 0x48c1  # 80000d44: li	a7,16
    .word 0x151e8763  # 80000d46: beq	t4,a7,0x80000e94
    .half 0x4889  # 80000d4a: li	a7,2
    .word 0x171e8363  # 80000d4c: beq	t4,a7,0x80000eb2
    .half 0x88a6  # 80000d50: mv	a7,s1
    .half 0xa025  # 80000d52: j	0x80000d7a
    .word 0xf1c7e8e3  # 80000d54: bltu	a5,t3,0x80000c64
    .word 0xe60a01e3  # 80000d58: beqz	s4,0x80000bba
    .word 0xfc0a89e3  # 80000d5c: beqz	s5,0x80000d2e
    .half 0x88a6  # 80000d60: mv	a7,s1
    .half 0x4341  # 80000d62: li	t1,16
    .word 0x046e8e63  # 80000d64: beq	t4,t1,0x80000dc0
    .half 0x4309  # 80000d68: li	t1,2
    .word 0x066e8c63  # 80000d6a: beq	t4,t1,0x80000de2
    .word 0x02000313  # 80000d6e: li	t1,32
    .word 0xe46789e3  # 80000d72: beq	a5,t1,0x80000bc4
    .half 0x833e  # 80000d76: mv	t1,a5
    .half 0x0785  # 80000d78: addi	a5,a5,1
    .half 0x930a  # 80000d7a: add	t1,t1,sp
    .word 0x03000e13  # 80000d7c: li	t3,48
    .word 0x01c30023  # 80000d80: sb	t3,0(t1)
    .half 0xbd25  # 80000d84: j	0x80000bbc
    .half 0x88a6  # 80000d86: mv	a7,s1
    .half 0x87fa  # 80000d88: mv	a5,t5
    .half 0xbd0d  # 80000d8a: j	0x80000bbc
    .half 0x88a6  # 80000d8c: mv	a7,s1
    .word 0xe20a0be3  # 80000d8e: beqz	s4,0x80000bc4
    .word 0xe20a99e3  # 80000d92: bnez	s5,0x80000bc4
    .word 0xf8f91ee3  # 80000d96: bne	s2,a5,0x80000d32
    .half 0x437d  # 80000d9a: li	t1,31
    .half 0xb765  # 80000d9c: j	0x80000d44
    .word 0xedc7e6e3  # 80000d9e: bltu	a5,t3,0x80000c6a
    .half 0xbf5d  # 80000da2: j	0x80000d58
    .word 0x0088f313  # 80000da4: andi	t1,a7,8
    .word 0xe0030ee3  # 80000da8: beqz	t1,0x80000bc4
    .word 0x02000e13  # 80000dac: li	t3,32
    .word 0x01c78433  # 80000db0: add	s0,a5,t3
    .word 0x00240333  # 80000db4: add	t1,s0,sp
    .word 0xffc30023  # 80000db8: sb	t3,-32(t1)
    .half 0x0785  # 80000dbc: addi	a5,a5,1
    .half 0xb519  # 80000dbe: j	0x80000bc4
    .word 0x0204f493  # 80000dc0: andi	s1,s1,32
    .word 0x02000313  # 80000dc4: li	t1,32
    .half 0xe8b1  # 80000dc8: bnez	s1,0x80000e1c
    .word 0xde678de3  # 80000dca: beq	a5,t1,0x80000bc4
    .word 0x00678433  # 80000dce: add	s0,a5,t1
    .word 0x07800e13  # 80000dd2: li	t3,120
    .word 0x00240333  # 80000dd6: add	t1,s0,sp
    .word 0xffc30023  # 80000dda: sb	t3,-32(t1)
    .half 0x0785  # 80000dde: addi	a5,a5,1
    .half 0xb779  # 80000de0: j	0x80000d6e
    .word 0x02000313  # 80000de2: li	t1,32
    .word 0xdc678fe3  # 80000de6: beq	a5,t1,0x80000bc4
    .half 0x833e  # 80000dea: mv	t1,a5
    .half 0x0785  # 80000dec: addi	a5,a5,1
    .half 0x930a  # 80000dee: add	t1,t1,sp
    .word 0x06200e13  # 80000df0: li	t3,98
    .word 0x01c30023  # 80000df4: sb	t3,0(t1)
    .half 0xbf9d  # 80000df8: j	0x80000d6e
    .word 0xe20e0be3  # 80000dfa: beqz	t3,0x80000c30
    .half 0x84c6  # 80000dfe: mv	s1,a7
    .half 0x4781  # 80000e00: li	a5,0
    .word 0x40000a93  # 80000e02: li	s5,1024
    .half 0x870a  # 80000e06: mv	a4,sp
    .half 0xbdb1  # 80000e08: j	0x80000c64
    .word 0x00c8f893  # 80000e0a: andi	a7,a7,12
    .word 0x00088363  # 80000e0e: beqz	a7,0x80000e14
    .half 0x387d  # 80000e12: addiw	a6,a6,-1
    .half 0x4f85  # 80000e14: li	t6,1
    .word 0xe5c7eae3  # 80000e16: bltu	a5,t3,0x80000c6a
    .half 0xbdd9  # 80000e1a: j	0x80000cf0
    .word 0xda6784e3  # 80000e1c: beq	a5,t1,0x80000bc4
    .word 0x00678433  # 80000e20: add	s0,a5,t1
    .word 0x05800e13  # 80000e24: li	t3,88
    .word 0x00240333  # 80000e28: add	t1,s0,sp
    .word 0xffc30023  # 80000e2c: sb	t3,-32(t1)
    .half 0x0785  # 80000e30: addi	a5,a5,1
    .half 0xbf35  # 80000e32: j	0x80000d6e
    .half 0x87fa  # 80000e34: mv	a5,t5
    .half 0xb72d  # 80000e36: j	0x80000d60
    .word 0x08080f3b  # 80000e38: .insn	4, 0x08080f3b
    .half 0x4781  # 80000e3c: li	a5,0
    .half 0x870a  # 80000e3e: mv	a4,sp
    .word 0xd6080ee3  # 80000e40: beqz	a6,0x80000bbc
    .half 0x84c6  # 80000e44: mv	s1,a7
    .half 0x4781  # 80000e46: li	a5,0
    .word 0x40000a93  # 80000e48: li	s5,1024
    .half 0xb591  # 80000e4c: j	0x80000c90
    .word 0x4854d793  # 80000e4e: .insn	4, 0x4854d793
    .word 0x40f007b3  # 80000e52: neg	a5,a5
    .half 0x9b81  # 80000e56: andi	a5,a5,-32
    .word 0x07878793  # 80000e58: addi	a5,a5,120
    .word 0x03000893  # 80000e5c: li	a7,48
    .word 0x00f10023  # 80000e60: sb	a5,0(sp)
    .word 0x011100a3  # 80000e64: sb	a7,1(sp)
    .half 0x88a6  # 80000e68: mv	a7,s1
    .half 0x4789  # 80000e6a: li	a5,2
    .word 0xdc0986e3  # 80000e6c: beqz	s3,0x80000c38
    .half 0xbd41  # 80000e70: j	0x80000d00
    .half 0x678d  # 80000e72: lui	a5,0x3
    .word 0x06278793  # 80000e74: addi	a5,a5,98 # 0x3062
    .word 0x00f11023  # 80000e78: sh	a5,0(sp)
    .half 0xb7f5  # 80000e7c: j	0x80000e68
    .half 0x8bb1  # 80000e7e: andi	a5,a5,12
    .half 0x84c6  # 80000e80: mv	s1,a7
    .half 0xeb95  # 80000e82: bnez	a5,0x80000eb6
    .word 0x08080f3b  # 80000e84: .insn	4, 0x08080f3b
    .word 0x40000a93  # 80000e88: li	s5,1024
    .half 0x870a  # 80000e8c: mv	a4,sp
    .word 0xd80e1ae3  # 80000e8e: bnez	t3,0x80000c22
    .half 0xbbfd  # 80000e92: j	0x80000c90
    .half 0x17f9  # 80000e94: addi	a5,a5,-2
    .word 0x02078793  # 80000e96: addi	a5,a5,32
    .word 0x0204f893  # 80000e9a: andi	a7,s1,32
    .half 0x978a  # 80000e9e: add	a5,a5,sp
    .word 0x02088163  # 80000ea0: beqz	a7,0x80000ec2
    .word 0x05800893  # 80000ea4: li	a7,88
    .word 0xff178023  # 80000ea8: sb	a7,-32(a5)
    .half 0x88a6  # 80000eac: mv	a7,s1
    .half 0x879a  # 80000eae: mv	a5,t1
    .half 0xb5d9  # 80000eb0: j	0x80000d76
    .half 0x88a6  # 80000eb2: mv	a7,s1
    .half 0xbf2d  # 80000eb4: j	0x80000dee
    .half 0x4781  # 80000eb6: li	a5,0
    .word 0x40000a93  # 80000eb8: li	s5,1024
    .half 0x870a  # 80000ebc: mv	a4,sp
    .half 0x387d  # 80000ebe: addiw	a6,a6,-1
    .half 0xbf91  # 80000ec0: j	0x80000e14
    .word 0x07800893  # 80000ec2: li	a7,120
    .word 0xff178023  # 80000ec6: sb	a7,-32(a5)
    .half 0xb7cd  # 80000eca: j	0x80000eac
    .half 0x8f3e  # 80000ecc: mv	t5,a5
    .half 0x88a6  # 80000ece: mv	a7,s1
    .word 0xce0a0ae3  # 80000ed0: beqz	s4,0x80000bc4
    .word 0xdc0a8fe3  # 80000ed4: beqz	s5,0x80000cb2
    .half 0xbfb1  # 80000ed8: j	0x80000e34
    .half 0x87fa  # 80000eda: mv	a5,t5
    .half 0xbd89  # 80000edc: j	0x80000d2e
    .half 0x711d  # 80000ede: addi	sp,sp,-96
    .half 0xf852  # 80000ee0: sd	s4,48(sp)
    .half 0x8a3e  # 80000ee2: mv	s4,a5
    .word 0xa2a527d3  # 80000ee4: feq.d	a5,fa0,fa0
    .half 0xe8a2  # 80000ee8: sd	s0,80(sp)
    .half 0xe4a6  # 80000eea: sd	s1,72(sp)
    .half 0xe0ca  # 80000eec: sd	s2,64(sp)
    .half 0xfc4e  # 80000eee: sd	s3,56(sp)
    .half 0xf456  # 80000ef0: sd	s5,40(sp)
    .half 0xec86  # 80000ef2: sd	ra,88(sp)
    .half 0x8aaa  # 80000ef4: mv	s5,a0
    .half 0x842e  # 80000ef6: mv	s0,a1
    .half 0x89b2  # 80000ef8: mv	s3,a2
    .half 0x84b6  # 80000efa: mv	s1,a3
    .half 0x8942  # 80000efc: mv	s2,a6
    .word 0x1c078863  # 80000efe: beqz	a5,0x800010ce
    .word 0x00001797  # 80000f02: auipc	a5,0x1
    .word 0x42e7b787  # 80000f06: fld	fa5,1070(a5) # 0x80002330
    .word 0xa2a797d3  # 80000f0a: flt.d	a5,fa5,fa0
    .word 0x1c079063  # 80000f0e: bnez	a5,0x800010ce
    .word 0x00001797  # 80000f12: auipc	a5,0x1
    .word 0x4267b787  # 80000f16: fld	fa5,1062(a5) # 0x80002338
    .word 0xa2f517d3  # 80000f1a: flt.d	a5,fa0,fa5
    .word 0x1a079863  # 80000f1e: bnez	a5,0x800010ce
    .word 0xf20007d3  # 80000f22: fmv.d.x	fa5,zero
    .half 0xf05a  # 80000f26: sd	s6,32(sp)
    .half 0xec5e  # 80000f28: sd	s7,24(sp)
    .word 0xa2f517d3  # 80000f2a: flt.d	a5,fa0,fa5
    .half 0xe862  # 80000f2e: sd	s8,16(sp)
    .word 0xe2050653  # 80000f30: fmv.x.d	a2,fa0
    .half 0xc789  # 80000f34: beqz	a5,0x80000f3e
    .word 0x22a517d3  # 80000f36: fneg.d	fa5,fa0
    .word 0xe2078653  # 80000f3a: fmv.x.d	a2,fa5
    .word 0x40097593  # 80000f3e: andi	a1,s2,1024
    .half 0xe191  # 80000f42: bnez	a1,0x80000f46
    .half 0x4719  # 80000f44: li	a4,6
    .word 0x03465793  # 80000f46: srli	a5,a2,0x34
    .word 0x7ff7f793  # 80000f4a: andi	a5,a5,2047
    .word 0xc017879b  # 80000f4e: addiw	a5,a5,-1023
    .word 0xd2078653  # 80000f52: fcvt.d.w	fa2,a5
    .word 0x00001797  # 80000f56: auipc	a5,0x1
    .word 0x3ea7b687  # 80000f5a: fld	fa3,1002(a5) # 0x80002340
    .word 0x00001797  # 80000f5e: auipc	a5,0x1
    .word 0x3ea7b707  # 80000f62: fld	fa4,1002(a5) # 0x80002348
    .word 0x00c61693  # 80000f66: slli	a3,a2,0xc
    .word 0x3ff00793  # 80000f6a: li	a5,1023
    .half 0x17d2  # 80000f6e: slli	a5,a5,0x34
    .half 0x82b1  # 80000f70: srli	a3,a3,0xc
    .half 0x8edd  # 80000f72: or	a3,a3,a5
    .word 0x72d67643  # 80000f74: fmadd.d	fa2,fa2,fa3,fa4
    .word 0x00001517  # 80000f78: auipc	a0,0x1
    .word 0x3d853787  # 80000f7c: fld	fa5,984(a0) # 0x80002350
    .word 0xf2068753  # 80000f80: fmv.d.x	fa4,a3
    .word 0x00001797  # 80000f84: auipc	a5,0x1
    .word 0x3d47b587  # 80000f88: fld	fa1,980(a5) # 0x80002358
    .word 0x00001797  # 80000f8c: auipc	a5,0x1
    .word 0x3d47b687  # 80000f90: fld	fa3,980(a5) # 0x80002360
    .word 0x0af777d3  # 80000f94: fsub.d	fa5,fa4,fa5
    .word 0x00001797  # 80000f98: auipc	a5,0x1
    .word 0x3d07b207  # 80000f9c: fld	ft4,976(a5) # 0x80002368
    .word 0x00001797  # 80000fa0: auipc	a5,0x1
    .word 0x3d07b187  # 80000fa4: fld	ft3,976(a5) # 0x80002370
    .word 0x00001797  # 80000fa8: auipc	a5,0x1
    .word 0x3d07b107  # 80000fac: fld	ft2,976(a5) # 0x80002378
    .word 0x00001797  # 80000fb0: auipc	a5,0x1
    .word 0x3d07b707  # 80000fb4: fld	fa4,976(a5) # 0x80002380
    .word 0x00001797  # 80000fb8: auipc	a5,0x1
    .word 0x3d87b087  # 80000fbc: fld	ft1,984(a5) # 0x80002390
    .word 0x00001797  # 80000fc0: auipc	a5,0x1
    .word 0x3e07b007  # 80000fc4: fld	ft0,992(a5) # 0x800023a0
    .word 0x62b7f7c3  # 80000fc8: fmadd.d	fa5,fa5,fa1,fa2
    .word 0x00001797  # 80000fcc: auipc	a5,0x1
    .word 0x3bc7b587  # 80000fd0: fld	fa1,956(a5) # 0x80002388
    .word 0x00001797  # 80000fd4: auipc	a5,0x1
    .word 0x3c47b607  # 80000fd8: fld	fa2,964(a5) # 0x80002398
    .word 0xc20797d3  # 80000fdc: fcvt.w.d	a5,fa5,rtz
    .word 0xd20787d3  # 80000fe0: fcvt.d.w	fa5,a5
    .word 0x00078b9b  # 80000fe4: sext.w	s7,a5
    .word 0x22d7f6c3  # 80000fe8: fmadd.d	fa3,fa5,fa3,ft4
    .word 0xc20696d3  # 80000fec: fcvt.w.d	a3,fa3,rtz
    .word 0xd20686d3  # 80000ff0: fcvt.d.w	fa3,a3
    .word 0x3ff6869b  # 80000ff4: addiw	a3,a3,1023
    .half 0x16d2  # 80000ff8: slli	a3,a3,0x34
    .word 0x1236f6d3  # 80000ffa: fmul.d	fa3,fa3,ft3
    .word 0x6a27f7c7  # 80000ffe: fmsub.d	fa5,fa5,ft2,fa3
    .word 0x12f7f6d3  # 80001002: fmul.d	fa3,fa5,fa5
    .word 0x0af67653  # 80001006: fsub.d	fa2,fa2,fa5
    .word 0x02f7f7d3  # 8000100a: fadd.d	fa5,fa5,fa5
    .word 0x1ae6f753  # 8000100e: fdiv.d	fa4,fa3,fa4
    .word 0x02b77753  # 80001012: fadd.d	fa4,fa4,fa1
    .word 0x1ae6f753  # 80001016: fdiv.d	fa4,fa3,fa4
    .word 0x02177753  # 8000101a: fadd.d	fa4,fa4,ft1
    .word 0x1ae6f6d3  # 8000101e: fdiv.d	fa3,fa3,fa4
    .word 0xf2068753  # 80001022: fmv.d.x	fa4,a3
    .word 0x02c6f6d3  # 80001026: fadd.d	fa3,fa3,fa2
    .word 0x1ad7f7d3  # 8000102a: fdiv.d	fa5,fa5,fa3
    .word 0x0207f7d3  # 8000102e: fadd.d	fa5,fa5,ft0
    .word 0x12e7f7d3  # 80001032: fmul.d	fa5,fa5,fa4
    .word 0xf2060753  # 80001036: fmv.d.x	fa4,a2
    .word 0xa2f716d3  # 8000103a: flt.d	a3,fa4,fa5
    .word 0xe20788d3  # 8000103e: fmv.x.d	a7,fa5
    .half 0xc699  # 80001042: beqz	a3,0x80001050
    .word 0x1ab7f7d3  # 80001044: fdiv.d	fa5,fa5,fa1
    .word 0xfff78b9b  # 80001048: addiw	s7,a5,-1
    .word 0xe20788d3  # 8000104c: fmv.x.d	a7,fa5
    .word 0x063b8b1b  # 80001050: addiw	s6,s7,99
    .word 0x0c600693  # 80001054: li	a3,198
    .word 0x28b01793  # 80001058: .insn	4, 0x28b01793
    .word 0x0166bb33  # 8000105c: sltu	s6,a3,s6
    .word 0x00f977b3  # 80001060: and	a5,s2,a5
    .half 0x0b11  # 80001064: addi	s6,s6,4
    .word 0x00297c13  # 80001066: andi	s8,s2,2
    .half 0xc3c9  # 8000106a: beqz	a5,0x800010ec
    .word 0x00001797  # 8000106c: auipc	a5,0x1
    .word 0x33c7b787  # 80001070: fld	fa5,828(a5) # 0x800023a8
    .word 0xf2060753  # 80001074: fmv.d.x	fa4,a2
    .word 0xa2e787d3  # 80001078: fle.d	a5,fa5,fa4
    .word 0x12078e63  # 8000107c: beqz	a5,0x800011b8
    .word 0x00001797  # 80001080: auipc	a5,0x1
    .word 0x3307b787  # 80001084: fld	fa5,816(a5) # 0x800023b0
    .word 0xa2f717d3  # 80001088: flt.d	a5,fa4,fa5
    .word 0x12078663  # 8000108c: beqz	a5,0x800011b8
    .half 0x4681  # 80001090: li	a3,0
    .word 0x00ebd663  # 80001092: bge	s7,a4,0x8000109e
    .word 0xfff7069b  # 80001096: addiw	a3,a4,-1
    .word 0x417686bb  # 8000109a: subw	a3,a3,s7
    .word 0xf20007d3  # 8000109e: fmv.d.x	fa5,zero
    .word 0xa2f517d3  # 800010a2: flt.d	a5,fa0,fa5
    .word 0x14079363  # 800010a6: bnez	a5,0x800011ec
    .word 0xf2060553  # 800010aa: fmv.d.x	fa0,a2
    .word 0xfff97813  # 800010ae: andi	a6,s2,-1
    .word 0x48b81813  # 800010b2: .insn	4, 0x48b81813
    .half 0x8736  # 800010b6: mv	a4,a3
    .half 0x7b02  # 800010b8: ld	s6,32(sp)
    .half 0x6be2  # 800010ba: ld	s7,24(sp)
    .half 0x6c42  # 800010bc: ld	s8,16(sp)
    .word 0x40086813  # 800010be: ori	a6,a6,1024
    .half 0x87d2  # 800010c2: mv	a5,s4
    .half 0x86a6  # 800010c4: mv	a3,s1
    .half 0x864e  # 800010c6: mv	a2,s3
    .half 0x85a2  # 800010c8: mv	a1,s0
    .half 0x8556  # 800010ca: mv	a0,s5
    .half 0xa039  # 800010cc: j	0x800010da
    .half 0x884a  # 800010ce: mv	a6,s2
    .half 0x87d2  # 800010d0: mv	a5,s4
    .half 0x86a6  # 800010d2: mv	a3,s1
    .half 0x864e  # 800010d4: mv	a2,s3
    .half 0x85a2  # 800010d6: mv	a1,s0
    .half 0x8556  # 800010d8: mv	a0,s5
    .half 0x6446  # 800010da: ld	s0,80(sp)
    .half 0x60e6  # 800010dc: ld	ra,88(sp)
    .half 0x64a6  # 800010de: ld	s1,72(sp)
    .half 0x6906  # 800010e0: ld	s2,64(sp)
    .half 0x79e2  # 800010e2: ld	s3,56(sp)
    .half 0x7a42  # 800010e4: ld	s4,48(sp)
    .half 0x7aa2  # 800010e6: ld	s5,40(sp)
    .half 0x6125  # 800010e8: addi	sp,sp,96
    .half 0xaa09  # 800010ea: j	0x800011fc
    .word 0x014b7563  # 800010ec: bgeu	s6,s4,0x800010f6
    .word 0x0c0c0f63  # 800010f0: beqz	s8,0x800011ce
    .half 0x4c09  # 800010f4: li	s8,2
    .word 0x000b8a63  # 800010f6: beqz	s7,0x8000110a
    .word 0xf20607d3  # 800010fa: fmv.d.x	fa5,a2
    .word 0xf2088753  # 800010fe: fmv.d.x	fa4,a7
    .word 0x1ae7f7d3  # 80001102: fdiv.d	fa5,fa5,fa4
    .word 0xe2078653  # 80001106: fmv.x.d	a2,fa5
    .word 0xf20007d3  # 8000110a: fmv.d.x	fa5,zero
    .word 0xa2f516d3  # 8000110e: flt.d	a3,fa0,fa5
    .word 0xf2060553  # 80001112: fmv.d.x	fa0,a2
    .half 0xe2e5  # 80001116: bnez	a3,0x800011f6
    .word 0xfff97813  # 80001118: andi	a6,s2,-1
    .word 0x48b81813  # 8000111c: .insn	4, 0x48b81813
    .half 0x86a6  # 80001120: mv	a3,s1
    .half 0x864e  # 80001122: mv	a2,s3
    .half 0x85a2  # 80001124: mv	a1,s0
    .half 0x8556  # 80001126: mv	a0,s5
    .word 0x0d4000ef  # 80001128: jal	0x800011fc
    .word 0x48595813  # 8000112c: .insn	4, 0x48595813
    .half 0x187d  # 80001130: addi	a6,a6,-1
    .word 0x02087813  # 80001132: andi	a6,a6,32
    .half 0x862a  # 80001136: mv	a2,a0
    .half 0x86a6  # 80001138: mv	a3,s1
    .word 0x04580513  # 8000113a: addi	a0,a6,69
    .half 0x85a2  # 8000113e: mv	a1,s0
    .word 0x00160913  # 80001140: addi	s2,a2,1
    .half 0x9a82  # 80001144: jalr	s5
    .half 0x4795  # 80001146: li	a5,5
    .half 0x3b7d  # 80001148: addiw	s6,s6,-1
    .word 0x4170073b  # 8000114a: negw	a4,s7
    .half 0x864a  # 8000114e: mv	a2,s2
    .half 0xe43e  # 80001150: sd	a5,8(sp)
    .half 0xe05a  # 80001152: sd	s6,0(sp)
    .word 0x0b776733  # 80001154: .insn	4, 0x0b776733
    .word 0x01fbd79b  # 80001158: srliw	a5,s7,0x1f
    .half 0x86a6  # 8000115c: mv	a3,s1
    .half 0x85a2  # 8000115e: mv	a1,s0
    .half 0x8556  # 80001160: mv	a0,s5
    .half 0x4881  # 80001162: li	a7,0
    .half 0x4829  # 80001164: li	a6,10
    .word 0x9c9ff0ef  # 80001166: jal	0x80000b2e
    .half 0x892a  # 8000116a: mv	s2,a0
    .word 0x020c0263  # 8000116c: beqz	s8,0x80001190
    .word 0x413509b3  # 80001170: sub	s3,a0,s3
    .word 0x080a0a3b  # 80001174: .insn	4, 0x080a0a3b
    .word 0x0149fc63  # 80001178: bgeu	s3,s4,0x80001190
    .half 0x864a  # 8000117c: mv	a2,s2
    .half 0x86a6  # 8000117e: mv	a3,s1
    .half 0x85a2  # 80001180: mv	a1,s0
    .word 0x02000513  # 80001182: li	a0,32
    .half 0x0985  # 80001186: addi	s3,s3,1
    .half 0x0905  # 80001188: addi	s2,s2,1
    .half 0x9a82  # 8000118a: jalr	s5
    .word 0xff49e8e3  # 8000118c: bltu	s3,s4,0x8000117c
    .half 0x60e6  # 80001190: ld	ra,88(sp)
    .half 0x6446  # 80001192: ld	s0,80(sp)
    .half 0x7b02  # 80001194: ld	s6,32(sp)
    .half 0x6be2  # 80001196: ld	s7,24(sp)
    .half 0x6c42  # 80001198: ld	s8,16(sp)
    .half 0x64a6  # 8000119a: ld	s1,72(sp)
    .half 0x79e2  # 8000119c: ld	s3,56(sp)
    .half 0x7a42  # 8000119e: ld	s4,48(sp)
    .half 0x7aa2  # 800011a0: ld	s5,40(sp)
    .half 0x854a  # 800011a2: mv	a0,s2
    .half 0x6906  # 800011a4: ld	s2,64(sp)
    .half 0x6125  # 800011a6: addi	sp,sp,96
    .half 0x4581  # 800011a8: li	a1,0
    .half 0x4601  # 800011aa: li	a2,0
    .half 0x4681  # 800011ac: li	a3,0
    .half 0x4701  # 800011ae: li	a4,0
    .half 0x4781  # 800011b0: li	a5,0
    .half 0x4801  # 800011b2: li	a6,0
    .half 0x4881  # 800011b4: li	a7,0
    .half 0x8082  # 800011b6: ret
    .half 0xcf11  # 800011b8: beqz	a4,0x800011d4
    .half 0xc58d  # 800011ba: beqz	a1,0x800011e4
    .half 0x377d  # 800011bc: addiw	a4,a4,-1
    .half 0x4781  # 800011be: li	a5,0
    .word 0xf34b7be3  # 800011c0: bgeu	s6,s4,0x800010f6
    .word 0x000c0563  # 800011c4: beqz	s8,0x800011ce
    .half 0x4c09  # 800011c8: li	s8,2
    .half 0x4781  # 800011ca: li	a5,0
    .half 0xb72d  # 800011cc: j	0x800010f6
    .word 0x416a07bb  # 800011ce: subw	a5,s4,s6
    .half 0xb715  # 800011d2: j	0x800010f6
    .half 0x4781  # 800011d4: li	a5,0
    .word 0xf34b70e3  # 800011d6: bgeu	s6,s4,0x800010f6
    .word 0xfe0c0ae3  # 800011da: beqz	s8,0x800011ce
    .half 0x4781  # 800011de: li	a5,0
    .half 0x4c09  # 800011e0: li	s8,2
    .half 0xbf11  # 800011e2: j	0x800010f6
    .word 0xff4b6be3  # 800011e4: bltu	s6,s4,0x800011da
    .half 0x4781  # 800011e8: li	a5,0
    .half 0xb731  # 800011ea: j	0x800010f6
    .word 0xf20607d3  # 800011ec: fmv.d.x	fa5,a2
    .word 0x22f79553  # 800011f0: fneg.d	fa0,fa5
    .half 0xbd6d  # 800011f4: j	0x800010ae
    .word 0x22a51553  # 800011f6: fneg.d	fa0,fa0
    .half 0xbf39  # 800011fa: j	0x80001118
    .half 0x88c2  # 800011fc: mv	a7,a6
    .word 0xa2a52853  # 800011fe: feq.d	a6,fa0,fa0
    .word 0x14080863  # 80001202: beqz	a6,0x80001352
    .half 0x7139  # 80001206: addi	sp,sp,-64
    .half 0xf426  # 80001208: sd	s1,40(sp)
    .word 0x00001497  # 8000120a: auipc	s1,0x1
    .word 0x12e4b787  # 8000120e: fld	fa5,302(s1) # 0x80002338
    .half 0xfc06  # 80001212: sd	ra,56(sp)
    .word 0xa2f51853  # 80001214: flt.d	a6,fa0,fa5
    .word 0x20081863  # 80001218: bnez	a6,0x80001428
    .half 0xf822  # 8000121c: sd	s0,48(sp)
    .half 0x8436  # 8000121e: mv	s0,a3
    .word 0x00001697  # 80001220: auipc	a3,0x1
    .word 0x1106b787  # 80001224: fld	fa5,272(a3) # 0x80002330
    .half 0x8faa  # 80001228: mv	t6,a0
    .half 0x82ae  # 8000122a: mv	t0,a1
    .word 0xa2a796d3  # 8000122c: flt.d	a3,fa5,fa0
    .half 0x83b2  # 80001230: mv	t2,a2
    .half 0xeee5  # 80001232: bnez	a3,0x8000132a
    .word 0x00001697  # 80001234: auipc	a3,0x1
    .word 0x1846b787  # 80001238: fld	fa5,388(a3) # 0x800023b8
    .word 0xa2a796d3  # 8000123c: flt.d	a3,fa5,fa0
    .word 0x1c069a63  # 80001240: bnez	a3,0x80001414
    .word 0x00001697  # 80001244: auipc	a3,0x1
    .word 0x17c6b787  # 80001248: fld	fa5,380(a3) # 0x800023c0
    .word 0xa2f516d3  # 8000124c: flt.d	a3,fa0,fa5
    .word 0x1c069263  # 80001250: bnez	a3,0x80001414
    .word 0xf20007d3  # 80001254: fmv.d.x	fa5,zero
    .half 0x4581  # 80001258: li	a1,0
    .word 0xa2f516d3  # 8000125a: flt.d	a3,fa0,fa5
    .word 0x1a069763  # 8000125e: bnez	a3,0x8000140c
    .word 0x4008f693  # 80001262: andi	a3,a7,1024
    .half 0xe291  # 80001266: bnez	a3,0x8000126a
    .half 0x4719  # 80001268: li	a4,6
    .half 0x4301  # 8000126a: li	t1,0
    .half 0x868a  # 8000126c: mv	a3,sp
    .half 0x4525  # 8000126e: li	a0,9
    .word 0x03000e13  # 80001270: li	t3,48
    .word 0x02000813  # 80001274: li	a6,32
    .word 0x00e57a63  # 80001278: bgeu	a0,a4,0x8000128c
    .half 0x0305  # 8000127c: addi	t1,t1,1
    .word 0x00668633  # 8000127e: add	a2,a3,t1
    .word 0xffc60fa3  # 80001282: sb	t3,-1(a2)
    .half 0x377d  # 80001286: addiw	a4,a4,-1
    .word 0xff0318e3  # 80001288: bne	t1,a6,0x80001278
    .word 0xc2051853  # 8000128c: fcvt.w.d	a6,fa0,rtz
    .word 0x00001617  # 80001290: auipc	a2,0x1
    .word 0x05060613  # 80001294: addi	a2,a2,80 # 0x800022e0
    .word 0x20c7663b  # 80001298: .insn	4, 0x20c7663b
    .word 0xd20807d3  # 8000129c: fcvt.d.w	fa5,a6
    .half 0x2214  # 800012a0: fld	fa3,0(a2)
    .word 0x00001617  # 800012a2: auipc	a2,0x1
    .word 0x0c663707  # 800012a6: fld	fa4,198(a2) # 0x80002368
    .word 0x0af577d3  # 800012aa: fsub.d	fa5,fa0,fa5
    .word 0x00080f1b  # 800012ae: sext.w	t5,a6
    .word 0x12d7f7d3  # 800012b2: fmul.d	fa5,fa5,fa3
    .word 0xc2379553  # 800012b6: fcvt.lu.d	a0,fa5,rtz
    .word 0xd2357653  # 800012ba: fcvt.d.lu	fa2,a0
    .word 0x0ac7f7d3  # 800012be: fsub.d	fa5,fa5,fa2
    .word 0xa2f71653  # 800012c2: flt.d	a2,fa4,fa5
    .half 0xce51  # 800012c6: beqz	a2,0x80001362
    .half 0x0505  # 800012c8: addi	a0,a0,1
    .word 0xd23577d3  # 800012ca: fcvt.d.lu	fa5,a0
    .word 0xa2f68653  # 800012ce: fle.d	a2,fa3,fa5
    .half 0xc601  # 800012d2: beqz	a2,0x800012da
    .word 0x00180f1b  # 800012d4: addiw	t5,a6,1
    .half 0x4501  # 800012d8: li	a0,0
    .half 0xcb59  # 800012da: beqz	a4,0x80001370
    .word 0xccccd637  # 800012dc: lui	a2,0xccccd
    .word 0xccd60613  # 800012e0: addi	a2,a2,-819 # 0xffffffffcccccccd
    .word 0x02061493  # 800012e4: slli	s1,a2,0x20
    .word 0xfe070e9b  # 800012e8: addiw	t4,a4,-32
    .half 0xf04a  # 800012ec: sd	s2,32(sp)
    .half 0x94b2  # 800012ee: add	s1,s1,a2
    .word 0x006e8ebb  # 800012f0: addw	t4,t4,t1
    .half 0x4925  # 800012f4: li	s2,9
    .half 0xa00d  # 800012f6: j	0x80001318
    .word 0x02953633  # 800012f8: mulhu	a2,a0,s1
    .half 0x377d  # 800012fc: addiw	a4,a4,-1
    .half 0x820d  # 800012fe: srli	a2,a2,0x3
    .word 0x20c64e33  # 80001300: .insn	4, 0x20c64e33
    .half 0x0e06  # 80001304: slli	t3,t3,0x1
    .word 0x41c50e33  # 80001306: sub	t3,a0,t3
    .word 0x030e0e1b  # 8000130a: addiw	t3,t3,48
    .word 0xffc80fa3  # 8000130e: sb	t3,-1(a6)
    .word 0x18a97363  # 80001312: bgeu	s2,a0,0x80001498
    .half 0x8532  # 80001316: mv	a0,a2
    .half 0x0305  # 80001318: addi	t1,t1,1
    .word 0x00668833  # 8000131a: add	a6,a3,t1
    .word 0xfdd71de3  # 8000131e: bne	a4,t4,0x800012f8
    .half 0x7902  # 80001322: ld	s2,32(sp)
    .word 0x02000313  # 80001324: li	t1,32
    .half 0xa8b1  # 80001328: j	0x80001384
    .word 0x0048f713  # 8000132a: andi	a4,a7,4
    .half 0xeb69  # 8000132e: bnez	a4,0x80001400
    .word 0x00001717  # 80001330: auipc	a4,0x1
    .word 0xdd070713  # 80001334: addi	a4,a4,-560 # 0x80002100
    .half 0x468d  # 80001338: li	a3,3
    .half 0x883e  # 8000133a: mv	a6,a5
    .half 0x87b6  # 8000133c: mv	a5,a3
    .half 0x86a2  # 8000133e: mv	a3,s0
    .half 0x7442  # 80001340: ld	s0,48(sp)
    .half 0x70e2  # 80001342: ld	ra,56(sp)
    .half 0x74a2  # 80001344: ld	s1,40(sp)
    .half 0x861e  # 80001346: mv	a2,t2
    .half 0x8596  # 80001348: mv	a1,t0
    .half 0x857e  # 8000134a: mv	a0,t6
    .half 0x6121  # 8000134c: addi	sp,sp,64
    .word 0xf12ff06f  # 8000134e: j	0x80000a60
    .half 0x883e  # 80001352: mv	a6,a5
    .word 0x00001717  # 80001354: auipc	a4,0x1
    .word 0xdb470713  # 80001358: addi	a4,a4,-588 # 0x80002108
    .half 0x478d  # 8000135c: li	a5,3
    .word 0xf02ff06f  # 8000135e: j	0x80000a60
    .word 0xa2e79653  # 80001362: flt.d	a2,fa5,fa4
    .half 0xfa35  # 80001366: bnez	a2,0x800012da
    .word 0x1a051563  # 80001368: bnez	a0,0x80001512
    .half 0x0505  # 8000136c: addi	a0,a0,1
    .half 0xf73d  # 8000136e: bnez	a4,0x800012dc
    .word 0xd20f07d3  # 80001370: fcvt.d.w	fa5,t5
    .word 0x0af57553  # 80001374: fsub.d	fa0,fa0,fa5
    .word 0xa2e51753  # 80001378: flt.d	a4,fa0,fa4
    .half 0xe701  # 8000137c: bnez	a4,0x80001384
    .half 0x2f05  # 8000137e: addiw	t5,t5,1
    .word 0xffef7f13  # 80001380: andi	t5,t5,-2
    .word 0x66666537  # 80001384: lui	a0,0x66666
    .word 0x66750513  # 80001388: addi	a0,a0,1639 # 0x66666667
    .word 0x02000813  # 8000138c: li	a6,32
    .half 0xa80d  # 80001390: j	0x800013c2
    .word 0x02af0eb3  # 80001392: mul	t4,t5,a0
    .half 0x0305  # 80001396: addi	t1,t1,1
    .word 0x00668633  # 80001398: add	a2,a3,t1
    .word 0x422ede93  # 8000139c: srai	t4,t4,0x22
    .word 0x40ee8ebb  # 800013a0: subw	t4,t4,a4
    .word 0x002e9e1b  # 800013a4: slliw	t3,t4,0x2
    .word 0x01de0e3b  # 800013a8: addw	t3,t3,t4
    .word 0x001e1e1b  # 800013ac: slliw	t3,t3,0x1
    .word 0x41cf0e3b  # 800013b0: subw	t3,t5,t3
    .word 0x030e0e1b  # 800013b4: addiw	t3,t3,48
    .word 0xffc60fa3  # 800013b8: sb	t3,-1(a2)
    .half 0x8f76  # 800013bc: mv	t5,t4
    .word 0x080e8063  # 800013be: beqz	t4,0x8000143e
    .word 0x41ff571b  # 800013c2: sraiw	a4,t5,0x1f
    .word 0xfd0316e3  # 800013c6: bne	t1,a6,0x80001392
    .word 0x0038f713  # 800013ca: andi	a4,a7,3
    .half 0x4605  # 800013ce: li	a2,1
    .word 0x08c71863  # 800013d0: bne	a4,a2,0x80001460
    .half 0xc7d1  # 800013d4: beqz	a5,0x80001460
    .word 0x0e058b63  # 800013d6: beqz	a1,0x800014cc
    .half 0x37fd  # 800013da: addiw	a5,a5,-1
    .word 0x08f37263  # 800013dc: bgeu	t1,a5,0x80001460
    .word 0x02000613  # 800013e0: li	a2,32
    .word 0x03000813  # 800013e4: li	a6,48
    .word 0x0807853b  # 800013e8: .insn	4, 0x0807853b
    .word 0x06c30a63  # 800013ec: beq	t1,a2,0x80001460
    .half 0x0305  # 800013f0: addi	t1,t1,1
    .word 0x00668733  # 800013f2: add	a4,a3,t1
    .word 0xff070fa3  # 800013f6: sb	a6,-1(a4)
    .word 0xfea369e3  # 800013fa: bltu	t1,a0,0x800013ec
    .half 0xa0a9  # 800013fe: j	0x80001448
    .word 0x00001717  # 80001400: auipc	a4,0x1
    .word 0xcf870713  # 80001404: addi	a4,a4,-776 # 0x800020f8
    .half 0x4691  # 80001408: li	a3,4
    .half 0xbf05  # 8000140a: j	0x8000133a
    .word 0x0aa7f553  # 8000140c: fsub.d	fa0,fa5,fa0
    .half 0x4585  # 80001410: li	a1,1
    .half 0xbd81  # 80001412: j	0x80001262
    .half 0x86a2  # 80001414: mv	a3,s0
    .half 0x7442  # 80001416: ld	s0,48(sp)
    .half 0x70e2  # 80001418: ld	ra,56(sp)
    .half 0x74a2  # 8000141a: ld	s1,40(sp)
    .half 0x8846  # 8000141c: mv	a6,a7
    .half 0x861e  # 8000141e: mv	a2,t2
    .half 0x8596  # 80001420: mv	a1,t0
    .half 0x857e  # 80001422: mv	a0,t6
    .half 0x6121  # 80001424: addi	sp,sp,64
    .half 0xbc65  # 80001426: j	0x80000ede
    .half 0x70e2  # 80001428: ld	ra,56(sp)
    .half 0x74a2  # 8000142a: ld	s1,40(sp)
    .half 0x883e  # 8000142c: mv	a6,a5
    .half 0x4791  # 8000142e: li	a5,4
    .word 0x00001717  # 80001430: auipc	a4,0x1
    .word 0xce070713  # 80001434: addi	a4,a4,-800 # 0x80002110
    .half 0x6121  # 80001438: addi	sp,sp,64
    .word 0xe26ff06f  # 8000143a: j	0x80000a60
    .word 0x0038f713  # 8000143e: andi	a4,a7,3
    .half 0x4605  # 80001442: li	a2,1
    .word 0x0ec70263  # 80001444: beq	a4,a2,0x80001528
    .word 0x02000713  # 80001448: li	a4,32
    .word 0x00e30a63  # 8000144c: beq	t1,a4,0x80001460
    .half 0xc9d1  # 80001450: beqz	a1,0x800014e4
    .word 0x00230733  # 80001452: add	a4,t1,sp
    .word 0x02d00613  # 80001456: li	a2,45
    .word 0x00c70023  # 8000145a: sb	a2,0(a4)
    .half 0x0305  # 8000145e: addi	t1,t1,1
    .half 0x883e  # 80001460: mv	a6,a5
    .half 0x8736  # 80001462: mv	a4,a3
    .half 0x879a  # 80001464: mv	a5,t1
    .half 0x86a2  # 80001466: mv	a3,s0
    .half 0x861e  # 80001468: mv	a2,t2
    .half 0x8596  # 8000146a: mv	a1,t0
    .half 0x857e  # 8000146c: mv	a0,t6
    .word 0xdf2ff0ef  # 8000146e: jal	0x80000a60
    .half 0x70e2  # 80001472: ld	ra,56(sp)
    .half 0x7442  # 80001474: ld	s0,48(sp)
    .half 0x74a2  # 80001476: ld	s1,40(sp)
    .half 0x6121  # 80001478: addi	sp,sp,64
    .half 0x4281  # 8000147a: li	t0,0
    .half 0x4301  # 8000147c: li	t1,0
    .half 0x4381  # 8000147e: li	t2,0
    .half 0x4581  # 80001480: li	a1,0
    .half 0x4601  # 80001482: li	a2,0
    .half 0x4681  # 80001484: li	a3,0
    .half 0x4701  # 80001486: li	a4,0
    .half 0x4781  # 80001488: li	a5,0
    .half 0x4801  # 8000148a: li	a6,0
    .half 0x4881  # 8000148c: li	a7,0
    .half 0x4e01  # 8000148e: li	t3,0
    .half 0x4e81  # 80001490: li	t4,0
    .half 0x4f01  # 80001492: li	t5,0
    .half 0x4f81  # 80001494: li	t6,0
    .half 0x8082  # 80001496: ret
    .word 0x02000613  # 80001498: li	a2,32
    .word 0xe8c303e3  # 8000149c: beq	t1,a2,0x80001322
    .word 0x08670e3b  # 800014a0: .insn	4, 0x08670e3b
    .word 0x03000513  # 800014a4: li	a0,48
    .word 0x01c30a63  # 800014a8: beq	t1,t3,0x800014bc
    .half 0x0305  # 800014ac: addi	t1,t1,1
    .word 0x00668733  # 800014ae: add	a4,a3,t1
    .word 0xfea70fa3  # 800014b2: sb	a0,-1(a4)
    .word 0xfec319e3  # 800014b6: bne	t1,a2,0x800014a8
    .half 0xb5a5  # 800014ba: j	0x80001322
    .half 0x9e0a  # 800014bc: add	t3,t3,sp
    .word 0x02e00713  # 800014be: li	a4,46
    .word 0x00ee0023  # 800014c2: sb	a4,0(t3)
    .half 0x7902  # 800014c6: ld	s2,32(sp)
    .half 0x0305  # 800014c8: addi	t1,t1,1
    .half 0xbd6d  # 800014ca: j	0x80001384
    .word 0x00c8f713  # 800014cc: andi	a4,a7,12
    .half 0xc739  # 800014d0: beqz	a4,0x8000151e
    .half 0x37fd  # 800014d2: addiw	a5,a5,-1
    .word 0x0807873b  # 800014d4: .insn	4, 0x0807873b
    .word 0xf0e364e3  # 800014d8: bltu	t1,a4,0x800013e0
    .word 0x02000713  # 800014dc: li	a4,32
    .word 0xf8e300e3  # 800014e0: beq	t1,a4,0x80001460
    .word 0x0048f713  # 800014e4: andi	a4,a7,4
    .half 0xcb09  # 800014e8: beqz	a4,0x800014fa
    .word 0x00230733  # 800014ea: add	a4,t1,sp
    .word 0x02b00613  # 800014ee: li	a2,43
    .word 0x00c70023  # 800014f2: sb	a2,0(a4)
    .half 0x0305  # 800014f6: addi	t1,t1,1
    .half 0xb7a5  # 800014f8: j	0x80001460
    .word 0x0088f713  # 800014fa: andi	a4,a7,8
    .half 0xd32d  # 800014fe: beqz	a4,0x80001460
    .word 0x02000613  # 80001500: li	a2,32
    .word 0x00c30733  # 80001504: add	a4,t1,a2
    .half 0x970a  # 80001508: add	a4,a4,sp
    .word 0xfec70023  # 8000150a: sb	a2,-32(a4)
    .half 0x0305  # 8000150e: addi	t1,t1,1
    .half 0xbf81  # 80001510: j	0x80001460
    .word 0x00157613  # 80001512: andi	a2,a0,1
    .word 0xdc0602e3  # 80001516: beqz	a2,0x800012da
    .half 0x0505  # 8000151a: addi	a0,a0,1
    .half 0xbd89  # 8000151c: j	0x8000136e
    .word 0x0807873b  # 8000151e: .insn	4, 0x0807873b
    .word 0xeae36fe3  # 80001522: bltu	t1,a4,0x800013e0
    .half 0xbf2d  # 80001526: j	0x80001460
    .half 0xd385  # 80001528: beqz	a5,0x80001448
    .half 0xd1cd  # 8000152a: beqz	a1,0x800014cc
    .half 0x37fd  # 8000152c: addiw	a5,a5,-1
    .word 0x0807873b  # 8000152e: .insn	4, 0x0807873b
    .word 0xeae367e3  # 80001532: bltu	t1,a4,0x800013e0
    .word 0xf1031ee3  # 80001536: bne	t1,a6,0x80001452
    .half 0xb71d  # 8000153a: j	0x80001460
    .half 0xe119  # 8000153c: bnez	a0,0x80001542
    .half 0x4501  # 8000153e: li	a0,0
    .half 0x8082  # 80001540: ret
    .word 0xc9aff06f  # 80001542: j	0x800009dc
    .half 0x7171  # 80001546: addi	sp,sp,-176
    .half 0xe94a  # 80001548: sd	s2,144(sp)
    .half 0xe54e  # 8000154a: sd	s3,136(sp)
    .half 0xe152  # 8000154c: sd	s4,128(sp)
    .half 0xf4de  # 8000154e: sd	s7,104(sp)
    .half 0xece6  # 80001550: sd	s9,88(sp)
    .half 0xf506  # 80001552: sd	ra,168(sp)
    .half 0xf122  # 80001554: sd	s0,160(sp)
    .half 0xe8ea  # 80001556: sd	s10,80(sp)
    .half 0x89ae  # 80001558: mv	s3,a1
    .half 0x8932  # 8000155a: mv	s2,a2
    .half 0x8cb6  # 8000155c: mv	s9,a3
    .half 0x8bba  # 8000155e: mv	s7,a4
    .half 0x8a2a  # 80001560: mv	s4,a0
    .word 0x38058863  # 80001562: beqz	a1,0x800018f2
    .word 0x000cc503  # 80001566: lbu	a0,0(s9)
    .half 0x4d01  # 8000156a: li	s10,0
    .word 0x38050c63  # 8000156c: beqz	a0,0x80001904
    .half 0xed26  # 80001570: sd	s1,152(sp)
    .half 0xfcd6  # 80001572: sd	s5,120(sp)
    .half 0xf8da  # 80001574: sd	s6,112(sp)
    .half 0xe4ee  # 80001576: sd	s11,72(sp)
    .word 0x02500b13  # 80001578: li	s6,37
    .half 0x44c1  # 8000157c: li	s1,16
    .word 0x00001d97  # 8000157e: auipc	s11,0x1
    .word 0xbc6d8d93  # 80001582: addi	s11,s11,-1082 # 0x80002144
    .half 0x4aa5  # 80001586: li	s5,9
    .half 0xa811  # 80001588: j	0x8000159c
    .half 0x866a  # 8000158a: mv	a2,s10
    .half 0x86ca  # 8000158c: mv	a3,s2
    .half 0x85ce  # 8000158e: mv	a1,s3
    .half 0x0d05  # 80001590: addi	s10,s10,1
    .half 0x9a02  # 80001592: jalr	s4
    .word 0x000cc503  # 80001594: lbu	a0,0(s9)
    .word 0x12050a63  # 80001598: beqz	a0,0x800016cc
    .half 0x0c85  # 8000159c: addi	s9,s9,1
    .word 0xff6516e3  # 8000159e: bne	a0,s6,0x8000158a
    .half 0x4401  # 800015a2: li	s0,0
    .word 0x000cc503  # 800015a4: lbu	a0,0(s9)
    .word 0x001c8693  # 800015a8: addi	a3,s9,1
    .word 0xfe05079b  # 800015ac: addiw	a5,a0,-32
    .word 0x0ff7f793  # 800015b0: zext.b	a5,a5
    .word 0x00f4e763  # 800015b4: bltu	s1,a5,0x800015c2
    .word 0x21b7c7b3  # 800015b8: .insn	4, 0x21b7c7b3
    .half 0x439c  # 800015bc: lw	a5,0(a5)
    .half 0x97ee  # 800015be: add	a5,a5,s11
    .half 0x8782  # 800015c0: jr	a5
    .word 0xfd05079b  # 800015c2: addiw	a5,a0,-48
    .word 0x0ff7f793  # 800015c6: zext.b	a5,a5
    .word 0x0afaf563  # 800015ca: bgeu	s5,a5,0x80001674
    .word 0x02a00713  # 800015ce: li	a4,42
    .half 0x4781  # 800015d2: li	a5,0
    .word 0x18e50463  # 800015d4: beq	a0,a4,0x8000175c
    .word 0x02e00713  # 800015d8: li	a4,46
    .half 0x4881  # 800015dc: li	a7,0
    .word 0x0ce50363  # 800015de: beq	a0,a4,0x800016a4
    .word 0xf985071b  # 800015e2: addiw	a4,a0,-104
    .word 0x0ff77713  # 800015e6: zext.b	a4,a4
    .half 0x4649  # 800015ea: li	a2,18
    .word 0x04e66a63  # 800015ec: bltu	a2,a4,0x80001640
    .word 0x00001617  # 800015f0: auipc	a2,0x1
    .word 0xb9860613  # 800015f4: addi	a2,a2,-1128 # 0x80002188
    .word 0x20c74733  # 800015f8: .insn	4, 0x20c74733
    .half 0x4318  # 800015fc: lw	a4,0(a4)
    .half 0x9732  # 800015fe: add	a4,a4,a2
    .half 0x8702  # 80001600: jr	a4
    .word 0x00146413  # 80001602: ori	s0,s0,1
    .half 0x2401  # 80001606: sext.w	s0,s0
    .half 0x8cb6  # 80001608: mv	s9,a3
    .half 0xbf69  # 8000160a: j	0x800015a4
    .word 0x00246413  # 8000160c: ori	s0,s0,2
    .half 0x2401  # 80001610: sext.w	s0,s0
    .half 0x8cb6  # 80001612: mv	s9,a3
    .half 0xbf41  # 80001614: j	0x800015a4
    .word 0x00446413  # 80001616: ori	s0,s0,4
    .half 0x2401  # 8000161a: sext.w	s0,s0
    .half 0x8cb6  # 8000161c: mv	s9,a3
    .half 0xb759  # 8000161e: j	0x800015a4
    .word 0x01046413  # 80001620: ori	s0,s0,16
    .half 0x2401  # 80001624: sext.w	s0,s0
    .half 0x8cb6  # 80001626: mv	s9,a3
    .half 0xbfb5  # 80001628: j	0x800015a4
    .word 0x00846413  # 8000162a: ori	s0,s0,8
    .half 0x2401  # 8000162e: sext.w	s0,s0
    .half 0x8cb6  # 80001630: mv	s9,a3
    .half 0xbf8d  # 80001632: j	0x800015a4
    .word 0x001cc503  # 80001634: lbu	a0,1(s9)
    .word 0x10046413  # 80001638: ori	s0,s0,256
    .half 0x2401  # 8000163c: sext.w	s0,s0
    .half 0x0685  # 8000163e: addi	a3,a3,1
    .word 0x06700713  # 80001640: li	a4,103
    .half 0x8cb6  # 80001644: mv	s9,a3
    .word 0x0ca76563  # 80001646: bltu	a4,a0,0x80001710
    .word 0x02400713  # 8000164a: li	a4,36
    .word 0xf2a77ee3  # 8000164e: bgeu	a4,a0,0x8000158a
    .word 0xfdb5071b  # 80001652: addiw	a4,a0,-37
    .word 0x0ff77713  # 80001656: zext.b	a4,a4
    .word 0x04200693  # 8000165a: li	a3,66
    .word 0xf2e6e6e3  # 8000165e: bltu	a3,a4,0x8000158a
    .word 0x00001697  # 80001662: auipc	a3,0x1
    .word 0xb7268693  # 80001666: addi	a3,a3,-1166 # 0x800021d4
    .word 0x20d74733  # 8000166a: .insn	4, 0x20d74733
    .half 0x4318  # 8000166e: lw	a4,0(a4)
    .half 0x9736  # 80001670: add	a4,a4,a3
    .half 0x8702  # 80001672: jr	a4
    .half 0x4781  # 80001674: li	a5,0
    .word 0x0027971b  # 80001676: slliw	a4,a5,0x2
    .half 0x9f3d  # 8000167a: addw	a4,a4,a5
    .word 0x0017171b  # 8000167c: slliw	a4,a4,0x1
    .half 0x9f29  # 80001680: addw	a4,a4,a0
    .word 0x0006c503  # 80001682: lbu	a0,0(a3)
    .word 0xfd07079b  # 80001686: addiw	a5,a4,-48
    .half 0x8cb6  # 8000168a: mv	s9,a3
    .word 0xfd05071b  # 8000168c: addiw	a4,a0,-48
    .word 0x0ff77713  # 80001690: zext.b	a4,a4
    .half 0x0685  # 80001694: addi	a3,a3,1
    .word 0xfeeaf0e3  # 80001696: bgeu	s5,a4,0x80001676
    .word 0x02e00713  # 8000169a: li	a4,46
    .half 0x4881  # 8000169e: li	a7,0
    .word 0xf4e511e3  # 800016a0: bne	a0,a4,0x800015e2
    .word 0x001cc503  # 800016a4: lbu	a0,1(s9)
    .word 0x40046413  # 800016a8: ori	s0,s0,1024
    .half 0x4725  # 800016ac: li	a4,9
    .word 0xfd05059b  # 800016ae: addiw	a1,a0,-48
    .word 0x0ff5f593  # 800016b2: zext.b	a1,a1
    .half 0x2401  # 800016b6: sext.w	s0,s0
    .half 0x8636  # 800016b8: mv	a2,a3
    .word 0x24b77963  # 800016ba: bgeu	a4,a1,0x8000190c
    .word 0x02a00713  # 800016be: li	a4,42
    .word 0x28e50b63  # 800016c2: beq	a0,a4,0x80001958
    .half 0x8cb6  # 800016c6: mv	s9,a3
    .half 0x0685  # 800016c8: addi	a3,a3,1
    .half 0xbf21  # 800016ca: j	0x800015e2
    .half 0x64ea  # 800016cc: ld	s1,152(sp)
    .half 0x7ae6  # 800016ce: ld	s5,120(sp)
    .half 0x7b46  # 800016d0: ld	s6,112(sp)
    .half 0x6da6  # 800016d2: ld	s11,72(sp)
    .word 0x000d041b  # 800016d4: sext.w	s0,s10
    .word 0x012d6463  # 800016d8: bltu	s10,s2,0x800016e0
    .word 0xfff90d13  # 800016dc: addi	s10,s2,-1
    .half 0x86ca  # 800016e0: mv	a3,s2
    .half 0x866a  # 800016e2: mv	a2,s10
    .half 0x85ce  # 800016e4: mv	a1,s3
    .half 0x4501  # 800016e6: li	a0,0
    .half 0x9a02  # 800016e8: jalr	s4
    .half 0x70aa  # 800016ea: ld	ra,168(sp)
    .half 0x8522  # 800016ec: mv	a0,s0
    .half 0x740a  # 800016ee: ld	s0,160(sp)
    .half 0x694a  # 800016f0: ld	s2,144(sp)
    .half 0x69aa  # 800016f2: ld	s3,136(sp)
    .half 0x6a0a  # 800016f4: ld	s4,128(sp)
    .half 0x7ba6  # 800016f6: ld	s7,104(sp)
    .half 0x6ce6  # 800016f8: ld	s9,88(sp)
    .half 0x6d46  # 800016fa: ld	s10,80(sp)
    .half 0x614d  # 800016fc: addi	sp,sp,176
    .half 0x4581  # 800016fe: li	a1,0
    .half 0x4601  # 80001700: li	a2,0
    .half 0x4681  # 80001702: li	a3,0
    .half 0x4701  # 80001704: li	a4,0
    .half 0x4781  # 80001706: li	a5,0
    .half 0x4801  # 80001708: li	a6,0
    .half 0x4881  # 8000170a: li	a7,0
    .half 0x4e01  # 8000170c: li	t3,0
    .half 0x8082  # 8000170e: ret
    .word 0xf975071b  # 80001710: addiw	a4,a0,-105
    .word 0x0ff77713  # 80001714: zext.b	a4,a4
    .half 0x46bd  # 80001718: li	a3,15
    .word 0xe6e6e8e3  # 8000171a: bltu	a3,a4,0x8000158a
    .half 0x66a5  # 8000171e: lui	a3,0x9
    .word 0x04168693  # 80001720: addi	a3,a3,65 # 0x9041
    .word 0x48e6d6b3  # 80001724: .insn	4, 0x48e6d6b3
    .word 0x20069963  # 80001728: bnez	a3,0x8000193a
    .half 0x46a9  # 8000172c: li	a3,10
    .word 0x04d70163  # 8000172e: beq	a4,a3,0x80001770
    .half 0x479d  # 80001732: li	a5,7
    .word 0xe4f71be3  # 80001734: bne	a4,a5,0x8000158a
    .word 0x000bb703  # 80001738: ld	a4,0(s7)
    .word 0x02146793  # 8000173c: ori	a5,s0,33
    .half 0x2781  # 80001740: sext.w	a5,a5
    .half 0x4841  # 80001742: li	a6,16
    .half 0x866a  # 80001744: mv	a2,s10
    .half 0xe43e  # 80001746: sd	a5,8(sp)
    .half 0xe042  # 80001748: sd	a6,0(sp)
    .half 0x4781  # 8000174a: li	a5,0
    .half 0x86ca  # 8000174c: mv	a3,s2
    .half 0x85ce  # 8000174e: mv	a1,s3
    .half 0x8552  # 80001750: mv	a0,s4
    .word 0xbdcff0ef  # 80001752: jal	0x80000b2e
    .half 0x0ba1  # 80001756: addi	s7,s7,8
    .half 0x8d2a  # 80001758: mv	s10,a0
    .half 0xbd2d  # 8000175a: j	0x80001594
    .word 0x000ba783  # 8000175c: lw	a5,0(s7)
    .half 0x0ba1  # 80001760: addi	s7,s7,8
    .word 0x0807cd63  # 80001762: bltz	a5,0x800017fc
    .word 0x001cc503  # 80001766: lbu	a0,1(s9)
    .half 0x8cb6  # 8000176a: mv	s9,a3
    .half 0x0685  # 8000176c: addi	a3,a3,1
    .half 0xb5ad  # 8000176e: j	0x800015d8
    .word 0x008b8713  # 80001770: addi	a4,s7,8
    .half 0xfc3a  # 80001774: sd	a4,56(sp)
    .word 0x000bb703  # 80001776: ld	a4,0(s7)
    .half 0xf0e2  # 8000177a: sd	s8,96(sp)
    .half 0x5bfd  # 8000177c: li	s7,-1
    .half 0xf43a  # 8000177e: sd	a4,40(sp)
    .word 0x00088463  # 80001780: beqz	a7,0x80001788
    .word 0x08088bbb  # 80001784: .insn	4, 0x08088bbb
    .half 0x7722  # 80001788: ld	a4,40(sp)
    .word 0x00074503  # 8000178a: lbu	a0,0(a4)
    .half 0x9bba  # 8000178e: add	s7,s7,a4
    .word 0x3e050463  # 80001790: beqz	a0,0x80001b78
    .word 0x2aeb8e63  # 80001794: beq	s7,a4,0x80001a50
    .word 0x00174683  # 80001798: lbu	a3,1(a4)
    .half 0x0705  # 8000179c: addi	a4,a4,1
    .half 0xfafd  # 8000179e: bnez	a3,0x80001794
    .half 0x76a2  # 800017a0: ld	a3,40(sp)
    .half 0x9f15  # 800017a2: subw	a4,a4,a3
    .half 0xf83a  # 800017a4: sd	a4,48(sp)
    .word 0x40047b93  # 800017a6: andi	s7,s0,1024
    .word 0x000b8763  # 800017aa: beqz	s7,0x800017b8
    .half 0x7742  # 800017ae: ld	a4,48(sp)
    .word 0x0ae8d733  # 800017b0: .insn	4, 0x0ae8d733
    .half 0x2701  # 800017b4: sext.w	a4,a4
    .half 0xf83a  # 800017b6: sd	a4,48(sp)
    .half 0x8809  # 800017b8: andi	s0,s0,2
    .word 0x2e040e63  # 800017ba: beqz	s0,0x80001ab6
    .half 0x4409  # 800017be: li	s0,2
    .half 0x8c6a  # 800017c0: mv	s8,s10
    .word 0x000b8763  # 800017c2: beqz	s7,0x800017d0
    .word 0xfff8871b  # 800017c6: addiw	a4,a7,-1
    .word 0x02088363  # 800017ca: beqz	a7,0x800017f0
    .half 0x88ba  # 800017ce: mv	a7,a4
    .half 0xf046  # 800017d0: sd	a7,32(sp)
    .half 0xec3e  # 800017d2: sd	a5,24(sp)
    .half 0x8662  # 800017d4: mv	a2,s8
    .half 0x86ca  # 800017d6: mv	a3,s2
    .half 0x85ce  # 800017d8: mv	a1,s3
    .half 0x9a02  # 800017da: jalr	s4
    .half 0x77a2  # 800017dc: ld	a5,40(sp)
    .half 0x0c05  # 800017de: addi	s8,s8,1
    .word 0x41ac0733  # 800017e0: sub	a4,s8,s10
    .half 0x973e  # 800017e4: add	a4,a4,a5
    .word 0x00074503  # 800017e6: lbu	a0,0(a4)
    .half 0x67e2  # 800017ea: ld	a5,24(sp)
    .half 0x7882  # 800017ec: ld	a7,32(sp)
    .half 0xf971  # 800017ee: bnez	a0,0x800017c2
    .word 0x30041963  # 800017f0: bnez	s0,0x80001b02
    .half 0x8d62  # 800017f4: mv	s10,s8
    .half 0x7be2  # 800017f6: ld	s7,56(sp)
    .half 0x7c06  # 800017f8: ld	s8,96(sp)
    .half 0xbb69  # 800017fa: j	0x80001594
    .word 0x00246413  # 800017fc: ori	s0,s0,2
    .word 0x001cc503  # 80001800: lbu	a0,1(s9)
    .half 0x2401  # 80001804: sext.w	s0,s0
    .half 0x8cb6  # 80001806: mv	s9,a3
    .word 0x40f007bb  # 80001808: negw	a5,a5
    .half 0x0685  # 8000180c: addi	a3,a3,1
    .half 0xb3e9  # 8000180e: j	0x800015d8
    .word 0x001cc503  # 80001810: lbu	a0,1(s9)
    .word 0x06c00713  # 80001814: li	a4,108
    .word 0xe2e510e3  # 80001818: bne	a0,a4,0x80001638
    .word 0x30046413  # 8000181c: ori	s0,s0,768
    .word 0x002cc503  # 80001820: lbu	a0,2(s9)
    .half 0x2401  # 80001824: sext.w	s0,s0
    .word 0x003c8693  # 80001826: addi	a3,s9,3
    .half 0xbd19  # 8000182a: j	0x80001640
    .word 0x001cc503  # 8000182c: lbu	a0,1(s9)
    .word 0x06800713  # 80001830: li	a4,104
    .word 0x22e50363  # 80001834: beq	a0,a4,0x80001a5a
    .word 0x08046413  # 80001838: ori	s0,s0,128
    .half 0x2401  # 8000183c: sext.w	s0,s0
    .half 0x0685  # 8000183e: addi	a3,a3,1
    .half 0xb501  # 80001840: j	0x80001640
    .word 0x06700713  # 80001842: li	a4,103
    .word 0x12e50863  # 80001846: beq	a0,a4,0x80001976
    .word 0x04700713  # 8000184a: li	a4,71
    .word 0x1ee50a63  # 8000184e: beq	a0,a4,0x80001a42
    .word 0x04500713  # 80001852: li	a4,69
    .word 0x1ee50963  # 80001856: beq	a0,a4,0x80001a48
    .word 0x000bb507  # 8000185a: fld	fa0,0(s7)
    .half 0x866a  # 8000185e: mv	a2,s10
    .half 0x8822  # 80001860: mv	a6,s0
    .half 0x8746  # 80001862: mv	a4,a7
    .half 0x86ca  # 80001864: mv	a3,s2
    .half 0x85ce  # 80001866: mv	a1,s3
    .half 0x8552  # 80001868: mv	a0,s4
    .word 0xe74ff0ef  # 8000186a: jal	0x80000ede
    .half 0x0ba1  # 8000186e: addi	s7,s7,8
    .half 0x8d2a  # 80001870: mv	s10,a0
    .half 0xb30d  # 80001872: j	0x80001594
    .word 0x04600713  # 80001874: li	a4,70
    .word 0x0ee50b63  # 80001878: beq	a0,a4,0x8000196e
    .word 0x000bb507  # 8000187c: fld	fa0,0(s7)
    .half 0x866a  # 80001880: mv	a2,s10
    .half 0x8822  # 80001882: mv	a6,s0
    .half 0x8746  # 80001884: mv	a4,a7
    .half 0x86ca  # 80001886: mv	a3,s2
    .half 0x85ce  # 80001888: mv	a1,s3
    .half 0x8552  # 8000188a: mv	a0,s4
    .word 0x971ff0ef  # 8000188c: jal	0x800011fc
    .half 0x0ba1  # 80001890: addi	s7,s7,8
    .half 0x8d2a  # 80001892: mv	s10,a0
    .half 0xb301  # 80001894: j	0x80001594
    .word 0x008b8713  # 80001896: addi	a4,s7,8
    .half 0xf0e2  # 8000189a: sd	s8,96(sp)
    .word 0x00247813  # 8000189c: andi	a6,s0,2
    .half 0xec3a  # 800018a0: sd	a4,24(sp)
    .word 0x001d0c13  # 800018a2: addi	s8,s10,1
    .word 0x1c080763  # 800018a6: beqz	a6,0x80001a74
    .word 0x000bc503  # 800018aa: lbu	a0,0(s7)
    .half 0xf03e  # 800018ae: sd	a5,32(sp)
    .half 0x86ca  # 800018b0: mv	a3,s2
    .half 0x866a  # 800018b2: mv	a2,s10
    .half 0x85ce  # 800018b4: mv	a1,s3
    .half 0x9a02  # 800018b6: jalr	s4
    .half 0x7782  # 800018b8: ld	a5,32(sp)
    .half 0x4705  # 800018ba: li	a4,1
    .word 0x2cf77e63  # 800018bc: bgeu	a4,a5,0x80001b98
    .half 0x37f9  # 800018c0: addiw	a5,a5,-2
    .word 0x002d0e13  # 800018c2: addi	t3,s10,2
    .word 0x09c78d3b  # 800018c6: .insn	4, 0x09c78d3b
    .half 0x8662  # 800018ca: mv	a2,s8
    .half 0x86ca  # 800018cc: mv	a3,s2
    .half 0x0c05  # 800018ce: addi	s8,s8,1
    .half 0x85ce  # 800018d0: mv	a1,s3
    .word 0x02000513  # 800018d2: li	a0,32
    .half 0x9a02  # 800018d6: jalr	s4
    .word 0xff8d19e3  # 800018d8: bne	s10,s8,0x800018ca
    .half 0x6be2  # 800018dc: ld	s7,24(sp)
    .half 0x7c06  # 800018de: ld	s8,96(sp)
    .half 0xb955  # 800018e0: j	0x80001594
    .half 0x866a  # 800018e2: mv	a2,s10
    .half 0x86ca  # 800018e4: mv	a3,s2
    .half 0x85ce  # 800018e6: mv	a1,s3
    .word 0x02500513  # 800018e8: li	a0,37
    .half 0x0d05  # 800018ec: addi	s10,s10,1
    .half 0x9a02  # 800018ee: jalr	s4
    .half 0xb155  # 800018f0: j	0x80001594
    .word 0x000cc503  # 800018f2: lbu	a0,0(s9)
    .word 0xfffffa17  # 800018f6: auipc	s4,0xfffff
    .word 0x168a0a13  # 800018fa: addi	s4,s4,360 # 0x80000a5e
    .half 0x4d01  # 800018fe: li	s10,0
    .word 0xc60518e3  # 80001900: bnez	a0,0x80001570
    .half 0x4401  # 80001904: li	s0,0
    .word 0xdd2d6de3  # 80001906: bltu	s10,s2,0x800016e0
    .half 0xbbc9  # 8000190a: j	0x800016dc
    .half 0x86ba  # 8000190c: mv	a3,a4
    .word 0x0028971b  # 8000190e: slliw	a4,a7,0x2
    .word 0x0117073b  # 80001912: addw	a4,a4,a7
    .half 0x0605  # 80001916: addi	a2,a2,1
    .word 0x0017171b  # 80001918: slliw	a4,a4,0x1
    .half 0x9f29  # 8000191c: addw	a4,a4,a0
    .word 0x00064503  # 8000191e: lbu	a0,0(a2)
    .word 0xfd07089b  # 80001922: addiw	a7,a4,-48
    .word 0xfd05071b  # 80001926: addiw	a4,a0,-48
    .word 0x0ff77713  # 8000192a: zext.b	a4,a4
    .word 0xfee6f0e3  # 8000192e: bgeu	a3,a4,0x8000190e
    .half 0x8cb2  # 80001932: mv	s9,a2
    .word 0x00160693  # 80001934: addi	a3,a2,1
    .half 0xb16d  # 80001938: j	0x800015e2
    .word 0x06f00713  # 8000193a: li	a4,111
    .word 0x04e50063  # 8000193e: beq	a0,a4,0x8000197e
    .word 0x28a77163  # 80001942: bgeu	a4,a0,0x80001bc4
    .word 0x07800713  # 80001946: li	a4,120
    .half 0x4841  # 8000194a: li	a6,16
    .word 0x02e50a63  # 8000194c: beq	a0,a4,0x80001980
    .half 0x983d  # 80001950: andi	s0,s0,-17
    .half 0x2401  # 80001952: sext.w	s0,s0
    .half 0x4829  # 80001954: li	a6,10
    .half 0xa02d  # 80001956: j	0x80001980
    .word 0x000ba883  # 80001958: lw	a7,0(s7)
    .word 0x002cc503  # 8000195c: lbu	a0,2(s9)
    .half 0x0c89  # 80001960: addi	s9,s9,2
    .word 0x001c8693  # 80001962: addi	a3,s9,1
    .word 0x0a08e8b3  # 80001966: .insn	4, 0x0a08e8b3
    .half 0x0ba1  # 8000196a: addi	s7,s7,8
    .half 0xb99d  # 8000196c: j	0x800015e2
    .word 0x02046413  # 8000196e: ori	s0,s0,32
    .half 0x2401  # 80001972: sext.w	s0,s0
    .half 0xb721  # 80001974: j	0x8000187c
    .word 0x28b41413  # 80001976: .insn	4, 0x28b41413
    .half 0x2401  # 8000197a: sext.w	s0,s0
    .half 0xbdf9  # 8000197c: j	0x8000185a
    .half 0x4821  # 8000197e: li	a6,8
    .word 0x40047713  # 80001980: andi	a4,s0,1024
    .word 0x1a070763  # 80001984: beqz	a4,0x80001b32
    .word 0xff247693  # 80001988: andi	a3,s0,-14
    .half 0x2681  # 8000198c: sext.w	a3,a3
    .word 0x2006f713  # 8000198e: andi	a4,a3,512
    .word 0x008b8413  # 80001992: addi	s0,s7,8
    .half 0x85b6  # 80001996: mv	a1,a3
    .word 0x20071263  # 80001998: bnez	a4,0x80001b9c
    .word 0x1006f713  # 8000199c: andi	a4,a3,256
    .word 0x22071e63  # 800019a0: bnez	a4,0x80001bdc
    .word 0x0406f713  # 800019a4: andi	a4,a3,64
    .word 0x1c071563  # 800019a8: bnez	a4,0x80001b72
    .word 0x0805f593  # 800019ac: andi	a1,a1,128
    .word 0x24058063  # 800019b0: beqz	a1,0x80001bf0
    .word 0x000bd703  # 800019b4: lhu	a4,0(s7)
    .half 0xe436  # 800019b8: sd	a3,8(sp)
    .half 0xe03e  # 800019ba: sd	a5,0(sp)
    .word 0x0807073b  # 800019bc: .insn	4, 0x0807073b
    .half 0x866a  # 800019c0: mv	a2,s10
    .half 0x4781  # 800019c2: li	a5,0
    .half 0xa0bd  # 800019c4: j	0x80001a32
    .word 0x05800713  # 800019c6: li	a4,88
    .word 0x0ae50063  # 800019ca: beq	a0,a4,0x80001a6a
    .word 0x06200713  # 800019ce: li	a4,98
    .half 0x4809  # 800019d2: li	a6,2
    .word 0xfae506e3  # 800019d4: beq	a0,a4,0x80001980
    .word 0x40047713  # 800019d8: andi	a4,s0,1024
    .word 0x18070763  # 800019dc: beqz	a4,0x80001b6a
    .word 0xfee47693  # 800019e0: andi	a3,s0,-18
    .half 0x2681  # 800019e4: sext.w	a3,a3
    .word 0x2006f713  # 800019e6: andi	a4,a3,512
    .word 0x008b8413  # 800019ea: addi	s0,s7,8
    .half 0x85b6  # 800019ee: mv	a1,a3
    .word 0x14071563  # 800019f0: bnez	a4,0x80001b3a
    .word 0x1006f713  # 800019f4: andi	a4,a3,256
    .word 0x1a071963  # 800019f8: bnez	a4,0x80001baa
    .word 0x0406f713  # 800019fc: andi	a4,a3,64
    .word 0x000ba603  # 80001a00: lw	a2,0(s7)
    .word 0x14071f63  # 80001a04: bnez	a4,0x80001b62
    .word 0x0805f593  # 80001a08: andi	a1,a1,128
    .word 0x1c058d63  # 80001a0c: beqz	a1,0x80001be6
    .word 0x60561613  # 80001a10: .insn	4, 0x60561613
    .word 0x40f6559b  # 80001a14: sraiw	a1,a2,0xf
    .word 0x00b64733  # 80001a18: xor	a4,a2,a1
    .half 0x9f0d  # 80001a1c: subw	a4,a4,a1
    .word 0x0807473b  # 80001a1e: .insn	4, 0x0807473b
    .half 0xe03e  # 80001a22: sd	a5,0(sp)
    .half 0xe436  # 80001a24: sd	a3,8(sp)
    .word 0x01f6579b  # 80001a26: srliw	a5,a2,0x1f
    .word 0x0807073b  # 80001a2a: .insn	4, 0x0807073b
    .half 0x866a  # 80001a2e: mv	a2,s10
    .half 0x4829  # 80001a30: li	a6,10
    .half 0x86ca  # 80001a32: mv	a3,s2
    .half 0x85ce  # 80001a34: mv	a1,s3
    .half 0x8552  # 80001a36: mv	a0,s4
    .word 0x8f6ff0ef  # 80001a38: jal	0x80000b2e
    .half 0x8ba2  # 80001a3c: mv	s7,s0
    .half 0x8d2a  # 80001a3e: mv	s10,a0
    .half 0xbe91  # 80001a40: j	0x80001594
    .word 0x28b41413  # 80001a42: .insn	4, 0x28b41413
    .half 0x2401  # 80001a46: sext.w	s0,s0
    .word 0x02046413  # 80001a48: ori	s0,s0,32
    .half 0x2401  # 80001a4c: sext.w	s0,s0
    .half 0xb531  # 80001a4e: j	0x8000185a
    .half 0x7722  # 80001a50: ld	a4,40(sp)
    .word 0x40eb873b  # 80001a52: subw	a4,s7,a4
    .half 0xf83a  # 80001a56: sd	a4,48(sp)
    .half 0xb3b9  # 80001a58: j	0x800017a6
    .word 0x0c046413  # 80001a5a: ori	s0,s0,192
    .word 0x002cc503  # 80001a5e: lbu	a0,2(s9)
    .half 0x2401  # 80001a62: sext.w	s0,s0
    .word 0x003c8693  # 80001a64: addi	a3,s9,3
    .half 0xbee1  # 80001a68: j	0x80001640
    .word 0x02046413  # 80001a6a: ori	s0,s0,32
    .half 0x2401  # 80001a6e: sext.w	s0,s0
    .half 0x4841  # 80001a70: li	a6,16
    .half 0xb739  # 80001a72: j	0x80001980
    .half 0x4705  # 80001a74: li	a4,1
    .word 0x10f77b63  # 80001a76: bgeu	a4,a5,0x80001b8c
    .half 0x37f9  # 80001a7a: addiw	a5,a5,-2
    .word 0x09878c3b  # 80001a7c: .insn	4, 0x09878c3b
    .word 0x080787bb  # 80001a80: .insn	4, 0x080787bb
    .half 0xf03e  # 80001a84: sd	a5,32(sp)
    .half 0x846a  # 80001a86: mv	s0,s10
    .half 0x8622  # 80001a88: mv	a2,s0
    .half 0x86ca  # 80001a8a: mv	a3,s2
    .half 0x0405  # 80001a8c: addi	s0,s0,1
    .half 0x85ce  # 80001a8e: mv	a1,s3
    .word 0x02000513  # 80001a90: li	a0,32
    .half 0x9a02  # 80001a94: jalr	s4
    .word 0xfe8c19e3  # 80001a96: bne	s8,s0,0x80001a88
    .word 0x000bc503  # 80001a9a: lbu	a0,0(s7)
    .half 0x7782  # 80001a9e: ld	a5,32(sp)
    .word 0x002d0e13  # 80001aa0: addi	t3,s10,2
    .half 0x8662  # 80001aa4: mv	a2,s8
    .half 0x86ca  # 80001aa6: mv	a3,s2
    .half 0x85ce  # 80001aa8: mv	a1,s3
    .word 0x01c78d33  # 80001aaa: add	s10,a5,t3
    .half 0x9a02  # 80001aae: jalr	s4
    .half 0x6be2  # 80001ab0: ld	s7,24(sp)
    .half 0x7c06  # 80001ab2: ld	s8,96(sp)
    .half 0xb4c5  # 80001ab4: j	0x80001594
    .half 0x7742  # 80001ab6: ld	a4,48(sp)
    .word 0x14f77b63  # 80001ab8: bgeu	a4,a5,0x80001c0e
    .half 0x7742  # 80001abc: ld	a4,48(sp)
    .word 0xfff7881b  # 80001abe: addiw	a6,a5,-1
    .word 0x001d0413  # 80001ac2: addi	s0,s10,1
    .word 0x40e8083b  # 80001ac6: subw	a6,a6,a4
    .word 0x08880c3b  # 80001aca: .insn	4, 0x08880c3b
    .half 0xa011  # 80001ace: j	0x80001ad2
    .half 0x0405  # 80001ad0: addi	s0,s0,1
    .half 0xf046  # 80001ad2: sd	a7,32(sp)
    .half 0xec3e  # 80001ad4: sd	a5,24(sp)
    .half 0x866a  # 80001ad6: mv	a2,s10
    .half 0x86ca  # 80001ad8: mv	a3,s2
    .half 0x85ce  # 80001ada: mv	a1,s3
    .word 0x02000513  # 80001adc: li	a0,32
    .half 0x9a02  # 80001ae0: jalr	s4
    .half 0x67e2  # 80001ae2: ld	a5,24(sp)
    .half 0x7882  # 80001ae4: ld	a7,32(sp)
    .half 0x8d22  # 80001ae6: mv	s10,s0
    .word 0xff8414e3  # 80001ae8: bne	s0,s8,0x80001ad0
    .half 0x7722  # 80001aec: ld	a4,40(sp)
    .word 0x00074503  # 80001aee: lbu	a0,0(a4)
    .word 0x0017871b  # 80001af2: addiw	a4,a5,1
    .half 0xf83a  # 80001af6: sd	a4,48(sp)
    .word 0xce050ee3  # 80001af8: beqz	a0,0x800017f4
    .half 0x4401  # 80001afc: li	s0,0
    .half 0x8c6a  # 80001afe: mv	s8,s10
    .half 0xb1c9  # 80001b00: j	0x800017c2
    .half 0x8d62  # 80001b02: mv	s10,s8
    .half 0x7742  # 80001b04: ld	a4,48(sp)
    .word 0x10f77263  # 80001b06: bgeu	a4,a5,0x80001c0a
    .word 0xfff7881b  # 80001b0a: addiw	a6,a5,-1
    .word 0x40e8083b  # 80001b0e: subw	a6,a6,a4
    .word 0x001d0413  # 80001b12: addi	s0,s10,1
    .word 0x08880c3b  # 80001b16: .insn	4, 0x08880c3b
    .half 0xa011  # 80001b1a: j	0x80001b1e
    .half 0x0405  # 80001b1c: addi	s0,s0,1
    .half 0x866a  # 80001b1e: mv	a2,s10
    .half 0x86ca  # 80001b20: mv	a3,s2
    .half 0x85ce  # 80001b22: mv	a1,s3
    .word 0x02000513  # 80001b24: li	a0,32
    .half 0x8d22  # 80001b28: mv	s10,s0
    .half 0x9a02  # 80001b2a: jalr	s4
    .word 0xff8418e3  # 80001b2c: bne	s0,s8,0x80001b1c
    .half 0xb1d1  # 80001b30: j	0x800017f4
    .word 0xff347693  # 80001b32: andi	a3,s0,-13
    .half 0x2681  # 80001b36: sext.w	a3,a3
    .half 0xbd99  # 80001b38: j	0x8000198e
    .word 0x000bb583  # 80001b3a: ld	a1,0(s7)
    .half 0x866a  # 80001b3e: mv	a2,s10
    .half 0xe03e  # 80001b40: sd	a5,0(sp)
    .word 0x40b00733  # 80001b42: neg	a4,a1
    .half 0xe436  # 80001b46: sd	a3,8(sp)
    .word 0x0ae5e733  # 80001b48: .insn	4, 0x0ae5e733
    .word 0x03f5d793  # 80001b4c: srli	a5,a1,0x3f
    .half 0x4829  # 80001b50: li	a6,10
    .half 0x86ca  # 80001b52: mv	a3,s2
    .half 0x85ce  # 80001b54: mv	a1,s3
    .half 0x8552  # 80001b56: mv	a0,s4
    .word 0xfd7fe0ef  # 80001b58: jal	0x80000b2e
    .half 0x8ba2  # 80001b5c: mv	s7,s0
    .half 0x8d2a  # 80001b5e: mv	s10,a0
    .half 0xbc15  # 80001b60: j	0x80001594
    .word 0x0ff67613  # 80001b62: zext.b	a2,a2
    .half 0x8732  # 80001b66: mv	a4,a2
    .half 0xbd6d  # 80001b68: j	0x80001a22
    .word 0xfef47693  # 80001b6a: andi	a3,s0,-17
    .half 0x2681  # 80001b6e: sext.w	a3,a3
    .half 0xbd9d  # 80001b70: j	0x800019e6
    .word 0x000bc703  # 80001b72: lbu	a4,0(s7)
    .half 0xb589  # 80001b76: j	0x800019b8
    .word 0x40047713  # 80001b78: andi	a4,s0,1024
    .half 0xf83a  # 80001b7c: sd	a4,48(sp)
    .half 0xcf3d  # 80001b7e: beqz	a4,0x80001bfc
    .word 0x00247813  # 80001b80: andi	a6,s0,2
    .word 0x08080963  # 80001b84: beqz	a6,0x80001c16
    .half 0xf802  # 80001b88: sd	zero,48(sp)
    .half 0xbfad  # 80001b8a: j	0x80001b04
    .word 0x000bc503  # 80001b8c: lbu	a0,0(s7)
    .half 0x866a  # 80001b90: mv	a2,s10
    .half 0x86ca  # 80001b92: mv	a3,s2
    .half 0x85ce  # 80001b94: mv	a1,s3
    .half 0x9a02  # 80001b96: jalr	s4
    .half 0x8d62  # 80001b98: mv	s10,s8
    .half 0xb389  # 80001b9a: j	0x800018dc
    .word 0x000bb703  # 80001b9c: ld	a4,0(s7)
    .half 0x866a  # 80001ba0: mv	a2,s10
    .half 0xe03e  # 80001ba2: sd	a5,0(sp)
    .half 0xe436  # 80001ba4: sd	a3,8(sp)
    .half 0x4781  # 80001ba6: li	a5,0
    .half 0xb76d  # 80001ba8: j	0x80001b52
    .word 0x000bb583  # 80001baa: ld	a1,0(s7)
    .half 0x866a  # 80001bae: mv	a2,s10
    .half 0xe03e  # 80001bb0: sd	a5,0(sp)
    .word 0x40b00733  # 80001bb2: neg	a4,a1
    .half 0xe436  # 80001bb6: sd	a3,8(sp)
    .word 0x0ae5e733  # 80001bb8: .insn	4, 0x0ae5e733
    .word 0x03f5d793  # 80001bbc: srli	a5,a1,0x3f
    .half 0x4829  # 80001bc0: li	a6,10
    .half 0xbd85  # 80001bc2: j	0x80001a32
    .word 0xfef47693  # 80001bc4: andi	a3,s0,-17
    .word 0x06900713  # 80001bc8: li	a4,105
    .half 0x2681  # 80001bcc: sext.w	a3,a3
    .word 0x02e51463  # 80001bce: bne	a0,a4,0x80001bf6
    .word 0x40047713  # 80001bd2: andi	a4,s0,1024
    .word 0xe00708e3  # 80001bd6: beqz	a4,0x800019e6
    .half 0xb519  # 80001bda: j	0x800019e0
    .word 0x000bb703  # 80001bdc: ld	a4,0(s7)
    .half 0xe436  # 80001be0: sd	a3,8(sp)
    .half 0xe03e  # 80001be2: sd	a5,0(sp)
    .half 0xbbf1  # 80001be4: j	0x800019c0
    .word 0x40c0073b  # 80001be6: negw	a4,a2
    .word 0x0ac76733  # 80001bea: .insn	4, 0x0ac76733
    .half 0xbd15  # 80001bee: j	0x80001a22
    .word 0x000ba703  # 80001bf0: lw	a4,0(s7)
    .half 0xb3d1  # 80001bf4: j	0x800019b8
    .half 0x8436  # 80001bf6: mv	s0,a3
    .half 0x4829  # 80001bf8: li	a6,10
    .half 0xb359  # 80001bfa: j	0x80001980
    .word 0x00247b93  # 80001bfc: andi	s7,s0,2
    .word 0xf00b92e3  # 80001c00: bnez	s7,0x80001b04
    .half 0xf802  # 80001c04: sd	zero,48(sp)
    .word 0xea079be3  # 80001c06: bnez	a5,0x80001abc
    .half 0x8c6a  # 80001c0a: mv	s8,s10
    .half 0xb6e5  # 80001c0c: j	0x800017f4
    .half 0x2705  # 80001c0e: addiw	a4,a4,1
    .half 0xf83a  # 80001c10: sd	a4,48(sp)
    .half 0x8c6a  # 80001c12: mv	s8,s10
    .half 0xb67d  # 80001c14: j	0x800017c2
    .word 0x40000b93  # 80001c16: li	s7,1024
    .half 0xb7ed  # 80001c1a: j	0x80001c04
    .half 0x711d  # 80001c1c: addi	sp,sp,-96
    .word 0x02810313  # 80001c1e: addi	t1,sp,40
    .half 0xf42e  # 80001c22: sd	a1,40(sp)
    .half 0xf832  # 80001c24: sd	a2,48(sp)
    .half 0xfc36  # 80001c26: sd	a3,56(sp)
    .half 0xe0ba  # 80001c28: sd	a4,64(sp)
    .half 0x86aa  # 80001c2a: mv	a3,a0
    .half 0x858a  # 80001c2c: mv	a1,sp
    .half 0x871a  # 80001c2e: mv	a4,t1
    .half 0x567d  # 80001c30: li	a2,-1
    .word 0x00000517  # 80001c32: auipc	a0,0x0
    .word 0x90a50513  # 80001c36: addi	a0,a0,-1782 # 0x8000153c
    .half 0xec06  # 80001c3a: sd	ra,24(sp)
    .half 0xe4be  # 80001c3c: sd	a5,72(sp)
    .half 0xe8c2  # 80001c3e: sd	a6,80(sp)
    .half 0xecc6  # 80001c40: sd	a7,88(sp)
    .half 0xe41a  # 80001c42: sd	t1,8(sp)
    .word 0x903ff0ef  # 80001c44: jal	0x80001546
    .half 0x60e2  # 80001c48: ld	ra,24(sp)
    .half 0x6125  # 80001c4a: addi	sp,sp,96
    .half 0x4301  # 80001c4c: li	t1,0
    .half 0x4581  # 80001c4e: li	a1,0
    .half 0x4601  # 80001c50: li	a2,0
    .half 0x4681  # 80001c52: li	a3,0
    .half 0x4701  # 80001c54: li	a4,0
    .half 0x4781  # 80001c56: li	a5,0
    .half 0x4801  # 80001c58: li	a6,0
    .half 0x4881  # 80001c5a: li	a7,0
    .half 0x8082  # 80001c5c: ret
    .half 0x0000  # 80001c5e: unimp
    .half 0x2030  # 80001c60: fld	fa2,64(s0)
    .half 0x7328  # 80001c62: ld	a0,96(a4)
    .half 0x6174  # 80001c64: ld	a3,192(a0)
    .half 0x656c  # 80001c66: ld	a1,200(a0)
    .half 0x203a  # 80001c68: fld	ft0,392(sp)
    .half 0x6f6c  # 80001c6a: ld	a1,216(a4)
    .half 0x6461  # 80001c6c: lui	s0,0x18
    .half 0x7220  # 80001c6e: ld	s0,96(a2)
    .half 0x6e61  # 80001c70: lui	t3,0x18
    .half 0x6220  # 80001c72: ld	s0,64(a2)
    .half 0x6665  # 80001c74: lui	a2,0x19
    .word 0x2065726f  # 80001c76: jal	tp,0x80058e7c
    .half 0x6168  # 80001c7a: ld	a0,192(a0)
    .half 0x646e  # 80001c7c: ld	s0,216(sp)
    .half 0x656c  # 80001c7e: ld	a1,200(a0)
    .half 0x2972  # 80001c80: fld	fs2,280(sp)
    .half 0x0000  # 80001c82: unimp
    .half 0x0000  # 80001c84: unimp
    .half 0x0000  # 80001c86: unimp
    .half 0x6f6e  # 80001c88: ld	t5,216(sp)
    .word 0x6c756d2f  # 80001c8a: .insn	4, 0x6c756d2f
    .half 0x6974  # 80001c8e: ld	a3,208(a0)
    .half 0x6c70  # 80001c90: ld	a2,216(s0)
    .half 0x2065  # 80001c92: .insn	2, 0x2065
    .half 0x7274  # 80001c94: ld	a3,224(a2)
    .half 0x7061  # 80001c96: c.lui	zero,0xffff8
    .zero 8  # 0x80001c98..0x80001ca0 zero padding
    .half 0x0031  # 80001ca0: c.nop	12
    .half 0x0000  # 80001ca2: unimp
    .half 0x0000  # 80001ca4: unimp
    .half 0x0000  # 80001ca6: unimp
    .word 0x203a4b4f  # 80001ca8: fnmadd.s	fs6,fs4,ft3,ft4,rmm
    .half 0x656d  # 80001cac: lui	a0,0x1b
    .half 0x6370  # 80001cae: ld	a2,192(a4)
    .half 0x3d20  # 80001cb0: fld	fs0,120(a0)
    .half 0x7720  # 80001cb2: ld	s0,104(a4)
    .half 0x6966  # 80001cb4: ld	s2,88(sp)
    .word 0x0000342b  # 80001cb6: .insn	4, 0x342b
    .half 0x0000  # 80001cba: unimp
    .half 0x0000  # 80001cbc: unimp
    .half 0x0000  # 80001cbe: unimp
    .half 0x6174  # 80001cc0: ld	a3,192(a0)
    .word 0x206e656b  # 80001cc2: .insn	4, 0x206e656b
    .word 0x74206e6f  # 80001cc6: jal	t3,0x80008408
    .half 0x6568  # 80001cca: ld	a0,200(a0)
    .half 0x5720  # 80001ccc: lw	s0,104(a4)
    .half 0x4946  # 80001cce: lw	s2,80(sp)
    .half 0x6920  # 80001cd0: ld	s0,80(a0)
    .half 0x7374  # 80001cd2: ld	a3,224(a4)
    .half 0x6c65  # 80001cd4: lui	s8,0x19
    .half 0x0066  # 80001cd6: c.slli	zero,0x19
    .half 0x6966  # 80001cd8: ld	s2,88(sp)
    .half 0x6572  # 80001cda: ld	a0,280(sp)
    .half 0x2064  # 80001cdc: fld	fs1,192(s0)
    .half 0x6562  # 80001cde: ld	a0,24(sp)
    .half 0x6f66  # 80001ce0: ld	t5,88(sp)
    .half 0x6572  # 80001ce2: ld	a0,280(sp)
    .half 0x5720  # 80001ce4: lw	s0,104(a4)
    .half 0x4946  # 80001ce6: lw	s2,80(sp)
    .half 0x2820  # 80001ce8: fld	fs0,80(s0)
    .half 0x6e69  # 80001cea: lui	t3,0x1a
    .word 0x61657263  # 80001cec: bgeu	a0,s6,0x800022f0
    .word 0x64206573  # 80001cf0: csrrsi	a0,0x642,0
    .half 0x6c65  # 80001cf4: lui	s8,0x19
    .half 0x7961  # 80001cf6: lui	s2,0xffff8
    .half 0x0029  # 80001cf8: c.nop	10
    .half 0x0000  # 80001cfa: unimp
    .half 0x0000  # 80001cfc: unimp
    .half 0x0000  # 80001cfe: unimp
    .half 0x4956  # 80001d00: lw	s2,84(sp)
    .word 0x54414c4f  # 80001d02: .insn	4, 0x54414c4f
    .half 0x4f49  # 80001d06: li	t5,18
    .half 0x3a4e  # 80001d08: fld	fs4,240(sp)
    .half 0x6d20  # 80001d0a: ld	s0,88(a0)
    .half 0x7065  # 80001d0c: c.lui	zero,0xffff9
    .word 0x3d212063  # 80001d0e: .insn	4, 0x3d212063
    .half 0x7720  # 80001d12: ld	s0,104(a4)
    .half 0x6966  # 80001d14: ld	s2,88(sp)
    .word 0x0000342b  # 80001d16: .insn	4, 0x342b
    .half 0x0000  # 80001d1a: unimp
    .half 0x0000  # 80001d1c: unimp
    .half 0x0000  # 80001d1e: unimp
    .half 0x2020  # 80001d20: fld	fs0,64(s0)
    .half 0x646c  # 80001d22: ld	a1,200(s0)
    .half 0x612d  # 80001d24: addi	sp,sp,224
    .half 0x7466  # 80001d26: ld	s0,120(sp)
    .half 0x7265  # 80001d28: lui	tp,0xffff9
    .half 0x772d  # 80001d2a: lui	a4,0xfffeb
    .half 0x6966  # 80001d2c: ld	s2,88(sp)
    .half 0x7220  # 80001d2e: ld	s0,96(a2)
    .half 0x6165  # 80001d30: addi	sp,sp,112
    .half 0x2064  # 80001d32: fld	fs1,192(s0)
    .half 0x6c66  # 80001d34: ld	s8,88(sp)
    .half 0x6761  # 80001d36: lui	a4,0x18
    .half 0x003d  # 80001d38: c.nop	15
    .half 0x0000  # 80001d3a: unimp
    .half 0x0000  # 80001d3c: unimp
    .half 0x0000  # 80001d3e: unimp
    .word 0x205d435b  # 80001d40: .insn	4, 0x205d435b
    .word 0x3b696677  # 80001d44: .insn	4, 0x3b696677
    .half 0x2d25  # 80001d48: addiw	s10,s10,9
    .half 0x7336  # 80001d4a: ld	t1,360(sp)
    .half 0x6420  # 80001d4c: ld	s0,72(s0)
    .half 0x6c65  # 80001d4e: lui	s8,0x19
    .half 0x7961  # 80001d50: lui	s2,0xffff8
    .half 0x253d  # 80001d52: addiw	a0,a0,15 # 0x1b00f
    .half 0x6c32  # 80001d54: ld	s8,264(sp)
    .half 0x2075  # 80001d56: .insn	2, 0x2075
    .half 0x7420  # 80001d58: ld	s0,104(s0)
    .half 0x6172  # 80001d5a: ld	sp,280(sp)
    .half 0x7370  # 80001d5c: ld	a2,224(a4)
    .half 0x253d  # 80001d5e: addiw	a0,a0,15
    .half 0x756c  # 80001d60: ld	a1,232(a0)
    .half 0x6320  # 80001d62: ld	s0,64(a4)
    .half 0x7561  # 80001d64: lui	a0,0xffff8
    .word 0x303d6573  # 80001d66: csrrsi	a0,mideleg,26
    .half 0x2578  # 80001d6a: fld	fa4,200(a0)
    .half 0x786c  # 80001d6c: ld	a1,240(s0)
    .half 0x2020  # 80001d6e: fld	fs0,64(s0)
    .half 0x656d  # 80001d70: lui	a0,0x1b
    .half 0x6370  # 80001d72: ld	a2,192(a4)
    .half 0x772d  # 80001d74: lui	a4,0xfffeb
    .half 0x6966  # 80001d76: ld	s2,88(sp)
    .half 0x253d  # 80001d78: addiw	a0,a0,15 # 0x1b00f
    .word 0x25646c2b  # 80001d7a: .insn	4, 0x25646c2b
    .word 0x20732573  # 80001d7e: csrrs	a0,0x207,t1
    .half 0x2520  # 80001d82: fld	fs0,72(a0)
    .word 0x00000a73  # 80001d84: .insn	4, 0x0a73
    .half 0x4559  # 80001d88: li	a0,22
    .word 0x62282053  # 80001d8a: .insn	4, 0x62282053
    .half 0x6775  # 80001d8e: lui	a4,0x1d
    .half 0x0029  # 80001d90: c.nop	10
    .half 0x0000  # 80001d92: unimp
    .half 0x0000  # 80001d94: unimp
    .half 0x0000  # 80001d96: unimp
    .half 0x6f6e  # 80001d98: ld	t5,216(sp)
    .half 0x0000  # 80001d9a: unimp
    .half 0x0000  # 80001d9c: unimp
    .half 0x0000  # 80001d9e: unimp
    .half 0x2020  # 80001da0: fld	fs0,64(s0)
    .half 0x2820  # 80001da2: fld	fs0,80(s0)
    .word 0x74697277  # 80001da4: .insn	4, 0x74697277
    .half 0x2065  # 80001da8: .insn	2, 0x2065
    .half 0x6769  # 80001daa: lui	a4,0x1a
    .half 0x6f6e  # 80001dac: ld	t5,216(sp)
    .half 0x6572  # 80001dae: ld	a0,280(sp)
    .half 0x2c64  # 80001db0: fld	fs1,216(s0)
    .half 0x5720  # 80001db2: lw	s0,104(a4)
    .half 0x5241  # 80001db4: li	tp,-16
    .half 0x204c  # 80001db6: fld	fa1,128(s0)
    .word 0x00296b6f  # 80001db8: jal	s6,0x80097dba
    .half 0x0000  # 80001dbc: unimp
    .half 0x0000  # 80001dbe: unimp
    .half 0x2020  # 80001dc0: fld	fs0,64(s0)
    .half 0x3c20  # 80001dc2: fld	fs0,120(s0)
    .half 0x2d2d  # 80001dc4: addiw	s10,s10,11
    .half 0x7220  # 80001dc6: ld	s0,96(a2)
    .half 0x7365  # 80001dc8: lui	t1,0xffff9
    .half 0x7265  # 80001dca: lui	tp,0xffff9
    .half 0x6576  # 80001dcc: ld	a0,344(sp)
    .half 0x2064  # 80001dce: fld	fs1,192(s0)
    .half 0x6176  # 80001dd0: ld	sp,344(sp)
    .half 0x756c  # 80001dd2: ld	a1,232(a0)
    .half 0x2065  # 80001dd4: .insn	2, 0x2065
    .word 0x726f7473  # 80001dd6: csrrci	s0,mhpmevent6h,30
    .half 0x6465  # 80001dda: lui	s0,0x19
    .half 0x2820  # 80001ddc: fld	fs0,80(s0)
    .half 0x5542  # 80001dde: lw	a0,48(sp)
    .word 0x00002947  # 80001de0: fmsub.s	fs2,ft0,ft0,ft0,rdn
    .half 0x0000  # 80001de4: unimp
    .half 0x0000  # 80001de6: unimp
    .half 0x3d3d  # 80001de8: addiw	s10,s10,-17
    .half 0x203d  # 80001dea: .insn	2, 0x203d
    .word 0x2d727363  # 80001dec: bgeu	tp,s7,0x800020b2
    .half 0x696d  # 80001df0: lui	s2,0x1b
    .word 0x702d6373  # 80001df2: csrrsi	t1,0x702,26
    .word 0x203a636f  # 80001df6: jal	t1,0x800a87f8
    .half 0x504d  # 80001dfa: c.li	zero,-13
    .half 0x2f50  # 80001dfc: fld	fa2,152(a4)
    .half 0x4e4d  # 80001dfe: li	t3,19
    .half 0x5050  # 80001e00: lw	a2,36(s0)
    .half 0x5720  # 80001e02: lw	s0,104(a4)
    .half 0x5241  # 80001e04: li	tp,-16
    .half 0x2c4c  # 80001e06: fld	fa1,152(s0)
    .half 0x6d20  # 80001e08: ld	s0,88(a0)
    .half 0x6e69  # 80001e0a: lui	t3,0x1a
    .word 0x65727473  # 80001e0c: csrrci	s0,hviprio2h,4
    .half 0x2074  # 80001e10: fld	fa3,192(s0)
    .word 0x74697277  # 80001e12: .insn	4, 0x74697277
    .half 0x2c65  # 80001e16: addiw	s8,s8,25 # 0x19019
    .half 0x5720  # 80001e18: lw	s0,104(a4)
    .half 0x4946  # 80001e1a: lw	s2,80(sp)
    .half 0x6d20  # 80001e1c: ld	s0,88(a0)
    .half 0x7065  # 80001e1e: c.lui	zero,0xffff9
    .word 0x3d3d2063  # 80001e20: .insn	4, 0x3d3d2063
    .half 0x0a3d  # 80001e24: addi	s4,s4,15
    .half 0x0000  # 80001e26: unimp
    .word 0x205d415b  # 80001e28: .insn	4, 0x205d415b
    .half 0x736d  # 80001e2c: lui	t1,0xffffb
    .half 0x6174  # 80001e2e: ld	a3,192(a0)
    .half 0x7574  # 80001e30: ld	a3,232(a0)
    .word 0x504d2e73  # 80001e32: csrrs	t3,0x504,s10
    .half 0x2050  # 80001e36: fld	fa2,128(s0)
    .half 0x7720  # 80001e38: ld	s0,104(a4)
    .half 0x6972  # 80001e3a: ld	s2,280(sp)
    .half 0x6574  # 80001e3c: ld	a3,200(a0)
    .half 0x2520  # 80001e3e: fld	fs0,72(a0)
    .half 0x2064  # 80001e40: fld	fs1,192(s0)
    .half 0x3e2d  # 80001e42: addiw	t3,t3,-21 # 0x19feb
    .half 0x7220  # 80001e44: ld	s0,96(a2)
    .half 0x6165  # 80001e46: addi	sp,sp,112
    .half 0x2064  # 80001e48: fld	fs1,192(s0)
    .half 0x6c25  # 80001e4a: lui	s8,0x9
    .half 0x2575  # 80001e4c: addiw	a0,a0,29
    .word 0x00000a73  # 80001e4e: .insn	4, 0x0a73
    .half 0x0000  # 80001e52: unimp
    .half 0x0000  # 80001e54: unimp
    .half 0x0000  # 80001e56: unimp
    .word 0x205d415b  # 80001e58: .insn	4, 0x205d415b
    .half 0x6e6d  # 80001e5c: lui	t3,0x1b
    .word 0x74617473  # 80001e5e: csrrci	s0,0x746,2
    .half 0x7375  # 80001e62: lui	t1,0xffffd
    .half 0x4d2e  # 80001e64: lw	s10,200(sp)
    .half 0x504e  # 80001e66: .insn	2, 0x504e
    .half 0x2050  # 80001e68: fld	fa2,128(s0)
    .word 0x74697277  # 80001e6a: .insn	4, 0x74697277
    .half 0x2065  # 80001e6e: .insn	2, 0x2065
    .half 0x6425  # 80001e70: lui	s0,0x9
    .half 0x2d20  # 80001e72: fld	fs0,88(a0)
    .half 0x203e  # 80001e74: fld	ft0,456(sp)
    .half 0x6572  # 80001e76: ld	a0,280(sp)
    .half 0x6461  # 80001e78: lui	s0,0x18
    .half 0x2520  # 80001e7a: fld	fs0,72(a0)
    .half 0x756c  # 80001e7c: ld	a1,232(a0)
    .half 0x7325  # 80001e7e: lui	t1,0xfffe9
    .half 0x000a  # 80001e80: c.slli	zero,0x2
    .half 0x0000  # 80001e82: unimp
    .half 0x0000  # 80001e84: unimp
    .half 0x0000  # 80001e86: unimp
    .word 0x205d425b  # 80001e88: .insn	4, 0x205d425b
    .word 0x77727363  # 80001e8c: bgeu	tp,s7,0x800025f2
    .half 0x6d20  # 80001e90: ld	s0,88(a0)
    .half 0x6e69  # 80001e92: lui	t3,0x1a
    .word 0x65727473  # 80001e94: csrrci	s0,hviprio2h,4
    .half 0x2c74  # 80001e98: fld	fa3,216(s0)
    .half 0x7830  # 80001e9a: ld	a2,112(s0)
    .half 0x6c25  # 80001e9c: lui	s8,0x9
    .half 0x2078  # 80001e9e: fld	fa4,192(s0)
    .word 0x7363203b  # 80001ea0: .insn	4, 0x7363203b
    .half 0x7272  # 80001ea4: ld	tp,312(sp)
    .half 0x2020  # 80001ea6: fld	fs0,64(s0)
    .half 0x2020  # 80001ea8: fld	fs0,64(s0)
    .half 0x2020  # 80001eaa: fld	fs0,64(s0)
    .half 0x2020  # 80001eac: fld	fs0,64(s0)
    .half 0x2020  # 80001eae: fld	fs0,64(s0)
    .half 0x2020  # 80001eb0: fld	fs0,64(s0)
    .half 0x3e2d  # 80001eb2: addiw	t3,t3,-21 # 0x19feb
    .half 0x3020  # 80001eb4: fld	fs0,96(s0)
    .half 0x2578  # 80001eb6: fld	fa4,200(a0)
    .half 0x786c  # 80001eb8: ld	a1,240(s0)
    .half 0x2820  # 80001eba: fld	fs0,80(s0)
    .half 0x2558  # 80001ebc: fld	fa4,136(a0)
    .word 0x29646c2b  # 80001ebe: .insn	4, 0x29646c2b
    .half 0x2020  # 80001ec2: fld	fs0,64(s0)
    .half 0x7320  # 80001ec4: ld	s0,96(a4)
    .half 0x6570  # 80001ec6: ld	a2,200(a0)
    .word 0x58203a63  # 80001ec8: .insn	4, 0x58203a63
    .half 0x000a  # 80001ecc: c.slli	zero,0x2
    .half 0x0000  # 80001ece: unimp
    .word 0x205d425b  # 80001ed0: .insn	4, 0x205d425b
    .word 0x77727363  # 80001ed4: bgeu	tp,s7,0x8000263a
    .half 0x6d20  # 80001ed8: ld	s0,88(a0)
    .half 0x6e69  # 80001eda: lui	t3,0x1a
    .word 0x65727473  # 80001edc: csrrci	s0,hviprio2h,4
    .half 0x2c74  # 80001ee0: fld	fa3,216(s0)
    .half 0x7830  # 80001ee2: ld	a2,112(s0)
    .half 0x6c25  # 80001ee4: lui	s8,0x9
    .half 0x2078  # 80001ee6: fld	fa4,192(s0)
    .word 0x6f6e203b  # 80001ee8: .insn	4, 0x6f6e203b
    .half 0x2070  # 80001eec: fld	fa2,192(s0)
    .word 0x7363203b  # 80001eee: .insn	4, 0x7363203b
    .half 0x7272  # 80001ef2: ld	tp,312(sp)
    .half 0x2020  # 80001ef4: fld	fs0,64(s0)
    .half 0x2020  # 80001ef6: fld	fs0,64(s0)
    .half 0x2020  # 80001ef8: fld	fs0,64(s0)
    .half 0x3e2d  # 80001efa: addiw	t3,t3,-21 # 0x19feb
    .half 0x3020  # 80001efc: fld	fs0,96(s0)
    .half 0x2578  # 80001efe: fld	fa4,200(a0)
    .half 0x786c  # 80001f00: ld	a1,240(s0)
    .half 0x2820  # 80001f02: fld	fs0,80(s0)
    .half 0x2558  # 80001f04: fld	fa4,136(a0)
    .word 0x29646c2b  # 80001f06: .insn	4, 0x29646c2b
    .half 0x2020  # 80001f0a: fld	fs0,64(s0)
    .half 0x7320  # 80001f0c: ld	s0,96(a4)
    .half 0x6570  # 80001f0e: ld	a2,200(a0)
    .word 0x58203a63  # 80001f10: .insn	4, 0x58203a63
    .word 0x000a312b  # 80001f14: .insn	4, 0x000a312b
    .word 0x205d425b  # 80001f18: .insn	4, 0x205d425b
    .word 0x77727363  # 80001f1c: bgeu	tp,s7,0x80002682
    .half 0x6d20  # 80001f20: ld	s0,88(a0)
    .half 0x6e69  # 80001f22: lui	t3,0x1a
    .word 0x65727473  # 80001f24: csrrci	s0,hviprio2h,4
    .half 0x2c74  # 80001f28: fld	fa3,216(s0)
    .half 0x7830  # 80001f2a: ld	a2,112(s0)
    .half 0x6c25  # 80001f2c: lui	s8,0x9
    .half 0x2078  # 80001f2e: fld	fa4,192(s0)
    .word 0x7833203b  # 80001f30: .insn	4, 0x7833203b
    .half 0x6e20  # 80001f34: ld	s0,88(a2)
    .word 0x3b20706f  # 80001f36: j	0x800092e8
    .half 0x6320  # 80001f3a: ld	s0,64(a4)
    .word 0x20727273  # 80001f3c: csrrci	tp,0x207,4
    .half 0x2020  # 80001f40: fld	fs0,64(s0)
    .half 0x3e2d  # 80001f42: addiw	t3,t3,-21 # 0x19feb
    .half 0x3020  # 80001f44: fld	fs0,96(s0)
    .half 0x2578  # 80001f46: fld	fa4,200(a0)
    .half 0x786c  # 80001f48: ld	a1,240(s0)
    .half 0x2820  # 80001f4a: fld	fs0,80(s0)
    .half 0x2558  # 80001f4c: fld	fa4,136(a0)
    .word 0x29646c2b  # 80001f4e: .insn	4, 0x29646c2b
    .half 0x2020  # 80001f52: fld	fs0,64(s0)
    .half 0x7320  # 80001f54: ld	s0,96(a4)
    .half 0x6570  # 80001f56: ld	a2,200(a0)
    .word 0x58203a63  # 80001f58: .insn	4, 0x58203a63
    .word 0x000a332b  # 80001f5c: .insn	4, 0x000a332b
    .word 0x205d425b  # 80001f60: .insn	4, 0x205d425b
    .half 0x5249  # 80001f64: li	tp,-14
    .half 0x313d  # 80001f66: addiw	sp,sp,-17
    .half 0x203a  # 80001f68: fld	ft0,392(sp)
    .word 0x77727363  # 80001f6a: bgeu	tp,s7,0x800026d0
    .half 0x6d20  # 80001f6e: ld	s0,88(a0)
    .half 0x6e69  # 80001f70: lui	t3,0x1a
    .word 0x65727473  # 80001f72: csrrci	s0,hviprio2h,4
    .half 0x2c74  # 80001f76: fld	fa3,216(s0)
    .half 0x7830  # 80001f78: ld	a2,112(s0)
    .half 0x6c25  # 80001f7a: lui	s8,0x9
    .half 0x2078  # 80001f7c: fld	fa4,192(s0)
    .word 0x7363203b  # 80001f7e: .insn	4, 0x7363203b
    .half 0x7272  # 80001f82: ld	tp,312(sp)
    .half 0x2020  # 80001f84: fld	fs0,64(s0)
    .half 0x2020  # 80001f86: fld	fs0,64(s0)
    .half 0x2020  # 80001f88: fld	fs0,64(s0)
    .half 0x3e2d  # 80001f8a: addiw	t3,t3,-21 # 0x19feb
    .half 0x3020  # 80001f8c: fld	fs0,96(s0)
    .half 0x2578  # 80001f8e: fld	fa4,200(a0)
    .half 0x786c  # 80001f90: ld	a1,240(s0)
    .half 0x2820  # 80001f92: fld	fs0,80(s0)
    .half 0x2558  # 80001f94: fld	fa4,136(a0)
    .word 0x29646c2b  # 80001f96: .insn	4, 0x29646c2b
    .half 0x2020  # 80001f9a: fld	fs0,64(s0)
    .half 0x7320  # 80001f9c: ld	s0,96(a4)
    .half 0x6570  # 80001f9e: ld	a2,200(a0)
    .word 0x58203a63  # 80001fa0: .insn	4, 0x58203a63
    .half 0x000a  # 80001fa4: c.slli	zero,0x2
    .half 0x0000  # 80001fa6: unimp
    .word 0x205d425b  # 80001fa8: .insn	4, 0x205d425b
    .half 0x3e2d  # 80001fac: addiw	t3,t3,-21
    .half 0x7720  # 80001fae: ld	s0,104(a4)
    .half 0x6972  # 80001fb0: ld	s2,280(sp)
    .half 0x6974  # 80001fb2: ld	a3,208(a0)
    .half 0x676e  # 80001fb4: ld	a4,216(sp)
    .half 0x6920  # 80001fb6: ld	s0,80(a0)
    .half 0x736e  # 80001fb8: ld	t1,248(sp)
    .half 0x7274  # 80001fba: ld	a3,224(a2)
    .half 0x6375  # 80001fbc: lui	t1,0x1d
    .half 0x6974  # 80001fbe: ld	a3,208(a0)
    .word 0x69206e6f  # 80001fc0: jal	t3,0x80008652
    .half 0x7374  # 80001fc4: ld	a3,224(a4)
    .half 0x6c65  # 80001fc6: lui	s8,0x19
    .half 0x2066  # 80001fc8: fld	ft0,88(sp)
    .word 0x20736177  # 80001fca: .insn	4, 0x20736177
    .word 0x6e756f63  # 80001fce: bltu	a0,t2,0x800026cc
    .half 0x6574  # 80001fd2: ld	a3,200(a0)
    .half 0x2064  # 80001fd4: fld	fs1,192(s0)
    .word 0x74206e6f  # 80001fd6: jal	t3,0x80008718
    .word 0x6f20706f  # 80001fda: j	0x800096cc
    .half 0x2066  # 80001fde: fld	ft0,88(sp)
    .half 0x6874  # 80001fe0: ld	a3,208(s0)
    .half 0x2065  # 80001fe2: .insn	2, 0x2065
    .word 0x74697277  # 80001fe4: .insn	4, 0x74697277
    .half 0x6574  # 80001fe8: ld	a3,200(a0)
    .half 0x206e  # 80001fea: fld	ft0,216(sp)
    .half 0x6176  # 80001fec: ld	sp,344(sp)
    .half 0x756c  # 80001fee: ld	a1,232(a0)
    .half 0x2065  # 80001ff0: .insn	2, 0x2065
    .half 0x4228  # 80001ff2: lw	a0,64(a2)
    .half 0x4755  # 80001ff4: li	a4,21
    .half 0x0a29  # 80001ff6: addi	s4,s4,10
    .zero 8  # 0x80001ff8..0x80002000 zero padding
    .word 0x205d435b  # 80002000: .insn	4, 0x205d435b
    .half 0x746d  # 80002004: lui	s0,0xffffb
    .half 0x6d69  # 80002006: lui	s10,0x1a
    .half 0x3d65  # 80002008: addiw	s10,s10,-7 # 0x19ff9
    .half 0x6c25  # 8000200a: lui	s8,0x9
    .half 0x2075  # 8000200c: .insn	2, 0x2075
    .half 0x696d  # 8000200e: lui	s2,0x1b
    .half 0x3d65  # 80002010: addiw	s10,s10,-7
    .half 0x6c25  # 80002012: lui	s8,0x9
    .half 0x2078  # 80002014: fld	fa4,192(s0)
    .half 0x696d  # 80002016: lui	s2,0x1b
    .half 0x3d70  # 80002018: fld	fa2,248(a0)
    .half 0x6c25  # 8000201a: lui	s8,0x9
    .half 0x2078  # 8000201c: fld	fa4,192(s0)
    .half 0x736d  # 8000201e: lui	t1,0xffffb
    .half 0x6174  # 80002020: ld	a3,192(a0)
    .half 0x7574  # 80002022: ld	a3,232(a0)
    .word 0x6c253d73  # 80002024: csrrc	s10,0x6c2,a0
    .half 0x0a78  # 80002028: addi	a4,sp,284
    .half 0x0000  # 8000202a: unimp
    .half 0x0000  # 8000202c: unimp
    .half 0x0000  # 8000202e: unimp
    .half 0x6f6e  # 80002030: ld	t5,216(sp)
    .half 0x0070  # 80002032: addi	a2,sp,12
    .half 0x0000  # 80002034: unimp
    .half 0x0000  # 80002036: unimp
    .half 0x646c  # 80002038: ld	a1,200(s0)
    .half 0x0000  # 8000203a: unimp
    .half 0x0000  # 8000203c: unimp
    .half 0x0000  # 8000203e: unimp
    .word 0x00006473  # 80002040: csrrsi	s0,0x0,0
    .half 0x0000  # 80002044: unimp
    .half 0x0000  # 80002046: unimp
    .word 0x72727363  # 80002048: bgeu	tp,t2,0x8000276e
    .half 0x0000  # 8000204c: unimp
    .half 0x0000  # 8000204e: unimp
    .half 0x6566  # 80002050: ld	a0,88(sp)
    .half 0x636e  # 80002052: ld	t1,216(sp)
    .half 0x0065  # 80002054: c.nop	25
    .half 0x0000  # 80002056: unimp
    .half 0x646c  # 80002058: ld	a1,200(s0)
    .half 0x7820  # 8000205a: ld	s0,112(s0)
    .word 0x00000033  # 8000205c: add	zero,zero,zero
    .half 0x3d3d  # 80002060: addiw	s10,s10,-17
    .half 0x203d  # 80002062: .insn	2, 0x203d
    .word 0x6d6d7573  # 80002064: csrrci	a0,0x6d6,26
    .half 0x7261  # 80002068: lui	tp,0xffff8
    .half 0x3a79  # 8000206a: addiw	s4,s4,-2
    .half 0x5b20  # 8000206c: lw	s0,112(a4)
    .half 0x5d41  # 8000206e: li	s10,-16
    .half 0x4d20  # 80002070: lw	s0,88(a0)
    .half 0x5050  # 80002072: lw	a2,36(s0)
    .word 0x504e4d2f  # 80002074: .insn	4, 0x504e4d2f
    .half 0x2050  # 80002078: fld	fa2,128(s0)
    .half 0x6572  # 8000207a: ld	a0,280(sp)
    .word 0x76726573  # 8000207c: csrrsi	a0,0x767,4
    .half 0x6465  # 80002080: lui	s0,0x19
    .half 0x762d  # 80002082: lui	a2,0xfffeb
    .half 0x6c61  # 80002084: lui	s8,0x18
    .half 0x6575  # 80002086: lui	a0,0x1d
    .half 0x7320  # 80002088: ld	s0,96(a4)
    .half 0x6f74  # 8000208a: ld	a3,216(a4)
    .half 0x6572  # 8000208c: ld	a0,280(sp)
    .half 0x3a64  # 8000208e: fld	fs1,240(a2)
    .half 0x2520  # 80002090: fld	fs0,72(a0)
    .word 0x207c2073  # 80002092: csrs	0x207,s8
    .word 0x205d425b  # 80002096: .insn	4, 0x205d425b
    .half 0x696d  # 8000209a: lui	s2,0x1b
    .half 0x736e  # 8000209c: ld	t1,248(sp)
    .half 0x7274  # 8000209e: ld	a3,224(a2)
    .half 0x7465  # 800020a0: lui	s0,0xffff9
    .half 0x7720  # 800020a2: ld	s0,104(a4)
    .half 0x6972  # 800020a4: ld	s2,280(sp)
    .half 0x6574  # 800020a6: ld	a3,200(a0)
    .half 0x6320  # 800020a8: ld	s0,64(a4)
    .word 0x746e756f  # 800020aa: jal	a0,0x800e97f0
    .half 0x6465  # 800020ae: lui	s0,0x19
    .half 0x6f20  # 800020b0: ld	s0,88(a4)
    .half 0x206e  # 800020b2: fld	ft0,216(sp)
    .half 0x6f74  # 800020b4: ld	a3,216(a4)
    .half 0x3a70  # 800020b6: fld	fa2,240(a2)
    .half 0x2520  # 800020b8: fld	fs0,72(a0)
    .word 0x207c2073  # 800020ba: csrs	0x207,s8
    .word 0x205d435b  # 800020be: .insn	4, 0x205d435b
    .word 0x20494657  # 800020c2: .insn	4, 0x20494657
    .half 0x656d  # 800020c6: lui	a0,0x1b
    .half 0x6370  # 800020c8: ld	a2,192(a4)
    .half 0x2120  # 800020ca: fld	fs0,64(a0)
    .half 0x203d  # 800020cc: .insn	2, 0x203d
    .word 0x2b696677  # 800020ce: .insn	4, 0x2b696677
    .half 0x3a34  # 800020d2: fld	fa3,112(a2)
    .half 0x2520  # 800020d4: fld	fs0,72(a0)
    .word 0x3d3d2073  # 800020d6: csrs	pmpaddr35,s10
    .half 0x0a3d  # 800020da: addi	s4,s4,15
    .half 0x0000  # 800020dc: unimp
    .half 0x0000  # 800020de: unimp
    .half 0x7845  # 800020e0: lui	a6,0xffff1
    .half 0x7469  # 800020e2: lui	s0,0xffffa
    .half 0x7720  # 800020e4: ld	s0,104(a4)
    .half 0x7469  # 800020e6: lui	s0,0xffffa
    .half 0x2068  # 800020e8: fld	fa0,192(s0)
    .word 0x65646f63  # 800020ea: bltu	s0,s6,0x80002748
    .half 0x3d20  # 800020ee: fld	fs0,120(a0)
    .half 0x2520  # 800020f0: fld	fs0,72(a0)
    .half 0x0a64  # 800020f2: addi	s1,sp,284
    .half 0x0000  # 800020f4: unimp
    .half 0x0000  # 800020f6: unimp
    .half 0x6e66  # 800020f8: ld	t3,88(sp)
    .half 0x2b69  # 800020fa: addiw	s6,s6,26
    .half 0x0000  # 800020fc: unimp
    .half 0x0000  # 800020fe: unimp
    .half 0x6e66  # 80002100: ld	t3,88(sp)
    .half 0x0069  # 80002102: c.nop	26
    .half 0x0000  # 80002104: unimp
    .half 0x0000  # 80002106: unimp
    .half 0x616e  # 80002108: ld	sp,216(sp)
    .half 0x006e  # 8000210a: c.slli	zero,0x1b
    .half 0x0000  # 8000210c: unimp
    .half 0x0000  # 8000210e: unimp
    .half 0x6e66  # 80002110: ld	t3,88(sp)
    .half 0x2d69  # 80002112: addiw	s10,s10,26
    .half 0x0000  # 80002114: unimp
    .half 0x0000  # 80002116: unimp
    .half 0x0004  # 80002118: .insn	2, 0x0004
    .half 0x0000  # 8000211a: unimp
    .half 0x0000  # 8000211c: unimp
    .half 0x0000  # 8000211e: unimp
    .half 0x0008  # 80002120: .insn	2, 0x0008
    .half 0x0000  # 80002122: unimp
    .half 0x0000  # 80002124: unimp
    .half 0x0000  # 80002126: unimp
    .half 0x0010  # 80002128: .insn	2, 0x0010
    .half 0x0000  # 8000212a: unimp
    .half 0x0000  # 8000212c: unimp
    .half 0x0000  # 8000212e: unimp
    .half 0x0020  # 80002130: addi	s0,sp,8
    .half 0x0000  # 80002132: unimp
    .half 0x0000  # 80002134: unimp
    .half 0x0000  # 80002136: unimp
    .half 0x0040  # 80002138: addi	s0,sp,4
    .zero 8  # 0x8000213a..0x80002142 zero padding
    .half 0x0000  # 80002142: unimp
    .half 0xf4e6  # 80002144: sd	s9,104(sp)
    .half 0xffff  # 80002146: .insn	2, 0xffff
    .half 0xf47e  # 80002148: sd	t6,40(sp)
    .half 0xffff  # 8000214a: .insn	2, 0xffff
    .half 0xf47e  # 8000214c: sd	t6,40(sp)
    .half 0xffff  # 8000214e: .insn	2, 0xffff
    .half 0xf4dc  # 80002150: sd	a5,168(s1)
    .half 0xffff  # 80002152: .insn	2, 0xffff
    .half 0xf47e  # 80002154: sd	t6,40(sp)
    .half 0xffff  # 80002156: .insn	2, 0xffff
    .half 0xf47e  # 80002158: sd	t6,40(sp)
    .half 0xffff  # 8000215a: .insn	2, 0xffff
    .half 0xf47e  # 8000215c: sd	t6,40(sp)
    .half 0xffff  # 8000215e: .insn	2, 0xffff
    .half 0xf47e  # 80002160: sd	t6,40(sp)
    .half 0xffff  # 80002162: .insn	2, 0xffff
    .half 0xf47e  # 80002164: sd	t6,40(sp)
    .half 0xffff  # 80002166: .insn	2, 0xffff
    .half 0xf47e  # 80002168: sd	t6,40(sp)
    .half 0xffff  # 8000216a: .insn	2, 0xffff
    .half 0xf47e  # 8000216c: sd	t6,40(sp)
    .half 0xffff  # 8000216e: .insn	2, 0xffff
    .half 0xf4d2  # 80002170: sd	s4,104(sp)
    .half 0xffff  # 80002172: .insn	2, 0xffff
    .half 0xf47e  # 80002174: sd	t6,40(sp)
    .half 0xffff  # 80002176: .insn	2, 0xffff
    .half 0xf4c8  # 80002178: sd	a0,168(s1)
    .half 0xffff  # 8000217a: .insn	2, 0xffff
    .half 0xf47e  # 8000217c: sd	t6,40(sp)
    .half 0xffff  # 8000217e: .insn	2, 0xffff
    .half 0xf47e  # 80002180: sd	t6,40(sp)
    .half 0xffff  # 80002182: .insn	2, 0xffff
    .half 0xf4be  # 80002184: sd	a5,104(sp)
    .half 0xffff  # 80002186: .insn	2, 0xffff
    .half 0xf6a4  # 80002188: sd	s1,104(a3)
    .half 0xffff  # 8000218a: .insn	2, 0xffff
    .half 0xf4b8  # 8000218c: sd	a4,104(s1)
    .half 0xffff  # 8000218e: .insn	2, 0xffff
    .half 0xf4ac  # 80002190: sd	a1,104(s1)
    .half 0xffff  # 80002192: .insn	2, 0xffff
    .half 0xf4b8  # 80002194: sd	a4,104(s1)
    .half 0xffff  # 80002196: .insn	2, 0xffff
    .half 0xf688  # 80002198: sd	a0,40(a3)
    .half 0xffff  # 8000219a: .insn	2, 0xffff
    .half 0xf4b8  # 8000219c: sd	a4,104(s1)
    .half 0xffff  # 8000219e: .insn	2, 0xffff
    .half 0xf4b8  # 800021a0: sd	a4,104(s1)
    .half 0xffff  # 800021a2: .insn	2, 0xffff
    .half 0xf4b8  # 800021a4: sd	a4,104(s1)
    .half 0xffff  # 800021a6: .insn	2, 0xffff
    .half 0xf4b8  # 800021a8: sd	a4,104(s1)
    .half 0xffff  # 800021aa: .insn	2, 0xffff
    .half 0xf4b8  # 800021ac: sd	a4,104(s1)
    .half 0xffff  # 800021ae: .insn	2, 0xffff
    .half 0xf4b8  # 800021b0: sd	a4,104(s1)
    .half 0xffff  # 800021b2: .insn	2, 0xffff
    .half 0xf4b8  # 800021b4: sd	a4,104(s1)
    .half 0xffff  # 800021b6: .insn	2, 0xffff
    .half 0xf4ac  # 800021b8: sd	a1,104(s1)
    .half 0xffff  # 800021ba: .insn	2, 0xffff
    .half 0xf4b8  # 800021bc: sd	a4,104(s1)
    .half 0xffff  # 800021be: .insn	2, 0xffff
    .half 0xf4b8  # 800021c0: sd	a4,104(s1)
    .half 0xffff  # 800021c2: .insn	2, 0xffff
    .half 0xf4b8  # 800021c4: sd	a4,104(s1)
    .half 0xffff  # 800021c6: .insn	2, 0xffff
    .half 0xf4b8  # 800021c8: sd	a4,104(s1)
    .half 0xffff  # 800021ca: .insn	2, 0xffff
    .half 0xf4b8  # 800021cc: sd	a4,104(s1)
    .half 0xffff  # 800021ce: .insn	2, 0xffff
    .half 0xf4ac  # 800021d0: sd	a1,104(s1)
    .half 0xffff  # 800021d2: .insn	2, 0xffff
    .half 0xf70e  # 800021d4: sd	gp,424(sp)
    .half 0xffff  # 800021d6: .insn	2, 0xffff
    .half 0xf3b6  # 800021d8: sd	a3,480(sp)
    .half 0xffff  # 800021da: .insn	2, 0xffff
    .half 0xf3b6  # 800021dc: sd	a3,480(sp)
    .half 0xffff  # 800021de: .insn	2, 0xffff
    .half 0xf3b6  # 800021e0: sd	a3,480(sp)
    .half 0xffff  # 800021e2: .insn	2, 0xffff
    .half 0xf3b6  # 800021e4: sd	a3,480(sp)
    .half 0xffff  # 800021e6: .insn	2, 0xffff
    .half 0xf3b6  # 800021e8: sd	a3,480(sp)
    .half 0xffff  # 800021ea: .insn	2, 0xffff
    .half 0xf3b6  # 800021ec: sd	a3,480(sp)
    .half 0xffff  # 800021ee: .insn	2, 0xffff
    .half 0xf3b6  # 800021f0: sd	a3,480(sp)
    .half 0xffff  # 800021f2: .insn	2, 0xffff
    .half 0xf3b6  # 800021f4: sd	a3,480(sp)
    .half 0xffff  # 800021f6: .insn	2, 0xffff
    .half 0xf3b6  # 800021f8: sd	a3,480(sp)
    .half 0xffff  # 800021fa: .insn	2, 0xffff
    .half 0xf3b6  # 800021fc: sd	a3,480(sp)
    .half 0xffff  # 800021fe: .insn	2, 0xffff
    .half 0xf3b6  # 80002200: sd	a3,480(sp)
    .half 0xffff  # 80002202: .insn	2, 0xffff
    .half 0xf3b6  # 80002204: sd	a3,480(sp)
    .half 0xffff  # 80002206: .insn	2, 0xffff
    .half 0xf3b6  # 80002208: sd	a3,480(sp)
    .half 0xffff  # 8000220a: .insn	2, 0xffff
    .half 0xf3b6  # 8000220c: sd	a3,480(sp)
    .half 0xffff  # 8000220e: .insn	2, 0xffff
    .half 0xf3b6  # 80002210: sd	a3,480(sp)
    .half 0xffff  # 80002212: .insn	2, 0xffff
    .half 0xf3b6  # 80002214: sd	a3,480(sp)
    .half 0xffff  # 80002216: .insn	2, 0xffff
    .half 0xf3b6  # 80002218: sd	a3,480(sp)
    .half 0xffff  # 8000221a: .insn	2, 0xffff
    .half 0xf3b6  # 8000221c: sd	a3,480(sp)
    .half 0xffff  # 8000221e: .insn	2, 0xffff
    .half 0xf3b6  # 80002220: sd	a3,480(sp)
    .half 0xffff  # 80002222: .insn	2, 0xffff
    .half 0xf3b6  # 80002224: sd	a3,480(sp)
    .half 0xffff  # 80002226: .insn	2, 0xffff
    .half 0xf3b6  # 80002228: sd	a3,480(sp)
    .half 0xffff  # 8000222a: .insn	2, 0xffff
    .half 0xf3b6  # 8000222c: sd	a3,480(sp)
    .half 0xffff  # 8000222e: .insn	2, 0xffff
    .half 0xf3b6  # 80002230: sd	a3,480(sp)
    .half 0xffff  # 80002232: .insn	2, 0xffff
    .half 0xf3b6  # 80002234: sd	a3,480(sp)
    .half 0xffff  # 80002236: .insn	2, 0xffff
    .half 0xf3b6  # 80002238: sd	a3,480(sp)
    .half 0xffff  # 8000223a: .insn	2, 0xffff
    .half 0xf3b6  # 8000223c: sd	a3,480(sp)
    .half 0xffff  # 8000223e: .insn	2, 0xffff
    .half 0xf3b6  # 80002240: sd	a3,480(sp)
    .half 0xffff  # 80002242: .insn	2, 0xffff
    .half 0xf3b6  # 80002244: sd	a3,480(sp)
    .half 0xffff  # 80002246: .insn	2, 0xffff
    .half 0xf3b6  # 80002248: sd	a3,480(sp)
    .half 0xffff  # 8000224a: .insn	2, 0xffff
    .half 0xf3b6  # 8000224c: sd	a3,480(sp)
    .half 0xffff  # 8000224e: .insn	2, 0xffff
    .half 0xf3b6  # 80002250: sd	a3,480(sp)
    .half 0xffff  # 80002252: .insn	2, 0xffff
    .half 0xf66e  # 80002254: sd	s11,296(sp)
    .half 0xffff  # 80002256: .insn	2, 0xffff
    .half 0xf6a0  # 80002258: sd	s0,104(a3)
    .half 0xffff  # 8000225a: .insn	2, 0xffff
    .half 0xf66e  # 8000225c: sd	s11,296(sp)
    .half 0xffff  # 8000225e: .insn	2, 0xffff
    .half 0xf3b6  # 80002260: sd	a3,480(sp)
    .half 0xffff  # 80002262: .insn	2, 0xffff
    .half 0xf3b6  # 80002264: sd	a3,480(sp)
    .half 0xffff  # 80002266: .insn	2, 0xffff
    .half 0xf3b6  # 80002268: sd	a3,480(sp)
    .half 0xffff  # 8000226a: .insn	2, 0xffff
    .half 0xf3b6  # 8000226c: sd	a3,480(sp)
    .half 0xffff  # 8000226e: .insn	2, 0xffff
    .half 0xf3b6  # 80002270: sd	a3,480(sp)
    .half 0xffff  # 80002272: .insn	2, 0xffff
    .half 0xf3b6  # 80002274: sd	a3,480(sp)
    .half 0xffff  # 80002276: .insn	2, 0xffff
    .half 0xf3b6  # 80002278: sd	a3,480(sp)
    .half 0xffff  # 8000227a: .insn	2, 0xffff
    .half 0xf3b6  # 8000227c: sd	a3,480(sp)
    .half 0xffff  # 8000227e: .insn	2, 0xffff
    .half 0xf3b6  # 80002280: sd	a3,480(sp)
    .half 0xffff  # 80002282: .insn	2, 0xffff
    .half 0xf3b6  # 80002284: sd	a3,480(sp)
    .half 0xffff  # 80002286: .insn	2, 0xffff
    .half 0xf3b6  # 80002288: sd	a3,480(sp)
    .half 0xffff  # 8000228a: .insn	2, 0xffff
    .half 0xf3b6  # 8000228c: sd	a3,480(sp)
    .half 0xffff  # 8000228e: .insn	2, 0xffff
    .half 0xf3b6  # 80002290: sd	a3,480(sp)
    .half 0xffff  # 80002292: .insn	2, 0xffff
    .half 0xf3b6  # 80002294: sd	a3,480(sp)
    .half 0xffff  # 80002296: .insn	2, 0xffff
    .half 0xf3b6  # 80002298: sd	a3,480(sp)
    .half 0xffff  # 8000229a: .insn	2, 0xffff
    .half 0xf3b6  # 8000229c: sd	a3,480(sp)
    .half 0xffff  # 8000229e: .insn	2, 0xffff
    .half 0xf7f2  # 800022a0: sd	t3,488(sp)
    .half 0xffff  # 800022a2: .insn	2, 0xffff
    .half 0xf3b6  # 800022a4: sd	a3,480(sp)
    .half 0xffff  # 800022a6: .insn	2, 0xffff
    .half 0xf3b6  # 800022a8: sd	a3,480(sp)
    .half 0xffff  # 800022aa: .insn	2, 0xffff
    .half 0xf3b6  # 800022ac: sd	a3,480(sp)
    .half 0xffff  # 800022ae: .insn	2, 0xffff
    .half 0xf3b6  # 800022b0: sd	a3,480(sp)
    .half 0xffff  # 800022b2: .insn	2, 0xffff
    .half 0xf3b6  # 800022b4: sd	a3,480(sp)
    .half 0xffff  # 800022b6: .insn	2, 0xffff
    .half 0xf3b6  # 800022b8: sd	a3,480(sp)
    .half 0xffff  # 800022ba: .insn	2, 0xffff
    .half 0xf3b6  # 800022bc: sd	a3,480(sp)
    .half 0xffff  # 800022be: .insn	2, 0xffff
    .half 0xf3b6  # 800022c0: sd	a3,480(sp)
    .half 0xffff  # 800022c2: .insn	2, 0xffff
    .half 0xf3b6  # 800022c4: sd	a3,480(sp)
    .half 0xffff  # 800022c6: .insn	2, 0xffff
    .half 0xf7f2  # 800022c8: sd	t3,488(sp)
    .half 0xffff  # 800022ca: .insn	2, 0xffff
    .half 0xf6c2  # 800022cc: sd	a6,360(sp)
    .half 0xffff  # 800022ce: .insn	2, 0xffff
    .half 0xf7f2  # 800022d0: sd	t3,488(sp)
    .half 0xffff  # 800022d2: .insn	2, 0xffff
    .half 0xf66e  # 800022d4: sd	s11,296(sp)
    .half 0xffff  # 800022d6: .insn	2, 0xffff
    .half 0xf6a0  # 800022d8: sd	s0,104(a3)
    .half 0xffff  # 800022da: .insn	2, 0xffff
    .half 0xf66e  # 800022dc: sd	s11,296(sp)
    .half 0xffff  # 800022de: .insn	2, 0xffff
    .half 0x0000  # 800022e0: unimp
    .half 0x0000  # 800022e2: unimp
    .half 0x0000  # 800022e4: unimp
    .half 0x3ff0  # 800022e6: fld	fa2,248(a5)
    .half 0x0000  # 800022e8: unimp
    .half 0x0000  # 800022ea: unimp
    .half 0x0000  # 800022ec: unimp
    .half 0x4024  # 800022ee: lw	s1,64(s0)
    .half 0x0000  # 800022f0: unimp
    .half 0x0000  # 800022f2: unimp
    .half 0x0000  # 800022f4: unimp
    .half 0x4059  # 800022f6: c.li	zero,22
    .half 0x0000  # 800022f8: unimp
    .half 0x0000  # 800022fa: unimp
    .half 0x4000  # 800022fc: lw	s0,0(s0)
    .word 0x0000408f  # 800022fe: .insn	4, 0x408f
    .half 0x0000  # 80002302: unimp
    .half 0x8800  # 80002304: .insn	2, 0x8800
    .word 0x000040c3  # 80002306: fmadd.s	ft1,ft0,ft0,ft0,rmm
    .half 0x0000  # 8000230a: unimp
    .half 0x6a00  # 8000230c: ld	s0,16(a2)
    .half 0x40f8  # 8000230e: lw	a4,68(s1)
    .half 0x0000  # 80002310: unimp
    .half 0x0000  # 80002312: unimp
    .half 0x8480  # 80002314: .insn	2, 0x8480
    .half 0x412e  # 80002316: lw	sp,200(sp)
    .half 0x0000  # 80002318: unimp
    .half 0x0000  # 8000231a: unimp
    .half 0x12d0  # 8000231c: addi	a2,sp,356
    .word 0x00004163  # 8000231e: bltz	zero,0x80002320
    .half 0x0000  # 80002322: unimp
    .half 0xd784  # 80002324: sw	s1,40(a5)
    .word 0x00004197  # 80002326: auipc	gp,0x4
    .half 0x0000  # 8000232a: unimp
    .half 0xcd65  # 8000232c: beqz	a0,0x80002424
    .half 0x41cd  # 8000232e: li	gp,19
    .half 0xffff  # 80002330: .insn	2, 0xffff
    .half 0xffff  # 80002332: .insn	2, 0xffff
    .half 0xffff  # 80002334: .insn	2, 0xffff
    .word 0xffff7fef  # 80002336: jal	t6,0x7fffa334
    .half 0xffff  # 8000233a: .insn	2, 0xffff
    .half 0xffff  # 8000233c: .insn	2, 0xffff
    .word 0x79fbffef  # 8000233e: jal	t6,0x800c22dc
    .half 0x509f  # 80002342: .insn	6, 0x3fd34413509f
    .half 0x4413  # 80002344: continuation
    .half 0x3fd3  # 80002346: continuation
    .word 0x8b60c8b3  # 80002348: .insn	4, 0x8b60c8b3
    .half 0x8a28  # 8000234c: .insn	2, 0x8a28
    .half 0x3fc6  # 8000234e: fld	ft11,112(sp)
    .half 0x0000  # 80002350: unimp
    .half 0x0000  # 80002352: unimp
    .half 0x0000  # 80002354: unimp
    .half 0x3ff8  # 80002356: fld	fa4,248(a5)
    .half 0x4361  # 80002358: li	t1,24
    .word 0x87a7636f  # 8000235a: jal	t1,0x7ff783d4
    .half 0x3fd2  # 8000235e: fld	ft11,304(sp)
    .half 0xa371  # 80002360: j	0x800028ec
    .half 0x0979  # 80002362: addi	s2,s2,30 # 0x1b01e
    .word 0x400a934f  # 80002364: fnmadd.s	ft6,fs5,ft0,fs0,rtz
    .half 0x0000  # 80002368: unimp
    .half 0x0000  # 8000236a: unimp
    .half 0x0000  # 8000236c: unimp
    .half 0x3fe0  # 8000236e: fld	fs0,248(a5)
    .word 0xfefa39ef  # 80002370: jal	s3,0x7ffa635e
    .half 0x2e42  # 80002374: fld	ft8,16(sp)
    .half 0x3fe6  # 80002376: fld	ft11,120(sp)
    .half 0x5516  # 80002378: lw	a0,100(sp)
    .half 0xbbb5  # 8000237a: j	0x800020f6
    .half 0x6bb1  # 8000237c: lui	s7,0xc
    .half 0x4002  # 8000237e: .insn	2, 0x4002
    .half 0x0000  # 80002380: unimp
    .half 0x0000  # 80002382: unimp
    .half 0x0000  # 80002384: unimp
    .half 0x402c  # 80002386: lw	a1,64(s0)
    .half 0x0000  # 80002388: unimp
    .half 0x0000  # 8000238a: unimp
    .half 0x0000  # 8000238c: unimp
    .half 0x4024  # 8000238e: lw	s1,64(s0)
    .half 0x0000  # 80002390: unimp
    .half 0x0000  # 80002392: unimp
    .half 0x0000  # 80002394: unimp
    .half 0x4018  # 80002396: lw	a4,0(s0)
    .half 0x0000  # 80002398: unimp
    .half 0x0000  # 8000239a: unimp
    .half 0x0000  # 8000239c: unimp
    .half 0x4000  # 8000239e: lw	s0,0(s0)
    .half 0x0000  # 800023a0: unimp
    .half 0x0000  # 800023a2: unimp
    .half 0x0000  # 800023a4: unimp
    .half 0x3ff0  # 800023a6: fld	fa2,248(a5)
    .half 0x432d  # 800023a8: li	t1,11
    .half 0xeb1c  # 800023aa: sd	a5,16(a4)
    .half 0x36e2  # 800023ac: fld	fa3,56(sp)
    .half 0x3f1a  # 800023ae: fld	ft10,416(sp)
    .half 0x0000  # 800023b0: unimp
    .half 0x0000  # 800023b2: unimp
    .half 0x8480  # 800023b4: .insn	2, 0x8480
    .half 0x412e  # 800023b6: lw	sp,200(sp)
    .half 0x0000  # 800023b8: unimp
    .half 0x0000  # 800023ba: unimp
    .half 0xcd65  # 800023bc: beqz	a0,0x800024b4
    .half 0x41cd  # 800023be: li	gp,19
    .half 0x0000  # 800023c0: unimp
    .half 0x0000  # 800023c2: unimp
    .half 0xcd65  # 800023c4: beqz	a0,0x800024bc
    .half 0xc1cd  # 800023c6: beqz	a1,0x80002468
    .zero 120  # 0x800023c8..0x80002440 zero padding
