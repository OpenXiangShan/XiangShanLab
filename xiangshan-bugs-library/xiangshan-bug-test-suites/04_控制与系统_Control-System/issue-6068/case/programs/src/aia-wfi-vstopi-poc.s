/*
 * Rebuildable assembly reconstructed from the compiled attached PoC image.
 * Every loadable instruction/data byte is emitted without .incbin.
 * Sections retain their original VMAs and ownership flags.
 */
.section .text, "ax"
.globl _start
.type _start, @function
_start:
    .word 0x00000093    # 80000000: li	ra,0
    .word 0x00000113    # 80000004: li	sp,0
    .word 0x00000193    # 80000008: li	gp,0
    .word 0x00000213    # 8000000c: li	tp,0
    .word 0x00000293    # 80000010: li	t0,0
    .word 0x00000313    # 80000014: li	t1,0
    .word 0x00000393    # 80000018: li	t2,0
    .word 0x00000413    # 8000001c: li	s0,0
    .word 0x00000493    # 80000020: li	s1,0
    .word 0x00000513    # 80000024: li	a0,0
    .word 0x00000593    # 80000028: li	a1,0
    .word 0x00000613    # 8000002c: li	a2,0
    .word 0x00000693    # 80000030: li	a3,0
    .word 0x00000713    # 80000034: li	a4,0
    .word 0x00000793    # 80000038: li	a5,0
    .word 0x00000813    # 8000003c: li	a6,0
    .word 0x00000893    # 80000040: li	a7,0
    .word 0x00000913    # 80000044: li	s2,0
    .word 0x00000993    # 80000048: li	s3,0
    .word 0x00000a13    # 8000004c: li	s4,0
    .word 0x00000a93    # 80000050: li	s5,0
    .word 0x00000b13    # 80000054: li	s6,0
    .word 0x00000b93    # 80000058: li	s7,0
    .word 0x00000c13    # 8000005c: li	s8,0
    .word 0x00000c93    # 80000060: li	s9,0
    .word 0x00000d13    # 80000064: li	s10,0
    .word 0x00000d93    # 80000068: li	s11,0
    .word 0x00000e13    # 8000006c: li	t3,0
    .word 0x00000e93    # 80000070: li	t4,0
    .word 0x00000f13    # 80000074: li	t5,0
    .word 0x00000f93    # 80000078: li	t6,0
    .half 0x6509    # 8000007c: lui	a0,0x2
    .word 0x30052073    # 8000007e: csrs	mstatus,a0
    .word 0x00305073    # 80000082: csrwi	fcsr,0
    .word 0xf0000053    # 80000086: fmv.w.x	ft0,zero
    .word 0xf00000d3    # 8000008a: fmv.w.x	ft1,zero
    .word 0xf0000153    # 8000008e: fmv.w.x	ft2,zero
    .word 0xf00001d3    # 80000092: fmv.w.x	ft3,zero
    .word 0xf0000253    # 80000096: fmv.w.x	ft4,zero
    .word 0xf00002d3    # 8000009a: fmv.w.x	ft5,zero
    .word 0xf0000353    # 8000009e: fmv.w.x	ft6,zero
    .word 0xf00003d3    # 800000a2: fmv.w.x	ft7,zero
    .word 0xf0000453    # 800000a6: fmv.w.x	fs0,zero
    .word 0xf00004d3    # 800000aa: fmv.w.x	fs1,zero
    .word 0xf0000553    # 800000ae: fmv.w.x	fa0,zero
    .word 0xf00005d3    # 800000b2: fmv.w.x	fa1,zero
    .word 0xf0000653    # 800000b6: fmv.w.x	fa2,zero
    .word 0xf00006d3    # 800000ba: fmv.w.x	fa3,zero
    .word 0xf0000753    # 800000be: fmv.w.x	fa4,zero
    .word 0xf00007d3    # 800000c2: fmv.w.x	fa5,zero
    .word 0xf0000853    # 800000c6: fmv.w.x	fa6,zero
    .word 0xf00008d3    # 800000ca: fmv.w.x	fa7,zero
    .word 0xf0000953    # 800000ce: fmv.w.x	fs2,zero
    .word 0xf00009d3    # 800000d2: fmv.w.x	fs3,zero
    .word 0xf0000a53    # 800000d6: fmv.w.x	fs4,zero
    .word 0xf0000ad3    # 800000da: fmv.w.x	fs5,zero
    .word 0xf0000b53    # 800000de: fmv.w.x	fs6,zero
    .word 0xf0000bd3    # 800000e2: fmv.w.x	fs7,zero
    .word 0xf0000c53    # 800000e6: fmv.w.x	fs8,zero
    .word 0xf0000cd3    # 800000ea: fmv.w.x	fs9,zero
    .word 0xf0000d53    # 800000ee: fmv.w.x	fs10,zero
    .word 0xf0000dd3    # 800000f2: fmv.w.x	fs11,zero
    .word 0xf0000e53    # 800000f6: fmv.w.x	ft8,zero
    .word 0xf0000ed3    # 800000fa: fmv.w.x	ft9,zero
    .word 0xf0000f53    # 800000fe: fmv.w.x	ft10,zero
    .word 0xf0000fd3    # 80000102: fmv.w.x	ft11,zero
    .word 0x00002297    # 80000106: auipc	t0,0x2
    .word 0xefa28293    # 8000010a: addi	t0,t0,-262 # 80002000 <_stack_top>
    .word 0x0000a317    # 8000010e: auipc	t1,0xa
    .word 0xef230313    # 80000112: addi	t1,t1,-270 # 8000a000 <_stack_pointer>
    .word 0x40530e33    # 80000116: sub	t3,t1,t0
    .word 0xf1402ef3    # 8000011a: csrr	t4,mhartid
    .word 0x03de0f33    # 8000011e: mul	t5,t3,t4
    .word 0x006f0133    # 80000122: add	sp,t5,t1
    .word 0x1a0000ef    # 80000126: jal	800002c6 <_trm_init>
    .half 0x0000    # 8000012a: unimp
    .half 0x0000    # 8000012c: unimp
    .byte 0x00    # 8000012e: alignment padding
    .byte 0x00    # 8000012f: alignment padding
m_trap_entry:
    .word 0x342023f3    # 80000130: csrr	t2,mcause
    .word 0x00001297    # 80000134: auipc	t0,0x1
    .word 0x6f428293    # 80000138: addi	t0,t0,1780 # 80001828 <trap_mcause>
    .word 0x0072b023    # 8000013c: sd	t2,0(t0)
    .word 0x341023f3    # 80000140: csrr	t2,mepc
    .word 0x00001297    # 80000144: auipc	t0,0x1
    .word 0x6dc28293    # 80000148: addi	t0,t0,1756 # 80001820 <trap_mepc>
    .word 0x0072b023    # 8000014c: sd	t2,0(t0)
    .word 0x343023f3    # 80000150: csrr	t2,mtval
    .word 0x00001297    # 80000154: auipc	t0,0x1
    .word 0x6c428293    # 80000158: addi	t0,t0,1732 # 80001818 <trap_mtval>
    .word 0x0072b023    # 8000015c: sd	t2,0(t0)
    .half 0x4305    # 80000160: li	t1,1
    .word 0x00001297    # 80000162: auipc	t0,0x1
    .word 0x6ae28293    # 80000166: addi	t0,t0,1710 # 80001810 <trap_taken>
    .word 0x0062b023    # 8000016a: sd	t1,0(t0)
    .word 0x341023f3    # 8000016e: csrr	t2,mepc
    .half 0x0391    # 80000172: addi	t2,t2,4
    .word 0x34139073    # 80000174: csrw	mepc,t2
    .word 0x30200073    # 80000178: mret
    .half 0x0001    # 8000017c: nop
    .word 0x00000013    # 8000017e: nop
main:
    .half 0x1101    # 80000182: addi	sp,sp,-32
    .half 0xec06    # 80000184: sd	ra,24(sp)
    .half 0xe822    # 80000186: sd	s0,16(sp)
    .half 0xe426    # 80000188: sd	s1,8(sp)
    .half 0x52fd    # 8000018a: li	t0,-1
    .word 0x3b029073    # 8000018c: csrw	pmpaddr0,t0
    .half 0x42fd    # 80000190: li	t0,31
    .word 0x3a029073    # 80000192: csrw	pmpcfg0,t0
    .word 0x00000797    # 80000196: auipc	a5,0x0
    .word 0xf9a78793    # 8000019a: addi	a5,a5,-102 # 80000130 <m_trap_entry>
    .word 0x30579073    # 8000019e: csrw	mtvec,a5
    .half 0x47a1    # 800001a2: li	a5,8
    .word 0x3007b073    # 800001a4: csrc	mstatus,a5
    .half 0x479d    # 800001a8: li	a5,7
    .half 0x17ea    # 800001aa: slli	a5,a5,0x3a
    .word 0x30c79073    # 800001ac: csrw	mstateen0,a5
    .word 0x00001797    # 800001b0: auipc	a5,0x1
    .word 0x6607b023    # 800001b4: sd	zero,1632(a5) # 80001810 <trap_taken>
    .half 0x4401    # 800001b8: li	s0,0
    .word 0x60941073    # 800001ba: csrw	hvictl,s0
    .word 0x64541073    # 800001be: csrw	hvip,s0
    .word 0x60441073    # 800001c2: csrw	hie,s0
    .word 0x34441073    # 800001c6: csrw	mip,s0
    .word 0x30441073    # 800001ca: csrw	mie,s0
    .word 0x60341073    # 800001ce: csrw	hideleg,s0
    .half 0x4791    # 800001d2: li	a5,4
    .word 0x64579073    # 800001d4: csrw	hvip,a5
    .word 0x60479073    # 800001d8: csrw	hie,a5
    .word 0x30479073    # 800001dc: csrw	mie,a5
    .word 0x0ff0000f    # 800001e0: fence
    .word 0x0ff0000f    # 800001e4: fence
    .word 0xb00027f3    # 800001e8: csrr	a5,mcycle
    .word 0x10500073    # 800001ec: wfi
    .word 0xb00024f3    # 800001f0: csrr	s1,mcycle
    .half 0x8c9d    # 800001f4: sub	s1,s1,a5
    .half 0x85a6    # 800001f6: mv	a1,s1
    .word 0x00001517    # 800001f8: auipc	a0,0x1
    .word 0x27850513    # 800001fc: addi	a0,a0,632 # 80001470 <printf_+0x32>
    .word 0x23e010ef    # 80000200: jal	8000143e <printf_>
    .word 0x60941073    # 80000204: csrw	hvictl,s0
    .word 0x64541073    # 80000208: csrw	hvip,s0
    .word 0x60441073    # 8000020c: csrw	hie,s0
    .word 0x34441073    # 80000210: csrw	mip,s0
    .word 0x30441073    # 80000214: csrw	mie,s0
    .word 0x60341073    # 80000218: csrw	hideleg,s0
    .word 0x68041073    # 8000021c: csrw	hgatp,s0
    .word 0x28041073    # 80000220: csrw	vsatp,s0
    .word 0x60041073    # 80000224: csrw	hstatus,s0
    .word 0x401007b7    # 80000228: lui	a5,0x40100
    .word 0x10278793    # 8000022c: addi	a5,a5,258 # 40100102 <i+0x401000e2>
    .word 0x60979073    # 80000230: csrw	hvictl,a5
    .word 0x0ff0000f    # 80000234: fence
    .half 0x0001    # 80000238: nop
    .half 0x0001    # 8000023a: nop
    .half 0x0001    # 8000023c: nop
    .half 0x0001    # 8000023e: nop
    .half 0x0001    # 80000240: nop
    .half 0x0001    # 80000242: nop
    .half 0x0001    # 80000244: nop
    .half 0x0001    # 80000246: nop
    .word 0xeb002673    # 80000248: csrr	a2,vstopi
    .word 0x0ff0000f    # 8000024c: fence
    .word 0xb00027f3    # 80000250: csrr	a5,mcycle
    .word 0x10500073    # 80000254: wfi
    .word 0xb0002473    # 80000258: csrr	s0,mcycle
    .half 0x8c1d    # 8000025c: sub	s0,s0,a5
    .half 0x85a2    # 8000025e: mv	a1,s0
    .word 0x00001517    # 80000260: auipc	a0,0x1
    .word 0x24050513    # 80000264: addi	a0,a0,576 # 800014a0 <printf_+0x62>
    .word 0x1d6010ef    # 80000268: jal	8000143e <printf_>
    .half 0x67e1    # 8000026c: lui	a5,0x18
    .word 0x6a078793    # 8000026e: addi	a5,a5,1696 # 186a0 <i+0x18680>
    .word 0x00f43733    # 80000272: sltu	a4,s0,a5
    .word 0x00f4b4b3    # 80000276: sltu	s1,s1,a5
    .word 0x00173793    # 8000027a: seqz	a5,a4
    .half 0x8cfd    # 8000027e: and	s1,s1,a5
    .half 0xcc91    # 80000280: beqz	s1,8000029c <main+0x11a>
    .half 0x85a2    # 80000282: mv	a1,s0
    .word 0x00001517    # 80000284: auipc	a0,0x1
    .word 0x26450513    # 80000288: addi	a0,a0,612 # 800014e8 <printf_+0xaa>
    .word 0x1b2010ef    # 8000028c: jal	8000143e <printf_>
    .half 0x60e2    # 80000290: ld	ra,24(sp)
    .half 0x6442    # 80000292: ld	s0,16(sp)
    .half 0x64a2    # 80000294: ld	s1,8(sp)
    .half 0x4501    # 80000296: li	a0,0
    .half 0x6105    # 80000298: addi	sp,sp,32
    .half 0x8082    # 8000029a: ret
    .word 0x00001517    # 8000029c: auipc	a0,0x1
    .word 0x29450513    # 800002a0: addi	a0,a0,660 # 80001530 <printf_+0xf2>
    .word 0x19a010ef    # 800002a4: jal	8000143e <printf_>
    .half 0xb7e5    # 800002a8: j	80000290 <main+0x10e>
_putc:
    .half 0xa081    # 800002aa: j	800002ea <__am_uartlite_putchar>
_halt:
    .half 0x1141    # 800002ac: addi	sp,sp,-16
    .half 0xe406    # 800002ae: sd	ra,8(sp)
    .half 0x85aa    # 800002b0: mv	a1,a0
    .half 0x852a    # 800002b2: mv	a0,a0
    .word 0x0005006b    # 800002b4: .word	0x0005006b
    .word 0x00001517    # 800002b8: auipc	a0,0x1
    .word 0x29850513    # 800002bc: addi	a0,a0,664 # 80001550 <printf_+0x112>
    .word 0x17e010ef    # 800002c0: jal	8000143e <printf_>
    .half 0xa001    # 800002c4: j	800002c4 <_halt+0x18>
_trm_init:
    .half 0x1141    # 800002c6: addi	sp,sp,-16
    .half 0xe406    # 800002c8: sd	ra,8(sp)
    .word 0x014000ef    # 800002ca: jal	800002de <__am_init_uartlite>
    .word 0x00001517    # 800002ce: auipc	a0,0x1
    .word 0x2b750513    # 800002d2: addi	a0,a0,695 # 80001585 <__am_mainargs>
    .word 0xeadff0ef    # 800002d6: jal	80000182 <main>
    .word 0xfd3ff0ef    # 800002da: jal	800002ac <_halt>
__am_init_uartlite:
    .word 0x406007b7    # 800002de: lui	a5,0x40600
    .half 0x470d    # 800002e2: li	a4,3
    .word 0x00e78623    # 800002e4: sb	a4,12(a5) # 4060000c <i+0x405fffec>
    .half 0x8082    # 800002e8: ret
__am_uartlite_putchar:
    .half 0x47a9    # 800002ea: li	a5,10
    .word 0x00f50e63    # 800002ec: beq	a0,a5,80000308 <__am_uartlite_putchar+0x1e>
    .word 0x40600737    # 800002f0: lui	a4,0x40600
    .half 0x0721    # 800002f4: addi	a4,a4,8 # 40600008 <i+0x405fffe8>
    .word 0x00074783    # 800002f6: lbu	a5,0(a4)
    .half 0x8ba1    # 800002fa: andi	a5,a5,8
    .half 0xffed    # 800002fc: bnez	a5,800002f6 <__am_uartlite_putchar+0xc>
    .word 0x406007b7    # 800002fe: lui	a5,0x40600
    .word 0x00a78223    # 80000302: sb	a0,4(a5) # 40600004 <i+0x405fffe4>
    .half 0x8082    # 80000306: ret
    .word 0x40600737    # 80000308: lui	a4,0x40600
    .half 0x0721    # 8000030c: addi	a4,a4,8 # 40600008 <i+0x405fffe8>
    .word 0x00074783    # 8000030e: lbu	a5,0(a4)
    .half 0x8ba1    # 80000312: andi	a5,a5,8
    .half 0xffed    # 80000314: bnez	a5,8000030e <__am_uartlite_putchar+0x24>
    .word 0x406007b7    # 80000316: lui	a5,0x40600
    .half 0x4735    # 8000031a: li	a4,13
    .word 0x00e78223    # 8000031c: sb	a4,4(a5) # 40600004 <i+0x405fffe4>
    .half 0xbfc1    # 80000320: j	800002f0 <__am_uartlite_putchar+0x6>
_out_null:
    .half 0x8082    # 80000322: ret
