/*
 * Lossless rebuildable assembly for issue #5958 testcase.
 * Source ELF : case/programs/elf/kmh-v2-vector-replay-min-poc.elf
 * ELF SHA256 : ecaac421bc57f6fab2c8c5946acf9c8e5c345728be4b314538ccd1b96c8e5636
 * Original BIN SHA256 : be312ebce2e5e091d4938e3742d19f6df5c3a95165a5dfcad9f59a782336d34e
 * Notes : Each instruction is emitted as .half/.word so every byte is preserved;
 *         the .text/.rodata/.bss layout matches the original standalone workload.
 */

    .section .text, "ax", @progbits
    .globl _start
_start:
    .word 0x00000413  /* 80000000: li	s0,0 */
    .half 0x6519  /* 80000004: lui	a0,0x6 */
    .word 0x6005051b  /* 80000006: addiw	a0,a0,1536 */
    .word 0x30052073  /* 8000000a: csrs	mstatus,a0 */
    .word 0x00305073  /* 8000000e: csrwi	fcsr,0 */
    .word 0xf1402573  /* 80000012: csrr	a0,mhartid */
    .word 0x0000a217  /* 80000016: auipc	tp,0xa */
    .word 0xfea20213  /* 8000001a: addi	tp,tp,-22 # 8000a000 <_bss_end> */
    .word 0x00150113  /* 8000001e: addi	sp,a0,1 # 6001 <_start-0x7fff9fff> */
    .half 0x0146  /* 80000022: slli	sp,sp,0x11 */
    .half 0x9112  /* 80000024: add	sp,sp,tp */
    .word 0x01151613  /* 80000026: slli	a2,a0,0x11 */
    .half 0x9232  /* 8000002a: add	tp,tp,a2 */
    .word 0x09e000ef  /* 8000002c: jal	ra,800000ca <main> */
    .word 0x00000513  /* 80000030: li	a0,0 */
    .word 0x0005006b  /* 80000034: 0x5006b */
    .half 0xbff5  /* 80000038: j	80000034 <_start+0x34> */
    .word 0x00009697  /* 8000003a: auipc	a3,0x9 */
    .word 0xfc668693  /* 8000003e: addi	a3,a3,-58 # 80009000 <src> */
    .word 0x00008717  /* 80000042: auipc	a4,0x8 */
    .word 0xfbe70713  /* 80000046: addi	a4,a4,-66 # 80008000 <dst> */
    .word 0x03100793  /* 8000004a: li	a5,49 */
    .word 0x0a100593  /* 8000004e: li	a1,161 */
    .word 0x0077861b  /* 80000052: addiw	a2,a5,7 */
    .word 0x00f68023  /* 80000056: sb	a5,0(a3) */
    .word 0x00070023  /* 8000005a: sb	zero,0(a4) */
    .word 0x0ff67793  /* 8000005e: zext.b	a5,a2 */
    .half 0x0685  /* 80000062: addi	a3,a3,1 */
    .half 0x0705  /* 80000064: addi	a4,a4,1 */
    .word 0xfeb796e3  /* 80000066: bne	a5,a1,80000052 <init_data+0x18> */
    .half 0x8082  /* 8000006a: ret */
    .half 0x87aa  /* 8000006c: mv	a5,a0 */
    .half 0x853e  /* 8000006e: mv	a0,a5 */
    .word 0x0005006b  /* 80000070: 0x5006b */
    .half 0x872a  /* 80000074: mv	a4,a0 */
    .half 0x87ae  /* 80000076: mv	a5,a1 */
    .half 0x46c1  /* 80000078: li	a3,16 */
    .half 0x8536  /* 8000007a: mv	a0,a3 */
    .word 0x0c0572d7  /* 8000007c: 0xc0572d7 */
    .half 0x8596  /* 80000080: mv	a1,t0 */
    .word 0x02d59f63  /* 80000082: bne	a1,a3,800000c0 <vector_roundtrip_once+0x4c> */
    .half 0x4801  /* 80000086: li	a6,0 */
    .half 0xc205  /* 80000088: beqz	a2,800000a8 <vector_roundtrip_once+0x34> */
    .word 0x30002873  /* 8000008a: csrr	a6,mstatus */
    .word 0xfffde6b7  /* 8000008e: lui	a3,0xfffde */
    .word 0x1ff68693  /* 80000092: addi	a3,a3,511 # fffffffffffde1ff <_pmem_end+0xffffffff3ffde1ff> */
    .word 0x000215b7  /* 80000096: lui	a1,0x21 */
    .word 0x00d876b3  /* 8000009a: and	a3,a6,a3 */
    .word 0xe0058593  /* 8000009e: addi	a1,a1,-512 # 20e00 <_start-0x7ffdf200> */
    .half 0x8ecd  /* 800000a2: or	a3,a3,a1 */
    .word 0x30069073  /* 800000a4: csrw	mstatus,a3 */
    .half 0x853a  /* 800000a8: mv	a0,a4 */
    .word 0x02050407  /* 800000aa: 0x2050407 */
    .half 0x85be  /* 800000ae: mv	a1,a5 */
    .word 0x02058427  /* 800000b0: 0x2058427 */
    .word 0x0330000f  /* 800000b4: fence	rw,rw */
    .half 0xc219  /* 800000b8: beqz	a2,800000be <vector_roundtrip_once+0x4a> */
    .word 0x30081073  /* 800000ba: csrw	mstatus,a6 */
    .half 0x8082  /* 800000be: ret */
    .half 0x1141  /* 800000c0: addi	sp,sp,-16 */
    .half 0x4509  /* 800000c2: li	a0,2 */
    .half 0xe406  /* 800000c4: sd	ra,8(sp) */
    .word 0xfa7ff0ef  /* 800000c6: jal	ra,8000006c <finish> */
    .half 0x1101  /* 800000ca: addi	sp,sp,-32 */
    .half 0xec06  /* 800000cc: sd	ra,24(sp) */
    .half 0xe822  /* 800000ce: sd	s0,16(sp) */
    .half 0xe426  /* 800000d0: sd	s1,8(sp) */
    .half 0xe04a  /* 800000d2: sd	s2,0(sp) */
    .half 0x47fd  /* 800000d4: li	a5,31 */
    .half 0x52fd  /* 800000d6: li	t0,-1 */
    .word 0x3bf29073  /* 800000d8: csrw	pmpaddr15,t0 */
    .half 0x17e2  /* 800000dc: slli	a5,a5,0x38 */
    .word 0x3a279073  /* 800000de: csrw	pmpcfg2,a5 */
    .word 0x12000073  /* 800000e2: sfence.vma */
    .half 0x4785  /* 800000e6: li	a5,1 */
    .half 0x853e  /* 800000e8: mv	a0,a5 */
    .word 0x0c0572d7  /* 800000ea: 0xc0572d7 */
    .half 0x8716  /* 800000ee: mv	a4,t0 */
    .word 0x00f70563  /* 800000f0: beq	a4,a5,800000fa <main+0x30> */
    .half 0x4509  /* 800000f4: li	a0,2 */
    .word 0xf77ff0ef  /* 800000f6: jal	ra,8000006c <finish> */
    .word 0x18001073  /* 800000fa: csrw	satp,zero */
    .word 0x12000073  /* 800000fe: sfence.vma */
    .word 0x00009497  /* 80000102: auipc	s1,0x9 */
    .word 0xefe48493  /* 80000106: addi	s1,s1,-258 # 80009000 <src> */
    .word 0xf31ff0ef  /* 8000010a: jal	ra,8000003a <init_data> */
    .word 0x00008417  /* 8000010e: auipc	s0,0x8 */
    .word 0xef240413  /* 80000112: addi	s0,s0,-270 # 80008000 <dst> */
    .half 0x4601  /* 80000116: li	a2,0 */
    .half 0x85a2  /* 80000118: mv	a1,s0 */
    .half 0x8526  /* 8000011a: mv	a0,s1 */
    .word 0xf59ff0ef  /* 8000011c: jal	ra,80000074 <vector_roundtrip_once> */
    .word 0x00008917  /* 80000120: auipc	s2,0x8 */
    .word 0xef090913  /* 80000124: addi	s2,s2,-272 # 80008010 <dst+0x10> */
    .half 0x8726  /* 80000128: mv	a4,s1 */
    .half 0x87a2  /* 8000012a: mv	a5,s0 */
    .word 0x00074603  /* 8000012c: lbu	a2,0(a4) */
    .word 0x0007c683  /* 80000130: lbu	a3,0(a5) */
    .word 0x1ad61463  /* 80000134: bne	a2,a3,800002dc <main+0x212> */
    .half 0x0785  /* 80000138: addi	a5,a5,1 */
    .half 0x0705  /* 8000013a: addi	a4,a4,1 */
    .word 0xff2798e3  /* 8000013c: bne	a5,s2,8000012c <main+0x62> */
    .word 0xefbff0ef  /* 80000140: jal	ra,8000003a <init_data> */
    .word 0x00003817  /* 80000144: auipc	a6,0x3 */
    .word 0xebc80813  /* 80000148: addi	a6,a6,-324 # 80003000 <root_pt> */
    .word 0x00004717  /* 8000014c: auipc	a4,0x4 */
    .word 0xeb470713  /* 80000150: addi	a4,a4,-332 # 80004000 <cross_dst> */
    .half 0x87c2  /* 80000154: mv	a5,a6 */
    .word 0x0007b023  /* 80000156: sd	zero,0(a5) */
    .half 0x07a1  /* 8000015a: addi	a5,a5,8 */
    .word 0xfee79de3  /* 8000015c: bne	a5,a4,80000156 <main+0x8c> */
    .word 0x00002897  /* 80000160: auipc	a7,0x2 */
    .word 0xea088893  /* 80000164: addi	a7,a7,-352 # 80002000 <l1_pt> */
    .word 0x00003717  /* 80000168: auipc	a4,0x3 */
    .word 0xe9870713  /* 8000016c: addi	a4,a4,-360 # 80003000 <root_pt> */
    .half 0x87c6  /* 80000170: mv	a5,a7 */
    .word 0x0007b023  /* 80000172: sd	zero,0(a5) */
    .half 0x07a1  /* 80000176: addi	a5,a5,8 */
    .word 0xfee79de3  /* 80000178: bne	a5,a4,80000172 <main+0xa8> */
    .word 0x00001697  /* 8000017c: auipc	a3,0x1 */
    .word 0xe8468693  /* 80000180: addi	a3,a3,-380 # 80001000 <l0_pt> */
    .word 0x00002717  /* 80000184: auipc	a4,0x2 */
    .word 0xe7c70713  /* 80000188: addi	a4,a4,-388 # 80002000 <l1_pt> */
    .half 0x87b6  /* 8000018c: mv	a5,a3 */
    .word 0x0007b023  /* 8000018e: sd	zero,0(a5) */
    .half 0x07a1  /* 80000192: addi	a5,a5,8 */
    .word 0xfee79de3  /* 80000194: bne	a5,a4,8000018e <main+0xc4> */
    .word 0x00005797  /* 80000198: auipc	a5,0x5 */
    .word 0xe6878793  /* 8000019c: addi	a5,a5,-408 # 80005000 <cross_dst+0x1000> */
    .half 0x83b1  /* 800001a0: srli	a5,a5,0xc */
    .word 0x00006597  /* 800001a2: auipc	a1,0x6 */
    .word 0xe5e58593  /* 800001a6: addi	a1,a1,-418 # 80006000 <cross_src> */
    .word 0x00007617  /* 800001aa: auipc	a2,0x7 */
    .word 0xe5660613  /* 800001ae: addi	a2,a2,-426 # 80007000 <cross_src+0x1000> */
    .word 0x00004717  /* 800001b2: auipc	a4,0x4 */
    .word 0xe4e70713  /* 800001b6: addi	a4,a4,-434 # 80004000 <cross_dst> */
    .half 0x07aa  /* 800001ba: slli	a5,a5,0xa */
    .word 0x00c8de93  /* 800001bc: srli	t4,a7,0xc */
    .word 0x00c6de13  /* 800001c0: srli	t3,a3,0xc */
    .word 0x00c4d313  /* 800001c4: srli	t1,s1,0xc */
    .word 0x00c45513  /* 800001c8: srli	a0,s0,0xc */
    .word 0x0cf7e793  /* 800001cc: ori	a5,a5,207 */
    .half 0x81b1  /* 800001d0: srli	a1,a1,0xc */
    .half 0x8231  /* 800001d2: srli	a2,a2,0xc */
    .half 0x8331  /* 800001d4: srli	a4,a4,0xc */
    .word 0x10f6b423  /* 800001d6: sd	a5,264(a3) */
    .half 0x0eaa  /* 800001da: slli	t4,t4,0xa */
    .half 0x0e2a  /* 800001dc: slli	t3,t3,0xa */
    .half 0x032a  /* 800001de: slli	t1,t1,0xa */
    .half 0x052a  /* 800001e0: slli	a0,a0,0xa */
    .half 0x05aa  /* 800001e2: slli	a1,a1,0xa */
    .half 0x062a  /* 800001e4: slli	a2,a2,0xa */
    .half 0x072a  /* 800001e6: slli	a4,a4,0xa */
    .word 0x20000fb7  /* 800001e8: lui	t6,0x20000 */
    .half 0x57fd  /* 800001ec: li	a5,-1 */
    .word 0x001eee93  /* 800001ee: ori	t4,t4,1 */
    .word 0x001e6e13  /* 800001f2: ori	t3,t3,1 */
    .word 0x0cf36313  /* 800001f6: ori	t1,t1,207 */
    .word 0x0cf56513  /* 800001fa: ori	a0,a0,207 */
    .word 0x0cf5e593  /* 800001fe: ori	a1,a1,207 */
    .word 0x0cf66613  /* 80000202: ori	a2,a2,207 */
    .word 0x0cf76713  /* 80000206: ori	a4,a4,207 */
    .word 0x00c85f13  /* 8000020a: srli	t5,a6,0xc */
    .word 0x0cff8f93  /* 8000020e: addi	t6,t6,207 # 200000cf <_start-0x5fffff31> */
    .half 0x17fe  /* 80000212: slli	a5,a5,0x3f */
    .word 0x01f83823  /* 80000214: sd	t6,16(a6) */
    .word 0x13d83023  /* 80000218: sd	t4,288(a6) */
    .word 0x01c8b423  /* 8000021c: sd	t3,8(a7) */
    .word 0x0066b023  /* 80000220: sd	t1,0(a3) */
    .half 0xe688  /* 80000224: sd	a0,8(a3) */
    .half 0xe2cc  /* 80000226: sd	a1,128(a3) */
    .half 0xe6d0  /* 80000228: sd	a2,136(a3) */
    .word 0x10e6b023  /* 8000022a: sd	a4,256(a3) */
    .word 0x00ff67b3  /* 8000022e: or	a5,t5,a5 */
    .word 0x18079073  /* 80000232: csrw	satp,a5 */
    .word 0x12000073  /* 80000236: sfence.vma */
    .word 0x009005b7  /* 8000023a: lui	a1,0x900 */
    .word 0x20158593  /* 8000023e: addi	a1,a1,513 # 900201 <_start-0x7f6ffdff> */
    .word 0x04801537  /* 80000242: lui	a0,0x4801 */
    .half 0x4605  /* 80000246: li	a2,1 */
    .half 0x05b2  /* 80000248: slli	a1,a1,0xc */
    .half 0x0526  /* 8000024a: slli	a0,a0,0x9 */
    .word 0xe29ff0ef  /* 8000024c: jal	ra,80000074 <vector_roundtrip_once> */
    .word 0x00044703  /* 80000250: lbu	a4,0(s0) */
    .word 0x0004c783  /* 80000254: lbu	a5,0(s1) */
    .word 0x08f71263  /* 80000258: bne	a4,a5,800002dc <main+0x212> */
    .half 0x0405  /* 8000025c: addi	s0,s0,1 */
    .half 0x0485  /* 8000025e: addi	s1,s1,1 */
    .word 0xff2418e3  /* 80000260: bne	s0,s2,80000250 <main+0x186> */
    .word 0x00007497  /* 80000264: auipc	s1,0x7 */
    .word 0xd9448493  /* 80000268: addi	s1,s1,-620 # 80006ff8 <cross_src+0xff8> */
    .half 0x8726  /* 8000026c: mv	a4,s1 */
    .word 0x06100793  /* 8000026e: li	a5,97 */
    .word 0x0d100613  /* 80000272: li	a2,209 */
    .word 0x0077869b  /* 80000276: addiw	a3,a5,7 */
    .word 0x00f70023  /* 8000027a: sb	a5,0(a4) */
    .word 0x0ff6f793  /* 8000027e: zext.b	a5,a3 */
    .half 0x0705  /* 80000282: addi	a4,a4,1 */
    .word 0xfec799e3  /* 80000284: bne	a5,a2,80000276 <main+0x1ac> */
    .word 0x00005417  /* 80000288: auipc	s0,0x5 */
    .word 0xd7040413  /* 8000028c: addi	s0,s0,-656 # 80004ff8 <cross_dst+0xff8> */
    .word 0x00005917  /* 80000290: auipc	s2,0x5 */
    .word 0xd7890913  /* 80000294: addi	s2,s2,-648 # 80005008 <cross_dst+0x1008> */
    .half 0x87a2  /* 80000298: mv	a5,s0 */
    .word 0x00078023  /* 8000029a: sb	zero,0(a5) */
    .half 0x0785  /* 8000029e: addi	a5,a5,1 */
    .word 0xff279de3  /* 800002a0: bne	a5,s2,8000029a <main+0x1d0> */
    .half 0x4605  /* 800002a4: li	a2,1 */
    .word 0x00000597  /* 800002a6: auipc	a1,0x0 */
    .word 0x0425b583  /* 800002aa: ld	a1,66(a1) # 800002e8 <main+0x21e> */
    .word 0x00000517  /* 800002ae: auipc	a0,0x0 */
    .word 0x04253503  /* 800002b2: ld	a0,66(a0) # 800002f0 <main+0x226> */
    .word 0xdbfff0ef  /* 800002b6: jal	ra,80000074 <vector_roundtrip_once> */
    .word 0x18001073  /* 800002ba: csrw	satp,zero */
    .word 0x12000073  /* 800002be: sfence.vma */
    .word 0x00044703  /* 800002c2: lbu	a4,0(s0) */
    .word 0x0004c783  /* 800002c6: lbu	a5,0(s1) */
    .word 0x00f71963  /* 800002ca: bne	a4,a5,800002dc <main+0x212> */
    .half 0x0405  /* 800002ce: addi	s0,s0,1 */
    .half 0x0485  /* 800002d0: addi	s1,s1,1 */
    .word 0xff2418e3  /* 800002d2: bne	s0,s2,800002c2 <main+0x1f8> */
    .half 0x4501  /* 800002d6: li	a0,0 */
    .word 0xd95ff0ef  /* 800002d8: jal	ra,8000006c <finish> */
    .half 0x4505  /* 800002dc: li	a0,1 */
    .word 0xd8fff0ef  /* 800002de: jal	ra,8000006c <finish> */

    .section .rodata, "a", @progbits
    .p2align 3
    .quad 0x0000000900220ff8  /* 0x800002e8 page-table entry */
    .quad 0x0000000900210ff8  /* 0x800002f0 page-table entry */

    .section .bss, "aw", @nobits
    .p2align 12
    .zero 0x9000  /* 0x80001000..0x8000a000 page tables and buffers */
