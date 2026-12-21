# Rebuildable reconstruction of raw RV64 image bug-canonical-fetch-fallthrough-riscv64-xs.bin (7060 bytes).
# Source derived from the actual attached binary using:
#   riscv64-linux-gnu-objdump -D -b binary -m riscv:rv64 --adjust-vma=0x80000000 bug-canonical-fetch-fallthrough-riscv64-xs.bin
# Encodings are preserved with .half/.word directives and disassembly comments;
# zero-filled trailing region is emitted with .zero.

.section .image, "a", @progbits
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
    .word 0x00002297  # 80000106: auipc	t0,0x2
    .word 0xefa28293  # 8000010a: addi	t0,t0,-262 # 0x80002000
    .word 0x0000a317  # 8000010e: auipc	t1,0xa
    .word 0xef230313  # 80000112: addi	t1,t1,-270 # 0x8000a000
    .word 0x40530e33  # 80000116: sub	t3,t1,t0
    .word 0xf1402ef3  # 8000011a: csrr	t4,mhartid
    .word 0x03de0f33  # 8000011e: mul	t5,t3,t4
    .word 0x006f0133  # 80000122: add	sp,t5,t1
    .word 0x3d0000ef  # 80000126: jal	0x800004f6
    .half 0x0000  # 8000012a: unimp
    .word 0x342022f3  # 8000012c: csrr	t0,mcause
    .half 0x4325  # 80000130: li	t1,9
    .word 0x06628763  # 80000132: beq	t0,t1,0x800001a0
    .half 0x432d  # 80000136: li	t1,11
    .word 0x06628463  # 80000138: beq	t0,t1,0x800001a0
    .word 0x00002317  # 8000013c: auipc	t1,0x2
    .word 0xa4c30313  # 80000140: addi	t1,t1,-1460 # 0x80001b88
    .word 0x00533023  # 80000144: sd	t0,0(t1)
    .word 0x343022f3  # 80000148: csrr	t0,mtval
    .word 0x00002317  # 8000014c: auipc	t1,0x2
    .word 0xa3430313  # 80000150: addi	t1,t1,-1484 # 0x80001b80
    .word 0x00533023  # 80000154: sd	t0,0(t1)
    .word 0x341022f3  # 80000158: csrr	t0,mepc
    .word 0x00002317  # 8000015c: auipc	t1,0x2
    .word 0xa1c30313  # 80000160: addi	t1,t1,-1508 # 0x80001b78
    .word 0x00533023  # 80000164: sd	t0,0(t1)
    .word 0x00002317  # 80000168: auipc	t1,0x2
    .word 0xa2830313  # 8000016c: addi	t1,t1,-1496 # 0x80001b90
    .word 0x00032283  # 80000170: lw	t0,0(t1)
    .half 0x0285  # 80000174: addi	t0,t0,1
    .word 0x00532023  # 80000176: sw	t0,0(t1)
    .word 0x00002317  # 8000017a: auipc	t1,0x2
    .word 0x9e630313  # 8000017e: addi	t1,t1,-1562 # 0x80001b60
    .word 0x00033283  # 80000182: ld	t0,0(t1)
    .word 0x00029963  # 80000186: bnez	t0,0x80000198
    .word 0x341022f3  # 8000018a: csrr	t0,mepc
    .half 0x0291  # 8000018e: addi	t0,t0,4
    .word 0x34129073  # 80000190: csrw	mepc,t0
    .word 0x30200073  # 80000194: mret
    .word 0x34129073  # 80000198: csrw	mepc,t0
    .word 0x30200073  # 8000019c: mret
    .word 0x00002317  # 800001a0: auipc	t1,0x2
    .word 0x9c830313  # 800001a4: addi	t1,t1,-1592 # 0x80001b68
    .word 0x00533023  # 800001a8: sd	t0,0(t1)
    .word 0x00002317  # 800001ac: auipc	t1,0x2
    .word 0x9c430313  # 800001b0: addi	t1,t1,-1596 # 0x80001b70
    .word 0x00033283  # 800001b4: ld	t0,0(t1)
    .word 0x34129073  # 800001b8: csrw	mepc,t0
    .half 0x6289  # 800001bc: lui	t0,0x2
    .word 0x8002829b  # 800001be: addiw	t0,t0,-2048 # 0x1800
    .word 0x3002a073  # 800001c2: csrs	mstatus,t0
    .word 0x30200073  # 800001c6: mret
    .half 0x0001  # 800001ca: nop
    .word 0x0010029b  # 800001cc: addiw	t0,zero,1
    .half 0x129a  # 800001d0: slli	t0,t0,0x26
    .word 0xfc028293  # 800001d2: addi	t0,t0,-64
    .half 0x8282  # 800001d6: jr	t0
    .word 0x00002397  # 800001d8: auipc	t2,0x2
    .word 0x9b038393  # 800001dc: addi	t2,t2,-1616 # 0x80001b88
    .word 0x0003be03  # 800001e0: ld	t3,0(t2)
    .word 0x00002397  # 800001e4: auipc	t2,0x2
    .word 0x97438393  # 800001e8: addi	t2,t2,-1676 # 0x80001b58
    .word 0x01c3b023  # 800001ec: sd	t3,0(t2)
    .word 0x00002397  # 800001f0: auipc	t2,0x2
    .word 0x99038393  # 800001f4: addi	t2,t2,-1648 # 0x80001b80
    .word 0x0003be03  # 800001f8: ld	t3,0(t2)
    .word 0x00002397  # 800001fc: auipc	t2,0x2
    .word 0x95438393  # 80000200: addi	t2,t2,-1708 # 0x80001b50
    .word 0x01c3b023  # 80000204: sd	t3,0(t2)
    .word 0x00002397  # 80000208: auipc	t2,0x2
    .word 0x97038393  # 8000020c: addi	t2,t2,-1680 # 0x80001b78
    .word 0x0003be03  # 80000210: ld	t3,0(t2)
    .word 0x00002397  # 80000214: auipc	t2,0x2
    .word 0x93438393  # 80000218: addi	t2,t2,-1740 # 0x80001b48
    .word 0x01c3b023  # 8000021c: sd	t3,0(t2)
    .word 0x00002397  # 80000220: auipc	t2,0x2
    .word 0x97038393  # 80000224: addi	t2,t2,-1680 # 0x80001b90
    .word 0x0003ae03  # 80000228: lw	t3,0(t2)
    .word 0x00002397  # 8000022c: auipc	t2,0x2
    .word 0x91438393  # 80000230: addi	t2,t2,-1772 # 0x80001b40
    .word 0x01c3a023  # 80000234: sw	t3,0(t2)
    .word 0x00000073  # 80000238: ecall
    .word 0x30002773  # 8000023c: csrr	a4,mstatus
    .word 0xfc0007b7  # 80000240: lui	a5,0xfc000
    .half 0x17fd  # 80000244: addi	a5,a5,-1 # 0xfffffffffbffffff
    .half 0x07b6  # 80000246: slli	a5,a5,0xd
    .word 0x7ff78793  # 80000248: addi	a5,a5,2047
    .half 0x8ff9  # 8000024c: and	a5,a5,a4
    .word 0x28b79793  # 8000024e: .insn	4, 0x28b79793
    .word 0x30079073  # 80000252: csrw	mstatus,a5
    .word 0x00000297  # 80000256: auipc	t0,0x0
    .word 0x01828293  # 8000025a: addi	t0,t0,24 # 0x8000026e
    .word 0x00002317  # 8000025e: auipc	t1,0x2
    .word 0x90533923  # 80000262: sd	t0,-1774(t1) # 0x80001b70
    .word 0x34151073  # 80000266: csrw	mepc,a0
    .word 0x30200073  # 8000026a: mret
    .half 0x8082  # 8000026e: ret
    .word 0x00082637  # 80000270: lui	a2,0x82
    .word 0x04100793  # 80000274: li	a5,65
    .half 0x0605  # 80000278: addi	a2,a2,1 # 0x82001
    .half 0x07e6  # 8000027a: slli	a5,a5,0x19
    .half 0x6511  # 8000027c: lui	a0,0x4
    .half 0x65a1  # 8000027e: lui	a1,0x8
    .half 0x0632  # 80000280: slli	a2,a2,0xc
    .word 0x0007b023  # 80000282: sd	zero,0(a5)
    .word 0x00a786b3  # 80000286: add	a3,a5,a0
    .word 0x00b78733  # 8000028a: add	a4,a5,a1
    .word 0x0006b023  # 8000028e: sd	zero,0(a3)
    .word 0x00073023  # 80000292: sd	zero,0(a4)
    .half 0x07a1  # 80000296: addi	a5,a5,8
    .word 0xfec795e3  # 80000298: bne	a5,a2,0x80000282
    .word 0x04100793  # 8000029c: li	a5,65
    .word 0x200005b7  # 800002a0: lui	a1,0x20000
    .half 0x07e6  # 800002a4: slli	a5,a5,0x19
    .word 0x0cf58593  # 800002a6: addi	a1,a1,207 # 0x200000cf
    .word 0x20801637  # 800002aa: lui	a2,0x20801
    .word 0x10401737  # 800002ae: lui	a4,0x10401
    .half 0xeb8c  # 800002b2: sd	a1,16(a5)
    .half 0x86be  # 800002b4: mv	a3,a5
    .half 0x0605  # 800002b6: addi	a2,a2,1 # 0x20801001
    .word 0x9ff70713  # 800002b8: addi	a4,a4,-1537 # 0x104009ff
    .word 0x204005b7  # 800002bc: lui	a1,0x20400
    .word 0x001047b7  # 800002c0: lui	a5,0x104
    .word 0x7ec6bc23  # 800002c4: sd	a2,2040(a3)
    .half 0x070e  # 800002c8: slli	a4,a4,0x3
    .word 0x0cf58593  # 800002ca: addi	a1,a1,207 # 0x204000cf
    .half 0x0785  # 800002ce: addi	a5,a5,1 # 0x104001
    .word 0x20802637  # 800002d0: lui	a2,0x20802
    .half 0xe30c  # 800002d4: sd	a1,0(a4)
    .half 0x07ae  # 800002d6: slli	a5,a5,0xb
    .half 0x0605  # 800002d8: addi	a2,a2,1 # 0x20802001
    .word 0x10401737  # 800002da: lui	a4,0x10401
    .word 0x204806b7  # 800002de: lui	a3,0x20480
    .half 0xe390  # 800002e2: sd	a2,0(a5)
    .half 0x070e  # 800002e4: slli	a4,a4,0x3
    .word 0x0cf68693  # 800002e6: addi	a3,a3,207 # 0x204800cf
    .half 0xe314  # 800002ea: sd	a3,0(a4)
    .word 0x0330000f  # 800002ec: fence	rw,rw
    .half 0x8082  # 800002f0: ret
    .half 0x57fd  # 800002f2: li	a5,-1
    .half 0x17ca  # 800002f4: slli	a5,a5,0x32
    .word 0x04178793  # 800002f6: addi	a5,a5,65
    .half 0x07b6  # 800002fa: slli	a5,a5,0xd
    .word 0x18079073  # 800002fc: csrw	satp,a5
    .word 0x12000073  # 80000300: sfence.vma
    .half 0x8082  # 80000304: ret
    .half 0x1101  # 80000306: addi	sp,sp,-32
    .word 0x00001517  # 80000308: auipc	a0,0x1
    .word 0x39850513  # 8000030c: addi	a0,a0,920 # 0x800016a0
    .half 0xec06  # 80000310: sd	ra,24(sp)
    .half 0xe822  # 80000312: sd	s0,16(sp)
    .half 0xe426  # 80000314: sd	s1,8(sp)
    .word 0x358010ef  # 80000316: jal	0x8000166e
    .word 0xf57ff0ef  # 8000031a: jal	0x80000270
    .half 0x57fd  # 8000031e: li	a5,-1
    .word 0x3b079073  # 80000320: csrw	pmpaddr0,a5
    .half 0x47fd  # 80000324: li	a5,31
    .word 0x3a079073  # 80000326: csrw	pmpcfg0,a5
    .half 0x4781  # 8000032a: li	a5,0
    .word 0x30279073  # 8000032c: csrw	medeleg,a5
    .word 0x30379073  # 80000330: csrw	mideleg,a5
    .word 0x00000797  # 80000334: auipc	a5,0x0
    .word 0xdf878793  # 80000338: addi	a5,a5,-520 # 0x8000012c
    .word 0x30579073  # 8000033c: csrw	mtvec,a5
    .word 0x40900793  # 80000340: li	a5,1033
    .half 0x07d6  # 80000344: slli	a5,a5,0x15
    .word 0x40900713  # 80000346: li	a4,1033
    .word 0xfc078793  # 8000034a: addi	a5,a5,-64
    .half 0x46cd  # 8000034e: li	a3,19
    .half 0x0756  # 80000350: slli	a4,a4,0x15
    .half 0xc394  # 80000352: sw	a3,0(a5)
    .half 0x0791  # 80000354: addi	a5,a5,4
    .word 0xfee79ee3  # 80000356: bne	a5,a4,0x80000352
    .word 0x820106b7  # 8000035a: lui	a3,0x82010
    .word 0x2b768693  # 8000035e: addi	a3,a3,695 # 0xffffffff820102b7
    .word 0x40900713  # 80000362: li	a4,1033
    .word 0x020295b7  # 80000366: lui	a1,0x2029
    .half 0xc394  # 8000036a: sw	a3,0(a5)
    .half 0x0756  # 8000036c: slli	a4,a4,0x15
    .word 0x29358593  # 8000036e: addi	a1,a1,659 # 0x2029293
    .word 0x0202d7b7  # 80000372: lui	a5,0x202d
    .half 0xc34c  # 80000376: sw	a1,4(a4)
    .word 0x29378793  # 80000378: addi	a5,a5,659 # 0x202d293
    .word 0x0fa005b7  # 8000037c: lui	a1,0xfa00
    .half 0xc71c  # 80000380: sw	a5,8(a4)
    .word 0x31358593  # 80000382: addi	a1,a1,787 # 0xfa00313
    .word 0x0062a637  # 80000386: lui	a2,0x62a
    .half 0xc74c  # 8000038a: sw	a1,12(a4)
    .word 0x02360613  # 8000038c: addi	a2,a2,35 # 0x62a023
    .half 0xcb10  # 80000390: sw	a2,16(a4)
    .half 0x86ba  # 80000392: mv	a3,a4
    .word 0x08201437  # 80000394: lui	s0,0x8201
    .word 0x07300713  # 80000398: li	a4,115
    .half 0xcad8  # 8000039c: sw	a4,20(a3)
    .half 0x0412  # 8000039e: slli	s0,s0,0x4
    .word 0x00042023  # 800003a0: sw	zero,0(s0) # 0x8201000
    .word 0x0330000f  # 800003a4: fence	rw,rw
    .word 0x0000100f  # 800003a8: fence.i
    .half 0x57fd  # 800003ac: li	a5,-1
    .half 0x17ca  # 800003ae: slli	a5,a5,0x32
    .word 0x04178793  # 800003b0: addi	a5,a5,65
    .half 0x07b6  # 800003b4: slli	a5,a5,0xd
    .word 0x18079073  # 800003b6: csrw	satp,a5
    .word 0x12000073  # 800003ba: sfence.vma
    .word 0x00001517  # 800003be: auipc	a0,0x1
    .word 0x32250513  # 800003c2: addi	a0,a0,802 # 0x800016e0
    .word 0x2a8010ef  # 800003c6: jal	0x8000166e
    .word 0x00001797  # 800003ca: auipc	a5,0x1
    .word 0x7c07a323  # 800003ce: sw	zero,1990(a5) # 0x80001b90
    .word 0x00001797  # 800003d2: auipc	a5,0x1
    .word 0x7a07b323  # 800003d6: sd	zero,1958(a5) # 0x80001b78
    .word 0x00001797  # 800003da: auipc	a5,0x1
    .word 0x7a07b323  # 800003de: sd	zero,1958(a5) # 0x80001b80
    .word 0x00001797  # 800003e2: auipc	a5,0x1
    .word 0x7a07b323  # 800003e6: sd	zero,1958(a5) # 0x80001b88
    .word 0x00001797  # 800003ea: auipc	a5,0x1
    .word 0x7407bf23  # 800003ee: sd	zero,1886(a5) # 0x80001b48
    .word 0x00001797  # 800003f2: auipc	a5,0x1
    .word 0x7407bf23  # 800003f6: sd	zero,1886(a5) # 0x80001b50
    .word 0x00001797  # 800003fa: auipc	a5,0x1
    .word 0x7407bf23  # 800003fe: sd	zero,1886(a5) # 0x80001b58
    .word 0x00001797  # 80000402: auipc	a5,0x1
    .word 0x7207af23  # 80000406: sw	zero,1854(a5) # 0x80001b40
    .word 0x00000797  # 8000040a: auipc	a5,0x0
    .word 0xdce78793  # 8000040e: addi	a5,a5,-562 # 0x800001d8
    .word 0x00000517  # 80000412: auipc	a0,0x0
    .word 0xdba50513  # 80000416: addi	a0,a0,-582 # 0x800001cc
    .word 0x00001717  # 8000041a: auipc	a4,0x1
    .word 0x74f73323  # 8000041e: sd	a5,1862(a4) # 0x80001b60
    .word 0xe1bff0ef  # 80000422: jal	0x8000023c
    .word 0x00001517  # 80000426: auipc	a0,0x1
    .word 0x30250513  # 8000042a: addi	a0,a0,770 # 0x80001728
    .half 0x4000  # 8000042e: lw	s0,0(s0)
    .word 0x00001597  # 80000430: auipc	a1,0x1
    .word 0x7385b583  # 80000434: ld	a1,1848(a1) # 0x80001b68
    .word 0x236010ef  # 80000438: jal	0x8000166e
    .word 0x00001497  # 8000043c: auipc	s1,0x1
    .word 0x71c48493  # 80000440: addi	s1,s1,1820 # 0x80001b58
    .word 0x00001597  # 80000444: auipc	a1,0x1
    .word 0x6fc5a583  # 80000448: lw	a1,1788(a1) # 0x80001b40
    .half 0x6090  # 8000044c: ld	a2,0(s1)
    .half 0x2401  # 8000044e: sext.w	s0,s0
    .word 0x00001697  # 80000450: auipc	a3,0x1
    .word 0x7006b683  # 80000454: ld	a3,1792(a3) # 0x80001b50
    .half 0x87a2  # 80000458: mv	a5,s0
    .word 0x00001717  # 8000045a: auipc	a4,0x1
    .word 0x6ee73703  # 8000045e: ld	a4,1774(a4) # 0x80001b48
    .word 0x00001517  # 80000462: auipc	a0,0x1
    .word 0x2ee50513  # 80000466: addi	a0,a0,750 # 0x80001750
    .word 0x204010ef  # 8000046a: jal	0x8000166e
    .word 0x00001797  # 8000046e: auipc	a5,0x1
    .word 0x6d27a783  # 80000472: lw	a5,1746(a5) # 0x80001b40
    .half 0xc789  # 80000476: beqz	a5,0x80000480
    .half 0x6098  # 80000478: ld	a4,0(s1)
    .half 0x47b1  # 8000047a: li	a5,12
    .word 0x04f70663  # 8000047c: beq	a4,a5,0x800004c8
    .word 0x0fa00793  # 80000480: li	a5,250
    .word 0x02f40463  # 80000484: beq	s0,a5,0x800004ac
    .word 0x00001597  # 80000488: auipc	a1,0x1
    .word 0x6b85a583  # 8000048c: lw	a1,1720(a1) # 0x80001b40
    .half 0x6090  # 80000490: ld	a2,0(s1)
    .half 0x86a2  # 80000492: mv	a3,s0
    .word 0x00001517  # 80000494: auipc	a0,0x1
    .word 0x3bc50513  # 80000498: addi	a0,a0,956 # 0x80001850
    .word 0x1d2010ef  # 8000049c: jal	0x8000166e
    .half 0x4509  # 800004a0: li	a0,2
    .half 0x60e2  # 800004a2: ld	ra,24(sp)
    .half 0x6442  # 800004a4: ld	s0,16(sp)
    .half 0x64a2  # 800004a6: ld	s1,8(sp)
    .half 0x6105  # 800004a8: addi	sp,sp,32
    .half 0x8082  # 800004aa: ret
    .word 0x00001517  # 800004ac: auipc	a0,0x1
    .word 0x32c50513  # 800004b0: addi	a0,a0,812 # 0x800017d8
    .word 0x1ba010ef  # 800004b4: jal	0x8000166e
    .word 0x00001517  # 800004b8: auipc	a0,0x1
    .word 0x36050513  # 800004bc: addi	a0,a0,864 # 0x80001818
    .word 0x1ae010ef  # 800004c0: jal	0x8000166e
    .half 0x4505  # 800004c4: li	a0,1
    .half 0xbff1  # 800004c6: j	0x800004a2
    .half 0xfc45  # 800004c8: bnez	s0,0x80000480
    .word 0x00001517  # 800004ca: auipc	a0,0x1
    .word 0x2d650513  # 800004ce: addi	a0,a0,726 # 0x800017a0
    .word 0x19c010ef  # 800004d2: jal	0x8000166e
    .half 0x4501  # 800004d6: li	a0,0
    .half 0xb7e9  # 800004d8: j	0x800004a2
    .half 0xa081  # 800004da: j	0x8000051a
    .half 0x1141  # 800004dc: addi	sp,sp,-16
    .half 0xe406  # 800004de: sd	ra,8(sp)
    .half 0x85aa  # 800004e0: mv	a1,a0
    .half 0x852a  # 800004e2: mv	a0,a0
    .word 0x0005006b  # 800004e4: .insn	4, 0x0005006b
    .word 0x00001517  # 800004e8: auipc	a0,0x1
    .word 0x39850513  # 800004ec: addi	a0,a0,920 # 0x80001880
    .word 0x17e010ef  # 800004f0: jal	0x8000166e
    .half 0xa001  # 800004f4: j	0x800004f4
    .half 0x1141  # 800004f6: addi	sp,sp,-16
    .half 0xe406  # 800004f8: sd	ra,8(sp)
    .word 0x014000ef  # 800004fa: jal	0x8000050e
    .word 0x00001517  # 800004fe: auipc	a0,0x1
    .word 0x3b750513  # 80000502: addi	a0,a0,951 # 0x800018b5
    .word 0xe01ff0ef  # 80000506: jal	0x80000306
    .word 0xfd3ff0ef  # 8000050a: jal	0x800004dc
    .word 0x406007b7  # 8000050e: lui	a5,0x40600
    .half 0x470d  # 80000512: li	a4,3
    .word 0x00e78623  # 80000514: sb	a4,12(a5) # 0x4060000c
    .half 0x8082  # 80000518: ret
    .half 0x47a9  # 8000051a: li	a5,10
    .word 0x00f50e63  # 8000051c: beq	a0,a5,0x80000538
    .word 0x40600737  # 80000520: lui	a4,0x40600
    .half 0x0721  # 80000524: addi	a4,a4,8 # 0x40600008
    .word 0x00074783  # 80000526: lbu	a5,0(a4)
    .half 0x8ba1  # 8000052a: andi	a5,a5,8
    .half 0xffed  # 8000052c: bnez	a5,0x80000526
    .word 0x406007b7  # 8000052e: lui	a5,0x40600
    .word 0x00a78223  # 80000532: sb	a0,4(a5) # 0x40600004
    .half 0x8082  # 80000536: ret
    .word 0x40600737  # 80000538: lui	a4,0x40600
    .half 0x0721  # 8000053c: addi	a4,a4,8 # 0x40600008
    .word 0x00074783  # 8000053e: lbu	a5,0(a4)
    .half 0x8ba1  # 80000542: andi	a5,a5,8
    .half 0xffed  # 80000544: bnez	a5,0x8000053e
    .word 0x406007b7  # 80000546: lui	a5,0x40600
    .half 0x4735  # 8000054a: li	a4,13
    .word 0x00e78223  # 8000054c: sb	a4,4(a5) # 0x40600004
    .half 0xbfc1  # 80000550: j	0x80000520
    .half 0x8082  # 80000552: ret
    .half 0x711d  # 80000554: addi	sp,sp,-96
    .half 0xe8a2  # 80000556: sd	s0,80(sp)
    .half 0xfc4e  # 80000558: sd	s3,56(sp)
    .half 0xf852  # 8000055a: sd	s4,48(sp)
    .half 0xf456  # 8000055c: sd	s5,40(sp)
    .half 0xf05a  # 8000055e: sd	s6,32(sp)
    .half 0xec5e  # 80000560: sd	s7,24(sp)
    .half 0xe862  # 80000562: sd	s8,16(sp)
    .half 0xe466  # 80000564: sd	s9,8(sp)
    .half 0xec86  # 80000566: sd	ra,88(sp)
    .half 0x8cc6  # 80000568: mv	s9,a7
    .half 0xe4a6  # 8000056a: sd	s1,72(sp)
    .half 0xe0ca  # 8000056c: sd	s2,64(sp)
    .word 0x0038f893  # 8000056e: andi	a7,a7,3
    .half 0x89aa  # 80000572: mv	s3,a0
    .half 0x8a2e  # 80000574: mv	s4,a1
    .half 0x8b32  # 80000576: mv	s6,a2
    .half 0x8ab6  # 80000578: mv	s5,a3
    .half 0x8bba  # 8000057a: mv	s7,a4
    .half 0x843e  # 8000057c: mv	s0,a5
    .half 0x8c42  # 8000057e: mv	s8,a6
    .word 0x08089363  # 80000580: bnez	a7,0x80000606
    .word 0x080807bb  # 80000584: .insn	4, 0x080807bb
    .word 0x40878933  # 80000588: sub	s2,a5,s0
    .half 0x9932  # 8000058c: add	s2,s2,a2
    .half 0x84b2  # 8000058e: mv	s1,a2
    .word 0x06f47f63  # 80000590: bgeu	s0,a5,0x8000060e
    .half 0x8626  # 80000594: mv	a2,s1
    .half 0x86d6  # 80000596: mv	a3,s5
    .half 0x0485  # 80000598: addi	s1,s1,1
    .half 0x85d2  # 8000059a: mv	a1,s4
    .word 0x02000513  # 8000059c: li	a0,32
    .half 0x9982  # 800005a0: jalr	s3
    .word 0xff2499e3  # 800005a2: bne	s1,s2,0x80000594
    .half 0xc031  # 800005a6: beqz	s0,0x800005ea
    .half 0x9922  # 800005a8: add	s2,s2,s0
    .word 0x40890633  # 800005aa: sub	a2,s2,s0
    .half 0x147d  # 800005ae: addi	s0,s0,-1
    .word 0x008b87b3  # 800005b0: add	a5,s7,s0
    .word 0x0007c503  # 800005b4: lbu	a0,0(a5)
    .half 0x86d6  # 800005b8: mv	a3,s5
    .half 0x85d2  # 800005ba: mv	a1,s4
    .half 0x84ca  # 800005bc: mv	s1,s2
    .half 0x9982  # 800005be: jalr	s3
    .half 0xf46d  # 800005c0: bnez	s0,0x800005aa
    .word 0x002cfc93  # 800005c2: andi	s9,s9,2
    .word 0x020c8263  # 800005c6: beqz	s9,0x800005ea
    .word 0x41648b33  # 800005ca: sub	s6,s1,s6
    .word 0x080c0c3b  # 800005ce: .insn	4, 0x080c0c3b
    .word 0x018b7c63  # 800005d2: bgeu	s6,s8,0x800005ea
    .half 0x8626  # 800005d6: mv	a2,s1
    .half 0x86d6  # 800005d8: mv	a3,s5
    .half 0x85d2  # 800005da: mv	a1,s4
    .word 0x02000513  # 800005dc: li	a0,32
    .half 0x0b05  # 800005e0: addi	s6,s6,1
    .half 0x0485  # 800005e2: addi	s1,s1,1
    .half 0x9982  # 800005e4: jalr	s3
    .word 0xff8b68e3  # 800005e6: bltu	s6,s8,0x800005d6
    .half 0x60e6  # 800005ea: ld	ra,88(sp)
    .half 0x6446  # 800005ec: ld	s0,80(sp)
    .half 0x6906  # 800005ee: ld	s2,64(sp)
    .half 0x79e2  # 800005f0: ld	s3,56(sp)
    .half 0x7a42  # 800005f2: ld	s4,48(sp)
    .half 0x7aa2  # 800005f4: ld	s5,40(sp)
    .half 0x7b02  # 800005f6: ld	s6,32(sp)
    .half 0x6be2  # 800005f8: ld	s7,24(sp)
    .half 0x6c42  # 800005fa: ld	s8,16(sp)
    .half 0x6ca2  # 800005fc: ld	s9,8(sp)
    .half 0x8526  # 800005fe: mv	a0,s1
    .half 0x64a6  # 80000600: ld	s1,72(sp)
    .half 0x6125  # 80000602: addi	sp,sp,96
    .half 0x8082  # 80000604: ret
    .half 0x8932  # 80000606: mv	s2,a2
    .half 0x84b2  # 80000608: mv	s1,a2
    .half 0xffd9  # 8000060a: bnez	a5,0x800005a8
    .half 0xbf5d  # 8000060c: j	0x800005c2
    .half 0x8932  # 8000060e: mv	s2,a2
    .half 0xfc41  # 80000610: bnez	s0,0x800005a8
    .half 0xbfe1  # 80000612: j	0x800005ea
    .half 0x715d  # 80000614: addi	sp,sp,-80
    .half 0xe0a2  # 80000616: sd	s0,64(sp)
    .half 0x4466  # 80000618: lw	s0,88(sp)
    .half 0xfc26  # 8000061a: sd	s1,56(sp)
    .half 0xf84a  # 8000061c: sd	s2,48(sp)
    .half 0xf44e  # 8000061e: sd	s3,40(sp)
    .half 0xe486  # 80000620: sd	ra,72(sp)
    .half 0x8ec2  # 80000622: mv	t4,a6
    .half 0x8e3a  # 80000624: mv	t3,a4
    .half 0x4846  # 80000626: lw	a6,80(sp)
    .half 0x84be  # 80000628: mv	s1,a5
    .word 0x40047993  # 8000062a: andi	s3,s0,1024
    .word 0x01047913  # 8000062e: andi	s2,s0,16
    .half 0xe711  # 80000632: bnez	a4,0x8000063e
    .half 0x8922  # 80000634: mv	s2,s0
    .half 0x983d  # 80000636: andi	s0,s0,-17
    .word 0x08099e63  # 80000638: bnez	s3,0x800006d4
    .half 0x4901  # 8000063c: li	s2,0
    .word 0x06100293  # 8000063e: li	t0,97
    .word 0x48545793  # 80000642: .insn	4, 0x48545793
    .word 0x10079363  # 80000646: bnez	a5,0x8000074c
    .half 0x4781  # 8000064a: li	a5,0
    .half 0x870a  # 8000064c: mv	a4,sp
    .half 0x43a5  # 8000064e: li	t2,9
    .half 0x32d9  # 80000650: addiw	t0,t0,-10
    .word 0x02000093  # 80000652: li	ra,32
    .half 0xa021  # 80000656: j	0x8000065e
    .word 0x02178a63  # 80000658: beq	a5,ra,0x8000068c
    .half 0x8e1a  # 8000065c: mv	t3,t1
    .word 0x03de7f33  # 8000065e: remu	t5,t3,t4
    .word 0x0fff7313  # 80000662: zext.b	t1,t5
    .word 0x03030f9b  # 80000666: addiw	t6,t1,48
    .word 0x0062833b  # 8000066a: addw	t1,t0,t1
    .word 0x0ff37313  # 8000066e: zext.b	t1,t1
    .word 0x01e3e463  # 80000672: bltu	t2,t5,0x8000067a
    .word 0x0ffff313  # 80000676: zext.b	t1,t6
    .half 0x0785  # 8000067a: addi	a5,a5,1
    .word 0x00f70f33  # 8000067c: add	t5,a4,a5
    .word 0xfe6f0fa3  # 80000680: sb	t1,-1(t5)
    .word 0x03de5333  # 80000684: divu	t1,t3,t4
    .word 0xfdde78e3  # 80000688: bgeu	t3,t4,0x80000658
    .word 0x00247313  # 8000068c: andi	t1,s0,2
    .word 0x04030b63  # 80000690: beqz	t1,0x800006e6
    .word 0x0e090a63  # 80000694: beqz	s2,0x80000788
    .word 0x0c099563  # 80000698: bnez	s3,0x80000762
    .half 0xebdd  # 8000069c: bnez	a5,0x80000752
    .half 0x47c1  # 8000069e: li	a5,16
    .word 0x20fe8963  # 800006a0: beq	t4,a5,0x800008b2
    .half 0x4789  # 800006a4: li	a5,2
    .word 0x26fe8263  # 800006a6: beq	t4,a5,0x8000090a
    .word 0x03000793  # 800006aa: li	a5,48
    .word 0x00f10023  # 800006ae: sb	a5,0(sp)
    .half 0x4785  # 800006b2: li	a5,1
    .word 0x14049a63  # 800006b4: bnez	s1,0x80000808
    .word 0x00447893  # 800006b8: andi	a7,s0,4
    .word 0x1c088d63  # 800006bc: beqz	a7,0x80000896
    .word 0x02078493  # 800006c0: addi	s1,a5,32
    .word 0x002488b3  # 800006c4: add	a7,s1,sp
    .word 0x02b00313  # 800006c8: li	t1,43
    .word 0xfe688023  # 800006cc: sb	t1,-32(a7)
    .half 0x0785  # 800006d0: addi	a5,a5,1
    .half 0xa87d  # 800006d2: j	0x80000790
    .word 0x00297913  # 800006d4: andi	s2,s2,2
    .half 0x4781  # 800006d8: li	a5,0
    .half 0x870a  # 800006da: mv	a4,sp
    .word 0xfc091ce3  # 800006dc: bnez	s2,0x800006b4
    .word 0x40000993  # 800006e0: li	s3,1024
    .half 0x870a  # 800006e4: mv	a4,sp
    .word 0x08088e3b  # 800006e6: .insn	4, 0x08088e3b
    .word 0x0a081d63  # 800006ea: bnez	a6,0x800007a4
    .word 0xfbc7f3e3  # 800006ee: bgeu	a5,t3,0x80000694
    .word 0x02000313  # 800006f2: li	t1,32
    .word 0x00147293  # 800006f6: andi	t0,s0,1
    .word 0x20678b63  # 800006fa: beq	a5,t1,0x80000910
    .word 0x03000f13  # 800006fe: li	t5,48
    .word 0x02000f93  # 80000702: li	t6,32
    .half 0xa019  # 80000706: j	0x8000070c
    .word 0x0ff78463  # 80000708: beq	a5,t6,0x800007f0
    .half 0x0785  # 8000070c: addi	a5,a5,1
    .word 0x00f70333  # 8000070e: add	t1,a4,a5
    .word 0xffe30fa3  # 80000712: sb	t5,-1(t1)
    .word 0xffc7e9e3  # 80000716: bltu	a5,t3,0x80000708
    .word 0xf6028de3  # 8000071a: beqz	t0,0x80000694
    .word 0x08080e3b  # 8000071e: .insn	4, 0x08080e3b
    .word 0xf7c7f9e3  # 80000722: bgeu	a5,t3,0x80000694
    .word 0x02000313  # 80000726: li	t1,32
    .word 0x03000f13  # 8000072a: li	t5,48
    .word 0x02000f93  # 8000072e: li	t6,32
    .word 0x00679563  # 80000732: bne	a5,t1,0x8000073c
    .half 0xa40d  # 80000736: j	0x80000958
    .word 0x13f78f63  # 80000738: beq	a5,t6,0x80000876
    .half 0x0785  # 8000073c: addi	a5,a5,1
    .word 0x00f70333  # 8000073e: add	t1,a4,a5
    .word 0xffe30fa3  # 80000742: sb	t5,-1(t1)
    .word 0xffc799e3  # 80000746: bne	a5,t3,0x80000738
    .half 0xb7a9  # 8000074a: j	0x80000694
    .word 0x04100293  # 8000074c: li	t0,65
    .half 0xbded  # 80000750: j	0x8000064a
    .word 0x080888bb  # 80000752: .insn	4, 0x080888bb
    .word 0x10f88b63  # 80000756: beq	a7,a5,0x8000086c
    .word 0x080808bb  # 8000075a: .insn	4, 0x080808bb
    .word 0x10f88763  # 8000075e: beq	a7,a5,0x8000086c
    .half 0x48c1  # 80000762: li	a7,16
    .word 0x111e8e63  # 80000764: beq	t4,a7,0x80000880
    .half 0x4889  # 80000768: li	a7,2
    .word 0x0f1e8263  # 8000076a: beq	t4,a7,0x8000084e
    .word 0x02000893  # 8000076e: li	a7,32
    .word 0x01178f63  # 80000772: beq	a5,a7,0x80000790
    .half 0x88be  # 80000776: mv	a7,a5
    .half 0x0785  # 80000778: addi	a5,a5,1
    .word 0x02088893  # 8000077a: addi	a7,a7,32
    .half 0x988a  # 8000077e: add	a7,a7,sp
    .word 0x03000313  # 80000780: li	t1,48
    .word 0xfe688023  # 80000784: sb	t1,-32(a7)
    .word 0x02000893  # 80000788: li	a7,32
    .word 0xf31794e3  # 8000078c: bne	a5,a7,0x800006b4
    .half 0x88a2  # 80000790: mv	a7,s0
    .word 0xdc3ff0ef  # 80000792: jal	0x80000554
    .half 0x60a6  # 80000796: ld	ra,72(sp)
    .half 0x6406  # 80000798: ld	s0,64(sp)
    .half 0x74e2  # 8000079a: ld	s1,56(sp)
    .half 0x7942  # 8000079c: ld	s2,48(sp)
    .half 0x79a2  # 8000079e: ld	s3,40(sp)
    .half 0x6161  # 800007a0: addi	sp,sp,80
    .half 0x8082  # 800007a2: ret
    .word 0x00147293  # 800007a4: andi	t0,s0,1
    .half 0x8322  # 800007a8: mv	t1,s0
    .word 0x06028963  # 800007aa: beqz	t0,0x8000081c
    .half 0xeccd  # 800007ae: bnez	s1,0x80000868
    .word 0x00c37313  # 800007b0: andi	t1,t1,12
    .word 0x0a031a63  # 800007b4: bnez	t1,0x80000868
    .word 0xf7c7f3e3  # 800007b8: bgeu	a5,t3,0x8000071e
    .word 0x02000313  # 800007bc: li	t1,32
    .word 0xf2679fe3  # 800007c0: bne	a5,t1,0x800006fe
    .word 0x0307ea63  # 800007c4: bltu	a5,a6,0x800007f8
    .word 0x02000793  # 800007c8: li	a5,32
    .word 0xfc0902e3  # 800007cc: beqz	s2,0x80000790
    .word 0x18099c63  # 800007d0: bnez	s3,0x80000968
    .word 0x00f88463  # 800007d4: beq	a7,a5,0x800007dc
    .word 0xf8f815e3  # 800007d8: bne	a6,a5,0x80000762
    .half 0x48fd  # 800007dc: li	a7,31
    .half 0x4341  # 800007de: li	t1,16
    .word 0x126e8b63  # 800007e0: beq	t4,t1,0x80000916
    .half 0x4789  # 800007e4: li	a5,2
    .word 0x14fe8763  # 800007e6: beq	t4,a5,0x80000934
    .word 0x00188793  # 800007ea: addi	a5,a7,1
    .half 0xb771  # 800007ee: j	0x8000077a
    .word 0x08028363  # 800007f0: beqz	t0,0x80000876
    .word 0x0907f163  # 800007f4: bgeu	a5,a6,0x80000876
    .word 0xf8090ce3  # 800007f8: beqz	s2,0x80000790
    .word 0x14099363  # 800007fc: bnez	s3,0x80000942
    .word 0xf6f891e3  # 80000800: bne	a7,a5,0x80000762
    .half 0x48fd  # 80000804: li	a7,31
    .half 0xbfe1  # 80000806: j	0x800007de
    .word 0x02078493  # 80000808: addi	s1,a5,32
    .word 0x002488b3  # 8000080c: add	a7,s1,sp
    .word 0x02d00313  # 80000810: li	t1,45
    .word 0xfe688023  # 80000814: sb	t1,-32(a7)
    .half 0x0785  # 80000818: addi	a5,a5,1
    .half 0xbf9d  # 8000081a: j	0x80000790
    .word 0xe7c7fce3  # 8000081c: bgeu	a5,t3,0x80000694
    .word 0x02000313  # 80000820: li	t1,32
    .word 0xec679de3  # 80000824: bne	a5,t1,0x800006fe
    .word 0x06090463  # 80000828: beqz	s2,0x80000890
    .word 0x06099263  # 8000082c: bnez	s3,0x80000890
    .word 0x02000793  # 80000830: li	a5,32
    .word 0x14fe0163  # 80000834: beq	t3,a5,0x80000976
    .word 0x12f80f63  # 80000838: beq	a6,a5,0x80000976
    .half 0x47c1  # 8000083c: li	a5,16
    .word 0x04fe8963  # 8000083e: beq	t4,a5,0x80000890
    .half 0x4789  # 80000842: li	a5,2
    .word 0x04fe8663  # 80000844: beq	t4,a5,0x80000890
    .word 0x02000793  # 80000848: li	a5,32
    .half 0xb70d  # 8000084c: j	0x8000076e
    .word 0x02000893  # 8000084e: li	a7,32
    .word 0xf3178fe3  # 80000852: beq	a5,a7,0x80000790
    .word 0x02078893  # 80000856: addi	a7,a5,32
    .half 0x988a  # 8000085a: add	a7,a7,sp
    .word 0x06200313  # 8000085c: li	t1,98
    .word 0xfe688023  # 80000860: sb	t1,-32(a7)
    .half 0x0785  # 80000864: addi	a5,a5,1
    .half 0xb721  # 80000866: j	0x8000076e
    .half 0x387d  # 80000868: addiw	a6,a6,-1
    .half 0xb7b9  # 8000086a: j	0x800007b8
    .word 0xfff78893  # 8000086c: addi	a7,a5,-1
    .word 0xe20887e3  # 80000870: beqz	a7,0x8000069e
    .half 0xb7ad  # 80000874: j	0x800007de
    .word 0x02000793  # 80000876: li	a5,32
    .word 0xe0091fe3  # 8000087a: bnez	s2,0x80000698
    .half 0xbf09  # 8000087e: j	0x80000790
    .word 0x02047893  # 80000880: andi	a7,s0,32
    .word 0x04089663  # 80000884: bnez	a7,0x800008d0
    .word 0x02000893  # 80000888: li	a7,32
    .word 0x07179663  # 8000088c: bne	a5,a7,0x800008f8
    .word 0x02000793  # 80000890: li	a5,32
    .half 0xbdf5  # 80000894: j	0x80000790
    .word 0x00847893  # 80000896: andi	a7,s0,8
    .word 0xee088be3  # 8000089a: beqz	a7,0x80000790
    .word 0x02078493  # 8000089e: addi	s1,a5,32
    .word 0x002488b3  # 800008a2: add	a7,s1,sp
    .word 0x02000313  # 800008a6: li	t1,32
    .word 0xfe688023  # 800008aa: sb	t1,-32(a7)
    .half 0x0785  # 800008ae: addi	a5,a5,1
    .half 0xb5c5  # 800008b0: j	0x80000790
    .word 0x02047793  # 800008b2: andi	a5,s0,32
    .half 0xeb95  # 800008b6: bnez	a5,0x800008ea
    .word 0x07800793  # 800008b8: li	a5,120
    .word 0x00f10023  # 800008bc: sb	a5,0(sp)
    .word 0x03000793  # 800008c0: li	a5,48
    .word 0x00f100a3  # 800008c4: sb	a5,1(sp)
    .half 0x4789  # 800008c8: li	a5,2
    .word 0xde0487e3  # 800008ca: beqz	s1,0x800006b8
    .half 0xbf2d  # 800008ce: j	0x80000808
    .word 0x02000893  # 800008d0: li	a7,32
    .word 0xfb178ee3  # 800008d4: beq	a5,a7,0x80000890
    .word 0x02078893  # 800008d8: addi	a7,a5,32
    .half 0x988a  # 800008dc: add	a7,a7,sp
    .word 0x05800313  # 800008de: li	t1,88
    .word 0xfe688023  # 800008e2: sb	t1,-32(a7)
    .half 0x0785  # 800008e6: addi	a5,a5,1
    .half 0xb559  # 800008e8: j	0x8000076e
    .half 0x678d  # 800008ea: lui	a5,0x3
    .word 0x05878793  # 800008ec: addi	a5,a5,88 # 0x3058
    .word 0x00f11023  # 800008f0: sh	a5,0(sp)
    .half 0x4789  # 800008f4: li	a5,2
    .half 0xbfd1  # 800008f6: j	0x800008ca
    .word 0x02078893  # 800008f8: addi	a7,a5,32
    .half 0x988a  # 800008fc: add	a7,a7,sp
    .word 0x07800313  # 800008fe: li	t1,120
    .word 0xfe688023  # 80000902: sb	t1,-32(a7)
    .half 0x0785  # 80000906: addi	a5,a5,1
    .half 0xb59d  # 80000908: j	0x8000076e
    .word 0x06200793  # 8000090a: li	a5,98
    .half 0xb77d  # 8000090e: j	0x800008bc
    .word 0xea029ce3  # 80000910: bnez	t0,0x800007c8
    .half 0xbf11  # 80000914: j	0x80000828
    .word 0xffe78893  # 80000916: addi	a7,a5,-2
    .word 0x02088893  # 8000091a: addi	a7,a7,32
    .word 0x02047313  # 8000091e: andi	t1,s0,32
    .half 0x988a  # 80000922: add	a7,a7,sp
    .half 0x17fd  # 80000924: addi	a5,a5,-1
    .word 0x00031963  # 80000926: bnez	t1,0x80000938
    .word 0x07800313  # 8000092a: li	t1,120
    .word 0xfe688023  # 8000092e: sb	t1,-32(a7)
    .half 0xb591  # 80000932: j	0x80000776
    .half 0x87c6  # 80000934: mv	a5,a7
    .half 0xb705  # 80000936: j	0x80000856
    .word 0x05800313  # 80000938: li	t1,88
    .word 0xfe688023  # 8000093c: sb	t1,-32(a7)
    .half 0xbd1d  # 80000940: j	0x80000776
    .half 0x47c1  # 80000942: li	a5,16
    .word 0xf4fe86e3  # 80000944: beq	t4,a5,0x80000890
    .half 0x4889  # 80000948: li	a7,2
    .word 0x02000793  # 8000094a: li	a5,32
    .word 0xe51e81e3  # 8000094e: beq	t4,a7,0x80000790
    .word 0x02000793  # 80000952: li	a5,32
    .half 0xbd2d  # 80000956: j	0x80000790
    .word 0xe2090ce3  # 80000958: beqz	s2,0x80000790
    .word 0xfe0993e3  # 8000095c: bnez	s3,0x80000942
    .word 0xe6f88ee3  # 80000960: beq	a7,a5,0x800007dc
    .word 0xe6f80ce3  # 80000964: beq	a6,a5,0x800007dc
    .half 0x48c1  # 80000968: li	a7,16
    .word 0xf31e83e3  # 8000096a: beq	t4,a7,0x80000890
    .half 0x4889  # 8000096e: li	a7,2
    .word 0xdf1e9fe3  # 80000970: bne	t4,a7,0x8000076e
    .half 0xbd31  # 80000974: j	0x80000790
    .word 0x02000793  # 80000976: li	a5,32
    .half 0x48fd  # 8000097a: li	a7,31
    .half 0xb58d  # 8000097c: j	0x800007de
    .word 0xa2a528d3  # 8000097e: feq.d	a7,fa0,fa0
    .half 0x7159  # 80000982: addi	sp,sp,-112
    .half 0xf0a2  # 80000984: sd	s0,96(sp)
    .half 0xe8ca  # 80000986: sd	s2,80(sp)
    .half 0xe4ce  # 80000988: sd	s3,72(sp)
    .half 0xe0d2  # 8000098a: sd	s4,64(sp)
    .half 0xfc56  # 8000098c: sd	s5,56(sp)
    .half 0xf85a  # 8000098e: sd	s6,48(sp)
    .half 0xf486  # 80000990: sd	ra,104(sp)
    .half 0x8a2a  # 80000992: mv	s4,a0
    .half 0x8aae  # 80000994: mv	s5,a1
    .half 0x8932  # 80000996: mv	s2,a2
    .half 0x8b36  # 80000998: mv	s6,a3
    .half 0x89be  # 8000099a: mv	s3,a5
    .half 0x8442  # 8000099c: mv	s0,a6
    .word 0x26088f63  # 8000099e: beqz	a7,0x80000c1c
    .word 0x00001797  # 800009a2: auipc	a5,0x1
    .word 0x1067b787  # 800009a6: fld	fa5,262(a5) # 0x80001aa8
    .word 0xa2a797d3  # 800009aa: flt.d	a5,fa5,fa0
    .word 0x26079763  # 800009ae: bnez	a5,0x80000c1c
    .word 0x00001797  # 800009b2: auipc	a5,0x1
    .word 0x0fe7b787  # 800009b6: fld	fa5,254(a5) # 0x80001ab0
    .word 0xa2f517d3  # 800009ba: flt.d	a5,fa0,fa5
    .word 0x24079f63  # 800009be: bnez	a5,0x80000c1c
    .word 0xf20007d3  # 800009c2: fmv.d.x	fa5,zero
    .half 0xeca6  # 800009c6: sd	s1,88(sp)
    .half 0xf45e  # 800009c8: sd	s7,40(sp)
    .word 0xa2f517d3  # 800009ca: flt.d	a5,fa0,fa5
    .half 0xf062  # 800009ce: sd	s8,32(sp)
    .half 0xec66  # 800009d0: sd	s9,24(sp)
    .word 0xe20506d3  # 800009d2: fmv.x.d	a3,fa0
    .half 0xc789  # 800009d6: beqz	a5,0x800009e0
    .word 0x22a517d3  # 800009d8: fneg.d	fa5,fa0
    .word 0xe20786d3  # 800009dc: fmv.x.d	a3,fa5
    .word 0x40047593  # 800009e0: andi	a1,s0,1024
    .half 0xe191  # 800009e4: bnez	a1,0x800009e8
    .half 0x4719  # 800009e6: li	a4,6
    .word 0x0346d793  # 800009e8: srli	a5,a3,0x34
    .word 0x7ff7f793  # 800009ec: andi	a5,a5,2047
    .word 0xc017879b  # 800009f0: addiw	a5,a5,-1023
    .word 0xd2078653  # 800009f4: fcvt.d.w	fa2,a5
    .word 0x3ff00613  # 800009f8: li	a2,1023
    .word 0x00c69793  # 800009fc: slli	a5,a3,0xc
    .half 0x1652  # 80000a00: slli	a2,a2,0x34
    .half 0x83b1  # 80000a02: srli	a5,a5,0xc
    .half 0x8fd1  # 80000a04: or	a5,a5,a2
    .word 0x00001517  # 80000a06: auipc	a0,0x1
    .word 0x0b253687  # 80000a0a: fld	fa3,178(a0) # 0x80001ab8
    .word 0x00001517  # 80000a0e: auipc	a0,0x1
    .word 0x0b253707  # 80000a12: fld	fa4,178(a0) # 0x80001ac0
    .word 0x72d67643  # 80000a16: fmadd.d	fa2,fa2,fa3,fa4
    .word 0xf2078753  # 80000a1a: fmv.d.x	fa4,a5
    .word 0x00001617  # 80000a1e: auipc	a2,0x1
    .word 0x0aa63787  # 80000a22: fld	fa5,170(a2) # 0x80001ac8
    .word 0x00001797  # 80000a26: auipc	a5,0x1
    .word 0x0aa7b587  # 80000a2a: fld	fa1,170(a5) # 0x80001ad0
    .word 0x0af777d3  # 80000a2e: fsub.d	fa5,fa4,fa5
    .word 0x00001797  # 80000a32: auipc	a5,0x1
    .word 0x0a67b687  # 80000a36: fld	fa3,166(a5) # 0x80001ad8
    .word 0x00001797  # 80000a3a: auipc	a5,0x1
    .word 0x0a67b207  # 80000a3e: fld	ft4,166(a5) # 0x80001ae0
    .word 0x00001797  # 80000a42: auipc	a5,0x1
    .word 0x0a67b187  # 80000a46: fld	ft3,166(a5) # 0x80001ae8
    .word 0x00001797  # 80000a4a: auipc	a5,0x1
    .word 0x0a67b107  # 80000a4e: fld	ft2,166(a5) # 0x80001af0
    .word 0x00001797  # 80000a52: auipc	a5,0x1
    .word 0x0a67b707  # 80000a56: fld	fa4,166(a5) # 0x80001af8
    .word 0x00001797  # 80000a5a: auipc	a5,0x1
    .word 0x0ae7b087  # 80000a5e: fld	ft1,174(a5) # 0x80001b08
    .word 0x62b7f7c3  # 80000a62: fmadd.d	fa5,fa5,fa1,fa2
    .word 0x00001797  # 80000a66: auipc	a5,0x1
    .word 0x0b27b007  # 80000a6a: fld	ft0,178(a5) # 0x80001b18
    .word 0x00001797  # 80000a6e: auipc	a5,0x1
    .word 0x0927b587  # 80000a72: fld	fa1,146(a5) # 0x80001b00
    .word 0x00001797  # 80000a76: auipc	a5,0x1
    .word 0x09a7b607  # 80000a7a: fld	fa2,154(a5) # 0x80001b10
    .word 0xc2079653  # 80000a7e: fcvt.w.d	a2,fa5,rtz
    .word 0xd20607d3  # 80000a82: fcvt.d.w	fa5,a2
    .word 0x00060c9b  # 80000a86: sext.w	s9,a2
    .word 0x22d7f6c3  # 80000a8a: fmadd.d	fa3,fa5,fa3,ft4
    .word 0xc20697d3  # 80000a8e: fcvt.w.d	a5,fa3,rtz
    .word 0xd20786d3  # 80000a92: fcvt.d.w	fa3,a5
    .word 0x3ff7879b  # 80000a96: addiw	a5,a5,1023
    .half 0x17d2  # 80000a9a: slli	a5,a5,0x34
    .word 0x1236f6d3  # 80000a9c: fmul.d	fa3,fa3,ft3
    .word 0x6a27f7c7  # 80000aa0: fmsub.d	fa5,fa5,ft2,fa3
    .word 0x12f7f6d3  # 80000aa4: fmul.d	fa3,fa5,fa5
    .word 0x0af67653  # 80000aa8: fsub.d	fa2,fa2,fa5
    .word 0x02f7f7d3  # 80000aac: fadd.d	fa5,fa5,fa5
    .word 0x1ae6f753  # 80000ab0: fdiv.d	fa4,fa3,fa4
    .word 0x02b77753  # 80000ab4: fadd.d	fa4,fa4,fa1
    .word 0x1ae6f753  # 80000ab8: fdiv.d	fa4,fa3,fa4
    .word 0x02177753  # 80000abc: fadd.d	fa4,fa4,ft1
    .word 0x1ae6f6d3  # 80000ac0: fdiv.d	fa3,fa3,fa4
    .word 0xf2078753  # 80000ac4: fmv.d.x	fa4,a5
    .word 0x02c6f6d3  # 80000ac8: fadd.d	fa3,fa3,fa2
    .word 0x1ad7f7d3  # 80000acc: fdiv.d	fa5,fa5,fa3
    .word 0x0207f7d3  # 80000ad0: fadd.d	fa5,fa5,ft0
    .word 0x12e7f7d3  # 80000ad4: fmul.d	fa5,fa5,fa4
    .word 0xf2068753  # 80000ad8: fmv.d.x	fa4,a3
    .word 0xa2f717d3  # 80000adc: flt.d	a5,fa4,fa5
    .word 0xe20788d3  # 80000ae0: fmv.x.d	a7,fa5
    .half 0xc799  # 80000ae4: beqz	a5,0x80000af2
    .word 0x1ab7f7d3  # 80000ae6: fdiv.d	fa5,fa5,fa1
    .word 0xfff60c9b  # 80000aea: addiw	s9,a2,-1
    .word 0xe20788d3  # 80000aee: fmv.x.d	a7,fa5
    .word 0x0c600793  # 80000af2: li	a5,198
    .word 0x063c8c1b  # 80000af6: addiw	s8,s9,99
    .word 0x0187bc33  # 80000afa: sltu	s8,a5,s8
    .word 0x03441793  # 80000afe: slli	a5,s0,0x34
    .half 0x0c11  # 80000b02: addi	s8,s8,4
    .word 0x0407d163  # 80000b04: bgez	a5,0x80000b46
    .word 0xf2068753  # 80000b08: fmv.d.x	fa4,a3
    .word 0x00001797  # 80000b0c: auipc	a5,0x1
    .word 0x0147b787  # 80000b10: fld	fa5,20(a5) # 0x80001b20
    .word 0xa2e787d3  # 80000b14: fle.d	a5,fa5,fa4
    .word 0x12078a63  # 80000b18: beqz	a5,0x80000c4c
    .word 0x00001797  # 80000b1c: auipc	a5,0x1
    .word 0x00c7b787  # 80000b20: fld	fa5,12(a5) # 0x80001b28
    .word 0xa2f717d3  # 80000b24: flt.d	a5,fa4,fa5
    .word 0x12078263  # 80000b28: beqz	a5,0x80000c4c
    .word 0x0007079b  # 80000b2c: sext.w	a5,a4
    .half 0x4701  # 80000b30: li	a4,0
    .word 0x00fcd663  # 80000b32: bge	s9,a5,0x80000b3e
    .word 0x419787bb  # 80000b36: subw	a5,a5,s9
    .word 0xfff7871b  # 80000b3a: addiw	a4,a5,-1
    .word 0x40046413  # 80000b3e: ori	s0,s0,1024
    .half 0x4c01  # 80000b42: li	s8,0
    .half 0x4c81  # 80000b44: li	s9,0
    .half 0x4781  # 80000b46: li	a5,0
    .word 0x013c7463  # 80000b48: bgeu	s8,s3,0x80000b50
    .word 0x418987bb  # 80000b4c: subw	a5,s3,s8
    .word 0x00247b93  # 80000b50: andi	s7,s0,2
    .word 0x000b8763  # 80000b54: beqz	s7,0x80000b62
    .word 0x001c3613  # 80000b58: seqz	a2,s8
    .word 0x40c00633  # 80000b5c: neg	a2,a2
    .half 0x8ff1  # 80000b60: and	a5,a5,a2
    .word 0x0c0c9c63  # 80000b62: bnez	s9,0x80000c3a
    .word 0xf20007d3  # 80000b66: fmv.d.x	fa5,zero
    .word 0xa2f51653  # 80000b6a: flt.d	a2,fa0,fa5
    .half 0xc619  # 80000b6e: beqz	a2,0x80000b7c
    .word 0xf20687d3  # 80000b70: fmv.d.x	fa5,a3
    .word 0x22f797d3  # 80000b74: fneg.d	fa5,fa5
    .word 0xe20786d3  # 80000b78: fmv.x.d	a3,fa5
    .word 0xf2068553  # 80000b7c: fmv.d.x	fa0,a3
    .half 0x864a  # 80000b80: mv	a2,s2
    .half 0x86da  # 80000b82: mv	a3,s6
    .half 0x85d6  # 80000b84: mv	a1,s5
    .half 0x8552  # 80000b86: mv	a0,s4
    .word 0xfff47813  # 80000b88: andi	a6,s0,-1
    .word 0x48b81813  # 80000b8c: .insn	4, 0x48b81813
    .word 0x0c8000ef  # 80000b90: jal	0x80000c58
    .half 0x84aa  # 80000b94: mv	s1,a0
    .word 0x060c0563  # 80000b96: beqz	s8,0x80000c00
    .word 0x02047413  # 80000b9a: andi	s0,s0,32
    .word 0x06500513  # 80000b9e: li	a0,101
    .half 0xc019  # 80000ba2: beqz	s0,0x80000ba8
    .word 0x04500513  # 80000ba4: li	a0,69
    .half 0x8626  # 80000ba8: mv	a2,s1
    .half 0x86da  # 80000baa: mv	a3,s6
    .half 0x85d6  # 80000bac: mv	a1,s5
    .half 0x9a02  # 80000bae: jalr	s4
    .word 0x41fcd71b  # 80000bb0: sraiw	a4,s9,0x1f
    .half 0x0485  # 80000bb4: addi	s1,s1,1
    .word 0x00ecc6b3  # 80000bb6: xor	a3,s9,a4
    .half 0x4795  # 80000bba: li	a5,5
    .half 0x3c7d  # 80000bbc: addiw	s8,s8,-1
    .half 0xe43e  # 80000bbe: sd	a5,8(sp)
    .word 0x40e6873b  # 80000bc0: subw	a4,a3,a4
    .half 0x8626  # 80000bc4: mv	a2,s1
    .half 0xe062  # 80000bc6: sd	s8,0(sp)
    .half 0x4881  # 80000bc8: li	a7,0
    .half 0x4829  # 80000bca: li	a6,10
    .word 0x01fcd79b  # 80000bcc: srliw	a5,s9,0x1f
    .half 0x86da  # 80000bd0: mv	a3,s6
    .half 0x85d6  # 80000bd2: mv	a1,s5
    .half 0x8552  # 80000bd4: mv	a0,s4
    .word 0xa3fff0ef  # 80000bd6: jal	0x80000614
    .half 0x84aa  # 80000bda: mv	s1,a0
    .word 0x020b8263  # 80000bdc: beqz	s7,0x80000c00
    .word 0x41250933  # 80000be0: sub	s2,a0,s2
    .word 0x080989bb  # 80000be4: .insn	4, 0x080989bb
    .word 0x01397c63  # 80000be8: bgeu	s2,s3,0x80000c00
    .half 0x8626  # 80000bec: mv	a2,s1
    .half 0x86da  # 80000bee: mv	a3,s6
    .half 0x85d6  # 80000bf0: mv	a1,s5
    .word 0x02000513  # 80000bf2: li	a0,32
    .half 0x0905  # 80000bf6: addi	s2,s2,1
    .half 0x0485  # 80000bf8: addi	s1,s1,1
    .half 0x9a02  # 80000bfa: jalr	s4
    .word 0xff3968e3  # 80000bfc: bltu	s2,s3,0x80000bec
    .half 0x70a6  # 80000c00: ld	ra,104(sp)
    .half 0x7406  # 80000c02: ld	s0,96(sp)
    .half 0x7ba2  # 80000c04: ld	s7,40(sp)
    .half 0x7c02  # 80000c06: ld	s8,32(sp)
    .half 0x6ce2  # 80000c08: ld	s9,24(sp)
    .half 0x6946  # 80000c0a: ld	s2,80(sp)
    .half 0x69a6  # 80000c0c: ld	s3,72(sp)
    .half 0x6a06  # 80000c0e: ld	s4,64(sp)
    .half 0x7ae2  # 80000c10: ld	s5,56(sp)
    .half 0x7b42  # 80000c12: ld	s6,48(sp)
    .half 0x8526  # 80000c14: mv	a0,s1
    .half 0x64e6  # 80000c16: ld	s1,88(sp)
    .half 0x6165  # 80000c18: addi	sp,sp,112
    .half 0x8082  # 80000c1a: ret
    .half 0x8822  # 80000c1c: mv	a6,s0
    .half 0x7406  # 80000c1e: ld	s0,96(sp)
    .half 0x70a6  # 80000c20: ld	ra,104(sp)
    .half 0x87ce  # 80000c22: mv	a5,s3
    .half 0x86da  # 80000c24: mv	a3,s6
    .half 0x69a6  # 80000c26: ld	s3,72(sp)
    .half 0x7b42  # 80000c28: ld	s6,48(sp)
    .half 0x864a  # 80000c2a: mv	a2,s2
    .half 0x85d6  # 80000c2c: mv	a1,s5
    .half 0x6946  # 80000c2e: ld	s2,80(sp)
    .half 0x7ae2  # 80000c30: ld	s5,56(sp)
    .half 0x8552  # 80000c32: mv	a0,s4
    .half 0x6a06  # 80000c34: ld	s4,64(sp)
    .half 0x6165  # 80000c36: addi	sp,sp,112
    .half 0xa005  # 80000c38: j	0x80000c58
    .word 0xf20687d3  # 80000c3a: fmv.d.x	fa5,a3
    .word 0xf2088753  # 80000c3e: fmv.d.x	fa4,a7
    .word 0x1ae7f7d3  # 80000c42: fdiv.d	fa5,fa5,fa4
    .word 0xe20786d3  # 80000c46: fmv.x.d	a3,fa5
    .half 0xbf31  # 80000c4a: j	0x80000b66
    .word 0xee070de3  # 80000c4c: beqz	a4,0x80000b46
    .word 0xee058be3  # 80000c50: beqz	a1,0x80000b46
    .half 0x377d  # 80000c54: addiw	a4,a4,-1
    .half 0xbdc5  # 80000c56: j	0x80000b46
    .word 0xa2a52353  # 80000c58: feq.d	t1,fa0,fa0
    .half 0x88c2  # 80000c5c: mv	a7,a6
    .word 0x18030463  # 80000c5e: beqz	t1,0x80000de6
    .word 0x00001817  # 80000c62: auipc	a6,0x1
    .word 0xe4e83787  # 80000c66: fld	fa5,-434(a6) # 0x80001ab0
    .word 0xa2f51853  # 80000c6a: flt.d	a6,fa0,fa5
    .word 0x1c081063  # 80000c6e: bnez	a6,0x80000e2e
    .half 0x7139  # 80000c72: addi	sp,sp,-64
    .half 0xf426  # 80000c74: sd	s1,40(sp)
    .half 0x84b6  # 80000c76: mv	s1,a3
    .word 0x00001697  # 80000c78: auipc	a3,0x1
    .word 0xe306b787  # 80000c7c: fld	fa5,-464(a3) # 0x80001aa8
    .word 0xa2a796d3  # 80000c80: flt.d	a3,fa5,fa0
    .half 0xf822  # 80000c84: sd	s0,48(sp)
    .half 0xfc06  # 80000c86: sd	ra,56(sp)
    .half 0x82aa  # 80000c88: mv	t0,a0
    .half 0x83ae  # 80000c8a: mv	t2,a1
    .half 0x8432  # 80000c8c: mv	s0,a2
    .word 0x12069863  # 80000c8e: bnez	a3,0x80000dbe
    .word 0x00001697  # 80000c92: auipc	a3,0x1
    .word 0xe9e6b787  # 80000c96: fld	fa5,-354(a3) # 0x80001b30
    .word 0xa2a796d3  # 80000c9a: flt.d	a3,fa5,fa0
    .word 0x16069e63  # 80000c9e: bnez	a3,0x80000e1a
    .word 0x00001697  # 80000ca2: auipc	a3,0x1
    .word 0xe966b707  # 80000ca6: fld	fa4,-362(a3) # 0x80001b38
    .word 0xa2e516d3  # 80000caa: flt.d	a3,fa0,fa4
    .word 0x16069663  # 80000cae: bnez	a3,0x80000e1a
    .word 0xf2000753  # 80000cb2: fmv.d.x	fa4,zero
    .half 0x4501  # 80000cb6: li	a0,0
    .word 0xa2e516d3  # 80000cb8: flt.d	a3,fa0,fa4
    .word 0x14069b63  # 80000cbc: bnez	a3,0x80000e12
    .word 0x4008f693  # 80000cc0: andi	a3,a7,1024
    .word 0x12068963  # 80000cc4: beqz	a3,0x80000df6
    .half 0x46a5  # 80000cc8: li	a3,9
    .word 0x2ae6f763  # 80000cca: bgeu	a3,a4,0x80000f78
    .word 0xff77031b  # 80000cce: addiw	t1,a4,-9
    .half 0x4e01  # 80000cd2: li	t3,0
    .half 0x8f0a  # 80000cd4: mv	t5,sp
    .word 0x03000613  # 80000cd6: li	a2,48
    .word 0x02000693  # 80000cda: li	a3,32
    .word 0x0803033b  # 80000cde: .insn	4, 0x0803033b
    .half 0x0e05  # 80000ce2: addi	t3,t3,1
    .word 0x01cf0eb3  # 80000ce4: add	t4,t5,t3
    .word 0xfece8fa3  # 80000ce8: sb	a2,-1(t4)
    .word 0x41c70fbb  # 80000cec: subw	t6,a4,t3
    .word 0x20de0b63  # 80000cf0: beq	t3,a3,0x80000f06
    .word 0xfe6e17e3  # 80000cf4: bne	t3,t1,0x80000ce2
    .word 0x22f78753  # 80000cf8: fmv.d	fa4,fa5
    .word 0xc20516d3  # 80000cfc: fcvt.w.d	a3,fa0,rtz
    .word 0x00001717  # 80000d00: auipc	a4,0x1
    .word 0xde073687  # 80000d04: fld	fa3,-544(a4) # 0x80001ae0
    .word 0xd20687d3  # 80000d08: fcvt.d.w	fa5,a3
    .word 0x00068e1b  # 80000d0c: sext.w	t3,a3
    .word 0x0af577d3  # 80000d10: fsub.d	fa5,fa0,fa5
    .word 0x12e7f7d3  # 80000d14: fmul.d	fa5,fa5,fa4
    .word 0xc2379753  # 80000d18: fcvt.lu.d	a4,fa5,rtz
    .word 0xd2377653  # 80000d1c: fcvt.d.lu	fa2,a4
    .word 0x0ac7f7d3  # 80000d20: fsub.d	fa5,fa5,fa2
    .word 0xa2f69653  # 80000d24: flt.d	a2,fa3,fa5
    .word 0x1a060063  # 80000d28: beqz	a2,0x80000ec8
    .half 0x0705  # 80000d2c: addi	a4,a4,1
    .word 0xd23777d3  # 80000d2e: fcvt.d.lu	fa5,a4
    .word 0xa2f70653  # 80000d32: fle.d	a2,fa4,fa5
    .half 0xc601  # 80000d36: beqz	a2,0x80000d3e
    .word 0x00168e1b  # 80000d38: addiw	t3,a3,1
    .half 0x4701  # 80000d3c: li	a4,0
    .word 0x140f9463  # 80000d3e: bnez	t6,0x80000e86
    .word 0xd20e07d3  # 80000d42: fcvt.d.w	fa5,t3
    .word 0x0af57553  # 80000d46: fsub.d	fa0,fa0,fa5
    .word 0xa2d51753  # 80000d4a: flt.d	a4,fa0,fa3
    .half 0xe709  # 80000d4e: bnez	a4,0x80000d58
    .word 0x001e7713  # 80000d50: andi	a4,t3,1
    .half 0xc311  # 80000d54: beqz	a4,0x80000d58
    .half 0x2e05  # 80000d56: addiw	t3,t3,1
    .word 0x02000693  # 80000d58: li	a3,32
    .half 0x4729  # 80000d5c: li	a4,10
    .word 0x0ed30063  # 80000d5e: beq	t1,a3,0x80000e3e
    .word 0x02ee6ebb  # 80000d62: remw	t4,t3,a4
    .half 0x0305  # 80000d66: addi	t1,t1,1
    .word 0x006f0833  # 80000d68: add	a6,t5,t1
    .word 0x02ee4e3b  # 80000d6c: divw	t3,t3,a4
    .word 0x030e8e9b  # 80000d70: addiw	t4,t4,48
    .word 0xffd80fa3  # 80000d74: sb	t4,-1(a6)
    .word 0xfe0e13e3  # 80000d78: bnez	t3,0x80000d5e
    .word 0x0038f713  # 80000d7c: andi	a4,a7,3
    .half 0x4685  # 80000d80: li	a3,1
    .word 0x20d70663  # 80000d82: beq	a4,a3,0x80000f8e
    .word 0x02000713  # 80000d86: li	a4,32
    .word 0x00e30c63  # 80000d8a: beq	t1,a4,0x80000da2
    .word 0x18050563  # 80000d8e: beqz	a0,0x80000f18
    .word 0x02030713  # 80000d92: addi	a4,t1,32
    .half 0x970a  # 80000d96: add	a4,a4,sp
    .word 0x02d00693  # 80000d98: li	a3,45
    .word 0xfed70023  # 80000d9c: sb	a3,-32(a4)
    .half 0x0305  # 80000da0: addi	t1,t1,1
    .half 0x883e  # 80000da2: mv	a6,a5
    .half 0x86a6  # 80000da4: mv	a3,s1
    .half 0x8622  # 80000da6: mv	a2,s0
    .half 0x879a  # 80000da8: mv	a5,t1
    .half 0x877a  # 80000daa: mv	a4,t5
    .half 0x859e  # 80000dac: mv	a1,t2
    .half 0x8516  # 80000dae: mv	a0,t0
    .word 0xfa4ff0ef  # 80000db0: jal	0x80000554
    .half 0x70e2  # 80000db4: ld	ra,56(sp)
    .half 0x7442  # 80000db6: ld	s0,48(sp)
    .half 0x74a2  # 80000db8: ld	s1,40(sp)
    .half 0x6121  # 80000dba: addi	sp,sp,64
    .half 0x8082  # 80000dbc: ret
    .word 0x0048f713  # 80000dbe: andi	a4,a7,4
    .half 0xe331  # 80000dc2: bnez	a4,0x80000e06
    .word 0x00001717  # 80000dc4: auipc	a4,0x1
    .word 0xadc70713  # 80000dc8: addi	a4,a4,-1316 # 0x800018a0
    .half 0x468d  # 80000dcc: li	a3,3
    .half 0x8622  # 80000dce: mv	a2,s0
    .half 0x7442  # 80000dd0: ld	s0,48(sp)
    .half 0x70e2  # 80000dd2: ld	ra,56(sp)
    .half 0x883e  # 80000dd4: mv	a6,a5
    .half 0x87b6  # 80000dd6: mv	a5,a3
    .half 0x86a6  # 80000dd8: mv	a3,s1
    .half 0x74a2  # 80000dda: ld	s1,40(sp)
    .half 0x859e  # 80000ddc: mv	a1,t2
    .half 0x8516  # 80000dde: mv	a0,t0
    .half 0x6121  # 80000de0: addi	sp,sp,64
    .word 0xf72ff06f  # 80000de2: j	0x80000554
    .half 0x883e  # 80000de6: mv	a6,a5
    .word 0x00001717  # 80000de8: auipc	a4,0x1
    .word 0xac070713  # 80000dec: addi	a4,a4,-1344 # 0x800018a8
    .half 0x478d  # 80000df0: li	a5,3
    .word 0xf62ff06f  # 80000df2: j	0x80000554
    .word 0x00001717  # 80000df6: auipc	a4,0x1
    .word 0xd3273707  # 80000dfa: fld	fa4,-718(a4) # 0x80001b28
    .half 0x4f99  # 80000dfe: li	t6,6
    .half 0x4301  # 80000e00: li	t1,0
    .half 0x8f0a  # 80000e02: mv	t5,sp
    .half 0xbde5  # 80000e04: j	0x80000cfc
    .word 0x00001717  # 80000e06: auipc	a4,0x1
    .word 0xa9270713  # 80000e0a: addi	a4,a4,-1390 # 0x80001898
    .half 0x4691  # 80000e0e: li	a3,4
    .half 0xbf7d  # 80000e10: j	0x80000dce
    .word 0x0aa77553  # 80000e12: fsub.d	fa0,fa4,fa0
    .half 0x4505  # 80000e16: li	a0,1
    .half 0xb565  # 80000e18: j	0x80000cc0
    .half 0x8622  # 80000e1a: mv	a2,s0
    .half 0x7442  # 80000e1c: ld	s0,48(sp)
    .half 0x70e2  # 80000e1e: ld	ra,56(sp)
    .half 0x86a6  # 80000e20: mv	a3,s1
    .half 0x74a2  # 80000e22: ld	s1,40(sp)
    .half 0x8846  # 80000e24: mv	a6,a7
    .half 0x859e  # 80000e26: mv	a1,t2
    .half 0x8516  # 80000e28: mv	a0,t0
    .half 0x6121  # 80000e2a: addi	sp,sp,64
    .half 0xbe89  # 80000e2c: j	0x8000097e
    .half 0x883e  # 80000e2e: mv	a6,a5
    .word 0x00001717  # 80000e30: auipc	a4,0x1
    .word 0xa8070713  # 80000e34: addi	a4,a4,-1408 # 0x800018b0
    .half 0x4791  # 80000e38: li	a5,4
    .word 0xf1aff06f  # 80000e3a: j	0x80000554
    .word 0x0038f713  # 80000e3e: andi	a4,a7,3
    .half 0x4685  # 80000e42: li	a3,1
    .word 0xf4d71fe3  # 80000e44: bne	a4,a3,0x80000da2
    .half 0xdfa9  # 80000e48: beqz	a5,0x80000da2
    .word 0x12051163  # 80000e4a: bnez	a0,0x80000f6c
    .word 0x00c8f713  # 80000e4e: andi	a4,a7,12
    .word 0x10071d63  # 80000e52: bnez	a4,0x80000f6c
    .word 0x080786bb  # 80000e56: .insn	4, 0x080786bb
    .word 0x0ad37b63  # 80000e5a: bgeu	t1,a3,0x80000f10
    .word 0x02000713  # 80000e5e: li	a4,32
    .word 0x03000613  # 80000e62: li	a2,48
    .word 0x02000593  # 80000e66: li	a1,32
    .word 0x00e30b63  # 80000e6a: beq	t1,a4,0x80000e80
    .half 0x0305  # 80000e6e: addi	t1,t1,1
    .word 0x006f0733  # 80000e70: add	a4,t5,t1
    .word 0xfec70fa3  # 80000e74: sb	a2,-1(a4)
    .word 0xf0d307e3  # 80000e78: beq	t1,a3,0x80000d86
    .word 0xfeb319e3  # 80000e7c: bne	t1,a1,0x80000e6e
    .word 0x02000313  # 80000e80: li	t1,32
    .half 0xbf39  # 80000e84: j	0x80000da2
    .word 0xfe0f809b  # 80000e86: addiw	ra,t6,-32
    .half 0xf04a  # 80000e8a: sd	s2,32(sp)
    .word 0x006080bb  # 80000e8c: addw	ra,ra,t1
    .half 0x46a9  # 80000e90: li	a3,10
    .half 0x4925  # 80000e92: li	s2,9
    .half 0xa005  # 80000e94: j	0x80000eb4
    .word 0x02d77833  # 80000e96: remu	a6,a4,a3
    .word 0xffff859b  # 80000e9a: addiw	a1,t6,-1
    .word 0x0308081b  # 80000e9e: addiw	a6,a6,48
    .word 0xff060fa3  # 80000ea2: sb	a6,-1(a2)
    .word 0x02d75633  # 80000ea6: divu	a2,a4,a3
    .word 0x02e97663  # 80000eaa: bgeu	s2,a4,0x80000ed6
    .half 0x8fae  # 80000eae: mv	t6,a1
    .half 0x8376  # 80000eb0: mv	t1,t4
    .half 0x8732  # 80000eb2: mv	a4,a2
    .word 0x00130e93  # 80000eb4: addi	t4,t1,1
    .word 0x01df0633  # 80000eb8: add	a2,t5,t4
    .word 0xfc1f9de3  # 80000ebc: bne	t6,ra,0x80000e96
    .half 0x7902  # 80000ec0: ld	s2,32(sp)
    .word 0x02000313  # 80000ec2: li	t1,32
    .half 0xbd49  # 80000ec6: j	0x80000d58
    .word 0xa2d796d3  # 80000ec8: flt.d	a3,fa5,fa3
    .word 0xe60699e3  # 80000ecc: bnez	a3,0x80000d3e
    .half 0xeb41  # 80000ed0: bnez	a4,0x80000f60
    .half 0x0705  # 80000ed2: addi	a4,a4,1
    .half 0xb5ad  # 80000ed4: j	0x80000d3e
    .word 0x02000713  # 80000ed6: li	a4,32
    .word 0xfeee83e3  # 80000eda: beq	t4,a4,0x80000ec0
    .half 0x3ff9  # 80000ede: addiw	t6,t6,-2
    .half 0x0309  # 80000ee0: addi	t1,t1,2
    .word 0x03000613  # 80000ee2: li	a2,48
    .word 0x02000693  # 80000ee6: li	a3,32
    .word 0x086f8fbb  # 80000eea: .insn	4, 0x086f8fbb
    .half 0xe581  # 80000eee: bnez	a1,0x80000ef6
    .half 0xa0a1  # 80000ef0: j	0x80000f38
    .word 0x05fe8363  # 80000ef2: beq	t4,t6,0x80000f38
    .half 0x0e85  # 80000ef6: addi	t4,t4,1
    .word 0x01df0733  # 80000ef8: add	a4,t5,t4
    .word 0xfec70fa3  # 80000efc: sb	a2,-1(a4)
    .word 0xfede99e3  # 80000f00: bne	t4,a3,0x80000ef2
    .half 0xbf75  # 80000f04: j	0x80000ec0
    .word 0x22f78753  # 80000f06: fmv.d	fa4,fa5
    .word 0x02000313  # 80000f0a: li	t1,32
    .half 0xb3fd  # 80000f0e: j	0x80000cfc
    .word 0x02000713  # 80000f10: li	a4,32
    .word 0xe8e307e3  # 80000f14: beq	t1,a4,0x80000da2
    .word 0x0048f713  # 80000f18: andi	a4,a7,4
    .half 0xeb0d  # 80000f1c: bnez	a4,0x80000f4e
    .word 0x0088f713  # 80000f1e: andi	a4,a7,8
    .word 0xe80700e3  # 80000f22: beqz	a4,0x80000da2
    .word 0x02030713  # 80000f26: addi	a4,t1,32
    .half 0x970a  # 80000f2a: add	a4,a4,sp
    .word 0x02000693  # 80000f2c: li	a3,32
    .word 0xfed70023  # 80000f30: sb	a3,-32(a4)
    .half 0x0305  # 80000f34: addi	t1,t1,1
    .half 0xb5b5  # 80000f36: j	0x80000da2
    .word 0x020e8713  # 80000f38: addi	a4,t4,32
    .half 0x970a  # 80000f3c: add	a4,a4,sp
    .word 0x02e00693  # 80000f3e: li	a3,46
    .word 0xfed70023  # 80000f42: sb	a3,-32(a4)
    .half 0x7902  # 80000f46: ld	s2,32(sp)
    .word 0x001e8313  # 80000f48: addi	t1,t4,1
    .half 0xb531  # 80000f4c: j	0x80000d58
    .word 0x02030713  # 80000f4e: addi	a4,t1,32
    .half 0x970a  # 80000f52: add	a4,a4,sp
    .word 0x02b00693  # 80000f54: li	a3,43
    .word 0xfed70023  # 80000f58: sb	a3,-32(a4)
    .half 0x0305  # 80000f5c: addi	t1,t1,1
    .half 0xb591  # 80000f5e: j	0x80000da2
    .word 0x00177693  # 80000f60: andi	a3,a4,1
    .word 0xdc068de3  # 80000f64: beqz	a3,0x80000d3e
    .half 0x0705  # 80000f68: addi	a4,a4,1
    .half 0xbbd1  # 80000f6a: j	0x80000d3e
    .half 0x37fd  # 80000f6c: addiw	a5,a5,-1
    .word 0x080786bb  # 80000f6e: .insn	4, 0x080786bb
    .word 0xeed366e3  # 80000f72: bltu	t1,a3,0x80000e5e
    .half 0xbd01  # 80000f76: j	0x80000d86
    .word 0x00001697  # 80000f78: auipc	a3,0x1
    .word 0xae068693  # 80000f7c: addi	a3,a3,-1312 # 0x80001a58
    .word 0x20d766bb  # 80000f80: .insn	4, 0x20d766bb
    .half 0x8fba  # 80000f84: mv	t6,a4
    .half 0x2298  # 80000f86: fld	fa4,0(a3)
    .half 0x4301  # 80000f88: li	t1,0
    .half 0x8f0a  # 80000f8a: mv	t5,sp
    .half 0xbb85  # 80000f8c: j	0x80000cfc
    .word 0xde078ce3  # 80000f8e: beqz	a5,0x80000d86
    .half 0xbd65  # 80000f92: j	0x80000e4a
    .half 0xe111  # 80000f94: bnez	a0,0x80000f98
    .half 0x8082  # 80000f96: ret
    .word 0xd42ff06f  # 80000f98: j	0x800004da
    .half 0x7171  # 80000f9c: addi	sp,sp,-176
    .half 0xe94a  # 80000f9e: sd	s2,144(sp)
    .half 0xe54e  # 80000fa0: sd	s3,136(sp)
    .half 0xe152  # 80000fa2: sd	s4,128(sp)
    .half 0xf0e2  # 80000fa4: sd	s8,96(sp)
    .half 0xece6  # 80000fa6: sd	s9,88(sp)
    .half 0xf506  # 80000fa8: sd	ra,168(sp)
    .half 0xf122  # 80000faa: sd	s0,160(sp)
    .half 0xe4ee  # 80000fac: sd	s11,72(sp)
    .half 0x89ae  # 80000fae: mv	s3,a1
    .half 0x8932  # 80000fb0: mv	s2,a2
    .half 0x8cb6  # 80000fb2: mv	s9,a3
    .half 0x8c3a  # 80000fb4: mv	s8,a4
    .half 0x8a2a  # 80000fb6: mv	s4,a0
    .word 0x38058763  # 80000fb8: beqz	a1,0x80001346
    .word 0x000cc503  # 80000fbc: lbu	a0,0(s9)
    .half 0x4d81  # 80000fc0: li	s11,0
    .word 0x38050b63  # 80000fc2: beqz	a0,0x80001358
    .half 0xed26  # 80000fc6: sd	s1,152(sp)
    .half 0xfcd6  # 80000fc8: sd	s5,120(sp)
    .half 0xf8da  # 80000fca: sd	s6,112(sp)
    .half 0xe8ea  # 80000fcc: sd	s10,80(sp)
    .half 0xf4de  # 80000fce: sd	s7,104(sp)
    .word 0x02500b13  # 80000fd0: li	s6,37
    .half 0x44c1  # 80000fd4: li	s1,16
    .word 0x00001d17  # 80000fd6: auipc	s10,0x1
    .word 0x8e2d0d13  # 80000fda: addi	s10,s10,-1822 # 0x800018b8
    .half 0x4aa5  # 80000fde: li	s5,9
    .half 0xa811  # 80000fe0: j	0x80000ff4
    .half 0x866e  # 80000fe2: mv	a2,s11
    .half 0x86ca  # 80000fe4: mv	a3,s2
    .half 0x85ce  # 80000fe6: mv	a1,s3
    .half 0x0d85  # 80000fe8: addi	s11,s11,1
    .half 0x9a02  # 80000fea: jalr	s4
    .word 0x000cc503  # 80000fec: lbu	a0,0(s9)
    .word 0x12050b63  # 80000ff0: beqz	a0,0x80001126
    .half 0x0c85  # 80000ff4: addi	s9,s9,1
    .word 0xff6516e3  # 80000ff6: bne	a0,s6,0x80000fe2
    .half 0x4401  # 80000ffa: li	s0,0
    .word 0x000cc503  # 80000ffc: lbu	a0,0(s9)
    .word 0x001c8693  # 80001000: addi	a3,s9,1
    .word 0xfe05079b  # 80001004: addiw	a5,a0,-32
    .word 0x0ff7f793  # 80001008: zext.b	a5,a5
    .word 0x00f4e763  # 8000100c: bltu	s1,a5,0x8000101a
    .word 0x21a7c7b3  # 80001010: .insn	4, 0x21a7c7b3
    .half 0x439c  # 80001014: lw	a5,0(a5)
    .half 0x97ea  # 80001016: add	a5,a5,s10
    .half 0x8782  # 80001018: jr	a5
    .word 0xfd05079b  # 8000101a: addiw	a5,a0,-48
    .word 0x0ff7f793  # 8000101e: zext.b	a5,a5
    .word 0x0afaf563  # 80001022: bgeu	s5,a5,0x800010cc
    .word 0x02a00713  # 80001026: li	a4,42
    .half 0x4b81  # 8000102a: li	s7,0
    .word 0x16e50f63  # 8000102c: beq	a0,a4,0x800011aa
    .word 0x02e00793  # 80001030: li	a5,46
    .half 0x4881  # 80001034: li	a7,0
    .word 0x0cf50463  # 80001036: beq	a0,a5,0x800010fe
    .word 0xf985071b  # 8000103a: addiw	a4,a0,-104
    .word 0x0ff77713  # 8000103e: zext.b	a4,a4
    .half 0x4649  # 80001042: li	a2,18
    .word 0x04e66a63  # 80001044: bltu	a2,a4,0x80001098
    .word 0x00001797  # 80001048: auipc	a5,0x1
    .word 0x8b478793  # 8000104c: addi	a5,a5,-1868 # 0x800018fc
    .word 0x20f74733  # 80001050: .insn	4, 0x20f74733
    .half 0x4318  # 80001054: lw	a4,0(a4)
    .half 0x973e  # 80001056: add	a4,a4,a5
    .half 0x8702  # 80001058: jr	a4
    .word 0x00146413  # 8000105a: ori	s0,s0,1
    .half 0x2401  # 8000105e: sext.w	s0,s0
    .half 0x8cb6  # 80001060: mv	s9,a3
    .half 0xbf69  # 80001062: j	0x80000ffc
    .word 0x00246413  # 80001064: ori	s0,s0,2
    .half 0x2401  # 80001068: sext.w	s0,s0
    .half 0x8cb6  # 8000106a: mv	s9,a3
    .half 0xbf41  # 8000106c: j	0x80000ffc
    .word 0x00446413  # 8000106e: ori	s0,s0,4
    .half 0x2401  # 80001072: sext.w	s0,s0
    .half 0x8cb6  # 80001074: mv	s9,a3
    .half 0xb759  # 80001076: j	0x80000ffc
    .word 0x01046413  # 80001078: ori	s0,s0,16
    .half 0x2401  # 8000107c: sext.w	s0,s0
    .half 0x8cb6  # 8000107e: mv	s9,a3
    .half 0xbfb5  # 80001080: j	0x80000ffc
    .word 0x00846413  # 80001082: ori	s0,s0,8
    .half 0x2401  # 80001086: sext.w	s0,s0
    .half 0x8cb6  # 80001088: mv	s9,a3
    .half 0xbf8d  # 8000108a: j	0x80000ffc
    .word 0x001cc503  # 8000108c: lbu	a0,1(s9)
    .word 0x10046413  # 80001090: ori	s0,s0,256
    .half 0x2401  # 80001094: sext.w	s0,s0
    .half 0x0685  # 80001096: addi	a3,a3,1
    .word 0x06700713  # 80001098: li	a4,103
    .half 0x8cb6  # 8000109c: mv	s9,a3
    .word 0x0aa76f63  # 8000109e: bltu	a4,a0,0x8000115c
    .word 0x02400713  # 800010a2: li	a4,36
    .word 0xf2a77ee3  # 800010a6: bgeu	a4,a0,0x80000fe2
    .word 0xfdb5071b  # 800010aa: addiw	a4,a0,-37
    .word 0x0ff77713  # 800010ae: zext.b	a4,a4
    .word 0x04200693  # 800010b2: li	a3,66
    .word 0xf2e6e6e3  # 800010b6: bltu	a3,a4,0x80000fe2
    .word 0x00001697  # 800010ba: auipc	a3,0x1
    .word 0x88e68693  # 800010be: addi	a3,a3,-1906 # 0x80001948
    .word 0x20d74733  # 800010c2: .insn	4, 0x20d74733
    .half 0x4318  # 800010c6: lw	a4,0(a4)
    .half 0x9736  # 800010c8: add	a4,a4,a3
    .half 0x8702  # 800010ca: jr	a4
    .half 0x4b81  # 800010cc: li	s7,0
    .word 0x002b971b  # 800010ce: slliw	a4,s7,0x2
    .word 0x0177073b  # 800010d2: addw	a4,a4,s7
    .word 0x0017171b  # 800010d6: slliw	a4,a4,0x1
    .half 0x9f29  # 800010da: addw	a4,a4,a0
    .word 0x0006c503  # 800010dc: lbu	a0,0(a3)
    .word 0xfd070b9b  # 800010e0: addiw	s7,a4,-48
    .half 0x8cb6  # 800010e4: mv	s9,a3
    .word 0xfd05071b  # 800010e6: addiw	a4,a0,-48
    .word 0x0ff77713  # 800010ea: zext.b	a4,a4
    .half 0x0685  # 800010ee: addi	a3,a3,1
    .word 0xfceaffe3  # 800010f0: bgeu	s5,a4,0x800010ce
    .word 0x02e00793  # 800010f4: li	a5,46
    .half 0x4881  # 800010f8: li	a7,0
    .word 0xf4f510e3  # 800010fa: bne	a0,a5,0x8000103a
    .word 0x001cc503  # 800010fe: lbu	a0,1(s9)
    .word 0x40046413  # 80001102: ori	s0,s0,1024
    .half 0x45a5  # 80001106: li	a1,9
    .word 0xfd05071b  # 80001108: addiw	a4,a0,-48
    .word 0x0ff77713  # 8000110c: zext.b	a4,a4
    .half 0x8636  # 80001110: mv	a2,a3
    .half 0x2401  # 80001112: sext.w	s0,s0
    .word 0x24e5f663  # 80001114: bgeu	a1,a4,0x80001360
    .word 0x02a00713  # 80001118: li	a4,42
    .word 0x28e50863  # 8000111c: beq	a0,a4,0x800013ac
    .half 0x8cb6  # 80001120: mv	s9,a3
    .half 0x0685  # 80001122: addi	a3,a3,1
    .half 0xbf19  # 80001124: j	0x8000103a
    .half 0x64ea  # 80001126: ld	s1,152(sp)
    .half 0x7ae6  # 80001128: ld	s5,120(sp)
    .half 0x7b46  # 8000112a: ld	s6,112(sp)
    .half 0x7ba6  # 8000112c: ld	s7,104(sp)
    .half 0x6d46  # 8000112e: ld	s10,80(sp)
    .word 0x000d841b  # 80001130: sext.w	s0,s11
    .word 0x012de463  # 80001134: bltu	s11,s2,0x8000113c
    .word 0xfff90d93  # 80001138: addi	s11,s2,-1
    .half 0x86ca  # 8000113c: mv	a3,s2
    .half 0x866e  # 8000113e: mv	a2,s11
    .half 0x85ce  # 80001140: mv	a1,s3
    .half 0x4501  # 80001142: li	a0,0
    .half 0x9a02  # 80001144: jalr	s4
    .half 0x70aa  # 80001146: ld	ra,168(sp)
    .half 0x8522  # 80001148: mv	a0,s0
    .half 0x740a  # 8000114a: ld	s0,160(sp)
    .half 0x694a  # 8000114c: ld	s2,144(sp)
    .half 0x69aa  # 8000114e: ld	s3,136(sp)
    .half 0x6a0a  # 80001150: ld	s4,128(sp)
    .half 0x7c06  # 80001152: ld	s8,96(sp)
    .half 0x6ce6  # 80001154: ld	s9,88(sp)
    .half 0x6da6  # 80001156: ld	s11,72(sp)
    .half 0x614d  # 80001158: addi	sp,sp,176
    .half 0x8082  # 8000115a: ret
    .word 0xf975071b  # 8000115c: addiw	a4,a0,-105
    .word 0x0ff77713  # 80001160: zext.b	a4,a4
    .half 0x46bd  # 80001164: li	a3,15
    .word 0xe6e6eee3  # 80001166: bltu	a3,a4,0x80000fe2
    .half 0x66a5  # 8000116a: lui	a3,0x9
    .word 0x04168693  # 8000116c: addi	a3,a3,65 # 0x9041
    .word 0x48e6d6b3  # 80001170: .insn	4, 0x48e6d6b3
    .word 0x20069d63  # 80001174: bnez	a3,0x8000138e
    .half 0x46a9  # 80001178: li	a3,10
    .word 0x04d70463  # 8000117a: beq	a4,a3,0x800011c2
    .half 0x479d  # 8000117e: li	a5,7
    .word 0xe6f711e3  # 80001180: bne	a4,a5,0x80000fe2
    .word 0x02146793  # 80001184: ori	a5,s0,33
    .word 0x000c3703  # 80001188: ld	a4,0(s8)
    .half 0x2781  # 8000118c: sext.w	a5,a5
    .half 0xe43e  # 8000118e: sd	a5,8(sp)
    .half 0x47c1  # 80001190: li	a5,16
    .half 0xe03e  # 80001192: sd	a5,0(sp)
    .half 0x866e  # 80001194: mv	a2,s11
    .half 0x4841  # 80001196: li	a6,16
    .half 0x4781  # 80001198: li	a5,0
    .half 0x86ca  # 8000119a: mv	a3,s2
    .half 0x85ce  # 8000119c: mv	a1,s3
    .half 0x8552  # 8000119e: mv	a0,s4
    .word 0xc74ff0ef  # 800011a0: jal	0x80000614
    .half 0x0c21  # 800011a4: addi	s8,s8,8
    .half 0x8daa  # 800011a6: mv	s11,a0
    .half 0xb591  # 800011a8: j	0x80000fec
    .word 0x000c2703  # 800011aa: lw	a4,0(s8)
    .half 0x0c21  # 800011ae: addi	s8,s8,8
    .word 0x00070b9b  # 800011b0: sext.w	s7,a4
    .word 0x08074f63  # 800011b4: bltz	a4,0x80001252
    .word 0x001cc503  # 800011b8: lbu	a0,1(s9)
    .half 0x8cb6  # 800011bc: mv	s9,a3
    .half 0x0685  # 800011be: addi	a3,a3,1
    .half 0xbd85  # 800011c0: j	0x80001030
    .word 0x000c3783  # 800011c2: ld	a5,0(s8)
    .half 0xf03e  # 800011c6: sd	a5,32(sp)
    .word 0x008c0793  # 800011c8: addi	a5,s8,8
    .half 0xfc3e  # 800011cc: sd	a5,56(sp)
    .half 0x5c7d  # 800011ce: li	s8,-1
    .word 0x1e089963  # 800011d0: bnez	a7,0x800013c2
    .half 0x7702  # 800011d4: ld	a4,32(sp)
    .word 0x00074503  # 800011d6: lbu	a0,0(a4)
    .word 0x46050963  # 800011da: beqz	a0,0x8000164c
    .half 0x9c3a  # 800011de: add	s8,s8,a4
    .half 0xa019  # 800011e0: j	0x800011e6
    .word 0x2aec0d63  # 800011e2: beq	s8,a4,0x8000149c
    .word 0x00174683  # 800011e6: lbu	a3,1(a4)
    .half 0x0705  # 800011ea: addi	a4,a4,1
    .half 0xfafd  # 800011ec: bnez	a3,0x800011e2
    .half 0x7782  # 800011ee: ld	a5,32(sp)
    .word 0x40f70c3b  # 800011f0: subw	s8,a4,a5
    .word 0x40047793  # 800011f4: andi	a5,s0,1024
    .half 0xf43e  # 800011f8: sd	a5,40(sp)
    .half 0xcb89  # 800011fa: beqz	a5,0x8000120c
    .word 0x080c0c3b  # 800011fc: .insn	4, 0x080c0c3b
    .word 0x0808873b  # 80001200: .insn	4, 0x0808873b
    .word 0x0b875733  # 80001204: .insn	4, 0x0b875733
    .word 0x00070c1b  # 80001208: sext.w	s8,a4
    .word 0x00247793  # 8000120c: andi	a5,s0,2
    .half 0xf83e  # 80001210: sd	a5,48(sp)
    .word 0x2a078263  # 80001212: beqz	a5,0x800014b6
    .word 0x22050e63  # 80001216: beqz	a0,0x80001452
    .half 0x846e  # 8000121a: mv	s0,s11
    .half 0x77a2  # 8000121c: ld	a5,40(sp)
    .half 0xc791  # 8000121e: beqz	a5,0x8000122a
    .word 0xfff8871b  # 80001220: addiw	a4,a7,-1
    .word 0x02088163  # 80001224: beqz	a7,0x80001246
    .half 0x88ba  # 80001228: mv	a7,a4
    .half 0xec46  # 8000122a: sd	a7,24(sp)
    .half 0x8622  # 8000122c: mv	a2,s0
    .half 0x86ca  # 8000122e: mv	a3,s2
    .half 0x85ce  # 80001230: mv	a1,s3
    .half 0x9a02  # 80001232: jalr	s4
    .half 0x7782  # 80001234: ld	a5,32(sp)
    .half 0x0405  # 80001236: addi	s0,s0,1
    .word 0x41b40733  # 80001238: sub	a4,s0,s11
    .half 0x973e  # 8000123c: add	a4,a4,a5
    .word 0x00074503  # 8000123e: lbu	a0,0(a4)
    .half 0x68e2  # 80001242: ld	a7,24(sp)
    .half 0xfd61  # 80001244: bnez	a0,0x8000121c
    .half 0x77c2  # 80001246: ld	a5,48(sp)
    .word 0x20079463  # 80001248: bnez	a5,0x80001450
    .half 0x7c62  # 8000124c: ld	s8,56(sp)
    .half 0x8da2  # 8000124e: mv	s11,s0
    .half 0xbb71  # 80001250: j	0x80000fec
    .word 0x00246413  # 80001252: ori	s0,s0,2
    .word 0x001cc503  # 80001256: lbu	a0,1(s9)
    .half 0x2401  # 8000125a: sext.w	s0,s0
    .half 0x8cb6  # 8000125c: mv	s9,a3
    .word 0x40e00bbb  # 8000125e: negw	s7,a4
    .half 0x0685  # 80001262: addi	a3,a3,1
    .half 0xb3f1  # 80001264: j	0x80001030
    .word 0x001cc503  # 80001266: lbu	a0,1(s9)
    .word 0x06c00713  # 8000126a: li	a4,108
    .word 0xe2e511e3  # 8000126e: bne	a0,a4,0x80001090
    .word 0x30046413  # 80001272: ori	s0,s0,768
    .word 0x002cc503  # 80001276: lbu	a0,2(s9)
    .half 0x2401  # 8000127a: sext.w	s0,s0
    .word 0x003c8693  # 8000127c: addi	a3,s9,3
    .half 0xbd21  # 80001280: j	0x80001098
    .word 0x001cc503  # 80001282: lbu	a0,1(s9)
    .word 0x06800713  # 80001286: li	a4,104
    .word 0x20e50163  # 8000128a: beq	a0,a4,0x8000148c
    .word 0x08046413  # 8000128e: ori	s0,s0,128
    .half 0x2401  # 80001292: sext.w	s0,s0
    .half 0x0685  # 80001294: addi	a3,a3,1
    .half 0xb509  # 80001296: j	0x80001098
    .word 0x06700713  # 80001298: li	a4,103
    .word 0x12e50a63  # 8000129c: beq	a0,a4,0x800013d0
    .word 0x04700713  # 800012a0: li	a4,71
    .word 0x1ce50d63  # 800012a4: beq	a0,a4,0x8000147e
    .word 0x04500713  # 800012a8: li	a4,69
    .word 0x1ce50c63  # 800012ac: beq	a0,a4,0x80001484
    .word 0x000c3507  # 800012b0: fld	fa0,0(s8)
    .half 0x866e  # 800012b4: mv	a2,s11
    .half 0x8822  # 800012b6: mv	a6,s0
    .half 0x87de  # 800012b8: mv	a5,s7
    .half 0x8746  # 800012ba: mv	a4,a7
    .half 0x86ca  # 800012bc: mv	a3,s2
    .half 0x85ce  # 800012be: mv	a1,s3
    .half 0x8552  # 800012c0: mv	a0,s4
    .word 0xebcff0ef  # 800012c2: jal	0x8000097e
    .half 0x0c21  # 800012c6: addi	s8,s8,8
    .half 0x8daa  # 800012c8: mv	s11,a0
    .half 0xb30d  # 800012ca: j	0x80000fec
    .word 0x04600713  # 800012cc: li	a4,70
    .word 0x0ee50c63  # 800012d0: beq	a0,a4,0x800013c8
    .word 0x000c3507  # 800012d4: fld	fa0,0(s8)
    .half 0x866e  # 800012d8: mv	a2,s11
    .half 0x8822  # 800012da: mv	a6,s0
    .half 0x87de  # 800012dc: mv	a5,s7
    .half 0x8746  # 800012de: mv	a4,a7
    .half 0x86ca  # 800012e0: mv	a3,s2
    .half 0x85ce  # 800012e2: mv	a1,s3
    .half 0x8552  # 800012e4: mv	a0,s4
    .word 0x973ff0ef  # 800012e6: jal	0x80000c58
    .half 0x0c21  # 800012ea: addi	s8,s8,8
    .half 0x8daa  # 800012ec: mv	s11,a0
    .half 0xb9fd  # 800012ee: j	0x80000fec
    .word 0x008c0793  # 800012f0: addi	a5,s8,8
    .word 0x00247813  # 800012f4: andi	a6,s0,2
    .half 0xec3e  # 800012f8: sd	a5,24(sp)
    .word 0x001d8413  # 800012fa: addi	s0,s11,1
    .word 0x1e080c63  # 800012fe: beqz	a6,0x800014f6
    .word 0x000c4503  # 80001302: lbu	a0,0(s8)
    .half 0x86ca  # 80001306: mv	a3,s2
    .half 0x866e  # 80001308: mv	a2,s11
    .half 0x85ce  # 8000130a: mv	a1,s3
    .half 0x9a02  # 8000130c: jalr	s4
    .word 0xffeb869b  # 8000130e: addiw	a3,s7,-2
    .word 0x002d8e13  # 80001312: addi	t3,s11,2
    .half 0x4705  # 80001316: li	a4,1
    .word 0x09c68dbb  # 80001318: .insn	4, 0x09c68dbb
    .word 0x23777763  # 8000131c: bgeu	a4,s7,0x8000154a
    .half 0x8622  # 80001320: mv	a2,s0
    .half 0x86ca  # 80001322: mv	a3,s2
    .half 0x0405  # 80001324: addi	s0,s0,1
    .half 0x85ce  # 80001326: mv	a1,s3
    .word 0x02000513  # 80001328: li	a0,32
    .half 0x9a02  # 8000132c: jalr	s4
    .word 0xfe8d99e3  # 8000132e: bne	s11,s0,0x80001320
    .half 0x6c62  # 80001332: ld	s8,24(sp)
    .half 0xb965  # 80001334: j	0x80000fec
    .half 0x866e  # 80001336: mv	a2,s11
    .half 0x86ca  # 80001338: mv	a3,s2
    .half 0x85ce  # 8000133a: mv	a1,s3
    .word 0x02500513  # 8000133c: li	a0,37
    .half 0x0d85  # 80001340: addi	s11,s11,1
    .half 0x9a02  # 80001342: jalr	s4
    .half 0xb165  # 80001344: j	0x80000fec
    .word 0x000cc503  # 80001346: lbu	a0,0(s9)
    .word 0xfffffa17  # 8000134a: auipc	s4,0xfffff
    .word 0x208a0a13  # 8000134e: addi	s4,s4,520 # 0x80000552
    .half 0x4d81  # 80001352: li	s11,0
    .word 0xc60519e3  # 80001354: bnez	a0,0x80000fc6
    .half 0x4401  # 80001358: li	s0,0
    .word 0xdf2de1e3  # 8000135a: bltu	s11,s2,0x8000113c
    .half 0xbbe9  # 8000135e: j	0x80001138
    .half 0x46a5  # 80001360: li	a3,9
    .word 0x0028971b  # 80001362: slliw	a4,a7,0x2
    .word 0x0117073b  # 80001366: addw	a4,a4,a7
    .half 0x0605  # 8000136a: addi	a2,a2,1
    .word 0x0017171b  # 8000136c: slliw	a4,a4,0x1
    .half 0x9f29  # 80001370: addw	a4,a4,a0
    .word 0x00064503  # 80001372: lbu	a0,0(a2)
    .word 0xfd07089b  # 80001376: addiw	a7,a4,-48
    .word 0xfd05071b  # 8000137a: addiw	a4,a0,-48
    .word 0x0ff77713  # 8000137e: zext.b	a4,a4
    .word 0xfee6f0e3  # 80001382: bgeu	a3,a4,0x80001362
    .half 0x8cb2  # 80001386: mv	s9,a2
    .word 0x00160693  # 80001388: addi	a3,a2,1
    .half 0xb17d  # 8000138c: j	0x8000103a
    .word 0x06f00713  # 8000138e: li	a4,111
    .word 0x04e50363  # 80001392: beq	a0,a4,0x800013d8
    .word 0x1ca77b63  # 80001396: bgeu	a4,a0,0x8000156c
    .word 0x07800713  # 8000139a: li	a4,120
    .half 0x4841  # 8000139e: li	a6,16
    .word 0x02e50d63  # 800013a0: beq	a0,a4,0x800013da
    .half 0x983d  # 800013a4: andi	s0,s0,-17
    .half 0x2401  # 800013a6: sext.w	s0,s0
    .half 0x4829  # 800013a8: li	a6,10
    .half 0xa805  # 800013aa: j	0x800013da
    .word 0x000c2883  # 800013ac: lw	a7,0(s8)
    .word 0x002cc503  # 800013b0: lbu	a0,2(s9)
    .half 0x0c89  # 800013b4: addi	s9,s9,2
    .half 0x0c21  # 800013b6: addi	s8,s8,8
    .word 0x001c8693  # 800013b8: addi	a3,s9,1
    .word 0x0a08e8b3  # 800013bc: .insn	4, 0x0a08e8b3
    .half 0xb9ad  # 800013c0: j	0x8000103a
    .word 0x08088c3b  # 800013c2: .insn	4, 0x08088c3b
    .half 0xb539  # 800013c6: j	0x800011d4
    .word 0x02046413  # 800013c8: ori	s0,s0,32
    .half 0x2401  # 800013cc: sext.w	s0,s0
    .half 0xb719  # 800013ce: j	0x800012d4
    .word 0x28b41413  # 800013d0: .insn	4, 0x28b41413
    .half 0x2401  # 800013d4: sext.w	s0,s0
    .half 0xbde9  # 800013d6: j	0x800012b0
    .half 0x4821  # 800013d8: li	a6,8
    .word 0x40047713  # 800013da: andi	a4,s0,1024
    .half 0xe379  # 800013de: bnez	a4,0x800014a4
    .word 0xffb47693  # 800013e0: andi	a3,s0,-5
    .half 0x9add  # 800013e4: andi	a3,a3,-9
    .half 0x2681  # 800013e6: sext.w	a3,a3
    .word 0x2006f713  # 800013e8: andi	a4,a3,512
    .word 0x008c0413  # 800013ec: addi	s0,s8,8
    .half 0x85b6  # 800013f0: mv	a1,a3
    .word 0x14071f63  # 800013f2: bnez	a4,0x80001550
    .word 0x1006f713  # 800013f6: andi	a4,a3,256
    .word 0x22071d63  # 800013fa: bnez	a4,0x80001634
    .word 0x0405f713  # 800013fe: andi	a4,a1,64
    .word 0x12071b63  # 80001402: bnez	a4,0x80001538
    .word 0x0805f593  # 80001406: andi	a1,a1,128
    .word 0x24058363  # 8000140a: beqz	a1,0x80001650
    .word 0x000c5703  # 8000140e: lhu	a4,0(s8)
    .half 0xe436  # 80001412: sd	a3,8(sp)
    .half 0x866e  # 80001414: mv	a2,s11
    .half 0xe05e  # 80001416: sd	s7,0(sp)
    .half 0x4781  # 80001418: li	a5,0
    .half 0x86ca  # 8000141a: mv	a3,s2
    .half 0x85ce  # 8000141c: mv	a1,s3
    .half 0x8552  # 8000141e: mv	a0,s4
    .word 0x0807073b  # 80001420: .insn	4, 0x0807073b
    .word 0x9f0ff0ef  # 80001424: jal	0x80000614
    .half 0x8daa  # 80001428: mv	s11,a0
    .half 0x8c22  # 8000142a: mv	s8,s0
    .half 0xb6c1  # 8000142c: j	0x80000fec
    .word 0x05800713  # 8000142e: li	a4,88
    .word 0x06e50d63  # 80001432: beq	a0,a4,0x800014ac
    .word 0x06200713  # 80001436: li	a4,98
    .half 0x4809  # 8000143a: li	a6,2
    .word 0xf8e50fe3  # 8000143c: beq	a0,a4,0x800013da
    .word 0x40047713  # 80001440: andi	a4,s0,1024
    .word 0x20071963  # 80001444: bnez	a4,0x80001656
    .word 0xfef47693  # 80001448: andi	a3,s0,-17
    .half 0x2681  # 8000144c: sext.w	a3,a3
    .half 0xaa3d  # 8000144e: j	0x8000158c
    .half 0x8da2  # 80001450: mv	s11,s0
    .word 0x0b7c7063  # 80001452: bgeu	s8,s7,0x800014f2
    .word 0xfffb881b  # 80001456: addiw	a6,s7,-1
    .word 0x4188083b  # 8000145a: subw	a6,a6,s8
    .word 0x001d8c13  # 8000145e: addi	s8,s11,1
    .word 0x0988043b  # 80001462: .insn	4, 0x0988043b
    .half 0xa011  # 80001466: j	0x8000146a
    .half 0x0c05  # 80001468: addi	s8,s8,1
    .half 0x866e  # 8000146a: mv	a2,s11
    .half 0x86ca  # 8000146c: mv	a3,s2
    .half 0x85ce  # 8000146e: mv	a1,s3
    .word 0x02000513  # 80001470: li	a0,32
    .half 0x8de2  # 80001474: mv	s11,s8
    .half 0x9a02  # 80001476: jalr	s4
    .word 0xfe8c18e3  # 80001478: bne	s8,s0,0x80001468
    .half 0xbbc1  # 8000147c: j	0x8000124c
    .word 0x28b41413  # 8000147e: .insn	4, 0x28b41413
    .half 0x2401  # 80001482: sext.w	s0,s0
    .word 0x02046413  # 80001484: ori	s0,s0,32
    .half 0x2401  # 80001488: sext.w	s0,s0
    .half 0xb51d  # 8000148a: j	0x800012b0
    .word 0x0c046413  # 8000148c: ori	s0,s0,192
    .word 0x002cc503  # 80001490: lbu	a0,2(s9)
    .half 0x2401  # 80001494: sext.w	s0,s0
    .word 0x003c8693  # 80001496: addi	a3,s9,3
    .half 0xbefd  # 8000149a: j	0x80001098
    .half 0x7782  # 8000149c: ld	a5,32(sp)
    .word 0x40fc0c3b  # 8000149e: subw	s8,s8,a5
    .half 0xbb89  # 800014a2: j	0x800011f4
    .word 0xff247693  # 800014a4: andi	a3,s0,-14
    .half 0x2681  # 800014a8: sext.w	a3,a3
    .half 0xbf3d  # 800014aa: j	0x800013e8
    .word 0x02046413  # 800014ac: ori	s0,s0,32
    .half 0x2401  # 800014b0: sext.w	s0,s0
    .half 0x4841  # 800014b2: li	a6,16
    .half 0xb71d  # 800014b4: j	0x800013da
    .word 0x1b7c7563  # 800014b6: bgeu	s8,s7,0x80001660
    .word 0xfffb871b  # 800014ba: addiw	a4,s7,-1
    .word 0x418707bb  # 800014be: subw	a5,a4,s8
    .word 0x001d8c13  # 800014c2: addi	s8,s11,1
    .word 0x0987843b  # 800014c6: .insn	4, 0x0987843b
    .half 0xa011  # 800014ca: j	0x800014ce
    .half 0x0c05  # 800014cc: addi	s8,s8,1
    .half 0xec46  # 800014ce: sd	a7,24(sp)
    .half 0x866e  # 800014d0: mv	a2,s11
    .half 0x86ca  # 800014d2: mv	a3,s2
    .half 0x85ce  # 800014d4: mv	a1,s3
    .word 0x02000513  # 800014d6: li	a0,32
    .half 0x9a02  # 800014da: jalr	s4
    .half 0x68e2  # 800014dc: ld	a7,24(sp)
    .half 0x8de2  # 800014de: mv	s11,s8
    .word 0xfe8c16e3  # 800014e0: bne	s8,s0,0x800014cc
    .half 0x7782  # 800014e4: ld	a5,32(sp)
    .word 0x001b8c1b  # 800014e6: addiw	s8,s7,1
    .word 0x0007c503  # 800014ea: lbu	a0,0(a5)
    .word 0xd20516e3  # 800014ee: bnez	a0,0x8000121a
    .half 0x846e  # 800014f2: mv	s0,s11
    .half 0xbba1  # 800014f4: j	0x8000124c
    .half 0x4705  # 800014f6: li	a4,1
    .word 0x05777363  # 800014f8: bgeu	a4,s7,0x8000153e
    .word 0xffeb879b  # 800014fc: addiw	a5,s7,-2
    .word 0x0807873b  # 80001500: .insn	4, 0x0807873b
    .half 0x8bee  # 80001504: mv	s7,s11
    .half 0xf03a  # 80001506: sd	a4,32(sp)
    .word 0x0887843b  # 80001508: .insn	4, 0x0887843b
    .half 0x865e  # 8000150c: mv	a2,s7
    .half 0x86ca  # 8000150e: mv	a3,s2
    .half 0x0b85  # 80001510: addi	s7,s7,1
    .half 0x85ce  # 80001512: mv	a1,s3
    .word 0x02000513  # 80001514: li	a0,32
    .half 0x9a02  # 80001518: jalr	s4
    .word 0xff7419e3  # 8000151a: bne	s0,s7,0x8000150c
    .word 0x000c4503  # 8000151e: lbu	a0,0(s8)
    .half 0x7782  # 80001522: ld	a5,32(sp)
    .word 0x002d8e13  # 80001524: addi	t3,s11,2
    .half 0x86ca  # 80001528: mv	a3,s2
    .half 0x8622  # 8000152a: mv	a2,s0
    .half 0x85ce  # 8000152c: mv	a1,s3
    .word 0x01c78db3  # 8000152e: add	s11,a5,t3
    .half 0x9a02  # 80001532: jalr	s4
    .half 0x6c62  # 80001534: ld	s8,24(sp)
    .half 0xbc5d  # 80001536: j	0x80000fec
    .word 0x000c4703  # 80001538: lbu	a4,0(s8)
    .half 0xbdd9  # 8000153c: j	0x80001412
    .word 0x000c4503  # 8000153e: lbu	a0,0(s8)
    .half 0x86ca  # 80001542: mv	a3,s2
    .half 0x866e  # 80001544: mv	a2,s11
    .half 0x85ce  # 80001546: mv	a1,s3
    .half 0x9a02  # 80001548: jalr	s4
    .half 0x6c62  # 8000154a: ld	s8,24(sp)
    .half 0x8da2  # 8000154c: mv	s11,s0
    .half 0xbc79  # 8000154e: j	0x80000fec
    .word 0x000c3703  # 80001550: ld	a4,0(s8)
    .half 0x866e  # 80001554: mv	a2,s11
    .half 0xe436  # 80001556: sd	a3,8(sp)
    .half 0xe05e  # 80001558: sd	s7,0(sp)
    .half 0x4781  # 8000155a: li	a5,0
    .half 0x86ca  # 8000155c: mv	a3,s2
    .half 0x85ce  # 8000155e: mv	a1,s3
    .half 0x8552  # 80001560: mv	a0,s4
    .word 0x8b2ff0ef  # 80001562: jal	0x80000614
    .half 0x8daa  # 80001566: mv	s11,a0
    .half 0x8c22  # 80001568: mv	s8,s0
    .half 0xb449  # 8000156a: j	0x80000fec
    .word 0xfef47693  # 8000156c: andi	a3,s0,-17
    .word 0x06900613  # 80001570: li	a2,105
    .half 0x8722  # 80001574: mv	a4,s0
    .half 0x2681  # 80001576: sext.w	a3,a3
    .word 0x0ec51863  # 80001578: bne	a0,a2,0x80001668
    .word 0x40047813  # 8000157c: andi	a6,s0,1024
    .word 0x00080663  # 80001580: beqz	a6,0x8000158c
    .half 0x9b79  # 80001584: andi	a4,a4,-2
    .half 0x9b3d  # 80001586: andi	a4,a4,-17
    .word 0x0007069b  # 80001588: sext.w	a3,a4
    .word 0x2006f713  # 8000158c: andi	a4,a3,512
    .word 0x008c0413  # 80001590: addi	s0,s8,8
    .half 0x85b6  # 80001594: mv	a1,a3
    .half 0xeb15  # 80001596: bnez	a4,0x800015ca
    .word 0x1006f713  # 80001598: andi	a4,a3,256
    .half 0xeb25  # 8000159c: bnez	a4,0x8000160c
    .word 0x0405f713  # 8000159e: andi	a4,a1,64
    .word 0x000c2783  # 800015a2: lw	a5,0(s8)
    .half 0xc731  # 800015a6: beqz	a4,0x800015f2
    .word 0x0ff7f793  # 800015a8: zext.b	a5,a5
    .half 0x873e  # 800015ac: mv	a4,a5
    .half 0xe436  # 800015ae: sd	a3,8(sp)
    .half 0xe05e  # 800015b0: sd	s7,0(sp)
    .half 0x4829  # 800015b2: li	a6,10
    .word 0x01f7d79b  # 800015b4: srliw	a5,a5,0x1f
    .half 0x866e  # 800015b8: mv	a2,s11
    .half 0x86ca  # 800015ba: mv	a3,s2
    .half 0x85ce  # 800015bc: mv	a1,s3
    .half 0x8552  # 800015be: mv	a0,s4
    .word 0x854ff0ef  # 800015c0: jal	0x80000614
    .half 0x8daa  # 800015c4: mv	s11,a0
    .half 0x8c22  # 800015c6: mv	s8,s0
    .half 0xb415  # 800015c8: j	0x80000fec
    .word 0x000c3703  # 800015ca: ld	a4,0(s8)
    .half 0x866e  # 800015ce: mv	a2,s11
    .half 0xe436  # 800015d0: sd	a3,8(sp)
    .word 0x40e00f33  # 800015d2: neg	t5,a4
    .word 0x03f75793  # 800015d6: srli	a5,a4,0x3f
    .half 0xe05e  # 800015da: sd	s7,0(sp)
    .half 0x4829  # 800015dc: li	a6,10
    .half 0x86ca  # 800015de: mv	a3,s2
    .half 0x85ce  # 800015e0: mv	a1,s3
    .half 0x8552  # 800015e2: mv	a0,s4
    .word 0x0be76733  # 800015e4: .insn	4, 0x0be76733
    .word 0x82cff0ef  # 800015e8: jal	0x80000614
    .half 0x8daa  # 800015ec: mv	s11,a0
    .half 0x8c22  # 800015ee: mv	s8,s0
    .half 0xbaf5  # 800015f0: j	0x80000fec
    .word 0x0805f593  # 800015f2: andi	a1,a1,128
    .half 0xc5a9  # 800015f6: beqz	a1,0x80001640
    .word 0x60579793  # 800015f8: .insn	4, 0x60579793
    .word 0x40f7d59b  # 800015fc: sraiw	a1,a5,0xf
    .word 0x00b7c733  # 80001600: xor	a4,a5,a1
    .half 0x9f0d  # 80001604: subw	a4,a4,a1
    .word 0x0807473b  # 80001606: .insn	4, 0x0807473b
    .half 0xb755  # 8000160a: j	0x800015ae
    .word 0x000c3703  # 8000160c: ld	a4,0(s8)
    .half 0x866e  # 80001610: mv	a2,s11
    .half 0xe436  # 80001612: sd	a3,8(sp)
    .word 0x40e00f33  # 80001614: neg	t5,a4
    .word 0x03f75793  # 80001618: srli	a5,a4,0x3f
    .half 0xe05e  # 8000161c: sd	s7,0(sp)
    .half 0x4829  # 8000161e: li	a6,10
    .half 0x86ca  # 80001620: mv	a3,s2
    .half 0x85ce  # 80001622: mv	a1,s3
    .half 0x8552  # 80001624: mv	a0,s4
    .word 0x0be76733  # 80001626: .insn	4, 0x0be76733
    .word 0xfebfe0ef  # 8000162a: jal	0x80000614
    .half 0x8daa  # 8000162e: mv	s11,a0
    .half 0x8c22  # 80001630: mv	s8,s0
    .half 0xba6d  # 80001632: j	0x80000fec
    .word 0x000c3703  # 80001634: ld	a4,0(s8)
    .half 0x4781  # 80001638: li	a5,0
    .half 0xe436  # 8000163a: sd	a3,8(sp)
    .half 0xe05e  # 8000163c: sd	s7,0(sp)
    .half 0xbfad  # 8000163e: j	0x800015b8
    .word 0x41f7d59b  # 80001640: sraiw	a1,a5,0x1f
    .word 0x00b7c733  # 80001644: xor	a4,a5,a1
    .half 0x9f0d  # 80001648: subw	a4,a4,a1
    .half 0xb795  # 8000164a: j	0x800015ae
    .half 0x4c01  # 8000164c: li	s8,0
    .half 0xb65d  # 8000164e: j	0x800011f4
    .word 0x000c2703  # 80001650: lw	a4,0(s8)
    .half 0xbb7d  # 80001654: j	0x80001412
    .word 0xffe47693  # 80001656: andi	a3,s0,-2
    .half 0x9abd  # 8000165a: andi	a3,a3,-17
    .half 0x2681  # 8000165c: sext.w	a3,a3
    .half 0xb73d  # 8000165e: j	0x8000158c
    .half 0x2c05  # 80001660: addiw	s8,s8,1
    .word 0xba051ce3  # 80001662: bnez	a0,0x8000121a
    .half 0xb571  # 80001666: j	0x800014f2
    .half 0x8436  # 80001668: mv	s0,a3
    .half 0x4829  # 8000166a: li	a6,10
    .half 0xb3bd  # 8000166c: j	0x800013da
    .half 0x711d  # 8000166e: addi	sp,sp,-96
    .word 0x02810313  # 80001670: addi	t1,sp,40
    .half 0xf42e  # 80001674: sd	a1,40(sp)
    .half 0xf832  # 80001676: sd	a2,48(sp)
    .half 0xfc36  # 80001678: sd	a3,56(sp)
    .half 0xe0ba  # 8000167a: sd	a4,64(sp)
    .half 0x86aa  # 8000167c: mv	a3,a0
    .half 0x858a  # 8000167e: mv	a1,sp
    .half 0x871a  # 80001680: mv	a4,t1
    .half 0x567d  # 80001682: li	a2,-1
    .word 0x00000517  # 80001684: auipc	a0,0x0
    .word 0x91050513  # 80001688: addi	a0,a0,-1776 # 0x80000f94
    .half 0xec06  # 8000168c: sd	ra,24(sp)
    .half 0xe4be  # 8000168e: sd	a5,72(sp)
    .half 0xe8c2  # 80001690: sd	a6,80(sp)
    .half 0xecc6  # 80001692: sd	a7,88(sp)
    .half 0xe41a  # 80001694: sd	t1,8(sp)
    .word 0x907ff0ef  # 80001696: jal	0x80000f9c
    .half 0x60e2  # 8000169a: ld	ra,24(sp)
    .half 0x6125  # 8000169c: addi	sp,sp,96
    .half 0x8082  # 8000169e: ret
    .half 0x3d3d  # 800016a0: addiw	s10,s10,-17
    .half 0x203d  # 800016a2: .insn	2, 0x203d
    .half 0x7562  # 800016a4: ld	a0,56(sp)
    .word 0x66203a67  # 800016a6: .insn	4, 0x66203a67
    .half 0x7465  # 800016aa: lui	s0,0xffff9
    .word 0x66206863  # 800016ac: bltu	zero,sp,0x80001d1c
    .half 0x6c61  # 800016b0: lui	s8,0x18
    .half 0x2d6c  # 800016b2: fld	fa1,216(a0)
    .half 0x6874  # 800016b4: ld	a3,208(s0)
    .half 0x6f72  # 800016b6: ld	t5,280(sp)
    .half 0x6775  # 800016b8: lui	a4,0x1d
    .half 0x2068  # 800016ba: fld	fa0,192(s0)
    .half 0x6361  # 800016bc: lui	t1,0x18
    .half 0x6f72  # 800016be: ld	t5,280(sp)
    .word 0x63207373  # 800016c0: csrrci	t1,0x632,0
    .half 0x6e61  # 800016c4: lui	t3,0x18
    .word 0x63696e6f  # 800016c6: jal	t3,0x80097cfc
    .half 0x6c61  # 800016ca: lui	s8,0x18
    .half 0x6220  # 800016cc: ld	s0,64(a2)
    .word 0x646e756f  # 800016ce: jal	a0,0x800e8d14
    .half 0x7261  # 800016d2: lui	tp,0xffff8
    .half 0x2079  # 800016d4: .insn	2, 0x2079
    .half 0x3d3d  # 800016d6: addiw	s10,s10,-17
    .half 0x0a3d  # 800016d8: addi	s4,s4,15
    .half 0x0000  # 800016da: unimp
    .half 0x0000  # 800016dc: unimp
    .half 0x0000  # 800016de: unimp
    .word 0x7365745b  # 800016e0: .insn	4, 0x7365745b
    .half 0x5d74  # 800016e4: lw	a3,124(a0)
    .half 0x6520  # 800016e6: ld	s0,72(a0)
    .half 0x746e  # 800016e8: ld	s0,248(sp)
    .half 0x7265  # 800016ea: lui	tp,0xffff9
    .half 0x6e69  # 800016ec: lui	t3,0x1a
    .word 0x2d532067  # 800016ee: .insn	4, 0x2d532067
    .half 0x6f6d  # 800016f2: lui	t5,0x1b
    .half 0x6564  # 800016f4: ld	s1,200(a0)
    .half 0x202c  # 800016f6: fld	fa1,64(s0)
    .half 0x726a  # 800016f8: ld	tp,184(sp)
    .half 0x3020  # 800016fa: fld	fs0,96(s0)
    .half 0x3378  # 800016fc: fld	fa4,224(a4)
    .half 0x4646  # 800016fe: lw	a2,80(sp)
    .half 0x4646  # 80001700: lw	a2,80(sp)
    .half 0x4646  # 80001702: lw	a2,80(sp)
    .half 0x4346  # 80001704: lw	t1,80(sp)
    .half 0x2030  # 80001706: fld	fa2,64(s0)
    .half 0x4e28  # 80001708: lw	a0,88(a2)
    .word 0x7320504f  # 8000170a: fnmadd.d	ft0,ft0,fs2,fa4,unknown
    .half 0x656c  # 8000170e: ld	a1,200(a0)
    .half 0x2964  # 80001710: fld	fs1,208(a0)
    .half 0x202c  # 80001712: fld	fa1,64(s0)
    .half 0x6166  # 80001714: ld	sp,88(sp)
    .half 0x6c6c  # 80001716: ld	a1,216(s0)
    .half 0x742d  # 80001718: lui	s0,0xfffeb
    .half 0x7268  # 8000171a: ld	a0,224(a2)
    .word 0x6867756f  # 8000171c: jal	a0,0x80078da2
    .half 0x2e20  # 80001720: fld	fs0,88(a2)
    .half 0x2e2e  # 80001722: fld	ft8,200(sp)
    .half 0x000a  # 80001724: c.slli	zero,0x2
    .half 0x0000  # 80001726: unimp
    .word 0x7365745b  # 80001728: .insn	4, 0x7365745b
    .half 0x5d74  # 8000172c: lw	a3,124(a0)
    .half 0x6220  # 8000172e: ld	s0,64(a2)
    .half 0x6361  # 80001730: lui	t1,0x18
    .word 0x6e69206b  # 80001732: .insn	4, 0x6e69206b
    .half 0x4d20  # 80001736: lw	s0,88(a0)
    .half 0x202c  # 80001738: fld	fa1,64(s0)
    .half 0x6365  # 8000173a: lui	t1,0x19
    .half 0x6c61  # 8000173c: lui	s8,0x18
    .half 0x206c  # 8000173e: fld	fa1,192(s0)
    .half 0x636d  # 80001740: lui	t1,0x1b
    .half 0x7561  # 80001742: lui	a0,0xffff8
    .word 0x3d206573  # 80001744: csrrsi	a0,pmpaddr34,0
    .half 0x2520  # 80001748: fld	fs0,72(a0)
    .half 0x756c  # 8000174a: ld	a1,232(a0)
    .half 0x000a  # 8000174c: c.slli	zero,0x2
    .half 0x0000  # 8000174e: unimp
    .word 0x7365745b  # 80001750: .insn	4, 0x7365745b
    .half 0x5d74  # 80001754: lw	a3,124(a0)
    .half 0x7420  # 80001756: ld	s0,104(s0)
    .half 0x6172  # 80001758: ld	sp,280(sp)
    .half 0x2070  # 8000175a: fld	fa2,192(s0)
    .half 0x203d  # 8000175c: .insn	2, 0x203d
    .half 0x7525  # 8000175e: lui	a0,0xfffe9
    .half 0x202c  # 80001760: fld	fa1,64(s0)
    .half 0x636d  # 80001762: lui	t1,0x1b
    .half 0x7561  # 80001764: lui	a0,0xffff8
    .word 0x3d206573  # 80001766: csrrsi	a0,pmpaddr34,0
    .half 0x2520  # 8000176a: fld	fs0,72(a0)
    .half 0x756c  # 8000176c: ld	a1,232(a0)
    .half 0x202c  # 8000176e: fld	fa1,64(s0)
    .half 0x746d  # 80001770: lui	s0,0xffffb
    .half 0x6176  # 80001772: ld	sp,344(sp)
    .half 0x206c  # 80001774: fld	fa1,192(s0)
    .half 0x203d  # 80001776: .insn	2, 0x203d
    .half 0x7830  # 80001778: ld	a2,112(s0)
    .half 0x6c25  # 8000177a: lui	s8,0x9
    .half 0x2c78  # 8000177c: fld	fa4,216(s0)
    .half 0x6d20  # 8000177e: ld	s0,88(a0)
    .half 0x7065  # 80001780: c.lui	zero,0xffff9
    .word 0x203d2063  # 80001782: .insn	4, 0x203d2063
    .half 0x7830  # 80001786: ld	a2,112(s0)
    .half 0x6c25  # 80001788: lui	s8,0x9
    .half 0x2c78  # 8000178a: fld	fa4,216(s0)
    .half 0x6120  # 8000178c: ld	s0,64(a0)
    .half 0x696c  # 8000178e: ld	a1,208(a0)
    .half 0x7361  # 80001790: lui	t1,0xffff8
    .half 0x6620  # 80001792: ld	s0,72(a2)
    .half 0x616c  # 80001794: ld	a1,192(a0)
    .word 0x203d2067  # 80001796: .insn	4, 0x203d2067
    .half 0x7830  # 8000179a: ld	a2,112(s0)
    .half 0x7825  # 8000179c: lui	a6,0xfffe9
    .half 0x000a  # 8000179e: c.slli	zero,0x2
    .word 0x52524f43  # 800017a0: fmadd.d	ft10,ft4,ft5,fa0,rmm
    .half 0x4345  # 800017a4: li	t1,17
    .half 0x3a54  # 800017a6: fld	fa3,176(a2)
    .half 0x6620  # 800017a8: ld	s0,72(a2)
    .half 0x6c61  # 800017aa: lui	s8,0x18
    .half 0x2d6c  # 800017ac: fld	fa1,216(a0)
    .half 0x6874  # 800017ae: ld	a3,208(s0)
    .half 0x6f72  # 800017b0: ld	t5,280(sp)
    .half 0x6775  # 800017b2: lui	a4,0x1d
    .half 0x2068  # 800017b4: fld	fa0,192(s0)
    .half 0x6f74  # 800017b6: ld	a3,216(a4)
    .half 0x6e20  # 800017b8: ld	s0,88(a2)
    .word 0x632d6e6f  # 800017ba: jal	t3,0x800d7dec
    .half 0x6e61  # 800017be: lui	t3,0x18
    .word 0x63696e6f  # 800017c0: jal	t3,0x80097df6
    .half 0x6c61  # 800017c4: lui	s8,0x18
    .half 0x5620  # 800017c6: lw	s0,104(a2)
    .half 0x2041  # 800017c8: .insn	2, 0x2041
    .half 0x6172  # 800017ca: ld	sp,280(sp)
    .half 0x7369  # 800017cc: lui	t1,0xffffa
    .half 0x6465  # 800017ce: lui	s0,0x19
    .half 0x4920  # 800017d0: lw	s0,80(a0)
    .half 0x4650  # 800017d2: lw	a2,12(a2)
    .half 0x000a  # 800017d4: c.slli	zero,0x2
    .half 0x0000  # 800017d6: unimp
    .half 0x5542  # 800017d8: lw	a0,48(sp)
    .word 0x45522047  # 800017da: .insn	4, 0x45522047
    .half 0x5250  # 800017de: lw	a2,36(a2)
    .word 0x4355444f  # 800017e0: fnmadd.d	fs0,fa0,fs5,fs0,rmm
    .half 0x4445  # 800017e4: li	s0,17
    .half 0x203a  # 800017e6: fld	ft0,392(sp)
    .half 0x6566  # 800017e8: ld	a0,88(sp)
    .half 0x6374  # 800017ea: ld	a3,192(a4)
    .half 0x2068  # 800017ec: fld	fa0,192(s0)
    .word 0x736f7263  # 800017ee: bgeu	t5,s6,0x80001f12
    .word 0x20646573  # 800017f2: csrrsi	a0,0x206,8
    .word 0x6f6e6163  # 800017f6: bltu	t3,s6,0x80001ed8
    .half 0x696e  # 800017fa: ld	s2,216(sp)
    .word 0x206c6163  # 800017fc: bltu	s8,t1,0x800019fe
    .half 0x6f62  # 80001800: ld	t5,24(sp)
    .half 0x6e75  # 80001802: lui	t3,0x1d
    .half 0x6164  # 80001804: ld	s1,192(a0)
    .half 0x7972  # 80001806: ld	s2,312(sp)
    .half 0x7720  # 80001808: ld	s0,104(a4)
    .half 0x7469  # 8000180a: lui	s0,0xffffa
    .half 0x6f68  # 8000180c: ld	a0,216(a4)
    .half 0x7475  # 8000180e: lui	s0,0xffffd
    .half 0x000a  # 80001810: c.slli	zero,0x2
    .half 0x0000  # 80001812: unimp
    .half 0x0000  # 80001814: unimp
    .half 0x0000  # 80001816: unimp
    .half 0x2020  # 80001818: fld	fs0,64(s0)
    .half 0x6166  # 8000181a: ld	sp,88(sp)
    .half 0x6c75  # 8000181c: lui	s8,0x1d
    .half 0x2074  # 8000181e: fld	fa3,192(s0)
    .half 0x6e61  # 80001820: lui	t3,0x18
    .half 0x2064  # 80001822: fld	fs1,192(s0)
    .half 0x7865  # 80001824: lui	a6,0xffff9
    .half 0x6365  # 80001826: lui	t1,0x19
    .half 0x7475  # 80001828: lui	s0,0xffffd
    .half 0x6465  # 8000182a: lui	s0,0x19
    .half 0x6120  # 8000182c: ld	s0,64(a0)
    .half 0x696c  # 8000182e: ld	a1,208(a0)
    .half 0x7361  # 80001830: lui	t1,0xffff8
    .half 0x6465  # 80001832: lui	s0,0x19
    .half 0x6320  # 80001834: ld	s0,64(a4)
    .word 0x2065646f  # 80001836: jal	s0,0x80057a3c
    .half 0x7461  # 8000183a: lui	s0,0xffff8
    .half 0x5020  # 8000183c: lw	s0,96(s0)
    .half 0x2041  # 8000183e: .insn	2, 0x2041
    .half 0x7830  # 80001840: ld	a2,112(s0)
    .half 0x3138  # 80001842: fld	fa4,96(a0)
    .half 0x3032  # 80001844: fld	ft0,296(sp)
    .half 0x3030  # 80001846: fld	fa2,96(s0)
    .half 0x3030  # 80001848: fld	fa2,96(s0)
    .half 0x000a  # 8000184a: c.slli	zero,0x2
    .half 0x0000  # 8000184c: unimp
    .half 0x0000  # 8000184e: unimp
    .half 0x4e49  # 80001850: li	t3,18
    .word 0x434e4f43  # 80001852: fmadd.d	ft10,ft8,fs4,fs0,rmm
    .half 0x554c  # 80001856: lw	a1,44(a0)
    .word 0x45564953  # 80001858: .insn	4, 0x45564953
    .half 0x2820  # 8000185c: fld	fs0,80(s0)
    .half 0x7274  # 8000185e: ld	a3,224(a2)
    .half 0x7061  # 80001860: c.lui	zero,0xffff8
    .half 0x253d  # 80001862: addiw	a0,a0,15 # 0xffffffffffff800f
    .half 0x2c75  # 80001864: addiw	s8,s8,29 # 0x1d01d
    .half 0x6d20  # 80001866: ld	s0,88(a0)
    .word 0x73756163  # 80001868: bltu	a0,s7,0x80001f8a
    .half 0x3d65  # 8000186c: addiw	s10,s10,-7
    .half 0x6c25  # 8000186e: lui	s8,0x9
    .half 0x2c75  # 80001870: addiw	s8,s8,29 # 0x901d
    .half 0x6620  # 80001872: ld	s0,72(a2)
    .half 0x616c  # 80001874: ld	a1,192(a0)
    .word 0x78303d67  # 80001876: .insn	4, 0x78303d67
    .half 0x7825  # 8000187a: lui	a6,0xfffe9
    .half 0x0a29  # 8000187c: addi	s4,s4,10
    .half 0x0000  # 8000187e: unimp
    .half 0x7845  # 80001880: lui	a6,0xffff1
    .half 0x7469  # 80001882: lui	s0,0xffffa
    .half 0x7720  # 80001884: ld	s0,104(a4)
    .half 0x7469  # 80001886: lui	s0,0xffffa
    .half 0x2068  # 80001888: fld	fa0,192(s0)
    .word 0x65646f63  # 8000188a: bltu	s0,s6,0x80001ee8
    .half 0x3d20  # 8000188e: fld	fs0,120(a0)
    .half 0x2520  # 80001890: fld	fs0,72(a0)
    .half 0x0a64  # 80001892: addi	s1,sp,284
    .half 0x0000  # 80001894: unimp
    .half 0x0000  # 80001896: unimp
    .half 0x6e66  # 80001898: ld	t3,88(sp)
    .half 0x2b69  # 8000189a: addiw	s6,s6,26
    .half 0x0000  # 8000189c: unimp
    .half 0x0000  # 8000189e: unimp
    .half 0x6e66  # 800018a0: ld	t3,88(sp)
    .half 0x0069  # 800018a2: c.nop	26
    .half 0x0000  # 800018a4: unimp
    .half 0x0000  # 800018a6: unimp
    .half 0x616e  # 800018a8: ld	sp,216(sp)
    .half 0x006e  # 800018aa: c.slli	zero,0x1b
    .half 0x0000  # 800018ac: unimp
    .half 0x0000  # 800018ae: unimp
    .half 0x6e66  # 800018b0: ld	t3,88(sp)
    .half 0x2d69  # 800018b2: addiw	s10,s10,26
    .half 0x0000  # 800018b4: unimp
    .half 0x0000  # 800018b6: unimp
    .half 0xf7ca  # 800018b8: sd	s2,488(sp)
    .half 0xffff  # 800018ba: .insn	2, 0xffff
    .half 0xf762  # 800018bc: sd	s8,424(sp)
    .half 0xffff  # 800018be: .insn	2, 0xffff
    .half 0xf762  # 800018c0: sd	s8,424(sp)
    .half 0xffff  # 800018c2: .insn	2, 0xffff
    .half 0xf7c0  # 800018c4: sd	s0,168(a5)
    .half 0xffff  # 800018c6: .insn	2, 0xffff
    .half 0xf762  # 800018c8: sd	s8,424(sp)
    .half 0xffff  # 800018ca: .insn	2, 0xffff
    .half 0xf762  # 800018cc: sd	s8,424(sp)
    .half 0xffff  # 800018ce: .insn	2, 0xffff
    .half 0xf762  # 800018d0: sd	s8,424(sp)
    .half 0xffff  # 800018d2: .insn	2, 0xffff
    .half 0xf762  # 800018d4: sd	s8,424(sp)
    .half 0xffff  # 800018d6: .insn	2, 0xffff
    .half 0xf762  # 800018d8: sd	s8,424(sp)
    .half 0xffff  # 800018da: .insn	2, 0xffff
    .half 0xf762  # 800018dc: sd	s8,424(sp)
    .half 0xffff  # 800018de: .insn	2, 0xffff
    .half 0xf762  # 800018e0: sd	s8,424(sp)
    .half 0xffff  # 800018e2: .insn	2, 0xffff
    .half 0xf7b6  # 800018e4: sd	a3,488(sp)
    .half 0xffff  # 800018e6: .insn	2, 0xffff
    .half 0xf762  # 800018e8: sd	s8,424(sp)
    .half 0xffff  # 800018ea: .insn	2, 0xffff
    .half 0xf7ac  # 800018ec: sd	a1,104(a5)
    .half 0xffff  # 800018ee: .insn	2, 0xffff
    .half 0xf762  # 800018f0: sd	s8,424(sp)
    .half 0xffff  # 800018f2: .insn	2, 0xffff
    .half 0xf762  # 800018f4: sd	s8,424(sp)
    .half 0xffff  # 800018f6: .insn	2, 0xffff
    .half 0xf7a2  # 800018f8: sd	s0,488(sp)
    .half 0xffff  # 800018fa: .insn	2, 0xffff
    .half 0xf986  # 800018fc: sd	ra,240(sp)
    .half 0xffff  # 800018fe: .insn	2, 0xffff
    .half 0xf79c  # 80001900: sd	a5,40(a5)
    .half 0xffff  # 80001902: .insn	2, 0xffff
    .half 0xf790  # 80001904: sd	a2,40(a5)
    .half 0xffff  # 80001906: .insn	2, 0xffff
    .half 0xf79c  # 80001908: sd	a5,40(a5)
    .half 0xffff  # 8000190a: .insn	2, 0xffff
    .half 0xf96a  # 8000190c: sd	s10,176(sp)
    .half 0xffff  # 8000190e: .insn	2, 0xffff
    .half 0xf79c  # 80001910: sd	a5,40(a5)
    .half 0xffff  # 80001912: .insn	2, 0xffff
    .half 0xf79c  # 80001914: sd	a5,40(a5)
    .half 0xffff  # 80001916: .insn	2, 0xffff
    .half 0xf79c  # 80001918: sd	a5,40(a5)
    .half 0xffff  # 8000191a: .insn	2, 0xffff
    .half 0xf79c  # 8000191c: sd	a5,40(a5)
    .half 0xffff  # 8000191e: .insn	2, 0xffff
    .half 0xf79c  # 80001920: sd	a5,40(a5)
    .half 0xffff  # 80001922: .insn	2, 0xffff
    .half 0xf79c  # 80001924: sd	a5,40(a5)
    .half 0xffff  # 80001926: .insn	2, 0xffff
    .half 0xf79c  # 80001928: sd	a5,40(a5)
    .half 0xffff  # 8000192a: .insn	2, 0xffff
    .half 0xf790  # 8000192c: sd	a2,40(a5)
    .half 0xffff  # 8000192e: .insn	2, 0xffff
    .half 0xf79c  # 80001930: sd	a5,40(a5)
    .half 0xffff  # 80001932: .insn	2, 0xffff
    .half 0xf79c  # 80001934: sd	a5,40(a5)
    .half 0xffff  # 80001936: .insn	2, 0xffff
    .half 0xf79c  # 80001938: sd	a5,40(a5)
    .half 0xffff  # 8000193a: .insn	2, 0xffff
    .half 0xf79c  # 8000193c: sd	a5,40(a5)
    .half 0xffff  # 8000193e: .insn	2, 0xffff
    .half 0xf79c  # 80001940: sd	a5,40(a5)
    .half 0xffff  # 80001942: .insn	2, 0xffff
    .half 0xf790  # 80001944: sd	a2,40(a5)
    .half 0xffff  # 80001946: .insn	2, 0xffff
    .half 0xf9ee  # 80001948: sd	s11,240(sp)
    .half 0xffff  # 8000194a: .insn	2, 0xffff
    .half 0xf69a  # 8000194c: sd	t1,360(sp)
    .half 0xffff  # 8000194e: .insn	2, 0xffff
    .half 0xf69a  # 80001950: sd	t1,360(sp)
    .half 0xffff  # 80001952: .insn	2, 0xffff
    .half 0xf69a  # 80001954: sd	t1,360(sp)
    .half 0xffff  # 80001956: .insn	2, 0xffff
    .half 0xf69a  # 80001958: sd	t1,360(sp)
    .half 0xffff  # 8000195a: .insn	2, 0xffff
    .half 0xf69a  # 8000195c: sd	t1,360(sp)
    .half 0xffff  # 8000195e: .insn	2, 0xffff
    .half 0xf69a  # 80001960: sd	t1,360(sp)
    .half 0xffff  # 80001962: .insn	2, 0xffff
    .half 0xf69a  # 80001964: sd	t1,360(sp)
    .half 0xffff  # 80001966: .insn	2, 0xffff
    .half 0xf69a  # 80001968: sd	t1,360(sp)
    .half 0xffff  # 8000196a: .insn	2, 0xffff
    .half 0xf69a  # 8000196c: sd	t1,360(sp)
    .half 0xffff  # 8000196e: .insn	2, 0xffff
    .half 0xf69a  # 80001970: sd	t1,360(sp)
    .half 0xffff  # 80001972: .insn	2, 0xffff
    .half 0xf69a  # 80001974: sd	t1,360(sp)
    .half 0xffff  # 80001976: .insn	2, 0xffff
    .half 0xf69a  # 80001978: sd	t1,360(sp)
    .half 0xffff  # 8000197a: .insn	2, 0xffff
    .half 0xf69a  # 8000197c: sd	t1,360(sp)
    .half 0xffff  # 8000197e: .insn	2, 0xffff
    .half 0xf69a  # 80001980: sd	t1,360(sp)
    .half 0xffff  # 80001982: .insn	2, 0xffff
    .half 0xf69a  # 80001984: sd	t1,360(sp)
    .half 0xffff  # 80001986: .insn	2, 0xffff
    .half 0xf69a  # 80001988: sd	t1,360(sp)
    .half 0xffff  # 8000198a: .insn	2, 0xffff
    .half 0xf69a  # 8000198c: sd	t1,360(sp)
    .half 0xffff  # 8000198e: .insn	2, 0xffff
    .half 0xf69a  # 80001990: sd	t1,360(sp)
    .half 0xffff  # 80001992: .insn	2, 0xffff
    .half 0xf69a  # 80001994: sd	t1,360(sp)
    .half 0xffff  # 80001996: .insn	2, 0xffff
    .half 0xf69a  # 80001998: sd	t1,360(sp)
    .half 0xffff  # 8000199a: .insn	2, 0xffff
    .half 0xf69a  # 8000199c: sd	t1,360(sp)
    .half 0xffff  # 8000199e: .insn	2, 0xffff
    .half 0xf69a  # 800019a0: sd	t1,360(sp)
    .half 0xffff  # 800019a2: .insn	2, 0xffff
    .half 0xf69a  # 800019a4: sd	t1,360(sp)
    .half 0xffff  # 800019a6: .insn	2, 0xffff
    .half 0xf69a  # 800019a8: sd	t1,360(sp)
    .half 0xffff  # 800019aa: .insn	2, 0xffff
    .half 0xf69a  # 800019ac: sd	t1,360(sp)
    .half 0xffff  # 800019ae: .insn	2, 0xffff
    .half 0xf69a  # 800019b0: sd	t1,360(sp)
    .half 0xffff  # 800019b2: .insn	2, 0xffff
    .half 0xf69a  # 800019b4: sd	t1,360(sp)
    .half 0xffff  # 800019b6: .insn	2, 0xffff
    .half 0xf69a  # 800019b8: sd	t1,360(sp)
    .half 0xffff  # 800019ba: .insn	2, 0xffff
    .half 0xf69a  # 800019bc: sd	t1,360(sp)
    .half 0xffff  # 800019be: .insn	2, 0xffff
    .half 0xf69a  # 800019c0: sd	t1,360(sp)
    .half 0xffff  # 800019c2: .insn	2, 0xffff
    .half 0xf69a  # 800019c4: sd	t1,360(sp)
    .half 0xffff  # 800019c6: .insn	2, 0xffff
    .half 0xf950  # 800019c8: sd	a2,176(a0)
    .half 0xffff  # 800019ca: .insn	2, 0xffff
    .half 0xf984  # 800019cc: sd	s1,48(a1)
    .half 0xffff  # 800019ce: .insn	2, 0xffff
    .half 0xf950  # 800019d0: sd	a2,176(a0)
    .half 0xffff  # 800019d2: .insn	2, 0xffff
    .half 0xf69a  # 800019d4: sd	t1,360(sp)
    .half 0xffff  # 800019d6: .insn	2, 0xffff
    .half 0xf69a  # 800019d8: sd	t1,360(sp)
    .half 0xffff  # 800019da: .insn	2, 0xffff
    .half 0xf69a  # 800019dc: sd	t1,360(sp)
    .half 0xffff  # 800019de: .insn	2, 0xffff
    .half 0xf69a  # 800019e0: sd	t1,360(sp)
    .half 0xffff  # 800019e2: .insn	2, 0xffff
    .half 0xf69a  # 800019e4: sd	t1,360(sp)
    .half 0xffff  # 800019e6: .insn	2, 0xffff
    .half 0xf69a  # 800019e8: sd	t1,360(sp)
    .half 0xffff  # 800019ea: .insn	2, 0xffff
    .half 0xf69a  # 800019ec: sd	t1,360(sp)
    .half 0xffff  # 800019ee: .insn	2, 0xffff
    .half 0xf69a  # 800019f0: sd	t1,360(sp)
    .half 0xffff  # 800019f2: .insn	2, 0xffff
    .half 0xf69a  # 800019f4: sd	t1,360(sp)
    .half 0xffff  # 800019f6: .insn	2, 0xffff
    .half 0xf69a  # 800019f8: sd	t1,360(sp)
    .half 0xffff  # 800019fa: .insn	2, 0xffff
    .half 0xf69a  # 800019fc: sd	t1,360(sp)
    .half 0xffff  # 800019fe: .insn	2, 0xffff
    .half 0xf69a  # 80001a00: sd	t1,360(sp)
    .half 0xffff  # 80001a02: .insn	2, 0xffff
    .half 0xf69a  # 80001a04: sd	t1,360(sp)
    .half 0xffff  # 80001a06: .insn	2, 0xffff
    .half 0xf69a  # 80001a08: sd	t1,360(sp)
    .half 0xffff  # 80001a0a: .insn	2, 0xffff
    .half 0xf69a  # 80001a0c: sd	t1,360(sp)
    .half 0xffff  # 80001a0e: .insn	2, 0xffff
    .half 0xf69a  # 80001a10: sd	t1,360(sp)
    .half 0xffff  # 80001a12: .insn	2, 0xffff
    .half 0xfae6  # 80001a14: sd	s9,368(sp)
    .half 0xffff  # 80001a16: .insn	2, 0xffff
    .half 0xf69a  # 80001a18: sd	t1,360(sp)
    .half 0xffff  # 80001a1a: .insn	2, 0xffff
    .half 0xf69a  # 80001a1c: sd	t1,360(sp)
    .half 0xffff  # 80001a1e: .insn	2, 0xffff
    .half 0xf69a  # 80001a20: sd	t1,360(sp)
    .half 0xffff  # 80001a22: .insn	2, 0xffff
    .half 0xf69a  # 80001a24: sd	t1,360(sp)
    .half 0xffff  # 80001a26: .insn	2, 0xffff
    .half 0xf69a  # 80001a28: sd	t1,360(sp)
    .half 0xffff  # 80001a2a: .insn	2, 0xffff
    .half 0xf69a  # 80001a2c: sd	t1,360(sp)
    .half 0xffff  # 80001a2e: .insn	2, 0xffff
    .half 0xf69a  # 80001a30: sd	t1,360(sp)
    .half 0xffff  # 80001a32: .insn	2, 0xffff
    .half 0xf69a  # 80001a34: sd	t1,360(sp)
    .half 0xffff  # 80001a36: .insn	2, 0xffff
    .half 0xf69a  # 80001a38: sd	t1,360(sp)
    .half 0xffff  # 80001a3a: .insn	2, 0xffff
    .half 0xfae6  # 80001a3c: sd	s9,368(sp)
    .half 0xffff  # 80001a3e: .insn	2, 0xffff
    .half 0xf9a8  # 80001a40: sd	a0,112(a1)
    .half 0xffff  # 80001a42: .insn	2, 0xffff
    .half 0xfae6  # 80001a44: sd	s9,368(sp)
    .half 0xffff  # 80001a46: .insn	2, 0xffff
    .half 0xf950  # 80001a48: sd	a2,176(a0)
    .half 0xffff  # 80001a4a: .insn	2, 0xffff
    .half 0xf984  # 80001a4c: sd	s1,48(a1)
    .half 0xffff  # 80001a4e: .insn	2, 0xffff
    .half 0xf950  # 80001a50: sd	a2,176(a0)
    .half 0xffff  # 80001a52: .insn	2, 0xffff
    .zero 8
    .half 0x0000  # 80001a5c: unimp
    .half 0x3ff0  # 80001a5e: fld	fa2,248(a5)
    .half 0x0000  # 80001a60: unimp
    .half 0x0000  # 80001a62: unimp
    .half 0x0000  # 80001a64: unimp
    .half 0x4024  # 80001a66: lw	s1,64(s0)
    .half 0x0000  # 80001a68: unimp
    .half 0x0000  # 80001a6a: unimp
    .half 0x0000  # 80001a6c: unimp
    .half 0x4059  # 80001a6e: c.li	zero,22
    .half 0x0000  # 80001a70: unimp
    .half 0x0000  # 80001a72: unimp
    .half 0x4000  # 80001a74: lw	s0,0(s0)
    .word 0x0000408f  # 80001a76: .insn	4, 0x408f
    .half 0x0000  # 80001a7a: unimp
    .half 0x8800  # 80001a7c: .insn	2, 0x8800
    .word 0x000040c3  # 80001a7e: fmadd.s	ft1,ft0,ft0,ft0,rmm
    .half 0x0000  # 80001a82: unimp
    .half 0x6a00  # 80001a84: ld	s0,16(a2)
    .half 0x40f8  # 80001a86: lw	a4,68(s1)
    .half 0x0000  # 80001a88: unimp
    .half 0x0000  # 80001a8a: unimp
    .half 0x8480  # 80001a8c: .insn	2, 0x8480
    .half 0x412e  # 80001a8e: lw	sp,200(sp)
    .half 0x0000  # 80001a90: unimp
    .half 0x0000  # 80001a92: unimp
    .half 0x12d0  # 80001a94: addi	a2,sp,356
    .word 0x00004163  # 80001a96: bltz	zero,0x80001a98
    .half 0x0000  # 80001a9a: unimp
    .half 0xd784  # 80001a9c: sw	s1,40(a5)
    .word 0x00004197  # 80001a9e: auipc	gp,0x4
    .half 0x0000  # 80001aa2: unimp
    .half 0xcd65  # 80001aa4: beqz	a0,0x80001b9c
    .half 0x41cd  # 80001aa6: li	gp,19
    .half 0xffff  # 80001aa8: .insn	2, 0xffff
    .half 0xffff  # 80001aaa: .insn	2, 0xffff
    .half 0xffff  # 80001aac: .insn	2, 0xffff
    .word 0xffff7fef  # 80001aae: jal	t6,0x7fff9aac
    .half 0xffff  # 80001ab2: .insn	2, 0xffff
    .half 0xffff  # 80001ab4: .insn	2, 0xffff
    .word 0x79fbffef  # 80001ab6: jal	t6,0x800c1a54
    .half 0x509f  # 80001aba: .insn	6, 0x3fd34413509f
    .half 0x4413  # 80001abc
    .half 0x3fd3  # 80001abe
    .word 0x8b60c8b3  # 80001ac0: .insn	4, 0x8b60c8b3
    .half 0x8a28  # 80001ac4: .insn	2, 0x8a28
    .half 0x3fc6  # 80001ac6: fld	ft11,112(sp)
    .half 0x0000  # 80001ac8: unimp
    .half 0x0000  # 80001aca: unimp
    .half 0x0000  # 80001acc: unimp
    .half 0x3ff8  # 80001ace: fld	fa4,248(a5)
    .half 0x4361  # 80001ad0: li	t1,24
    .word 0x87a7636f  # 80001ad2: jal	t1,0x7ff77b4c
    .half 0x3fd2  # 80001ad6: fld	ft11,304(sp)
    .half 0xa371  # 80001ad8: j	0x80002064
    .half 0x0979  # 80001ada: addi	s2,s2,30
    .word 0x400a934f  # 80001adc: fnmadd.s	ft6,fs5,ft0,fs0,rtz
    .half 0x0000  # 80001ae0: unimp
    .half 0x0000  # 80001ae2: unimp
    .half 0x0000  # 80001ae4: unimp
    .half 0x3fe0  # 80001ae6: fld	fs0,248(a5)
    .word 0xfefa39ef  # 80001ae8: jal	s3,0x7ffa5ad6
    .half 0x2e42  # 80001aec: fld	ft8,16(sp)
    .half 0x3fe6  # 80001aee: fld	ft11,120(sp)
    .half 0x5516  # 80001af0: lw	a0,100(sp)
    .half 0xbbb5  # 80001af2: j	0x8000186e
    .half 0x6bb1  # 80001af4: lui	s7,0xc
    .half 0x4002  # 80001af6: .insn	2, 0x4002
    .half 0x0000  # 80001af8: unimp
    .half 0x0000  # 80001afa: unimp
    .half 0x0000  # 80001afc: unimp
    .half 0x402c  # 80001afe: lw	a1,64(s0)
    .half 0x0000  # 80001b00: unimp
    .half 0x0000  # 80001b02: unimp
    .half 0x0000  # 80001b04: unimp
    .half 0x4024  # 80001b06: lw	s1,64(s0)
    .half 0x0000  # 80001b08: unimp
    .half 0x0000  # 80001b0a: unimp
    .half 0x0000  # 80001b0c: unimp
    .half 0x4018  # 80001b0e: lw	a4,0(s0)
    .half 0x0000  # 80001b10: unimp
    .half 0x0000  # 80001b12: unimp
    .half 0x0000  # 80001b14: unimp
    .half 0x4000  # 80001b16: lw	s0,0(s0)
    .half 0x0000  # 80001b18: unimp
    .half 0x0000  # 80001b1a: unimp
    .half 0x0000  # 80001b1c: unimp
    .half 0x3ff0  # 80001b1e: fld	fa2,248(a5)
    .half 0x432d  # 80001b20: li	t1,11
    .half 0xeb1c  # 80001b22: sd	a5,16(a4)
    .half 0x36e2  # 80001b24: fld	fa3,56(sp)
    .half 0x3f1a  # 80001b26: fld	ft10,416(sp)
    .half 0x0000  # 80001b28: unimp
    .half 0x0000  # 80001b2a: unimp
    .half 0x8480  # 80001b2c: .insn	2, 0x8480
    .half 0x412e  # 80001b2e: lw	sp,200(sp)
    .half 0x0000  # 80001b30: unimp
    .half 0x0000  # 80001b32: unimp
    .half 0xcd65  # 80001b34: beqz	a0,0x80001c2c
    .half 0x41cd  # 80001b36: li	gp,19
    .half 0x0000  # 80001b38: unimp
    .half 0x0000  # 80001b3a: unimp
    .half 0xcd65  # 80001b3c: beqz	a0,0x80001c34
    .half 0xc1cd  # 80001b3e: beqz	a1,0x80001be0
    .zero 84