_out_rev:
    .half 0x711d    # 80000324: addi	sp,sp,-96
    .half 0xe8a2    # 80000326: sd	s0,80(sp)
    .half 0xfc4e    # 80000328: sd	s3,56(sp)
    .half 0xf852    # 8000032a: sd	s4,48(sp)
    .half 0xf456    # 8000032c: sd	s5,40(sp)
    .half 0xf05a    # 8000032e: sd	s6,32(sp)
    .half 0xec5e    # 80000330: sd	s7,24(sp)
    .half 0xe862    # 80000332: sd	s8,16(sp)
    .half 0xe466    # 80000334: sd	s9,8(sp)
    .half 0xec86    # 80000336: sd	ra,88(sp)
    .half 0x8cc6    # 80000338: mv	s9,a7
    .half 0xe4a6    # 8000033a: sd	s1,72(sp)
    .half 0xe0ca    # 8000033c: sd	s2,64(sp)
    .word 0x0038f893    # 8000033e: andi	a7,a7,3
    .half 0x89aa    # 80000342: mv	s3,a0
    .half 0x8a2e    # 80000344: mv	s4,a1
    .half 0x8b32    # 80000346: mv	s6,a2
    .half 0x8ab6    # 80000348: mv	s5,a3
    .half 0x8bba    # 8000034a: mv	s7,a4
    .half 0x843e    # 8000034c: mv	s0,a5
    .half 0x8c42    # 8000034e: mv	s8,a6
    .word 0x08089363    # 80000350: bnez	a7,800003d6 <_out_rev+0xb2>
    .word 0x080807bb    # 80000354: zext.w	a5,a6
    .word 0x40878933    # 80000358: sub	s2,a5,s0
    .half 0x9932    # 8000035c: add	s2,s2,a2
    .half 0x84b2    # 8000035e: mv	s1,a2
    .word 0x06f47f63    # 80000360: bgeu	s0,a5,800003de <_out_rev+0xba>
    .half 0x8626    # 80000364: mv	a2,s1
    .half 0x86d6    # 80000366: mv	a3,s5
    .half 0x0485    # 80000368: addi	s1,s1,1
    .half 0x85d2    # 8000036a: mv	a1,s4
    .word 0x02000513    # 8000036c: li	a0,32
    .half 0x9982    # 80000370: jalr	s3
    .word 0xff2499e3    # 80000372: bne	s1,s2,80000364 <_out_rev+0x40>
    .half 0xc031    # 80000376: beqz	s0,800003ba <_out_rev+0x96>
    .half 0x9922    # 80000378: add	s2,s2,s0
    .word 0x40890633    # 8000037a: sub	a2,s2,s0
    .half 0x147d    # 8000037e: addi	s0,s0,-1
    .word 0x008b87b3    # 80000380: add	a5,s7,s0
    .word 0x0007c503    # 80000384: lbu	a0,0(a5)
    .half 0x86d6    # 80000388: mv	a3,s5
    .half 0x85d2    # 8000038a: mv	a1,s4
    .half 0x84ca    # 8000038c: mv	s1,s2
    .half 0x9982    # 8000038e: jalr	s3
    .half 0xf46d    # 80000390: bnez	s0,8000037a <_out_rev+0x56>
    .word 0x002cfc93    # 80000392: andi	s9,s9,2
    .word 0x020c8263    # 80000396: beqz	s9,800003ba <_out_rev+0x96>
    .word 0x41648b33    # 8000039a: sub	s6,s1,s6
    .word 0x080c0c3b    # 8000039e: zext.w	s8,s8
    .word 0x018b7c63    # 800003a2: bgeu	s6,s8,800003ba <_out_rev+0x96>
    .half 0x8626    # 800003a6: mv	a2,s1
    .half 0x86d6    # 800003a8: mv	a3,s5
    .half 0x85d2    # 800003aa: mv	a1,s4
    .word 0x02000513    # 800003ac: li	a0,32
    .half 0x0b05    # 800003b0: addi	s6,s6,1
    .half 0x0485    # 800003b2: addi	s1,s1,1
    .half 0x9982    # 800003b4: jalr	s3
    .word 0xff8b68e3    # 800003b6: bltu	s6,s8,800003a6 <_out_rev+0x82>
    .half 0x60e6    # 800003ba: ld	ra,88(sp)
    .half 0x6446    # 800003bc: ld	s0,80(sp)
    .half 0x6906    # 800003be: ld	s2,64(sp)
    .half 0x79e2    # 800003c0: ld	s3,56(sp)
    .half 0x7a42    # 800003c2: ld	s4,48(sp)
    .half 0x7aa2    # 800003c4: ld	s5,40(sp)
    .half 0x7b02    # 800003c6: ld	s6,32(sp)
    .half 0x6be2    # 800003c8: ld	s7,24(sp)
    .half 0x6c42    # 800003ca: ld	s8,16(sp)
    .half 0x6ca2    # 800003cc: ld	s9,8(sp)
    .half 0x8526    # 800003ce: mv	a0,s1
    .half 0x64a6    # 800003d0: ld	s1,72(sp)
    .half 0x6125    # 800003d2: addi	sp,sp,96
    .half 0x8082    # 800003d4: ret
    .half 0x8932    # 800003d6: mv	s2,a2
    .half 0x84b2    # 800003d8: mv	s1,a2
    .half 0xffd9    # 800003da: bnez	a5,80000378 <_out_rev+0x54>
    .half 0xbf5d    # 800003dc: j	80000392 <_out_rev+0x6e>
    .half 0x8932    # 800003de: mv	s2,a2
    .half 0xfc41    # 800003e0: bnez	s0,80000378 <_out_rev+0x54>
    .half 0xbfe1    # 800003e2: j	800003ba <_out_rev+0x96>
_ntoa_long:
    .half 0x715d    # 800003e4: addi	sp,sp,-80
    .half 0xe0a2    # 800003e6: sd	s0,64(sp)
    .half 0x4466    # 800003e8: lw	s0,88(sp)
    .half 0xfc26    # 800003ea: sd	s1,56(sp)
    .half 0xf84a    # 800003ec: sd	s2,48(sp)
    .half 0xf44e    # 800003ee: sd	s3,40(sp)
    .half 0xe486    # 800003f0: sd	ra,72(sp)
    .half 0x8ec2    # 800003f2: mv	t4,a6
    .half 0x8e3a    # 800003f4: mv	t3,a4
    .half 0x4846    # 800003f6: lw	a6,80(sp)
    .half 0x84be    # 800003f8: mv	s1,a5
    .word 0x40047993    # 800003fa: andi	s3,s0,1024
    .word 0x01047913    # 800003fe: andi	s2,s0,16
    .half 0xe711    # 80000402: bnez	a4,8000040e <_ntoa_long+0x2a>
    .half 0x8922    # 80000404: mv	s2,s0
    .half 0x983d    # 80000406: andi	s0,s0,-17
    .word 0x08099e63    # 80000408: bnez	s3,800004a4 <_ntoa_long+0xc0>
    .half 0x4901    # 8000040c: li	s2,0
    .word 0x06100293    # 8000040e: li	t0,97
    .word 0x48545793    # 80000412: bexti	a5,s0,0x5
    .word 0x10079363    # 80000416: bnez	a5,8000051c <_ntoa_long+0x138>
    .half 0x4781    # 8000041a: li	a5,0
    .half 0x870a    # 8000041c: mv	a4,sp
    .half 0x43a5    # 8000041e: li	t2,9
    .half 0x32d9    # 80000420: addiw	t0,t0,-10
    .word 0x02000093    # 80000422: li	ra,32
    .half 0xa021    # 80000426: j	8000042e <_ntoa_long+0x4a>
    .word 0x02178a63    # 80000428: beq	a5,ra,8000045c <_ntoa_long+0x78>
    .half 0x8e1a    # 8000042c: mv	t3,t1
    .word 0x03de7f33    # 8000042e: remu	t5,t3,t4
    .word 0x0fff7313    # 80000432: zext.b	t1,t5
    .word 0x03030f9b    # 80000436: addiw	t6,t1,48
    .word 0x0062833b    # 8000043a: addw	t1,t0,t1
    .word 0x0ff37313    # 8000043e: zext.b	t1,t1
    .word 0x01e3e463    # 80000442: bltu	t2,t5,8000044a <_ntoa_long+0x66>
    .word 0x0ffff313    # 80000446: zext.b	t1,t6
    .half 0x0785    # 8000044a: addi	a5,a5,1
    .word 0x00f70f33    # 8000044c: add	t5,a4,a5
    .word 0xfe6f0fa3    # 80000450: sb	t1,-1(t5)
    .word 0x03de5333    # 80000454: divu	t1,t3,t4
    .word 0xfdde78e3    # 80000458: bgeu	t3,t4,80000428 <_ntoa_long+0x44>
    .word 0x00247313    # 8000045c: andi	t1,s0,2
    .word 0x04030b63    # 80000460: beqz	t1,800004b6 <_ntoa_long+0xd2>
    .word 0x0e090a63    # 80000464: beqz	s2,80000558 <_ntoa_long+0x174>
    .word 0x0c099563    # 80000468: bnez	s3,80000532 <_ntoa_long+0x14e>
    .half 0xebdd    # 8000046c: bnez	a5,80000522 <_ntoa_long+0x13e>
    .half 0x47c1    # 8000046e: li	a5,16
    .word 0x20fe8963    # 80000470: beq	t4,a5,80000682 <_ntoa_long+0x29e>
    .half 0x4789    # 80000474: li	a5,2
    .word 0x26fe8263    # 80000476: beq	t4,a5,800006da <_ntoa_long+0x2f6>
    .word 0x03000793    # 8000047a: li	a5,48
    .word 0x00f10023    # 8000047e: sb	a5,0(sp)
    .half 0x4785    # 80000482: li	a5,1
    .word 0x14049a63    # 80000484: bnez	s1,800005d8 <_ntoa_long+0x1f4>
    .word 0x00447893    # 80000488: andi	a7,s0,4
    .word 0x1c088d63    # 8000048c: beqz	a7,80000666 <_ntoa_long+0x282>
    .word 0x02078493    # 80000490: addi	s1,a5,32
    .word 0x002488b3    # 80000494: add	a7,s1,sp
    .word 0x02b00313    # 80000498: li	t1,43
    .word 0xfe688023    # 8000049c: sb	t1,-32(a7)
    .half 0x0785    # 800004a0: addi	a5,a5,1
    .half 0xa87d    # 800004a2: j	80000560 <_ntoa_long+0x17c>
    .word 0x00297913    # 800004a4: andi	s2,s2,2
    .half 0x4781    # 800004a8: li	a5,0
    .half 0x870a    # 800004aa: mv	a4,sp
    .word 0xfc091ce3    # 800004ac: bnez	s2,80000484 <_ntoa_long+0xa0>
    .word 0x40000993    # 800004b0: li	s3,1024
    .half 0x870a    # 800004b4: mv	a4,sp
    .word 0x08088e3b    # 800004b6: zext.w	t3,a7
    .word 0x0a081d63    # 800004ba: bnez	a6,80000574 <_ntoa_long+0x190>
    .word 0xfbc7f3e3    # 800004be: bgeu	a5,t3,80000464 <_ntoa_long+0x80>
    .word 0x02000313    # 800004c2: li	t1,32
    .word 0x00147293    # 800004c6: andi	t0,s0,1
    .word 0x20678b63    # 800004ca: beq	a5,t1,800006e0 <_ntoa_long+0x2fc>
    .word 0x03000f13    # 800004ce: li	t5,48
    .word 0x02000f93    # 800004d2: li	t6,32
    .half 0xa019    # 800004d6: j	800004dc <_ntoa_long+0xf8>
    .word 0x0ff78463    # 800004d8: beq	a5,t6,800005c0 <_ntoa_long+0x1dc>
    .half 0x0785    # 800004dc: addi	a5,a5,1
    .word 0x00f70333    # 800004de: add	t1,a4,a5
    .word 0xffe30fa3    # 800004e2: sb	t5,-1(t1)
    .word 0xffc7e9e3    # 800004e6: bltu	a5,t3,800004d8 <_ntoa_long+0xf4>
    .word 0xf6028de3    # 800004ea: beqz	t0,80000464 <_ntoa_long+0x80>
    .word 0x08080e3b    # 800004ee: zext.w	t3,a6
    .word 0xf7c7f9e3    # 800004f2: bgeu	a5,t3,80000464 <_ntoa_long+0x80>
    .word 0x02000313    # 800004f6: li	t1,32
    .word 0x03000f13    # 800004fa: li	t5,48
    .word 0x02000f93    # 800004fe: li	t6,32
    .word 0x00679563    # 80000502: bne	a5,t1,8000050c <_ntoa_long+0x128>
    .half 0xa40d    # 80000506: j	80000728 <_ntoa_long+0x344>
    .word 0x13f78f63    # 80000508: beq	a5,t6,80000646 <_ntoa_long+0x262>
    .half 0x0785    # 8000050c: addi	a5,a5,1
    .word 0x00f70333    # 8000050e: add	t1,a4,a5
    .word 0xffe30fa3    # 80000512: sb	t5,-1(t1)
    .word 0xffc799e3    # 80000516: bne	a5,t3,80000508 <_ntoa_long+0x124>
    .half 0xb7a9    # 8000051a: j	80000464 <_ntoa_long+0x80>
    .word 0x04100293    # 8000051c: li	t0,65
    .half 0xbded    # 80000520: j	8000041a <_ntoa_long+0x36>
    .word 0x080888bb    # 80000522: zext.w	a7,a7
    .word 0x10f88b63    # 80000526: beq	a7,a5,8000063c <_ntoa_long+0x258>
    .word 0x080808bb    # 8000052a: zext.w	a7,a6
    .word 0x10f88763    # 8000052e: beq	a7,a5,8000063c <_ntoa_long+0x258>
    .half 0x48c1    # 80000532: li	a7,16
    .word 0x111e8e63    # 80000534: beq	t4,a7,80000650 <_ntoa_long+0x26c>
    .half 0x4889    # 80000538: li	a7,2
    .word 0x0f1e8263    # 8000053a: beq	t4,a7,8000061e <_ntoa_long+0x23a>
    .word 0x02000893    # 8000053e: li	a7,32
    .word 0x01178f63    # 80000542: beq	a5,a7,80000560 <_ntoa_long+0x17c>
    .half 0x88be    # 80000546: mv	a7,a5
    .half 0x0785    # 80000548: addi	a5,a5,1
    .word 0x02088893    # 8000054a: addi	a7,a7,32
    .half 0x988a    # 8000054e: add	a7,a7,sp
    .word 0x03000313    # 80000550: li	t1,48
    .word 0xfe688023    # 80000554: sb	t1,-32(a7)
    .word 0x02000893    # 80000558: li	a7,32
    .word 0xf31794e3    # 8000055c: bne	a5,a7,80000484 <_ntoa_long+0xa0>
    .half 0x88a2    # 80000560: mv	a7,s0
    .word 0xdc3ff0ef    # 80000562: jal	80000324 <_out_rev>
    .half 0x60a6    # 80000566: ld	ra,72(sp)
    .half 0x6406    # 80000568: ld	s0,64(sp)
    .half 0x74e2    # 8000056a: ld	s1,56(sp)
    .half 0x7942    # 8000056c: ld	s2,48(sp)
    .half 0x79a2    # 8000056e: ld	s3,40(sp)
    .half 0x6161    # 80000570: addi	sp,sp,80
    .half 0x8082    # 80000572: ret
    .word 0x00147293    # 80000574: andi	t0,s0,1
    .half 0x8322    # 80000578: mv	t1,s0
    .word 0x06028963    # 8000057a: beqz	t0,800005ec <_ntoa_long+0x208>
    .half 0xeccd    # 8000057e: bnez	s1,80000638 <_ntoa_long+0x254>
    .word 0x00c37313    # 80000580: andi	t1,t1,12
    .word 0x0a031a63    # 80000584: bnez	t1,80000638 <_ntoa_long+0x254>
    .word 0xf7c7f3e3    # 80000588: bgeu	a5,t3,800004ee <_ntoa_long+0x10a>
    .word 0x02000313    # 8000058c: li	t1,32
    .word 0xf2679fe3    # 80000590: bne	a5,t1,800004ce <_ntoa_long+0xea>
    .word 0x0307ea63    # 80000594: bltu	a5,a6,800005c8 <_ntoa_long+0x1e4>
    .word 0x02000793    # 80000598: li	a5,32
    .word 0xfc0902e3    # 8000059c: beqz	s2,80000560 <_ntoa_long+0x17c>
    .word 0x18099c63    # 800005a0: bnez	s3,80000738 <_ntoa_long+0x354>
    .word 0x00f88463    # 800005a4: beq	a7,a5,800005ac <_ntoa_long+0x1c8>
    .word 0xf8f815e3    # 800005a8: bne	a6,a5,80000532 <_ntoa_long+0x14e>
    .half 0x48fd    # 800005ac: li	a7,31
    .half 0x4341    # 800005ae: li	t1,16
    .word 0x126e8b63    # 800005b0: beq	t4,t1,800006e6 <_ntoa_long+0x302>
    .half 0x4789    # 800005b4: li	a5,2
    .word 0x14fe8763    # 800005b6: beq	t4,a5,80000704 <_ntoa_long+0x320>
    .word 0x00188793    # 800005ba: addi	a5,a7,1
    .half 0xb771    # 800005be: j	8000054a <_ntoa_long+0x166>
    .word 0x08028363    # 800005c0: beqz	t0,80000646 <_ntoa_long+0x262>
    .word 0x0907f163    # 800005c4: bgeu	a5,a6,80000646 <_ntoa_long+0x262>
    .word 0xf8090ce3    # 800005c8: beqz	s2,80000560 <_ntoa_long+0x17c>
    .word 0x14099363    # 800005cc: bnez	s3,80000712 <_ntoa_long+0x32e>
    .word 0xf6f891e3    # 800005d0: bne	a7,a5,80000532 <_ntoa_long+0x14e>
    .half 0x48fd    # 800005d4: li	a7,31
    .half 0xbfe1    # 800005d6: j	800005ae <_ntoa_long+0x1ca>
    .word 0x02078493    # 800005d8: addi	s1,a5,32
    .word 0x002488b3    # 800005dc: add	a7,s1,sp
    .word 0x02d00313    # 800005e0: li	t1,45
    .word 0xfe688023    # 800005e4: sb	t1,-32(a7)
    .half 0x0785    # 800005e8: addi	a5,a5,1
    .half 0xbf9d    # 800005ea: j	80000560 <_ntoa_long+0x17c>
    .word 0xe7c7fce3    # 800005ec: bgeu	a5,t3,80000464 <_ntoa_long+0x80>
    .word 0x02000313    # 800005f0: li	t1,32
    .word 0xec679de3    # 800005f4: bne	a5,t1,800004ce <_ntoa_long+0xea>
    .word 0x06090463    # 800005f8: beqz	s2,80000660 <_ntoa_long+0x27c>
    .word 0x06099263    # 800005fc: bnez	s3,80000660 <_ntoa_long+0x27c>
    .word 0x02000793    # 80000600: li	a5,32
    .word 0x14fe0163    # 80000604: beq	t3,a5,80000746 <_ntoa_long+0x362>
    .word 0x12f80f63    # 80000608: beq	a6,a5,80000746 <_ntoa_long+0x362>
    .half 0x47c1    # 8000060c: li	a5,16
    .word 0x04fe8963    # 8000060e: beq	t4,a5,80000660 <_ntoa_long+0x27c>
    .half 0x4789    # 80000612: li	a5,2
    .word 0x04fe8663    # 80000614: beq	t4,a5,80000660 <_ntoa_long+0x27c>
    .word 0x02000793    # 80000618: li	a5,32
    .half 0xb70d    # 8000061c: j	8000053e <_ntoa_long+0x15a>
    .word 0x02000893    # 8000061e: li	a7,32
    .word 0xf3178fe3    # 80000622: beq	a5,a7,80000560 <_ntoa_long+0x17c>
    .word 0x02078893    # 80000626: addi	a7,a5,32
    .half 0x988a    # 8000062a: add	a7,a7,sp
    .word 0x06200313    # 8000062c: li	t1,98
    .word 0xfe688023    # 80000630: sb	t1,-32(a7)
    .half 0x0785    # 80000634: addi	a5,a5,1
    .half 0xb721    # 80000636: j	8000053e <_ntoa_long+0x15a>
    .half 0x387d    # 80000638: addiw	a6,a6,-1
    .half 0xb7b9    # 8000063a: j	80000588 <_ntoa_long+0x1a4>
    .word 0xfff78893    # 8000063c: addi	a7,a5,-1
    .word 0xe20887e3    # 80000640: beqz	a7,8000046e <_ntoa_long+0x8a>
    .half 0xb7ad    # 80000644: j	800005ae <_ntoa_long+0x1ca>
    .word 0x02000793    # 80000646: li	a5,32
    .word 0xe0091fe3    # 8000064a: bnez	s2,80000468 <_ntoa_long+0x84>
    .half 0xbf09    # 8000064e: j	80000560 <_ntoa_long+0x17c>
    .word 0x02047893    # 80000650: andi	a7,s0,32
    .word 0x04089663    # 80000654: bnez	a7,800006a0 <_ntoa_long+0x2bc>
    .word 0x02000893    # 80000658: li	a7,32
    .word 0x07179663    # 8000065c: bne	a5,a7,800006c8 <_ntoa_long+0x2e4>
    .word 0x02000793    # 80000660: li	a5,32
    .half 0xbdf5    # 80000664: j	80000560 <_ntoa_long+0x17c>
    .word 0x00847893    # 80000666: andi	a7,s0,8
    .word 0xee088be3    # 8000066a: beqz	a7,80000560 <_ntoa_long+0x17c>
    .word 0x02078493    # 8000066e: addi	s1,a5,32
    .word 0x002488b3    # 80000672: add	a7,s1,sp
    .word 0x02000313    # 80000676: li	t1,32
    .word 0xfe688023    # 8000067a: sb	t1,-32(a7)
    .half 0x0785    # 8000067e: addi	a5,a5,1
    .half 0xb5c5    # 80000680: j	80000560 <_ntoa_long+0x17c>
    .word 0x02047793    # 80000682: andi	a5,s0,32
    .half 0xeb95    # 80000686: bnez	a5,800006ba <_ntoa_long+0x2d6>
    .word 0x07800793    # 80000688: li	a5,120
    .word 0x00f10023    # 8000068c: sb	a5,0(sp)
    .word 0x03000793    # 80000690: li	a5,48
    .word 0x00f100a3    # 80000694: sb	a5,1(sp)
    .half 0x4789    # 80000698: li	a5,2
    .word 0xde0487e3    # 8000069a: beqz	s1,80000488 <_ntoa_long+0xa4>
    .half 0xbf2d    # 8000069e: j	800005d8 <_ntoa_long+0x1f4>
    .word 0x02000893    # 800006a0: li	a7,32
    .word 0xfb178ee3    # 800006a4: beq	a5,a7,80000660 <_ntoa_long+0x27c>
    .word 0x02078893    # 800006a8: addi	a7,a5,32
    .half 0x988a    # 800006ac: add	a7,a7,sp
    .word 0x05800313    # 800006ae: li	t1,88
    .word 0xfe688023    # 800006b2: sb	t1,-32(a7)
    .half 0x0785    # 800006b6: addi	a5,a5,1
    .half 0xb559    # 800006b8: j	8000053e <_ntoa_long+0x15a>
    .half 0x678d    # 800006ba: lui	a5,0x3
    .word 0x05878793    # 800006bc: addi	a5,a5,88 # 3058 <i+0x3038>
    .word 0x00f11023    # 800006c0: sh	a5,0(sp)
    .half 0x4789    # 800006c4: li	a5,2
    .half 0xbfd1    # 800006c6: j	8000069a <_ntoa_long+0x2b6>
    .word 0x02078893    # 800006c8: addi	a7,a5,32
    .half 0x988a    # 800006cc: add	a7,a7,sp
    .word 0x07800313    # 800006ce: li	t1,120
    .word 0xfe688023    # 800006d2: sb	t1,-32(a7)
    .half 0x0785    # 800006d6: addi	a5,a5,1
    .half 0xb59d    # 800006d8: j	8000053e <_ntoa_long+0x15a>
    .word 0x06200793    # 800006da: li	a5,98
    .half 0xb77d    # 800006de: j	8000068c <_ntoa_long+0x2a8>
    .word 0xea029ce3    # 800006e0: bnez	t0,80000598 <_ntoa_long+0x1b4>
    .half 0xbf11    # 800006e4: j	800005f8 <_ntoa_long+0x214>
    .word 0xffe78893    # 800006e6: addi	a7,a5,-2
    .word 0x02088893    # 800006ea: addi	a7,a7,32
    .word 0x02047313    # 800006ee: andi	t1,s0,32
    .half 0x988a    # 800006f2: add	a7,a7,sp
    .half 0x17fd    # 800006f4: addi	a5,a5,-1
    .word 0x00031963    # 800006f6: bnez	t1,80000708 <_ntoa_long+0x324>
    .word 0x07800313    # 800006fa: li	t1,120
    .word 0xfe688023    # 800006fe: sb	t1,-32(a7)
    .half 0xb591    # 80000702: j	80000546 <_ntoa_long+0x162>
    .half 0x87c6    # 80000704: mv	a5,a7
    .half 0xb705    # 80000706: j	80000626 <_ntoa_long+0x242>
    .word 0x05800313    # 80000708: li	t1,88
    .word 0xfe688023    # 8000070c: sb	t1,-32(a7)
    .half 0xbd1d    # 80000710: j	80000546 <_ntoa_long+0x162>
    .half 0x47c1    # 80000712: li	a5,16
    .word 0xf4fe86e3    # 80000714: beq	t4,a5,80000660 <_ntoa_long+0x27c>
    .half 0x4889    # 80000718: li	a7,2
    .word 0x02000793    # 8000071a: li	a5,32
    .word 0xe51e81e3    # 8000071e: beq	t4,a7,80000560 <_ntoa_long+0x17c>
    .word 0x02000793    # 80000722: li	a5,32
    .half 0xbd2d    # 80000726: j	80000560 <_ntoa_long+0x17c>
    .word 0xe2090ce3    # 80000728: beqz	s2,80000560 <_ntoa_long+0x17c>
    .word 0xfe0993e3    # 8000072c: bnez	s3,80000712 <_ntoa_long+0x32e>
    .word 0xe6f88ee3    # 80000730: beq	a7,a5,800005ac <_ntoa_long+0x1c8>
    .word 0xe6f80ce3    # 80000734: beq	a6,a5,800005ac <_ntoa_long+0x1c8>
    .half 0x48c1    # 80000738: li	a7,16
    .word 0xf31e83e3    # 8000073a: beq	t4,a7,80000660 <_ntoa_long+0x27c>
    .half 0x4889    # 8000073e: li	a7,2
    .word 0xdf1e9fe3    # 80000740: bne	t4,a7,8000053e <_ntoa_long+0x15a>
    .half 0xbd31    # 80000744: j	80000560 <_ntoa_long+0x17c>
    .word 0x02000793    # 80000746: li	a5,32
    .half 0x48fd    # 8000074a: li	a7,31
    .half 0xb58d    # 8000074c: j	800005ae <_ntoa_long+0x1ca>
_etoa:
    .word 0xa2a528d3    # 8000074e: feq.d	a7,fa0,fa0
    .half 0x7159    # 80000752: addi	sp,sp,-112
    .half 0xf0a2    # 80000754: sd	s0,96(sp)
    .half 0xe8ca    # 80000756: sd	s2,80(sp)
    .half 0xe4ce    # 80000758: sd	s3,72(sp)
    .half 0xe0d2    # 8000075a: sd	s4,64(sp)
    .half 0xfc56    # 8000075c: sd	s5,56(sp)
    .half 0xf85a    # 8000075e: sd	s6,48(sp)
    .half 0xf486    # 80000760: sd	ra,104(sp)
    .half 0x8a2a    # 80000762: mv	s4,a0
    .half 0x8aae    # 80000764: mv	s5,a1
    .half 0x8932    # 80000766: mv	s2,a2
    .half 0x8b36    # 80000768: mv	s6,a3
    .half 0x89be    # 8000076a: mv	s3,a5
    .half 0x8442    # 8000076c: mv	s0,a6
    .word 0x26088f63    # 8000076e: beqz	a7,800009ec <_etoa+0x29e>
    .word 0x00001797    # 80000772: auipc	a5,0x1
    .word 0x0067b787    # 80000776: fld	fa5,6(a5) # 80001778 <pow10.0+0x50>
    .word 0xa2a797d3    # 8000077a: flt.d	a5,fa5,fa0
    .word 0x26079763    # 8000077e: bnez	a5,800009ec <_etoa+0x29e>
    .word 0x00001797    # 80000782: auipc	a5,0x1
    .word 0xffe7b787    # 80000786: fld	fa5,-2(a5) # 80001780 <pow10.0+0x58>
    .word 0xa2f517d3    # 8000078a: flt.d	a5,fa0,fa5
    .word 0x24079f63    # 8000078e: bnez	a5,800009ec <_etoa+0x29e>
    .word 0xf20007d3    # 80000792: fmv.d.x	fa5,zero
    .half 0xeca6    # 80000796: sd	s1,88(sp)
    .half 0xf45e    # 80000798: sd	s7,40(sp)
    .word 0xa2f517d3    # 8000079a: flt.d	a5,fa0,fa5
    .half 0xf062    # 8000079e: sd	s8,32(sp)
    .half 0xec66    # 800007a0: sd	s9,24(sp)
    .word 0xe20506d3    # 800007a2: fmv.x.d	a3,fa0
    .half 0xc789    # 800007a6: beqz	a5,800007b0 <_etoa+0x62>
    .word 0x22a517d3    # 800007a8: fneg.d	fa5,fa0
    .word 0xe20786d3    # 800007ac: fmv.x.d	a3,fa5
    .word 0x40047593    # 800007b0: andi	a1,s0,1024
    .half 0xe191    # 800007b4: bnez	a1,800007b8 <_etoa+0x6a>
    .half 0x4719    # 800007b6: li	a4,6
    .word 0x0346d793    # 800007b8: srli	a5,a3,0x34
    .word 0x7ff7f793    # 800007bc: andi	a5,a5,2047
    .word 0xc017879b    # 800007c0: addiw	a5,a5,-1023
    .word 0xd2078653    # 800007c4: fcvt.d.w	fa2,a5
    .word 0x3ff00613    # 800007c8: li	a2,1023
    .word 0x00c69793    # 800007cc: slli	a5,a3,0xc
    .half 0x1652    # 800007d0: slli	a2,a2,0x34
    .half 0x83b1    # 800007d2: srli	a5,a5,0xc
    .half 0x8fd1    # 800007d4: or	a5,a5,a2
    .word 0x00001517    # 800007d6: auipc	a0,0x1
    .word 0xfb253687    # 800007da: fld	fa3,-78(a0) # 80001788 <pow10.0+0x60>
    .word 0x00001517    # 800007de: auipc	a0,0x1
    .word 0xfb253707    # 800007e2: fld	fa4,-78(a0) # 80001790 <pow10.0+0x68>
    .word 0x72d67643    # 800007e6: fmadd.d	fa2,fa2,fa3,fa4
    .word 0xf2078753    # 800007ea: fmv.d.x	fa4,a5
    .word 0x00001617    # 800007ee: auipc	a2,0x1
    .word 0xfaa63787    # 800007f2: fld	fa5,-86(a2) # 80001798 <pow10.0+0x70>
    .word 0x00001797    # 800007f6: auipc	a5,0x1
    .word 0xfaa7b587    # 800007fa: fld	fa1,-86(a5) # 800017a0 <pow10.0+0x78>
    .word 0x0af777d3    # 800007fe: fsub.d	fa5,fa4,fa5
    .word 0x00001797    # 80000802: auipc	a5,0x1
    .word 0xfa67b687    # 80000806: fld	fa3,-90(a5) # 800017a8 <pow10.0+0x80>
    .word 0x00001797    # 8000080a: auipc	a5,0x1
    .word 0xfa67b207    # 8000080e: fld	ft4,-90(a5) # 800017b0 <pow10.0+0x88>
    .word 0x00001797    # 80000812: auipc	a5,0x1
    .word 0xfa67b187    # 80000816: fld	ft3,-90(a5) # 800017b8 <pow10.0+0x90>
    .word 0x00001797    # 8000081a: auipc	a5,0x1
    .word 0xfa67b107    # 8000081e: fld	ft2,-90(a5) # 800017c0 <pow10.0+0x98>
    .word 0x00001797    # 80000822: auipc	a5,0x1
    .word 0xfa67b707    # 80000826: fld	fa4,-90(a5) # 800017c8 <pow10.0+0xa0>
    .word 0x00001797    # 8000082a: auipc	a5,0x1
    .word 0xfae7b087    # 8000082e: fld	ft1,-82(a5) # 800017d8 <pow10.0+0xb0>
    .word 0x62b7f7c3    # 80000832: fmadd.d	fa5,fa5,fa1,fa2
    .word 0x00001797    # 80000836: auipc	a5,0x1
    .word 0xfb27b007    # 8000083a: fld	ft0,-78(a5) # 800017e8 <pow10.0+0xc0>
    .word 0x00001797    # 8000083e: auipc	a5,0x1
    .word 0xf927b587    # 80000842: fld	fa1,-110(a5) # 800017d0 <pow10.0+0xa8>
    .word 0x00001797    # 80000846: auipc	a5,0x1
    .word 0xf9a7b607    # 8000084a: fld	fa2,-102(a5) # 800017e0 <pow10.0+0xb8>
    .word 0xc2079653    # 8000084e: fcvt.w.d	a2,fa5,rtz
    .word 0xd20607d3    # 80000852: fcvt.d.w	fa5,a2
    .word 0x00060c9b    # 80000856: sext.w	s9,a2
    .word 0x22d7f6c3    # 8000085a: fmadd.d	fa3,fa5,fa3,ft4
    .word 0xc20697d3    # 8000085e: fcvt.w.d	a5,fa3,rtz
    .word 0xd20786d3    # 80000862: fcvt.d.w	fa3,a5
    .word 0x3ff7879b    # 80000866: addiw	a5,a5,1023
    .half 0x17d2    # 8000086a: slli	a5,a5,0x34
    .word 0x1236f6d3    # 8000086c: fmul.d	fa3,fa3,ft3
    .word 0x6a27f7c7    # 80000870: fmsub.d	fa5,fa5,ft2,fa3
    .word 0x12f7f6d3    # 80000874: fmul.d	fa3,fa5,fa5
    .word 0x0af67653    # 80000878: fsub.d	fa2,fa2,fa5
    .word 0x02f7f7d3    # 8000087c: fadd.d	fa5,fa5,fa5
    .word 0x1ae6f753    # 80000880: fdiv.d	fa4,fa3,fa4
    .word 0x02b77753    # 80000884: fadd.d	fa4,fa4,fa1
    .word 0x1ae6f753    # 80000888: fdiv.d	fa4,fa3,fa4
    .word 0x02177753    # 8000088c: fadd.d	fa4,fa4,ft1
    .word 0x1ae6f6d3    # 80000890: fdiv.d	fa3,fa3,fa4
    .word 0xf2078753    # 80000894: fmv.d.x	fa4,a5
    .word 0x02c6f6d3    # 80000898: fadd.d	fa3,fa3,fa2
    .word 0x1ad7f7d3    # 8000089c: fdiv.d	fa5,fa5,fa3
    .word 0x0207f7d3    # 800008a0: fadd.d	fa5,fa5,ft0
    .word 0x12e7f7d3    # 800008a4: fmul.d	fa5,fa5,fa4
    .word 0xf2068753    # 800008a8: fmv.d.x	fa4,a3
    .word 0xa2f717d3    # 800008ac: flt.d	a5,fa4,fa5
    .word 0xe20788d3    # 800008b0: fmv.x.d	a7,fa5
    .half 0xc799    # 800008b4: beqz	a5,800008c2 <_etoa+0x174>
    .word 0x1ab7f7d3    # 800008b6: fdiv.d	fa5,fa5,fa1
    .word 0xfff60c9b    # 800008ba: addiw	s9,a2,-1
    .word 0xe20788d3    # 800008be: fmv.x.d	a7,fa5
    .word 0x0c600793    # 800008c2: li	a5,198
    .word 0x063c8c1b    # 800008c6: addiw	s8,s9,99
    .word 0x0187bc33    # 800008ca: sltu	s8,a5,s8
    .word 0x03441793    # 800008ce: slli	a5,s0,0x34
    .half 0x0c11    # 800008d2: addi	s8,s8,4
    .word 0x0407d163    # 800008d4: bgez	a5,80000916 <_etoa+0x1c8>
    .word 0xf2068753    # 800008d8: fmv.d.x	fa4,a3
    .word 0x00001797    # 800008dc: auipc	a5,0x1
    .word 0xf147b787    # 800008e0: fld	fa5,-236(a5) # 800017f0 <pow10.0+0xc8>
    .word 0xa2e787d3    # 800008e4: fle.d	a5,fa5,fa4
    .word 0x12078a63    # 800008e8: beqz	a5,80000a1c <_etoa+0x2ce>
    .word 0x00001797    # 800008ec: auipc	a5,0x1
    .word 0xf0c7b787    # 800008f0: fld	fa5,-244(a5) # 800017f8 <pow10.0+0xd0>
    .word 0xa2f717d3    # 800008f4: flt.d	a5,fa4,fa5
    .word 0x12078263    # 800008f8: beqz	a5,80000a1c <_etoa+0x2ce>
    .word 0x0007079b    # 800008fc: sext.w	a5,a4
    .half 0x4701    # 80000900: li	a4,0
    .word 0x00fcd663    # 80000902: bge	s9,a5,8000090e <_etoa+0x1c0>
    .word 0x419787bb    # 80000906: subw	a5,a5,s9
    .word 0xfff7871b    # 8000090a: addiw	a4,a5,-1
    .word 0x40046413    # 8000090e: ori	s0,s0,1024
    .half 0x4c01    # 80000912: li	s8,0
    .half 0x4c81    # 80000914: li	s9,0
    .half 0x4781    # 80000916: li	a5,0
    .word 0x013c7463    # 80000918: bgeu	s8,s3,80000920 <_etoa+0x1d2>
    .word 0x418987bb    # 8000091c: subw	a5,s3,s8
    .word 0x00247b93    # 80000920: andi	s7,s0,2
    .word 0x000b8763    # 80000924: beqz	s7,80000932 <_etoa+0x1e4>
    .word 0x001c3613    # 80000928: seqz	a2,s8
    .word 0x40c00633    # 8000092c: neg	a2,a2
    .half 0x8ff1    # 80000930: and	a5,a5,a2
    .word 0x0c0c9c63    # 80000932: bnez	s9,80000a0a <_etoa+0x2bc>
    .word 0xf20007d3    # 80000936: fmv.d.x	fa5,zero
    .word 0xa2f51653    # 8000093a: flt.d	a2,fa0,fa5
    .half 0xc619    # 8000093e: beqz	a2,8000094c <_etoa+0x1fe>
    .word 0xf20687d3    # 80000940: fmv.d.x	fa5,a3
    .word 0x22f797d3    # 80000944: fneg.d	fa5,fa5
    .word 0xe20786d3    # 80000948: fmv.x.d	a3,fa5
    .word 0xf2068553    # 8000094c: fmv.d.x	fa0,a3
    .half 0x864a    # 80000950: mv	a2,s2
    .half 0x86da    # 80000952: mv	a3,s6
    .half 0x85d6    # 80000954: mv	a1,s5
    .half 0x8552    # 80000956: mv	a0,s4
    .word 0xfff47813    # 80000958: andi	a6,s0,-1
    .word 0x48b81813    # 8000095c: bclri	a6,a6,0xb
    .word 0x0c8000ef    # 80000960: jal	80000a28 <_ftoa>
    .half 0x84aa    # 80000964: mv	s1,a0
    .word 0x060c0563    # 80000966: beqz	s8,800009d0 <_etoa+0x282>
    .word 0x02047413    # 8000096a: andi	s0,s0,32
    .word 0x06500513    # 8000096e: li	a0,101
    .half 0xc019    # 80000972: beqz	s0,80000978 <_etoa+0x22a>
    .word 0x04500513    # 80000974: li	a0,69
    .half 0x8626    # 80000978: mv	a2,s1
    .half 0x86da    # 8000097a: mv	a3,s6
    .half 0x85d6    # 8000097c: mv	a1,s5
    .half 0x9a02    # 8000097e: jalr	s4
    .word 0x41fcd71b    # 80000980: sraiw	a4,s9,0x1f
    .half 0x0485    # 80000984: addi	s1,s1,1
    .word 0x00ecc6b3    # 80000986: xor	a3,s9,a4
    .half 0x4795    # 8000098a: li	a5,5
    .half 0x3c7d    # 8000098c: addiw	s8,s8,-1
    .half 0xe43e    # 8000098e: sd	a5,8(sp)
    .word 0x40e6873b    # 80000990: subw	a4,a3,a4
    .half 0x8626    # 80000994: mv	a2,s1
    .half 0xe062    # 80000996: sd	s8,0(sp)
    .half 0x4881    # 80000998: li	a7,0
    .half 0x4829    # 8000099a: li	a6,10
    .word 0x01fcd79b    # 8000099c: srliw	a5,s9,0x1f
    .half 0x86da    # 800009a0: mv	a3,s6
    .half 0x85d6    # 800009a2: mv	a1,s5
    .half 0x8552    # 800009a4: mv	a0,s4
    .word 0xa3fff0ef    # 800009a6: jal	800003e4 <_ntoa_long>
    .half 0x84aa    # 800009aa: mv	s1,a0
    .word 0x020b8263    # 800009ac: beqz	s7,800009d0 <_etoa+0x282>
    .word 0x41250933    # 800009b0: sub	s2,a0,s2
    .word 0x080989bb    # 800009b4: zext.w	s3,s3
    .word 0x01397c63    # 800009b8: bgeu	s2,s3,800009d0 <_etoa+0x282>
    .half 0x8626    # 800009bc: mv	a2,s1
    .half 0x86da    # 800009be: mv	a3,s6
    .half 0x85d6    # 800009c0: mv	a1,s5
    .word 0x02000513    # 800009c2: li	a0,32
    .half 0x0905    # 800009c6: addi	s2,s2,1
    .half 0x0485    # 800009c8: addi	s1,s1,1
    .half 0x9a02    # 800009ca: jalr	s4
    .word 0xff3968e3    # 800009cc: bltu	s2,s3,800009bc <_etoa+0x26e>
    .half 0x70a6    # 800009d0: ld	ra,104(sp)
    .half 0x7406    # 800009d2: ld	s0,96(sp)
    .half 0x7ba2    # 800009d4: ld	s7,40(sp)
    .half 0x7c02    # 800009d6: ld	s8,32(sp)
    .half 0x6ce2    # 800009d8: ld	s9,24(sp)
    .half 0x6946    # 800009da: ld	s2,80(sp)
    .half 0x69a6    # 800009dc: ld	s3,72(sp)
    .half 0x6a06    # 800009de: ld	s4,64(sp)
    .half 0x7ae2    # 800009e0: ld	s5,56(sp)
    .half 0x7b42    # 800009e2: ld	s6,48(sp)
    .half 0x8526    # 800009e4: mv	a0,s1
    .half 0x64e6    # 800009e6: ld	s1,88(sp)
    .half 0x6165    # 800009e8: addi	sp,sp,112
    .half 0x8082    # 800009ea: ret
    .half 0x8822    # 800009ec: mv	a6,s0
    .half 0x7406    # 800009ee: ld	s0,96(sp)
    .half 0x70a6    # 800009f0: ld	ra,104(sp)
    .half 0x87ce    # 800009f2: mv	a5,s3
    .half 0x86da    # 800009f4: mv	a3,s6
    .half 0x69a6    # 800009f6: ld	s3,72(sp)
    .half 0x7b42    # 800009f8: ld	s6,48(sp)
    .half 0x864a    # 800009fa: mv	a2,s2
    .half 0x85d6    # 800009fc: mv	a1,s5
    .half 0x6946    # 800009fe: ld	s2,80(sp)
    .half 0x7ae2    # 80000a00: ld	s5,56(sp)
    .half 0x8552    # 80000a02: mv	a0,s4
    .half 0x6a06    # 80000a04: ld	s4,64(sp)
    .half 0x6165    # 80000a06: addi	sp,sp,112
    .half 0xa005    # 80000a08: j	80000a28 <_ftoa>
    .word 0xf20687d3    # 80000a0a: fmv.d.x	fa5,a3
    .word 0xf2088753    # 80000a0e: fmv.d.x	fa4,a7
    .word 0x1ae7f7d3    # 80000a12: fdiv.d	fa5,fa5,fa4
    .word 0xe20786d3    # 80000a16: fmv.x.d	a3,fa5
    .half 0xbf31    # 80000a1a: j	80000936 <_etoa+0x1e8>
    .word 0xee070de3    # 80000a1c: beqz	a4,80000916 <_etoa+0x1c8>
    .word 0xee058be3    # 80000a20: beqz	a1,80000916 <_etoa+0x1c8>
    .half 0x377d    # 80000a24: addiw	a4,a4,-1
    .half 0xbdc5    # 80000a26: j	80000916 <_etoa+0x1c8>
_ftoa:
    .word 0xa2a52353    # 80000a28: feq.d	t1,fa0,fa0
    .half 0x88c2    # 80000a2c: mv	a7,a6
    .word 0x18030463    # 80000a2e: beqz	t1,80000bb6 <_ftoa+0x18e>
    .word 0x00001817    # 80000a32: auipc	a6,0x1
    .word 0xd4e83787    # 80000a36: fld	fa5,-690(a6) # 80001780 <pow10.0+0x58>
    .word 0xa2f51853    # 80000a3a: flt.d	a6,fa0,fa5
    .word 0x1c081063    # 80000a3e: bnez	a6,80000bfe <_ftoa+0x1d6>
    .half 0x7139    # 80000a42: addi	sp,sp,-64
    .half 0xf426    # 80000a44: sd	s1,40(sp)
    .half 0x84b6    # 80000a46: mv	s1,a3
    .word 0x00001697    # 80000a48: auipc	a3,0x1
    .word 0xd306b787    # 80000a4c: fld	fa5,-720(a3) # 80001778 <pow10.0+0x50>
    .word 0xa2a796d3    # 80000a50: flt.d	a3,fa5,fa0
    .half 0xf822    # 80000a54: sd	s0,48(sp)
    .half 0xfc06    # 80000a56: sd	ra,56(sp)
    .half 0x82aa    # 80000a58: mv	t0,a0
    .half 0x83ae    # 80000a5a: mv	t2,a1
    .half 0x8432    # 80000a5c: mv	s0,a2
    .word 0x12069863    # 80000a5e: bnez	a3,80000b8e <_ftoa+0x166>
    .word 0x00001697    # 80000a62: auipc	a3,0x1
    .word 0xd9e6b787    # 80000a66: fld	fa5,-610(a3) # 80001800 <pow10.0+0xd8>
    .word 0xa2a796d3    # 80000a6a: flt.d	a3,fa5,fa0
    .word 0x16069e63    # 80000a6e: bnez	a3,80000bea <_ftoa+0x1c2>
    .word 0x00001697    # 80000a72: auipc	a3,0x1
    .word 0xd966b707    # 80000a76: fld	fa4,-618(a3) # 80001808 <pow10.0+0xe0>
    .word 0xa2e516d3    # 80000a7a: flt.d	a3,fa0,fa4
    .word 0x16069663    # 80000a7e: bnez	a3,80000bea <_ftoa+0x1c2>
    .word 0xf2000753    # 80000a82: fmv.d.x	fa4,zero
    .half 0x4501    # 80000a86: li	a0,0
    .word 0xa2e516d3    # 80000a88: flt.d	a3,fa0,fa4
    .word 0x14069b63    # 80000a8c: bnez	a3,80000be2 <_ftoa+0x1ba>
    .word 0x4008f693    # 80000a90: andi	a3,a7,1024
    .word 0x12068963    # 80000a94: beqz	a3,80000bc6 <_ftoa+0x19e>
    .half 0x46a5    # 80000a98: li	a3,9
    .word 0x2ae6f763    # 80000a9a: bgeu	a3,a4,80000d48 <_ftoa+0x320>
    .word 0xff77031b    # 80000a9e: addiw	t1,a4,-9
    .half 0x4e01    # 80000aa2: li	t3,0
    .half 0x8f0a    # 80000aa4: mv	t5,sp
    .word 0x03000613    # 80000aa6: li	a2,48
    .word 0x02000693    # 80000aaa: li	a3,32
    .word 0x0803033b    # 80000aae: zext.w	t1,t1
    .half 0x0e05    # 80000ab2: addi	t3,t3,1
    .word 0x01cf0eb3    # 80000ab4: add	t4,t5,t3
    .word 0xfece8fa3    # 80000ab8: sb	a2,-1(t4)
    .word 0x41c70fbb    # 80000abc: subw	t6,a4,t3
    .word 0x20de0b63    # 80000ac0: beq	t3,a3,80000cd6 <_ftoa+0x2ae>
    .word 0xfe6e17e3    # 80000ac4: bne	t3,t1,80000ab2 <_ftoa+0x8a>
    .word 0x22f78753    # 80000ac8: fmv.d	fa4,fa5
    .word 0xc20516d3    # 80000acc: fcvt.w.d	a3,fa0,rtz
    .word 0x00001717    # 80000ad0: auipc	a4,0x1
    .word 0xce073687    # 80000ad4: fld	fa3,-800(a4) # 800017b0 <pow10.0+0x88>
    .word 0xd20687d3    # 80000ad8: fcvt.d.w	fa5,a3
    .word 0x00068e1b    # 80000adc: sext.w	t3,a3
    .word 0x0af577d3    # 80000ae0: fsub.d	fa5,fa0,fa5
    .word 0x12e7f7d3    # 80000ae4: fmul.d	fa5,fa5,fa4
    .word 0xc2379753    # 80000ae8: fcvt.lu.d	a4,fa5,rtz
    .word 0xd2377653    # 80000aec: fcvt.d.lu	fa2,a4
    .word 0x0ac7f7d3    # 80000af0: fsub.d	fa5,fa5,fa2
    .word 0xa2f69653    # 80000af4: flt.d	a2,fa3,fa5
    .word 0x1a060063    # 80000af8: beqz	a2,80000c98 <_ftoa+0x270>
    .half 0x0705    # 80000afc: addi	a4,a4,1
    .word 0xd23777d3    # 80000afe: fcvt.d.lu	fa5,a4
    .word 0xa2f70653    # 80000b02: fle.d	a2,fa4,fa5
    .half 0xc601    # 80000b06: beqz	a2,80000b0e <_ftoa+0xe6>
    .word 0x00168e1b    # 80000b08: addiw	t3,a3,1
    .half 0x4701    # 80000b0c: li	a4,0
    .word 0x140f9463    # 80000b0e: bnez	t6,80000c56 <_ftoa+0x22e>
    .word 0xd20e07d3    # 80000b12: fcvt.d.w	fa5,t3
    .word 0x0af57553    # 80000b16: fsub.d	fa0,fa0,fa5
    .word 0xa2d51753    # 80000b1a: flt.d	a4,fa0,fa3
    .half 0xe709    # 80000b1e: bnez	a4,80000b28 <_ftoa+0x100>
    .word 0x001e7713    # 80000b20: andi	a4,t3,1
    .half 0xc311    # 80000b24: beqz	a4,80000b28 <_ftoa+0x100>
    .half 0x2e05    # 80000b26: addiw	t3,t3,1
    .word 0x02000693    # 80000b28: li	a3,32
    .half 0x4729    # 80000b2c: li	a4,10
    .word 0x0ed30063    # 80000b2e: beq	t1,a3,80000c0e <_ftoa+0x1e6>
    .word 0x02ee6ebb    # 80000b32: remw	t4,t3,a4
    .half 0x0305    # 80000b36: addi	t1,t1,1
    .word 0x006f0833    # 80000b38: add	a6,t5,t1
    .word 0x02ee4e3b    # 80000b3c: divw	t3,t3,a4
    .word 0x030e8e9b    # 80000b40: addiw	t4,t4,48
    .word 0xffd80fa3    # 80000b44: sb	t4,-1(a6)
    .word 0xfe0e13e3    # 80000b48: bnez	t3,80000b2e <_ftoa+0x106>
    .word 0x0038f713    # 80000b4c: andi	a4,a7,3
    .half 0x4685    # 80000b50: li	a3,1
    .word 0x20d70663    # 80000b52: beq	a4,a3,80000d5e <_ftoa+0x336>
    .word 0x02000713    # 80000b56: li	a4,32
    .word 0x00e30c63    # 80000b5a: beq	t1,a4,80000b72 <_ftoa+0x14a>
    .word 0x18050563    # 80000b5e: beqz	a0,80000ce8 <_ftoa+0x2c0>
    .word 0x02030713    # 80000b62: addi	a4,t1,32
    .half 0x970a    # 80000b66: add	a4,a4,sp
    .word 0x02d00693    # 80000b68: li	a3,45
    .word 0xfed70023    # 80000b6c: sb	a3,-32(a4)
    .half 0x0305    # 80000b70: addi	t1,t1,1
    .half 0x883e    # 80000b72: mv	a6,a5
    .half 0x86a6    # 80000b74: mv	a3,s1
    .half 0x8622    # 80000b76: mv	a2,s0
    .half 0x879a    # 80000b78: mv	a5,t1
    .half 0x877a    # 80000b7a: mv	a4,t5
    .half 0x859e    # 80000b7c: mv	a1,t2
    .half 0x8516    # 80000b7e: mv	a0,t0
    .word 0xfa4ff0ef    # 80000b80: jal	80000324 <_out_rev>
    .half 0x70e2    # 80000b84: ld	ra,56(sp)
    .half 0x7442    # 80000b86: ld	s0,48(sp)
    .half 0x74a2    # 80000b88: ld	s1,40(sp)
    .half 0x6121    # 80000b8a: addi	sp,sp,64
    .half 0x8082    # 80000b8c: ret
    .word 0x0048f713    # 80000b8e: andi	a4,a7,4
    .half 0xe331    # 80000b92: bnez	a4,80000bd6 <_ftoa+0x1ae>
    .word 0x00001717    # 80000b94: auipc	a4,0x1
    .word 0x9dc70713    # 80000b98: addi	a4,a4,-1572 # 80001570 <printf_+0x132>
    .half 0x468d    # 80000b9c: li	a3,3
    .half 0x8622    # 80000b9e: mv	a2,s0
    .half 0x7442    # 80000ba0: ld	s0,48(sp)
    .half 0x70e2    # 80000ba2: ld	ra,56(sp)
    .half 0x883e    # 80000ba4: mv	a6,a5
    .half 0x87b6    # 80000ba6: mv	a5,a3
    .half 0x86a6    # 80000ba8: mv	a3,s1
    .half 0x74a2    # 80000baa: ld	s1,40(sp)
    .half 0x859e    # 80000bac: mv	a1,t2
    .half 0x8516    # 80000bae: mv	a0,t0
    .half 0x6121    # 80000bb0: addi	sp,sp,64
    .word 0xf72ff06f    # 80000bb2: j	80000324 <_out_rev>
    .half 0x883e    # 80000bb6: mv	a6,a5
    .word 0x00001717    # 80000bb8: auipc	a4,0x1
    .word 0x9c070713    # 80000bbc: addi	a4,a4,-1600 # 80001578 <printf_+0x13a>
    .half 0x478d    # 80000bc0: li	a5,3
    .word 0xf62ff06f    # 80000bc2: j	80000324 <_out_rev>
    .word 0x00001717    # 80000bc6: auipc	a4,0x1
    .word 0xc3273707    # 80000bca: fld	fa4,-974(a4) # 800017f8 <pow10.0+0xd0>
    .half 0x4f99    # 80000bce: li	t6,6
    .half 0x4301    # 80000bd0: li	t1,0
    .half 0x8f0a    # 80000bd2: mv	t5,sp
    .half 0xbde5    # 80000bd4: j	80000acc <_ftoa+0xa4>
    .word 0x00001717    # 80000bd6: auipc	a4,0x1
    .word 0x99270713    # 80000bda: addi	a4,a4,-1646 # 80001568 <printf_+0x12a>
    .half 0x4691    # 80000bde: li	a3,4
    .half 0xbf7d    # 80000be0: j	80000b9e <_ftoa+0x176>
    .word 0x0aa77553    # 80000be2: fsub.d	fa0,fa4,fa0
    .half 0x4505    # 80000be6: li	a0,1
    .half 0xb565    # 80000be8: j	80000a90 <_ftoa+0x68>
    .half 0x8622    # 80000bea: mv	a2,s0
    .half 0x7442    # 80000bec: ld	s0,48(sp)
    .half 0x70e2    # 80000bee: ld	ra,56(sp)
    .half 0x86a6    # 80000bf0: mv	a3,s1
    .half 0x74a2    # 80000bf2: ld	s1,40(sp)
    .half 0x8846    # 80000bf4: mv	a6,a7
    .half 0x859e    # 80000bf6: mv	a1,t2
    .half 0x8516    # 80000bf8: mv	a0,t0
    .half 0x6121    # 80000bfa: addi	sp,sp,64
    .half 0xbe89    # 80000bfc: j	8000074e <_etoa>
    .half 0x883e    # 80000bfe: mv	a6,a5
    .word 0x00001717    # 80000c00: auipc	a4,0x1
    .word 0x98070713    # 80000c04: addi	a4,a4,-1664 # 80001580 <printf_+0x142>
    .half 0x4791    # 80000c08: li	a5,4
    .word 0xf1aff06f    # 80000c0a: j	80000324 <_out_rev>
    .word 0x0038f713    # 80000c0e: andi	a4,a7,3
    .half 0x4685    # 80000c12: li	a3,1
    .word 0xf4d71fe3    # 80000c14: bne	a4,a3,80000b72 <_ftoa+0x14a>
    .half 0xdfa9    # 80000c18: beqz	a5,80000b72 <_ftoa+0x14a>
    .word 0x12051163    # 80000c1a: bnez	a0,80000d3c <_ftoa+0x314>
    .word 0x00c8f713    # 80000c1e: andi	a4,a7,12
    .word 0x10071d63    # 80000c22: bnez	a4,80000d3c <_ftoa+0x314>
    .word 0x080786bb    # 80000c26: zext.w	a3,a5
    .word 0x0ad37b63    # 80000c2a: bgeu	t1,a3,80000ce0 <_ftoa+0x2b8>
    .word 0x02000713    # 80000c2e: li	a4,32
    .word 0x03000613    # 80000c32: li	a2,48
    .word 0x02000593    # 80000c36: li	a1,32
    .word 0x00e30b63    # 80000c3a: beq	t1,a4,80000c50 <_ftoa+0x228>
    .half 0x0305    # 80000c3e: addi	t1,t1,1
    .word 0x006f0733    # 80000c40: add	a4,t5,t1
    .word 0xfec70fa3    # 80000c44: sb	a2,-1(a4)
    .word 0xf0d307e3    # 80000c48: beq	t1,a3,80000b56 <_ftoa+0x12e>
    .word 0xfeb319e3    # 80000c4c: bne	t1,a1,80000c3e <_ftoa+0x216>
    .word 0x02000313    # 80000c50: li	t1,32
    .half 0xbf39    # 80000c54: j	80000b72 <_ftoa+0x14a>
    .word 0xfe0f809b    # 80000c56: addiw	ra,t6,-32
    .half 0xf04a    # 80000c5a: sd	s2,32(sp)
    .word 0x006080bb    # 80000c5c: addw	ra,ra,t1
    .half 0x46a9    # 80000c60: li	a3,10
    .half 0x4925    # 80000c62: li	s2,9
    .half 0xa005    # 80000c64: j	80000c84 <_ftoa+0x25c>
    .word 0x02d77833    # 80000c66: remu	a6,a4,a3
    .word 0xffff859b    # 80000c6a: addiw	a1,t6,-1
    .word 0x0308081b    # 80000c6e: addiw	a6,a6,48
    .word 0xff060fa3    # 80000c72: sb	a6,-1(a2)
    .word 0x02d75633    # 80000c76: divu	a2,a4,a3
    .word 0x02e97663    # 80000c7a: bgeu	s2,a4,80000ca6 <_ftoa+0x27e>
    .half 0x8fae    # 80000c7e: mv	t6,a1
    .half 0x8376    # 80000c80: mv	t1,t4
    .half 0x8732    # 80000c82: mv	a4,a2
    .word 0x00130e93    # 80000c84: addi	t4,t1,1
    .word 0x01df0633    # 80000c88: add	a2,t5,t4
    .word 0xfc1f9de3    # 80000c8c: bne	t6,ra,80000c66 <_ftoa+0x23e>
    .half 0x7902    # 80000c90: ld	s2,32(sp)
    .word 0x02000313    # 80000c92: li	t1,32
    .half 0xbd49    # 80000c96: j	80000b28 <_ftoa+0x100>
    .word 0xa2d796d3    # 80000c98: flt.d	a3,fa5,fa3
    .word 0xe60699e3    # 80000c9c: bnez	a3,80000b0e <_ftoa+0xe6>
    .half 0xeb41    # 80000ca0: bnez	a4,80000d30 <_ftoa+0x308>
    .half 0x0705    # 80000ca2: addi	a4,a4,1
    .half 0xb5ad    # 80000ca4: j	80000b0e <_ftoa+0xe6>
    .word 0x02000713    # 80000ca6: li	a4,32
    .word 0xfeee83e3    # 80000caa: beq	t4,a4,80000c90 <_ftoa+0x268>
    .half 0x3ff9    # 80000cae: addiw	t6,t6,-2
    .half 0x0309    # 80000cb0: addi	t1,t1,2
    .word 0x03000613    # 80000cb2: li	a2,48
    .word 0x02000693    # 80000cb6: li	a3,32
    .word 0x086f8fbb    # 80000cba: add.uw	t6,t6,t1
    .half 0xe581    # 80000cbe: bnez	a1,80000cc6 <_ftoa+0x29e>
    .half 0xa0a1    # 80000cc0: j	80000d08 <_ftoa+0x2e0>
    .word 0x05fe8363    # 80000cc2: beq	t4,t6,80000d08 <_ftoa+0x2e0>
    .half 0x0e85    # 80000cc6: addi	t4,t4,1
    .word 0x01df0733    # 80000cc8: add	a4,t5,t4
    .word 0xfec70fa3    # 80000ccc: sb	a2,-1(a4)
    .word 0xfede99e3    # 80000cd0: bne	t4,a3,80000cc2 <_ftoa+0x29a>
    .half 0xbf75    # 80000cd4: j	80000c90 <_ftoa+0x268>
    .word 0x22f78753    # 80000cd6: fmv.d	fa4,fa5
    .word 0x02000313    # 80000cda: li	t1,32
    .half 0xb3fd    # 80000cde: j	80000acc <_ftoa+0xa4>
    .word 0x02000713    # 80000ce0: li	a4,32
    .word 0xe8e307e3    # 80000ce4: beq	t1,a4,80000b72 <_ftoa+0x14a>
    .word 0x0048f713    # 80000ce8: andi	a4,a7,4
    .half 0xeb0d    # 80000cec: bnez	a4,80000d1e <_ftoa+0x2f6>
    .word 0x0088f713    # 80000cee: andi	a4,a7,8
    .word 0xe80700e3    # 80000cf2: beqz	a4,80000b72 <_ftoa+0x14a>
    .word 0x02030713    # 80000cf6: addi	a4,t1,32
    .half 0x970a    # 80000cfa: add	a4,a4,sp
    .word 0x02000693    # 80000cfc: li	a3,32
    .word 0xfed70023    # 80000d00: sb	a3,-32(a4)
    .half 0x0305    # 80000d04: addi	t1,t1,1
    .half 0xb5b5    # 80000d06: j	80000b72 <_ftoa+0x14a>
    .word 0x020e8713    # 80000d08: addi	a4,t4,32
    .half 0x970a    # 80000d0c: add	a4,a4,sp
    .word 0x02e00693    # 80000d0e: li	a3,46
    .word 0xfed70023    # 80000d12: sb	a3,-32(a4)
    .half 0x7902    # 80000d16: ld	s2,32(sp)
    .word 0x001e8313    # 80000d18: addi	t1,t4,1
    .half 0xb531    # 80000d1c: j	80000b28 <_ftoa+0x100>
    .word 0x02030713    # 80000d1e: addi	a4,t1,32
    .half 0x970a    # 80000d22: add	a4,a4,sp
    .word 0x02b00693    # 80000d24: li	a3,43
    .word 0xfed70023    # 80000d28: sb	a3,-32(a4)
    .half 0x0305    # 80000d2c: addi	t1,t1,1
    .half 0xb591    # 80000d2e: j	80000b72 <_ftoa+0x14a>
    .word 0x00177693    # 80000d30: andi	a3,a4,1
    .word 0xdc068de3    # 80000d34: beqz	a3,80000b0e <_ftoa+0xe6>
    .half 0x0705    # 80000d38: addi	a4,a4,1
    .half 0xbbd1    # 80000d3a: j	80000b0e <_ftoa+0xe6>
    .half 0x37fd    # 80000d3c: addiw	a5,a5,-1
    .word 0x080786bb    # 80000d3e: zext.w	a3,a5
    .word 0xeed366e3    # 80000d42: bltu	t1,a3,80000c2e <_ftoa+0x206>
    .half 0xbd01    # 80000d46: j	80000b56 <_ftoa+0x12e>
    .word 0x00001697    # 80000d48: auipc	a3,0x1
    .word 0x9e068693    # 80000d4c: addi	a3,a3,-1568 # 80001728 <pow10.0>
    .word 0x20d766bb    # 80000d50: sh3add.uw	a3,a4,a3
    .half 0x8fba    # 80000d54: mv	t6,a4
    .half 0x2298    # 80000d56: fld	fa4,0(a3)
    .half 0x4301    # 80000d58: li	t1,0
    .half 0x8f0a    # 80000d5a: mv	t5,sp
    .half 0xbb85    # 80000d5c: j	80000acc <_ftoa+0xa4>
    .word 0xde078ce3    # 80000d5e: beqz	a5,80000b56 <_ftoa+0x12e>
    .half 0xbd65    # 80000d62: j	80000c1a <_ftoa+0x1f2>
_out_char:
    .half 0xe111    # 80000d64: bnez	a0,80000d68 <_out_char+0x4>
    .half 0x8082    # 80000d66: ret
    .word 0xd42ff06f    # 80000d68: j	800002aa <_putc>
_vsnprintf:
    .half 0x7171    # 80000d6c: addi	sp,sp,-176
    .half 0xe94a    # 80000d6e: sd	s2,144(sp)
    .half 0xe54e    # 80000d70: sd	s3,136(sp)
    .half 0xe152    # 80000d72: sd	s4,128(sp)
    .half 0xf0e2    # 80000d74: sd	s8,96(sp)
    .half 0xece6    # 80000d76: sd	s9,88(sp)
    .half 0xf506    # 80000d78: sd	ra,168(sp)
    .half 0xf122    # 80000d7a: sd	s0,160(sp)
    .half 0xe4ee    # 80000d7c: sd	s11,72(sp)
    .half 0x89ae    # 80000d7e: mv	s3,a1
    .half 0x8932    # 80000d80: mv	s2,a2
    .half 0x8cb6    # 80000d82: mv	s9,a3
    .half 0x8c3a    # 80000d84: mv	s8,a4
    .half 0x8a2a    # 80000d86: mv	s4,a0
    .word 0x38058763    # 80000d88: beqz	a1,80001116 <_vsnprintf+0x3aa>
    .word 0x000cc503    # 80000d8c: lbu	a0,0(s9)
    .half 0x4d81    # 80000d90: li	s11,0
    .word 0x38050b63    # 80000d92: beqz	a0,80001128 <_vsnprintf+0x3bc>
    .half 0xed26    # 80000d96: sd	s1,152(sp)
    .half 0xfcd6    # 80000d98: sd	s5,120(sp)
    .half 0xf8da    # 80000d9a: sd	s6,112(sp)
    .half 0xe8ea    # 80000d9c: sd	s10,80(sp)
    .half 0xf4de    # 80000d9e: sd	s7,104(sp)
    .word 0x02500b13    # 80000da0: li	s6,37
    .half 0x44c1    # 80000da4: li	s1,16
    .word 0x00000d17    # 80000da6: auipc	s10,0x0
    .word 0x7e2d0d13    # 80000daa: addi	s10,s10,2018 # 80001588 <__am_mainargs+0x3>
    .half 0x4aa5    # 80000dae: li	s5,9
    .half 0xa811    # 80000db0: j	80000dc4 <_vsnprintf+0x58>
    .half 0x866e    # 80000db2: mv	a2,s11
    .half 0x86ca    # 80000db4: mv	a3,s2
    .half 0x85ce    # 80000db6: mv	a1,s3
    .half 0x0d85    # 80000db8: addi	s11,s11,1
    .half 0x9a02    # 80000dba: jalr	s4
    .word 0x000cc503    # 80000dbc: lbu	a0,0(s9)
    .word 0x12050b63    # 80000dc0: beqz	a0,80000ef6 <_vsnprintf+0x18a>
    .half 0x0c85    # 80000dc4: addi	s9,s9,1
    .word 0xff6516e3    # 80000dc6: bne	a0,s6,80000db2 <_vsnprintf+0x46>
    .half 0x4401    # 80000dca: li	s0,0
    .word 0x000cc503    # 80000dcc: lbu	a0,0(s9)
    .word 0x001c8693    # 80000dd0: addi	a3,s9,1
    .word 0xfe05079b    # 80000dd4: addiw	a5,a0,-32
    .word 0x0ff7f793    # 80000dd8: zext.b	a5,a5
    .word 0x00f4e763    # 80000ddc: bltu	s1,a5,80000dea <_vsnprintf+0x7e>
    .word 0x21a7c7b3    # 80000de0: sh2add	a5,a5,s10
    .half 0x439c    # 80000de4: lw	a5,0(a5)
    .half 0x97ea    # 80000de6: add	a5,a5,s10
    .half 0x8782    # 80000de8: jr	a5
    .word 0xfd05079b    # 80000dea: addiw	a5,a0,-48
    .word 0x0ff7f793    # 80000dee: zext.b	a5,a5
    .word 0x0afaf563    # 80000df2: bgeu	s5,a5,80000e9c <_vsnprintf+0x130>
    .word 0x02a00713    # 80000df6: li	a4,42
    .half 0x4b81    # 80000dfa: li	s7,0
    .word 0x16e50f63    # 80000dfc: beq	a0,a4,80000f7a <_vsnprintf+0x20e>
    .word 0x02e00793    # 80000e00: li	a5,46
    .half 0x4881    # 80000e04: li	a7,0
    .word 0x0cf50463    # 80000e06: beq	a0,a5,80000ece <_vsnprintf+0x162>
    .word 0xf985071b    # 80000e0a: addiw	a4,a0,-104
    .word 0x0ff77713    # 80000e0e: zext.b	a4,a4
    .half 0x4649    # 80000e12: li	a2,18
    .word 0x04e66a63    # 80000e14: bltu	a2,a4,80000e68 <_vsnprintf+0xfc>
    .word 0x00000797    # 80000e18: auipc	a5,0x0
    .word 0x7b478793    # 80000e1c: addi	a5,a5,1972 # 800015cc <__am_mainargs+0x47>
    .word 0x20f74733    # 80000e20: sh2add	a4,a4,a5
    .half 0x4318    # 80000e24: lw	a4,0(a4)
    .half 0x973e    # 80000e26: add	a4,a4,a5
    .half 0x8702    # 80000e28: jr	a4
    .word 0x00146413    # 80000e2a: ori	s0,s0,1
    .half 0x2401    # 80000e2e: sext.w	s0,s0
    .half 0x8cb6    # 80000e30: mv	s9,a3
    .half 0xbf69    # 80000e32: j	80000dcc <_vsnprintf+0x60>
    .word 0x00246413    # 80000e34: ori	s0,s0,2
    .half 0x2401    # 80000e38: sext.w	s0,s0
    .half 0x8cb6    # 80000e3a: mv	s9,a3
    .half 0xbf41    # 80000e3c: j	80000dcc <_vsnprintf+0x60>
    .word 0x00446413    # 80000e3e: ori	s0,s0,4
    .half 0x2401    # 80000e42: sext.w	s0,s0
    .half 0x8cb6    # 80000e44: mv	s9,a3
    .half 0xb759    # 80000e46: j	80000dcc <_vsnprintf+0x60>
    .word 0x01046413    # 80000e48: ori	s0,s0,16
    .half 0x2401    # 80000e4c: sext.w	s0,s0
    .half 0x8cb6    # 80000e4e: mv	s9,a3
    .half 0xbfb5    # 80000e50: j	80000dcc <_vsnprintf+0x60>
    .word 0x00846413    # 80000e52: ori	s0,s0,8
    .half 0x2401    # 80000e56: sext.w	s0,s0
    .half 0x8cb6    # 80000e58: mv	s9,a3
    .half 0xbf8d    # 80000e5a: j	80000dcc <_vsnprintf+0x60>
    .word 0x001cc503    # 80000e5c: lbu	a0,1(s9)
    .word 0x10046413    # 80000e60: ori	s0,s0,256
    .half 0x2401    # 80000e64: sext.w	s0,s0
    .half 0x0685    # 80000e66: addi	a3,a3,1
    .word 0x06700713    # 80000e68: li	a4,103
    .half 0x8cb6    # 80000e6c: mv	s9,a3
    .word 0x0aa76f63    # 80000e6e: bltu	a4,a0,80000f2c <_vsnprintf+0x1c0>
    .word 0x02400713    # 80000e72: li	a4,36
    .word 0xf2a77ee3    # 80000e76: bgeu	a4,a0,80000db2 <_vsnprintf+0x46>
    .word 0xfdb5071b    # 80000e7a: addiw	a4,a0,-37
    .word 0x0ff77713    # 80000e7e: zext.b	a4,a4
    .word 0x04200693    # 80000e82: li	a3,66
    .word 0xf2e6e6e3    # 80000e86: bltu	a3,a4,80000db2 <_vsnprintf+0x46>
    .word 0x00000697    # 80000e8a: auipc	a3,0x0
    .word 0x78e68693    # 80000e8e: addi	a3,a3,1934 # 80001618 <__am_mainargs+0x93>
    .word 0x20d74733    # 80000e92: sh2add	a4,a4,a3
    .half 0x4318    # 80000e96: lw	a4,0(a4)
    .half 0x9736    # 80000e98: add	a4,a4,a3
    .half 0x8702    # 80000e9a: jr	a4
    .half 0x4b81    # 80000e9c: li	s7,0
    .word 0x002b971b    # 80000e9e: slliw	a4,s7,0x2
    .word 0x0177073b    # 80000ea2: addw	a4,a4,s7
    .word 0x0017171b    # 80000ea6: slliw	a4,a4,0x1
    .half 0x9f29    # 80000eaa: addw	a4,a4,a0
    .word 0x0006c503    # 80000eac: lbu	a0,0(a3)
    .word 0xfd070b9b    # 80000eb0: addiw	s7,a4,-48
    .half 0x8cb6    # 80000eb4: mv	s9,a3
    .word 0xfd05071b    # 80000eb6: addiw	a4,a0,-48
    .word 0x0ff77713    # 80000eba: zext.b	a4,a4
    .half 0x0685    # 80000ebe: addi	a3,a3,1
    .word 0xfceaffe3    # 80000ec0: bgeu	s5,a4,80000e9e <_vsnprintf+0x132>
    .word 0x02e00793    # 80000ec4: li	a5,46
    .half 0x4881    # 80000ec8: li	a7,0
    .word 0xf4f510e3    # 80000eca: bne	a0,a5,80000e0a <_vsnprintf+0x9e>
    .word 0x001cc503    # 80000ece: lbu	a0,1(s9)
    .word 0x40046413    # 80000ed2: ori	s0,s0,1024
    .half 0x45a5    # 80000ed6: li	a1,9
    .word 0xfd05071b    # 80000ed8: addiw	a4,a0,-48
    .word 0x0ff77713    # 80000edc: zext.b	a4,a4
    .half 0x8636    # 80000ee0: mv	a2,a3
    .half 0x2401    # 80000ee2: sext.w	s0,s0
    .word 0x24e5f663    # 80000ee4: bgeu	a1,a4,80001130 <_vsnprintf+0x3c4>
    .word 0x02a00713    # 80000ee8: li	a4,42
    .word 0x28e50863    # 80000eec: beq	a0,a4,8000117c <_vsnprintf+0x410>
    .half 0x8cb6    # 80000ef0: mv	s9,a3
    .half 0x0685    # 80000ef2: addi	a3,a3,1
    .half 0xbf19    # 80000ef4: j	80000e0a <_vsnprintf+0x9e>
    .half 0x64ea    # 80000ef6: ld	s1,152(sp)
    .half 0x7ae6    # 80000ef8: ld	s5,120(sp)
    .half 0x7b46    # 80000efa: ld	s6,112(sp)
    .half 0x7ba6    # 80000efc: ld	s7,104(sp)
    .half 0x6d46    # 80000efe: ld	s10,80(sp)
    .word 0x000d841b    # 80000f00: sext.w	s0,s11
    .word 0x012de463    # 80000f04: bltu	s11,s2,80000f0c <_vsnprintf+0x1a0>
    .word 0xfff90d93    # 80000f08: addi	s11,s2,-1
    .half 0x86ca    # 80000f0c: mv	a3,s2
    .half 0x866e    # 80000f0e: mv	a2,s11
    .half 0x85ce    # 80000f10: mv	a1,s3
    .half 0x4501    # 80000f12: li	a0,0
    .half 0x9a02    # 80000f14: jalr	s4
    .half 0x70aa    # 80000f16: ld	ra,168(sp)
    .half 0x8522    # 80000f18: mv	a0,s0
    .half 0x740a    # 80000f1a: ld	s0,160(sp)
    .half 0x694a    # 80000f1c: ld	s2,144(sp)
    .half 0x69aa    # 80000f1e: ld	s3,136(sp)
    .half 0x6a0a    # 80000f20: ld	s4,128(sp)
    .half 0x7c06    # 80000f22: ld	s8,96(sp)
    .half 0x6ce6    # 80000f24: ld	s9,88(sp)
    .half 0x6da6    # 80000f26: ld	s11,72(sp)
    .half 0x614d    # 80000f28: addi	sp,sp,176
    .half 0x8082    # 80000f2a: ret
    .word 0xf975071b    # 80000f2c: addiw	a4,a0,-105
    .word 0x0ff77713    # 80000f30: zext.b	a4,a4
    .half 0x46bd    # 80000f34: li	a3,15
    .word 0xe6e6eee3    # 80000f36: bltu	a3,a4,80000db2 <_vsnprintf+0x46>
    .half 0x66a5    # 80000f3a: lui	a3,0x9
    .word 0x04168693    # 80000f3c: addi	a3,a3,65 # 9041 <i+0x9021>
    .word 0x48e6d6b3    # 80000f40: bext	a3,a3,a4
    .word 0x20069d63    # 80000f44: bnez	a3,8000115e <_vsnprintf+0x3f2>
    .half 0x46a9    # 80000f48: li	a3,10
    .word 0x04d70463    # 80000f4a: beq	a4,a3,80000f92 <_vsnprintf+0x226>
    .half 0x479d    # 80000f4e: li	a5,7
    .word 0xe6f711e3    # 80000f50: bne	a4,a5,80000db2 <_vsnprintf+0x46>
    .word 0x02146793    # 80000f54: ori	a5,s0,33
    .word 0x000c3703    # 80000f58: ld	a4,0(s8)
    .half 0x2781    # 80000f5c: sext.w	a5,a5
    .half 0xe43e    # 80000f5e: sd	a5,8(sp)
    .half 0x47c1    # 80000f60: li	a5,16
    .half 0xe03e    # 80000f62: sd	a5,0(sp)
    .half 0x866e    # 80000f64: mv	a2,s11
    .half 0x4841    # 80000f66: li	a6,16
    .half 0x4781    # 80000f68: li	a5,0
    .half 0x86ca    # 80000f6a: mv	a3,s2
    .half 0x85ce    # 80000f6c: mv	a1,s3
    .half 0x8552    # 80000f6e: mv	a0,s4
    .word 0xc74ff0ef    # 80000f70: jal	800003e4 <_ntoa_long>
    .half 0x0c21    # 80000f74: addi	s8,s8,8
    .half 0x8daa    # 80000f76: mv	s11,a0
    .half 0xb591    # 80000f78: j	80000dbc <_vsnprintf+0x50>
    .word 0x000c2703    # 80000f7a: lw	a4,0(s8)
    .half 0x0c21    # 80000f7e: addi	s8,s8,8
    .word 0x00070b9b    # 80000f80: sext.w	s7,a4
    .word 0x08074f63    # 80000f84: bltz	a4,80001022 <_vsnprintf+0x2b6>
    .word 0x001cc503    # 80000f88: lbu	a0,1(s9)
    .half 0x8cb6    # 80000f8c: mv	s9,a3
    .half 0x0685    # 80000f8e: addi	a3,a3,1
    .half 0xbd85    # 80000f90: j	80000e00 <_vsnprintf+0x94>
    .word 0x000c3783    # 80000f92: ld	a5,0(s8)
    .half 0xf03e    # 80000f96: sd	a5,32(sp)
    .word 0x008c0793    # 80000f98: addi	a5,s8,8
    .half 0xfc3e    # 80000f9c: sd	a5,56(sp)
    .half 0x5c7d    # 80000f9e: li	s8,-1
    .word 0x1e089963    # 80000fa0: bnez	a7,80001192 <_vsnprintf+0x426>
    .half 0x7702    # 80000fa4: ld	a4,32(sp)
    .word 0x00074503    # 80000fa6: lbu	a0,0(a4)
    .word 0x46050963    # 80000faa: beqz	a0,8000141c <_vsnprintf+0x6b0>
    .half 0x9c3a    # 80000fae: add	s8,s8,a4
    .half 0xa019    # 80000fb0: j	80000fb6 <_vsnprintf+0x24a>
    .word 0x2aec0d63    # 80000fb2: beq	s8,a4,8000126c <_vsnprintf+0x500>
    .word 0x00174683    # 80000fb6: lbu	a3,1(a4)
    .half 0x0705    # 80000fba: addi	a4,a4,1
    .half 0xfafd    # 80000fbc: bnez	a3,80000fb2 <_vsnprintf+0x246>
    .half 0x7782    # 80000fbe: ld	a5,32(sp)
    .word 0x40f70c3b    # 80000fc0: subw	s8,a4,a5
    .word 0x40047793    # 80000fc4: andi	a5,s0,1024
    .half 0xf43e    # 80000fc8: sd	a5,40(sp)
    .half 0xcb89    # 80000fca: beqz	a5,80000fdc <_vsnprintf+0x270>
    .word 0x080c0c3b    # 80000fcc: zext.w	s8,s8
    .word 0x0808873b    # 80000fd0: zext.w	a4,a7
    .word 0x0b875733    # 80000fd4: minu	a4,a4,s8
    .word 0x00070c1b    # 80000fd8: sext.w	s8,a4
    .word 0x00247793    # 80000fdc: andi	a5,s0,2
    .half 0xf83e    # 80000fe0: sd	a5,48(sp)
    .word 0x2a078263    # 80000fe2: beqz	a5,80001286 <_vsnprintf+0x51a>
    .word 0x22050e63    # 80000fe6: beqz	a0,80001222 <_vsnprintf+0x4b6>
    .half 0x846e    # 80000fea: mv	s0,s11
    .half 0x77a2    # 80000fec: ld	a5,40(sp)
    .half 0xc791    # 80000fee: beqz	a5,80000ffa <_vsnprintf+0x28e>
    .word 0xfff8871b    # 80000ff0: addiw	a4,a7,-1
    .word 0x02088163    # 80000ff4: beqz	a7,80001016 <_vsnprintf+0x2aa>
    .half 0x88ba    # 80000ff8: mv	a7,a4
    .half 0xec46    # 80000ffa: sd	a7,24(sp)
    .half 0x8622    # 80000ffc: mv	a2,s0
    .half 0x86ca    # 80000ffe: mv	a3,s2
    .half 0x85ce    # 80001000: mv	a1,s3
    .half 0x9a02    # 80001002: jalr	s4
    .half 0x7782    # 80001004: ld	a5,32(sp)
    .half 0x0405    # 80001006: addi	s0,s0,1
    .word 0x41b40733    # 80001008: sub	a4,s0,s11
    .half 0x973e    # 8000100c: add	a4,a4,a5
    .word 0x00074503    # 8000100e: lbu	a0,0(a4)
    .half 0x68e2    # 80001012: ld	a7,24(sp)
    .half 0xfd61    # 80001014: bnez	a0,80000fec <_vsnprintf+0x280>
    .half 0x77c2    # 80001016: ld	a5,48(sp)
    .word 0x20079463    # 80001018: bnez	a5,80001220 <_vsnprintf+0x4b4>
    .half 0x7c62    # 8000101c: ld	s8,56(sp)
    .half 0x8da2    # 8000101e: mv	s11,s0
    .half 0xbb71    # 80001020: j	80000dbc <_vsnprintf+0x50>
    .word 0x00246413    # 80001022: ori	s0,s0,2
    .word 0x001cc503    # 80001026: lbu	a0,1(s9)
    .half 0x2401    # 8000102a: sext.w	s0,s0
    .half 0x8cb6    # 8000102c: mv	s9,a3
    .word 0x40e00bbb    # 8000102e: negw	s7,a4
    .half 0x0685    # 80001032: addi	a3,a3,1
    .half 0xb3f1    # 80001034: j	80000e00 <_vsnprintf+0x94>
    .word 0x001cc503    # 80001036: lbu	a0,1(s9)
    .word 0x06c00713    # 8000103a: li	a4,108
    .word 0xe2e511e3    # 8000103e: bne	a0,a4,80000e60 <_vsnprintf+0xf4>
    .word 0x30046413    # 80001042: ori	s0,s0,768
    .word 0x002cc503    # 80001046: lbu	a0,2(s9)
    .half 0x2401    # 8000104a: sext.w	s0,s0
    .word 0x003c8693    # 8000104c: addi	a3,s9,3
    .half 0xbd21    # 80001050: j	80000e68 <_vsnprintf+0xfc>
    .word 0x001cc503    # 80001052: lbu	a0,1(s9)
    .word 0x06800713    # 80001056: li	a4,104
    .word 0x20e50163    # 8000105a: beq	a0,a4,8000125c <_vsnprintf+0x4f0>
    .word 0x08046413    # 8000105e: ori	s0,s0,128
    .half 0x2401    # 80001062: sext.w	s0,s0
    .half 0x0685    # 80001064: addi	a3,a3,1
    .half 0xb509    # 80001066: j	80000e68 <_vsnprintf+0xfc>
    .word 0x06700713    # 80001068: li	a4,103
    .word 0x12e50a63    # 8000106c: beq	a0,a4,800011a0 <_vsnprintf+0x434>
    .word 0x04700713    # 80001070: li	a4,71
    .word 0x1ce50d63    # 80001074: beq	a0,a4,8000124e <_vsnprintf+0x4e2>
    .word 0x04500713    # 80001078: li	a4,69
    .word 0x1ce50c63    # 8000107c: beq	a0,a4,80001254 <_vsnprintf+0x4e8>
    .word 0x000c3507    # 80001080: fld	fa0,0(s8)
    .half 0x866e    # 80001084: mv	a2,s11
    .half 0x8822    # 80001086: mv	a6,s0
    .half 0x87de    # 80001088: mv	a5,s7
    .half 0x8746    # 8000108a: mv	a4,a7
    .half 0x86ca    # 8000108c: mv	a3,s2
    .half 0x85ce    # 8000108e: mv	a1,s3
    .half 0x8552    # 80001090: mv	a0,s4
    .word 0xebcff0ef    # 80001092: jal	8000074e <_etoa>
    .half 0x0c21    # 80001096: addi	s8,s8,8
    .half 0x8daa    # 80001098: mv	s11,a0
    .half 0xb30d    # 8000109a: j	80000dbc <_vsnprintf+0x50>
    .word 0x04600713    # 8000109c: li	a4,70
    .word 0x0ee50c63    # 800010a0: beq	a0,a4,80001198 <_vsnprintf+0x42c>
    .word 0x000c3507    # 800010a4: fld	fa0,0(s8)
    .half 0x866e    # 800010a8: mv	a2,s11
    .half 0x8822    # 800010aa: mv	a6,s0
    .half 0x87de    # 800010ac: mv	a5,s7
    .half 0x8746    # 800010ae: mv	a4,a7
    .half 0x86ca    # 800010b0: mv	a3,s2
    .half 0x85ce    # 800010b2: mv	a1,s3
    .half 0x8552    # 800010b4: mv	a0,s4
    .word 0x973ff0ef    # 800010b6: jal	80000a28 <_ftoa>
    .half 0x0c21    # 800010ba: addi	s8,s8,8
    .half 0x8daa    # 800010bc: mv	s11,a0
    .half 0xb9fd    # 800010be: j	80000dbc <_vsnprintf+0x50>
    .word 0x008c0793    # 800010c0: addi	a5,s8,8
    .word 0x00247813    # 800010c4: andi	a6,s0,2
    .half 0xec3e    # 800010c8: sd	a5,24(sp)
    .word 0x001d8413    # 800010ca: addi	s0,s11,1
    .word 0x1e080c63    # 800010ce: beqz	a6,800012c6 <_vsnprintf+0x55a>
    .word 0x000c4503    # 800010d2: lbu	a0,0(s8)
    .half 0x86ca    # 800010d6: mv	a3,s2
    .half 0x866e    # 800010d8: mv	a2,s11
    .half 0x85ce    # 800010da: mv	a1,s3
    .half 0x9a02    # 800010dc: jalr	s4
    .word 0xffeb869b    # 800010de: addiw	a3,s7,-2
    .word 0x002d8e13    # 800010e2: addi	t3,s11,2
    .half 0x4705    # 800010e6: li	a4,1
    .word 0x09c68dbb    # 800010e8: add.uw	s11,a3,t3
    .word 0x23777763    # 800010ec: bgeu	a4,s7,8000131a <_vsnprintf+0x5ae>
    .half 0x8622    # 800010f0: mv	a2,s0
    .half 0x86ca    # 800010f2: mv	a3,s2
    .half 0x0405    # 800010f4: addi	s0,s0,1
    .half 0x85ce    # 800010f6: mv	a1,s3
    .word 0x02000513    # 800010f8: li	a0,32
    .half 0x9a02    # 800010fc: jalr	s4
    .word 0xfe8d99e3    # 800010fe: bne	s11,s0,800010f0 <_vsnprintf+0x384>
    .half 0x6c62    # 80001102: ld	s8,24(sp)
    .half 0xb965    # 80001104: j	80000dbc <_vsnprintf+0x50>
    .half 0x866e    # 80001106: mv	a2,s11
    .half 0x86ca    # 80001108: mv	a3,s2
    .half 0x85ce    # 8000110a: mv	a1,s3
    .word 0x02500513    # 8000110c: li	a0,37
    .half 0x0d85    # 80001110: addi	s11,s11,1
    .half 0x9a02    # 80001112: jalr	s4
    .half 0xb165    # 80001114: j	80000dbc <_vsnprintf+0x50>
    .word 0x000cc503    # 80001116: lbu	a0,0(s9)
    .word 0xfffffa17    # 8000111a: auipc	s4,0xfffff
    .word 0x208a0a13    # 8000111e: addi	s4,s4,520 # 80000322 <_out_null>
    .half 0x4d81    # 80001122: li	s11,0
    .word 0xc60519e3    # 80001124: bnez	a0,80000d96 <_vsnprintf+0x2a>
    .half 0x4401    # 80001128: li	s0,0
    .word 0xdf2de1e3    # 8000112a: bltu	s11,s2,80000f0c <_vsnprintf+0x1a0>
    .half 0xbbe9    # 8000112e: j	80000f08 <_vsnprintf+0x19c>
    .half 0x46a5    # 80001130: li	a3,9
    .word 0x0028971b    # 80001132: slliw	a4,a7,0x2
    .word 0x0117073b    # 80001136: addw	a4,a4,a7
    .half 0x0605    # 8000113a: addi	a2,a2,1
    .word 0x0017171b    # 8000113c: slliw	a4,a4,0x1
    .half 0x9f29    # 80001140: addw	a4,a4,a0
    .word 0x00064503    # 80001142: lbu	a0,0(a2)
    .word 0xfd07089b    # 80001146: addiw	a7,a4,-48
    .word 0xfd05071b    # 8000114a: addiw	a4,a0,-48
    .word 0x0ff77713    # 8000114e: zext.b	a4,a4
    .word 0xfee6f0e3    # 80001152: bgeu	a3,a4,80001132 <_vsnprintf+0x3c6>
    .half 0x8cb2    # 80001156: mv	s9,a2
    .word 0x00160693    # 80001158: addi	a3,a2,1
    .half 0xb17d    # 8000115c: j	80000e0a <_vsnprintf+0x9e>
    .word 0x06f00713    # 8000115e: li	a4,111
    .word 0x04e50363    # 80001162: beq	a0,a4,800011a8 <_vsnprintf+0x43c>
    .word 0x1ca77b63    # 80001166: bgeu	a4,a0,8000133c <_vsnprintf+0x5d0>
    .word 0x07800713    # 8000116a: li	a4,120
    .half 0x4841    # 8000116e: li	a6,16
    .word 0x02e50d63    # 80001170: beq	a0,a4,800011aa <_vsnprintf+0x43e>
    .half 0x983d    # 80001174: andi	s0,s0,-17
    .half 0x2401    # 80001176: sext.w	s0,s0
    .half 0x4829    # 80001178: li	a6,10
    .half 0xa805    # 8000117a: j	800011aa <_vsnprintf+0x43e>
    .word 0x000c2883    # 8000117c: lw	a7,0(s8)
    .word 0x002cc503    # 80001180: lbu	a0,2(s9)
    .half 0x0c89    # 80001184: addi	s9,s9,2
    .half 0x0c21    # 80001186: addi	s8,s8,8
    .word 0x001c8693    # 80001188: addi	a3,s9,1
    .word 0x0a08e8b3    # 8000118c: max	a7,a7,zero
    .half 0xb9ad    # 80001190: j	80000e0a <_vsnprintf+0x9e>
    .word 0x08088c3b    # 80001192: zext.w	s8,a7
    .half 0xb539    # 80001196: j	80000fa4 <_vsnprintf+0x238>
    .word 0x02046413    # 80001198: ori	s0,s0,32
    .half 0x2401    # 8000119c: sext.w	s0,s0
    .half 0xb719    # 8000119e: j	800010a4 <_vsnprintf+0x338>
    .word 0x28b41413    # 800011a0: bseti	s0,s0,0xb
    .half 0x2401    # 800011a4: sext.w	s0,s0
    .half 0xbde9    # 800011a6: j	80001080 <_vsnprintf+0x314>
    .half 0x4821    # 800011a8: li	a6,8
    .word 0x40047713    # 800011aa: andi	a4,s0,1024
    .half 0xe379    # 800011ae: bnez	a4,80001274 <_vsnprintf+0x508>
    .word 0xffb47693    # 800011b0: andi	a3,s0,-5
    .half 0x9add    # 800011b4: andi	a3,a3,-9
    .half 0x2681    # 800011b6: sext.w	a3,a3
    .word 0x2006f713    # 800011b8: andi	a4,a3,512
    .word 0x008c0413    # 800011bc: addi	s0,s8,8
    .half 0x85b6    # 800011c0: mv	a1,a3
    .word 0x14071f63    # 800011c2: bnez	a4,80001320 <_vsnprintf+0x5b4>
    .word 0x1006f713    # 800011c6: andi	a4,a3,256
    .word 0x22071d63    # 800011ca: bnez	a4,80001404 <_vsnprintf+0x698>
    .word 0x0405f713    # 800011ce: andi	a4,a1,64
    .word 0x12071b63    # 800011d2: bnez	a4,80001308 <_vsnprintf+0x59c>
    .word 0x0805f593    # 800011d6: andi	a1,a1,128
    .word 0x24058363    # 800011da: beqz	a1,80001420 <_vsnprintf+0x6b4>
    .word 0x000c5703    # 800011de: lhu	a4,0(s8)
    .half 0xe436    # 800011e2: sd	a3,8(sp)
    .half 0x866e    # 800011e4: mv	a2,s11
    .half 0xe05e    # 800011e6: sd	s7,0(sp)
    .half 0x4781    # 800011e8: li	a5,0
    .half 0x86ca    # 800011ea: mv	a3,s2
    .half 0x85ce    # 800011ec: mv	a1,s3
    .half 0x8552    # 800011ee: mv	a0,s4
    .word 0x0807073b    # 800011f0: zext.w	a4,a4
    .word 0x9f0ff0ef    # 800011f4: jal	800003e4 <_ntoa_long>
    .half 0x8daa    # 800011f8: mv	s11,a0
    .half 0x8c22    # 800011fa: mv	s8,s0
    .half 0xb6c1    # 800011fc: j	80000dbc <_vsnprintf+0x50>
    .word 0x05800713    # 800011fe: li	a4,88
    .word 0x06e50d63    # 80001202: beq	a0,a4,8000127c <_vsnprintf+0x510>
    .word 0x06200713    # 80001206: li	a4,98
    .half 0x4809    # 8000120a: li	a6,2
    .word 0xf8e50fe3    # 8000120c: beq	a0,a4,800011aa <_vsnprintf+0x43e>
    .word 0x40047713    # 80001210: andi	a4,s0,1024
    .word 0x20071963    # 80001214: bnez	a4,80001426 <_vsnprintf+0x6ba>
    .word 0xfef47693    # 80001218: andi	a3,s0,-17
    .half 0x2681    # 8000121c: sext.w	a3,a3
    .half 0xaa3d    # 8000121e: j	8000135c <_vsnprintf+0x5f0>
    .half 0x8da2    # 80001220: mv	s11,s0
    .word 0x0b7c7063    # 80001222: bgeu	s8,s7,800012c2 <_vsnprintf+0x556>
    .word 0xfffb881b    # 80001226: addiw	a6,s7,-1
    .word 0x4188083b    # 8000122a: subw	a6,a6,s8
    .word 0x001d8c13    # 8000122e: addi	s8,s11,1
    .word 0x0988043b    # 80001232: add.uw	s0,a6,s8
    .half 0xa011    # 80001236: j	8000123a <_vsnprintf+0x4ce>
    .half 0x0c05    # 80001238: addi	s8,s8,1
    .half 0x866e    # 8000123a: mv	a2,s11
    .half 0x86ca    # 8000123c: mv	a3,s2
    .half 0x85ce    # 8000123e: mv	a1,s3
    .word 0x02000513    # 80001240: li	a0,32
    .half 0x8de2    # 80001244: mv	s11,s8
    .half 0x9a02    # 80001246: jalr	s4
    .word 0xfe8c18e3    # 80001248: bne	s8,s0,80001238 <_vsnprintf+0x4cc>
    .half 0xbbc1    # 8000124c: j	8000101c <_vsnprintf+0x2b0>
    .word 0x28b41413    # 8000124e: bseti	s0,s0,0xb
    .half 0x2401    # 80001252: sext.w	s0,s0
    .word 0x02046413    # 80001254: ori	s0,s0,32
    .half 0x2401    # 80001258: sext.w	s0,s0
    .half 0xb51d    # 8000125a: j	80001080 <_vsnprintf+0x314>
    .word 0x0c046413    # 8000125c: ori	s0,s0,192
    .word 0x002cc503    # 80001260: lbu	a0,2(s9)
    .half 0x2401    # 80001264: sext.w	s0,s0
    .word 0x003c8693    # 80001266: addi	a3,s9,3
    .half 0xbefd    # 8000126a: j	80000e68 <_vsnprintf+0xfc>
    .half 0x7782    # 8000126c: ld	a5,32(sp)
    .word 0x40fc0c3b    # 8000126e: subw	s8,s8,a5
    .half 0xbb89    # 80001272: j	80000fc4 <_vsnprintf+0x258>
    .word 0xff247693    # 80001274: andi	a3,s0,-14
    .half 0x2681    # 80001278: sext.w	a3,a3
    .half 0xbf3d    # 8000127a: j	800011b8 <_vsnprintf+0x44c>
    .word 0x02046413    # 8000127c: ori	s0,s0,32
    .half 0x2401    # 80001280: sext.w	s0,s0
    .half 0x4841    # 80001282: li	a6,16
    .half 0xb71d    # 80001284: j	800011aa <_vsnprintf+0x43e>
    .word 0x1b7c7563    # 80001286: bgeu	s8,s7,80001430 <_vsnprintf+0x6c4>
    .word 0xfffb871b    # 8000128a: addiw	a4,s7,-1
    .word 0x418707bb    # 8000128e: subw	a5,a4,s8
    .word 0x001d8c13    # 80001292: addi	s8,s11,1
    .word 0x0987843b    # 80001296: add.uw	s0,a5,s8
    .half 0xa011    # 8000129a: j	8000129e <_vsnprintf+0x532>
    .half 0x0c05    # 8000129c: addi	s8,s8,1
    .half 0xec46    # 8000129e: sd	a7,24(sp)
    .half 0x866e    # 800012a0: mv	a2,s11
    .half 0x86ca    # 800012a2: mv	a3,s2
    .half 0x85ce    # 800012a4: mv	a1,s3
    .word 0x02000513    # 800012a6: li	a0,32
    .half 0x9a02    # 800012aa: jalr	s4
    .half 0x68e2    # 800012ac: ld	a7,24(sp)
    .half 0x8de2    # 800012ae: mv	s11,s8
    .word 0xfe8c16e3    # 800012b0: bne	s8,s0,8000129c <_vsnprintf+0x530>
    .half 0x7782    # 800012b4: ld	a5,32(sp)
    .word 0x001b8c1b    # 800012b6: addiw	s8,s7,1
    .word 0x0007c503    # 800012ba: lbu	a0,0(a5)
    .word 0xd20516e3    # 800012be: bnez	a0,80000fea <_vsnprintf+0x27e>
    .half 0x846e    # 800012c2: mv	s0,s11
    .half 0xbba1    # 800012c4: j	8000101c <_vsnprintf+0x2b0>
    .half 0x4705    # 800012c6: li	a4,1
    .word 0x05777363    # 800012c8: bgeu	a4,s7,8000130e <_vsnprintf+0x5a2>
    .word 0xffeb879b    # 800012cc: addiw	a5,s7,-2
    .word 0x0807873b    # 800012d0: zext.w	a4,a5
    .half 0x8bee    # 800012d4: mv	s7,s11
    .half 0xf03a    # 800012d6: sd	a4,32(sp)
    .word 0x0887843b    # 800012d8: add.uw	s0,a5,s0
    .half 0x865e    # 800012dc: mv	a2,s7
    .half 0x86ca    # 800012de: mv	a3,s2
    .half 0x0b85    # 800012e0: addi	s7,s7,1
    .half 0x85ce    # 800012e2: mv	a1,s3
    .word 0x02000513    # 800012e4: li	a0,32
    .half 0x9a02    # 800012e8: jalr	s4
    .word 0xff7419e3    # 800012ea: bne	s0,s7,800012dc <_vsnprintf+0x570>
    .word 0x000c4503    # 800012ee: lbu	a0,0(s8)
    .half 0x7782    # 800012f2: ld	a5,32(sp)
    .word 0x002d8e13    # 800012f4: addi	t3,s11,2
    .half 0x86ca    # 800012f8: mv	a3,s2
    .half 0x8622    # 800012fa: mv	a2,s0
    .half 0x85ce    # 800012fc: mv	a1,s3
    .word 0x01c78db3    # 800012fe: add	s11,a5,t3
    .half 0x9a02    # 80001302: jalr	s4
    .half 0x6c62    # 80001304: ld	s8,24(sp)
    .half 0xbc5d    # 80001306: j	80000dbc <_vsnprintf+0x50>
    .word 0x000c4703    # 80001308: lbu	a4,0(s8)
    .half 0xbdd9    # 8000130c: j	800011e2 <_vsnprintf+0x476>
    .word 0x000c4503    # 8000130e: lbu	a0,0(s8)
    .half 0x86ca    # 80001312: mv	a3,s2
    .half 0x866e    # 80001314: mv	a2,s11
    .half 0x85ce    # 80001316: mv	a1,s3
    .half 0x9a02    # 80001318: jalr	s4
    .half 0x6c62    # 8000131a: ld	s8,24(sp)
    .half 0x8da2    # 8000131c: mv	s11,s0
    .half 0xbc79    # 8000131e: j	80000dbc <_vsnprintf+0x50>
    .word 0x000c3703    # 80001320: ld	a4,0(s8)
    .half 0x866e    # 80001324: mv	a2,s11
    .half 0xe436    # 80001326: sd	a3,8(sp)
    .half 0xe05e    # 80001328: sd	s7,0(sp)
    .half 0x4781    # 8000132a: li	a5,0
    .half 0x86ca    # 8000132c: mv	a3,s2
    .half 0x85ce    # 8000132e: mv	a1,s3
    .half 0x8552    # 80001330: mv	a0,s4
    .word 0x8b2ff0ef    # 80001332: jal	800003e4 <_ntoa_long>
    .half 0x8daa    # 80001336: mv	s11,a0
    .half 0x8c22    # 80001338: mv	s8,s0
    .half 0xb449    # 8000133a: j	80000dbc <_vsnprintf+0x50>
    .word 0xfef47693    # 8000133c: andi	a3,s0,-17
    .word 0x06900613    # 80001340: li	a2,105
    .half 0x8722    # 80001344: mv	a4,s0
    .half 0x2681    # 80001346: sext.w	a3,a3
    .word 0x0ec51863    # 80001348: bne	a0,a2,80001438 <_vsnprintf+0x6cc>
    .word 0x40047813    # 8000134c: andi	a6,s0,1024
    .word 0x00080663    # 80001350: beqz	a6,8000135c <_vsnprintf+0x5f0>
    .half 0x9b79    # 80001354: andi	a4,a4,-2
    .half 0x9b3d    # 80001356: andi	a4,a4,-17
    .word 0x0007069b    # 80001358: sext.w	a3,a4
    .word 0x2006f713    # 8000135c: andi	a4,a3,512
    .word 0x008c0413    # 80001360: addi	s0,s8,8
    .half 0x85b6    # 80001364: mv	a1,a3
    .half 0xeb15    # 80001366: bnez	a4,8000139a <_vsnprintf+0x62e>
    .word 0x1006f713    # 80001368: andi	a4,a3,256
    .half 0xeb25    # 8000136c: bnez	a4,800013dc <_vsnprintf+0x670>
    .word 0x0405f713    # 8000136e: andi	a4,a1,64
    .word 0x000c2783    # 80001372: lw	a5,0(s8)
    .half 0xc731    # 80001376: beqz	a4,800013c2 <_vsnprintf+0x656>
    .word 0x0ff7f793    # 80001378: zext.b	a5,a5
    .half 0x873e    # 8000137c: mv	a4,a5
    .half 0xe436    # 8000137e: sd	a3,8(sp)
    .half 0xe05e    # 80001380: sd	s7,0(sp)
    .half 0x4829    # 80001382: li	a6,10
    .word 0x01f7d79b    # 80001384: srliw	a5,a5,0x1f
    .half 0x866e    # 80001388: mv	a2,s11
    .half 0x86ca    # 8000138a: mv	a3,s2
    .half 0x85ce    # 8000138c: mv	a1,s3
    .half 0x8552    # 8000138e: mv	a0,s4
    .word 0x854ff0ef    # 80001390: jal	800003e4 <_ntoa_long>
    .half 0x8daa    # 80001394: mv	s11,a0
    .half 0x8c22    # 80001396: mv	s8,s0
    .half 0xb415    # 80001398: j	80000dbc <_vsnprintf+0x50>
    .word 0x000c3703    # 8000139a: ld	a4,0(s8)
    .half 0x866e    # 8000139e: mv	a2,s11
    .half 0xe436    # 800013a0: sd	a3,8(sp)
    .word 0x40e00f33    # 800013a2: neg	t5,a4
    .word 0x03f75793    # 800013a6: srli	a5,a4,0x3f
    .half 0xe05e    # 800013aa: sd	s7,0(sp)
    .half 0x4829    # 800013ac: li	a6,10
    .half 0x86ca    # 800013ae: mv	a3,s2
    .half 0x85ce    # 800013b0: mv	a1,s3
    .half 0x8552    # 800013b2: mv	a0,s4
    .word 0x0be76733    # 800013b4: max	a4,a4,t5
    .word 0x82cff0ef    # 800013b8: jal	800003e4 <_ntoa_long>
    .half 0x8daa    # 800013bc: mv	s11,a0
    .half 0x8c22    # 800013be: mv	s8,s0
    .half 0xbaf5    # 800013c0: j	80000dbc <_vsnprintf+0x50>
    .word 0x0805f593    # 800013c2: andi	a1,a1,128
    .half 0xc5a9    # 800013c6: beqz	a1,80001410 <_vsnprintf+0x6a4>
    .word 0x60579793    # 800013c8: sext.h	a5,a5
    .word 0x40f7d59b    # 800013cc: sraiw	a1,a5,0xf
    .word 0x00b7c733    # 800013d0: xor	a4,a5,a1
    .half 0x9f0d    # 800013d4: subw	a4,a4,a1
    .word 0x0807473b    # 800013d6: zext.h	a4,a4
    .half 0xb755    # 800013da: j	8000137e <_vsnprintf+0x612>
    .word 0x000c3703    # 800013dc: ld	a4,0(s8)
    .half 0x866e    # 800013e0: mv	a2,s11
    .half 0xe436    # 800013e2: sd	a3,8(sp)
    .word 0x40e00f33    # 800013e4: neg	t5,a4
    .word 0x03f75793    # 800013e8: srli	a5,a4,0x3f
    .half 0xe05e    # 800013ec: sd	s7,0(sp)
    .half 0x4829    # 800013ee: li	a6,10
    .half 0x86ca    # 800013f0: mv	a3,s2
    .half 0x85ce    # 800013f2: mv	a1,s3
    .half 0x8552    # 800013f4: mv	a0,s4
    .word 0x0be76733    # 800013f6: max	a4,a4,t5
    .word 0xfebfe0ef    # 800013fa: jal	800003e4 <_ntoa_long>
    .half 0x8daa    # 800013fe: mv	s11,a0
    .half 0x8c22    # 80001400: mv	s8,s0
    .half 0xba6d    # 80001402: j	80000dbc <_vsnprintf+0x50>
    .word 0x000c3703    # 80001404: ld	a4,0(s8)
    .half 0x4781    # 80001408: li	a5,0
    .half 0xe436    # 8000140a: sd	a3,8(sp)
    .half 0xe05e    # 8000140c: sd	s7,0(sp)
    .half 0xbfad    # 8000140e: j	80001388 <_vsnprintf+0x61c>
    .word 0x41f7d59b    # 80001410: sraiw	a1,a5,0x1f
    .word 0x00b7c733    # 80001414: xor	a4,a5,a1
    .half 0x9f0d    # 80001418: subw	a4,a4,a1
    .half 0xb795    # 8000141a: j	8000137e <_vsnprintf+0x612>
    .half 0x4c01    # 8000141c: li	s8,0
    .half 0xb65d    # 8000141e: j	80000fc4 <_vsnprintf+0x258>
    .word 0x000c2703    # 80001420: lw	a4,0(s8)
    .half 0xbb7d    # 80001424: j	800011e2 <_vsnprintf+0x476>
    .word 0xffe47693    # 80001426: andi	a3,s0,-2
    .half 0x9abd    # 8000142a: andi	a3,a3,-17
    .half 0x2681    # 8000142c: sext.w	a3,a3
    .half 0xb73d    # 8000142e: j	8000135c <_vsnprintf+0x5f0>
    .half 0x2c05    # 80001430: addiw	s8,s8,1
    .word 0xba051ce3    # 80001432: bnez	a0,80000fea <_vsnprintf+0x27e>
    .half 0xb571    # 80001436: j	800012c2 <_vsnprintf+0x556>
    .half 0x8436    # 80001438: mv	s0,a3
    .half 0x4829    # 8000143a: li	a6,10
    .half 0xb3bd    # 8000143c: j	800011aa <_vsnprintf+0x43e>
printf_:
    .half 0x711d    # 8000143e: addi	sp,sp,-96
    .word 0x02810313    # 80001440: addi	t1,sp,40
    .half 0xf42e    # 80001444: sd	a1,40(sp)
    .half 0xf832    # 80001446: sd	a2,48(sp)
    .half 0xfc36    # 80001448: sd	a3,56(sp)
    .half 0xe0ba    # 8000144a: sd	a4,64(sp)
    .half 0x86aa    # 8000144c: mv	a3,a0
    .half 0x858a    # 8000144e: mv	a1,sp
    .half 0x871a    # 80001450: mv	a4,t1
    .half 0x567d    # 80001452: li	a2,-1
    .word 0x00000517    # 80001454: auipc	a0,0x0
    .word 0x91050513    # 80001458: addi	a0,a0,-1776 # 80000d64 <_out_char>
    .half 0xec06    # 8000145c: sd	ra,24(sp)
    .half 0xe4be    # 8000145e: sd	a5,72(sp)
    .half 0xe8c2    # 80001460: sd	a6,80(sp)
    .half 0xecc6    # 80001462: sd	a7,88(sp)
    .half 0xe41a    # 80001464: sd	t1,8(sp)
    .word 0x907ff0ef    # 80001466: jal	80000d6c <_vsnprintf>
    .half 0x60e2    # 8000146a: ld	ra,24(sp)
    .half 0x6125    # 8000146c: addi	sp,sp,96
    .half 0x8082    # 8000146e: ret

.section .rodata, "a", @progbits
    .word 0x205d415b    # 80001470: [A] 
    .word 0x2070696d    # 80001474: mip 
    .word 0x68746170    # 80001478: path
    .word 0x4657203a    # 8000147c: : WF
    .word 0x65722049    # 80001480: I re
    .word 0x656d7573    # 80001484: sume
    .word 0x6e692064    # 80001488: d in
    .word 0x756c2520    # 8000148c:  %lu
    .word 0x63796320    # 80001490:  cyc
    .word 0x0a73656c    # 80001494: les.
    .word 0x00000000    # 80001498: ....
    .word 0x00000000    # 8000149c: ....
    .word 0x205d425b    # 800014a0: [B] 
    .word 0x63697668    # 800014a4: hvic
    .word 0x562e6c74    # 800014a8: tl.V
    .word 0x70204954    # 800014ac: TI p
    .word 0x3a687461    # 800014b0: ath:
    .word 0x49465720    # 800014b4:  WFI
    .word 0x73657220    # 800014b8:  res
    .word 0x64656d75    # 800014bc: umed
    .word 0x206e6920    # 800014c0:  in 
    .word 0x20756c25    # 800014c4: %lu 
    .word 0x6c637963    # 800014c8: cycl
    .word 0x28207365    # 800014cc: es (
    .word 0x6f747376    # 800014d0: vsto
    .word 0x303d6970    # 800014d4: pi=0
    .word 0x38302578    # 800014d8: x%08
    .word 0x0a29786c    # 800014dc: lx).
    .word 0x00000000    # 800014e0: ....
    .word 0x00000000    # 800014e4: ....
    .word 0x3a475542    # 800014e8: BUG:
    .word 0x74737620    # 800014ec:  vst
    .word 0x2069706f    # 800014f0: opi 
    .word 0x646e6570    # 800014f4: pend
    .word 0x20676e69    # 800014f8: ing 
    .word 0x20747562    # 800014fc: but 
    .word 0x20494657    # 80001500: WFI 
    .word 0x6c617473    # 80001504: stal
    .word 0x2064656c    # 80001508: led 
    .word 0x20756c25    # 8000150c: %lu 
    .word 0x6c637963    # 80001510: cycl
    .word 0x74207365    # 80001514: es t
    .word 0x6168206f    # 80001518: o ha
    .word 0x61776472    # 8000151c: rdwa
    .word 0x74206572    # 80001520: re t
    .word 0x6f656d69    # 80001524: imeo
    .word 0x000a7475    # 80001528: ut..
    .word 0x00000000    # 8000152c: ....
    .word 0x203a4b4f    # 80001530: OK: 
    .word 0x68746f62    # 80001534: both
    .word 0x74617020    # 80001538:  pat
    .word 0x77207368    # 8000153c: hs w
    .word 0x20656b6f    # 80001540: oke 
    .word 0x6d6f7270    # 80001544: prom
    .word 0x796c7470    # 80001548: ptly
    .word 0x0000000a    # 8000154c: ....
    .word 0x74697845    # 80001550: Exit
    .word 0x74697720    # 80001554:  wit
    .word 0x6f632068    # 80001558: h co
    .word 0x3d206564    # 8000155c: de =
    .word 0x0a642520    # 80001560:  %d.
    .word 0x00000000    # 80001564: ....
    .word 0x2b696e66    # 80001568: fni+
    .word 0x00000000    # 8000156c: ....
    .word 0x00696e66    # 80001570: fni.
    .word 0x00000000    # 80001574: ....
    .word 0x006e616e    # 80001578: nan.
    .word 0x00000000    # 8000157c: ....
    .word 0x2d696e66    # 80001580: fni-
    .word 0x00000000    # 80001584: ....
    .word 0xfffff8ca    # 80001588: ....
    .word 0xfffff862    # 8000158c: b...
    .word 0xfffff862    # 80001590: b...
    .word 0xfffff8c0    # 80001594: ....
    .word 0xfffff862    # 80001598: b...
    .word 0xfffff862    # 8000159c: b...
    .word 0xfffff862    # 800015a0: b...
    .word 0xfffff862    # 800015a4: b...
    .word 0xfffff862    # 800015a8: b...
    .word 0xfffff862    # 800015ac: b...
    .word 0xfffff862    # 800015b0: b...
    .word 0xfffff8b6    # 800015b4: ....
    .word 0xfffff862    # 800015b8: b...
    .word 0xfffff8ac    # 800015bc: ....
    .word 0xfffff862    # 800015c0: b...
    .word 0xfffff862    # 800015c4: b...
    .word 0xfffff8a2    # 800015c8: ....
    .word 0xfffffa86    # 800015cc: ....
    .word 0xfffff89c    # 800015d0: ....
    .word 0xfffff890    # 800015d4: ....
    .word 0xfffff89c    # 800015d8: ....
    .word 0xfffffa6a    # 800015dc: j...
    .word 0xfffff89c    # 800015e0: ....
    .word 0xfffff89c    # 800015e4: ....
    .word 0xfffff89c    # 800015e8: ....
    .word 0xfffff89c    # 800015ec: ....
    .word 0xfffff89c    # 800015f0: ....
    .word 0xfffff89c    # 800015f4: ....
    .word 0xfffff89c    # 800015f8: ....
    .word 0xfffff890    # 800015fc: ....
    .word 0xfffff89c    # 80001600: ....
    .word 0xfffff89c    # 80001604: ....
    .word 0xfffff89c    # 80001608: ....
    .word 0xfffff89c    # 8000160c: ....
    .word 0xfffff89c    # 80001610: ....
    .word 0xfffff890    # 80001614: ....
    .word 0xfffffaee    # 80001618: ....
    .word 0xfffff79a    # 8000161c: ....
    .word 0xfffff79a    # 80001620: ....
    .word 0xfffff79a    # 80001624: ....
    .word 0xfffff79a    # 80001628: ....
    .word 0xfffff79a    # 8000162c: ....
    .word 0xfffff79a    # 80001630: ....
    .word 0xfffff79a    # 80001634: ....
    .word 0xfffff79a    # 80001638: ....
    .word 0xfffff79a    # 8000163c: ....
    .word 0xfffff79a    # 80001640: ....
    .word 0xfffff79a    # 80001644: ....
    .word 0xfffff79a    # 80001648: ....
    .word 0xfffff79a    # 8000164c: ....
    .word 0xfffff79a    # 80001650: ....
    .word 0xfffff79a    # 80001654: ....
    .word 0xfffff79a    # 80001658: ....
    .word 0xfffff79a    # 8000165c: ....
    .word 0xfffff79a    # 80001660: ....
    .word 0xfffff79a    # 80001664: ....
    .word 0xfffff79a    # 80001668: ....
    .word 0xfffff79a    # 8000166c: ....
    .word 0xfffff79a    # 80001670: ....
    .word 0xfffff79a    # 80001674: ....
    .word 0xfffff79a    # 80001678: ....
    .word 0xfffff79a    # 8000167c: ....
    .word 0xfffff79a    # 80001680: ....
    .word 0xfffff79a    # 80001684: ....
    .word 0xfffff79a    # 80001688: ....
    .word 0xfffff79a    # 8000168c: ....
    .word 0xfffff79a    # 80001690: ....
    .word 0xfffff79a    # 80001694: ....
    .word 0xfffffa50    # 80001698: P...
    .word 0xfffffa84    # 8000169c: ....
    .word 0xfffffa50    # 800016a0: P...
    .word 0xfffff79a    # 800016a4: ....
    .word 0xfffff79a    # 800016a8: ....
    .word 0xfffff79a    # 800016ac: ....
    .word 0xfffff79a    # 800016b0: ....
    .word 0xfffff79a    # 800016b4: ....
    .word 0xfffff79a    # 800016b8: ....
    .word 0xfffff79a    # 800016bc: ....
    .word 0xfffff79a    # 800016c0: ....
    .word 0xfffff79a    # 800016c4: ....
    .word 0xfffff79a    # 800016c8: ....
    .word 0xfffff79a    # 800016cc: ....
    .word 0xfffff79a    # 800016d0: ....
    .word 0xfffff79a    # 800016d4: ....
    .word 0xfffff79a    # 800016d8: ....
    .word 0xfffff79a    # 800016dc: ....
    .word 0xfffff79a    # 800016e0: ....
    .word 0xfffffbe6    # 800016e4: ....
    .word 0xfffff79a    # 800016e8: ....
    .word 0xfffff79a    # 800016ec: ....
    .word 0xfffff79a    # 800016f0: ....
    .word 0xfffff79a    # 800016f4: ....
    .word 0xfffff79a    # 800016f8: ....
    .word 0xfffff79a    # 800016fc: ....
    .word 0xfffff79a    # 80001700: ....
    .word 0xfffff79a    # 80001704: ....
    .word 0xfffff79a    # 80001708: ....
    .word 0xfffffbe6    # 8000170c: ....
    .word 0xfffffaa8    # 80001710: ....
    .word 0xfffffbe6    # 80001714: ....
    .word 0xfffffa50    # 80001718: P...
    .word 0xfffffa84    # 8000171c: ....
    .word 0xfffffa50    # 80001720: P...
    .word 0x00000000    # 80001724: ....
    .word 0x00000000    # 80001728: ....
    .word 0x3ff00000    # 8000172c: ...?
    .word 0x00000000    # 80001730: ....
    .word 0x40240000    # 80001734: ..$@
    .word 0x00000000    # 80001738: ....
    .word 0x40590000    # 8000173c: ..Y@
    .word 0x00000000    # 80001740: ....
    .word 0x408f4000    # 80001744: .@.@
    .word 0x00000000    # 80001748: ....
    .word 0x40c38800    # 8000174c: ...@
    .word 0x00000000    # 80001750: ....
    .word 0x40f86a00    # 80001754: .j.@
    .word 0x00000000    # 80001758: ....
    .word 0x412e8480    # 8000175c: ...A
    .word 0x00000000    # 80001760: ....
    .word 0x416312d0    # 80001764: ..cA
    .word 0x00000000    # 80001768: ....
    .word 0x4197d784    # 8000176c: ...A
    .word 0x00000000    # 80001770: ....
    .word 0x41cdcd65    # 80001774: e..A

.section .srodata, "a", @progbits
    .word 0xffffffff    # 80001778
    .word 0x7fefffff    # 8000177c
    .word 0xffffffff    # 80001780
    .word 0xffefffff    # 80001784
    .word 0x509f79fb    # 80001788
    .word 0x3fd34413    # 8000178c
    .word 0x8b60c8b3    # 80001790
    .word 0x3fc68a28    # 80001794
    .word 0x00000000    # 80001798
    .word 0x3ff80000    # 8000179c
    .word 0x636f4361    # 800017a0
    .word 0x3fd287a7    # 800017a4
    .word 0x0979a371    # 800017a8
    .word 0x400a934f    # 800017ac
    .word 0x00000000    # 800017b0
    .word 0x3fe00000    # 800017b4
    .word 0xfefa39ef    # 800017b8
    .word 0x3fe62e42    # 800017bc
    .word 0xbbb55516    # 800017c0
    .word 0x40026bb1    # 800017c4
    .word 0x00000000    # 800017c8
    .word 0x402c0000    # 800017cc
    .word 0x00000000    # 800017d0
    .word 0x40240000    # 800017d4
    .word 0x00000000    # 800017d8
    .word 0x40180000    # 800017dc
    .word 0x00000000    # 800017e0
    .word 0x40000000    # 800017e4
    .word 0x00000000    # 800017e8
    .word 0x3ff00000    # 800017ec
    .word 0xeb1c432d    # 800017f0
    .word 0x3f1a36e2    # 800017f4
    .word 0x00000000    # 800017f8
    .word 0x412e8480    # 800017fc
    .word 0x00000000    # 80001800
    .word 0x41cdcd65    # 80001804
    .word 0x00000000    # 80001808
    .word 0xc1cdcd65    # 8000180c

.section .bss, "aw", @nobits
    .zero 0x20
