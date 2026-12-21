/*
 * Lossless disassembly of lcofip-lost-poc-riscv64-xs.elf from issue-6497
 * attachment source/lcofip-lost-poc-results.zip.
 * ELF SHA256 : cc5328711ee154f00b263d4e1fb5d8fa1341232bd49d57980f3b57ab94a3c8c0
 * BIN SHA256 : 23e404d75883e8f371438dc9a32995b516ae18b3438702176a683f2d14d1572e
 * ISA string : rv64imafdcb_zicsr_zifencei_zmmul_zaamo_zalrsc_zca_zcd_zba_zbb_zbc_zbkb_zbkc_zbkx_zbs_zkn_zknd_zkne_zknh_zkr_zks_zksed_zksh_zkt
 * Notes      : Each instruction/data word is emitted from the original
 *              ELF/BIN bytes via .half/.word/.byte so every original byte is preserved.
 */
    .section .text, "ax", @progbits
    .balign 2
    .globl _start
_start:
    .word 0x00000093  # li	ra,0
    .word 0x00000113  # li	sp,0
    .word 0x00000193  # li	gp,0
    .word 0x00000213  # li	tp,0
    .word 0x00000293  # li	t0,0
    .word 0x00000313  # li	t1,0
    .word 0x00000393  # li	t2,0
    .word 0x00000413  # li	s0,0
    .word 0x00000493  # li	s1,0
    .word 0x00000513  # li	a0,0
    .word 0x00000593  # li	a1,0
    .word 0x00000613  # li	a2,0
    .word 0x00000693  # li	a3,0
    .word 0x00000713  # li	a4,0
    .word 0x00000793  # li	a5,0
    .word 0x00000813  # li	a6,0
    .word 0x00000893  # li	a7,0
    .word 0x00000913  # li	s2,0
    .word 0x00000993  # li	s3,0
    .word 0x00000a13  # li	s4,0
    .word 0x00000a93  # li	s5,0
    .word 0x00000b13  # li	s6,0
    .word 0x00000b93  # li	s7,0
    .word 0x00000c13  # li	s8,0
    .word 0x00000c93  # li	s9,0
    .word 0x00000d13  # li	s10,0
    .word 0x00000d93  # li	s11,0
    .word 0x00000e13  # li	t3,0
    .word 0x00000e93  # li	t4,0
    .word 0x00000f13  # li	t5,0
    .word 0x00000f93  # li	t6,0
    .half 0x6509  # lui	a0,0x2
    .word 0x30052073  # csrs	mstatus,a0
    .word 0x00305073  # csrwi	fcsr,0
    .word 0xf0000053  # fmv.w.x	ft0,zero
    .word 0xf00000d3  # fmv.w.x	ft1,zero
    .word 0xf0000153  # fmv.w.x	ft2,zero
    .word 0xf00001d3  # fmv.w.x	ft3,zero
    .word 0xf0000253  # fmv.w.x	ft4,zero
    .word 0xf00002d3  # fmv.w.x	ft5,zero
    .word 0xf0000353  # fmv.w.x	ft6,zero
    .word 0xf00003d3  # fmv.w.x	ft7,zero
    .word 0xf0000453  # fmv.w.x	fs0,zero
    .word 0xf00004d3  # fmv.w.x	fs1,zero
    .word 0xf0000553  # fmv.w.x	fa0,zero
    .word 0xf00005d3  # fmv.w.x	fa1,zero
    .word 0xf0000653  # fmv.w.x	fa2,zero
    .word 0xf00006d3  # fmv.w.x	fa3,zero
    .word 0xf0000753  # fmv.w.x	fa4,zero
    .word 0xf00007d3  # fmv.w.x	fa5,zero
    .word 0xf0000853  # fmv.w.x	fa6,zero
    .word 0xf00008d3  # fmv.w.x	fa7,zero
    .word 0xf0000953  # fmv.w.x	fs2,zero
    .word 0xf00009d3  # fmv.w.x	fs3,zero
    .word 0xf0000a53  # fmv.w.x	fs4,zero
    .word 0xf0000ad3  # fmv.w.x	fs5,zero
    .word 0xf0000b53  # fmv.w.x	fs6,zero
    .word 0xf0000bd3  # fmv.w.x	fs7,zero
    .word 0xf0000c53  # fmv.w.x	fs8,zero
    .word 0xf0000cd3  # fmv.w.x	fs9,zero
    .word 0xf0000d53  # fmv.w.x	fs10,zero
    .word 0xf0000dd3  # fmv.w.x	fs11,zero
    .word 0xf0000e53  # fmv.w.x	ft8,zero
    .word 0xf0000ed3  # fmv.w.x	ft9,zero
    .word 0xf0000f53  # fmv.w.x	ft10,zero
    .word 0xf0000fd3  # fmv.w.x	ft11,zero
    .word 0x00002297  # auipc	t0,0x2
    .word 0xefa28293  # addi	t0,t0,-262 # 80002000 <_stack_top>
    .word 0x0000a317  # auipc	t1,0xa
    .word 0xef230313  # addi	t1,t1,-270 # 8000a000 <_stack_pointer>
    .word 0x40530e33  # sub	t3,t1,t0
    .word 0xf1402ef3  # csrr	t4,mhartid
    .word 0x03de0f33  # mul	t5,t3,t4
    .word 0x006f0133  # add	sp,t5,t1
    .word 0x4b2000ef  # jal	800005d8 <_trm_init>
run_csrrc_mip_c11:
    .half 0x1141  # addi	sp,sp,-16
    .half 0xe022  # sd	s0,0(sp)
    .half 0xe406  # sd	ra,8(sp)
    .half 0x0800  # addi	s0,sp,16
    .word 0x34401073  # csrw	mip,zero
    .word 0x32b51073  # csrw	mhpmevent11,a0
    .word 0xb0b59073  # csrw	mhpmcounter11,a1
    .word 0x34463073  # csrc	mip,a2
    .word 0x34463073  # csrc	mip,a2
    .word 0x34463073  # csrc	mip,a2
    .word 0x34463073  # csrc	mip,a2
    .word 0xb0b02873  # csrr	a6,mhpmcounter11
    .word 0x32b02373  # csrr	t1,mhpmevent11
    .word 0x344028f3  # csrr	a7,mip
    .word 0x0066b023  # sd	t1,0(a3)
    .half 0x60a2  # ld	ra,8(sp)
    .half 0x6402  # ld	s0,0(sp)
    .word 0x01173023  # sd	a7,0(a4)
    .word 0x0107b023  # sd	a6,0(a5)
    .half 0x0141  # addi	sp,sp,16
    .half 0x8082  # ret
run_csrrc_sip_c11:
    .half 0x1141  # addi	sp,sp,-16
    .half 0xe022  # sd	s0,0(sp)
    .half 0xe406  # sd	ra,8(sp)
    .half 0x0800  # addi	s0,sp,16
    .word 0x34401073  # csrw	mip,zero
    .word 0x32b51073  # csrw	mhpmevent11,a0
    .word 0xb0b59073  # csrw	mhpmcounter11,a1
    .word 0x14463073  # csrc	sip,a2
    .word 0x14463073  # csrc	sip,a2
    .word 0x14463073  # csrc	sip,a2
    .word 0x14463073  # csrc	sip,a2
    .word 0xb0b02873  # csrr	a6,mhpmcounter11
    .word 0x32b02373  # csrr	t1,mhpmevent11
    .word 0x344028f3  # csrr	a7,mip
    .word 0x0066b023  # sd	t1,0(a3)
    .half 0x60a2  # ld	ra,8(sp)
    .half 0x6402  # ld	s0,0(sp)
    .word 0x01173023  # sd	a7,0(a4)
    .word 0x0107b023  # sd	a6,0(a5)
    .half 0x0141  # addi	sp,sp,16
    .half 0x8082  # ret
run_csrrc_mscr_c11:
    .half 0x1141  # addi	sp,sp,-16
    .half 0xe022  # sd	s0,0(sp)
    .half 0xe406  # sd	ra,8(sp)
    .half 0x0800  # addi	s0,sp,16
    .word 0x34401073  # csrw	mip,zero
    .word 0x32b51073  # csrw	mhpmevent11,a0
    .word 0xb0b59073  # csrw	mhpmcounter11,a1
    .word 0x34063073  # csrc	mscratch,a2
    .word 0x34063073  # csrc	mscratch,a2
    .word 0x34063073  # csrc	mscratch,a2
    .word 0x34063073  # csrc	mscratch,a2
    .word 0xb0b02873  # csrr	a6,mhpmcounter11
    .word 0x32b02373  # csrr	t1,mhpmevent11
    .word 0x344028f3  # csrr	a7,mip
    .word 0x0066b023  # sd	t1,0(a3)
    .half 0x60a2  # ld	ra,8(sp)
    .half 0x6402  # ld	s0,0(sp)
    .word 0x01173023  # sd	a7,0(a4)
    .word 0x0107b023  # sd	a6,0(a5)
    .half 0x0141  # addi	sp,sp,16
    .half 0x8082  # ret
run_nop_c11:
    .half 0x1141  # addi	sp,sp,-16
    .half 0xe022  # sd	s0,0(sp)
    .half 0xe406  # sd	ra,8(sp)
    .half 0x0800  # addi	s0,sp,16
    .word 0x34401073  # csrw	mip,zero
    .word 0x32b51073  # csrw	mhpmevent11,a0
    .word 0xb0b59073  # csrw	mhpmcounter11,a1
    .half 0x0001  # nop
    .half 0x0001  # nop
    .half 0x0001  # nop
    .half 0x0001  # nop
    .word 0xb0b02873  # csrr	a6,mhpmcounter11
    .word 0x32b02373  # csrr	t1,mhpmevent11
    .word 0x344028f3  # csrr	a7,mip
    .word 0x0066b023  # sd	t1,0(a3)
    .half 0x60a2  # ld	ra,8(sp)
    .half 0x6402  # ld	s0,0(sp)
    .word 0x01173023  # sd	a7,0(a4)
    .word 0x0107b023  # sd	a6,0(a5)
    .half 0x0141  # addi	sp,sp,16
    .half 0x8082  # ret
sweep:
    .half 0x715d  # addi	sp,sp,-80
    .half 0xe0a2  # sd	s0,64(sp)
    .half 0x0880  # addi	s0,sp,80
    .half 0xfc26  # sd	s1,56(sp)
    .half 0xf44e  # sd	s3,40(sp)
    .half 0x84b2  # mv	s1,a2
    .half 0xf052  # sd	s4,32(sp)
    .half 0xe486  # sd	ra,72(sp)
    .half 0x89aa  # mv	s3,a0
    .word 0xfc840793  # addi	a5,s0,-56
    .half 0x852e  # mv	a0,a1
    .word 0xfc040713  # addi	a4,s0,-64
    .word 0xfb840693  # addi	a3,s0,-72
    .half 0x8a2e  # mv	s4,a1
    .half 0x4609  # li	a2,2
    .half 0x4581  # li	a1,0
    .half 0x9982  # jalr	s3
    .word 0xfc843783  # ld	a5,-56(s0)
    .word 0x12c00693  # li	a3,300
    .word 0x0204b423  # sd	zero,40(s1)
    .word 0x00478713  # addi	a4,a5,4
    .word 0x0ad75733  # minu	a4,a4,a3
    .half 0xe498  # sd	a4,8(s1)
    .word 0x0204b023  # sd	zero,32(s1)
    .word 0x0004bc23  # sd	zero,24(s1)
    .word 0x0004b823  # sd	zero,16(s1)
    .half 0xe09c  # sd	a5,0(s1)
    .half 0x5771  # li	a4,-4
    .word 0x06e78463  # beq	a5,a4,800002e8 <sweep+0xb6>
    .half 0xf84a  # sd	s2,48(sp)
    .half 0x4905  # li	s2,1
    .half 0xa01d  # j	800002ae <sweep+0x7c>
    .half 0x689c  # ld	a5,16(s1)
    .half 0x0785  # addi	a5,a5,1
    .half 0xe89c  # sd	a5,16(s1)
    .word 0x03271793  # slli	a5,a4,0x32
    .word 0x0007c963  # bltz	a5,800002a6 <sweep+0x74>
    .half 0x6c9c  # ld	a5,24(s1)
    .half 0x7498  # ld	a4,40(s1)
    .half 0x0785  # addi	a5,a5,1
    .half 0xec9c  # sd	a5,24(s1)
    .half 0xe319  # bnez	a4,800002a6 <sweep+0x74>
    .word 0x0324b423  # sd	s2,40(s1)
    .half 0x649c  # ld	a5,8(s1)
    .half 0x0905  # addi	s2,s2,1
    .word 0x0327ee63  # bltu	a5,s2,800002e6 <sweep+0xb4>
    .word 0xfc840793  # addi	a5,s0,-56
    .word 0xfc040713  # addi	a4,s0,-64
    .word 0xfb840693  # addi	a3,s0,-72
    .half 0x4609  # li	a2,2
    .word 0x412005b3  # neg	a1,s2
    .half 0x8552  # mv	a0,s4
    .half 0x9982  # jalr	s3
    .word 0xfb843783  # ld	a5,-72(s0)
    .word 0xfc043703  # ld	a4,-64(s0)
    .word 0xfa07cfe3  # bltz	a5,8000028a <sweep+0x58>
    .word 0x03271793  # slli	a5,a4,0x32
    .word 0xfc07d9e3  # bgez	a5,800002a6 <sweep+0x74>
    .half 0x709c  # ld	a5,32(s1)
    .half 0x0905  # addi	s2,s2,1
    .half 0x0785  # addi	a5,a5,1
    .half 0xf09c  # sd	a5,32(s1)
    .half 0x649c  # ld	a5,8(s1)
    .word 0xfd27f6e3  # bgeu	a5,s2,800002ae <sweep+0x7c>
    .half 0x7942  # ld	s2,48(sp)
    .half 0x60a6  # ld	ra,72(sp)
    .half 0x6406  # ld	s0,64(sp)
    .half 0x74e2  # ld	s1,56(sp)
    .half 0x79a2  # ld	s3,40(sp)
    .half 0x7a02  # ld	s4,32(sp)
    .half 0x6161  # addi	sp,sp,80
    .half 0x8082  # ret
report:
    .half 0x1141  # addi	sp,sp,-16
    .half 0xe022  # sd	s0,0(sp)
    .half 0xe406  # sd	ra,8(sp)
    .half 0x0800  # addi	s0,sp,16
    .half 0x6402  # ld	s0,0(sp)
    .word 0x0285b883  # ld	a7,40(a1)
    .word 0x0205b803  # ld	a6,32(a1)
    .half 0x6d9c  # ld	a5,24(a1)
    .half 0x6998  # ld	a4,16(a1)
    .half 0x6594  # ld	a3,8(a1)
    .half 0x6190  # ld	a2,0(a1)
    .half 0x60a2  # ld	ra,8(sp)
    .half 0x85aa  # mv	a1,a0
    .word 0x00001517  # auipc	a0,0x1
    .word 0x52c50513  # addi	a0,a0,1324 # 80001840 <printf_+0x44>
    .half 0x0141  # addi	sp,sp,16
    .word 0x4de0106f  # j	800017fc <printf_>
    .section .text.startup, "ax", @progbits
    .balign 2
main:
    .half 0x710d  # addi	sp,sp,-352
    .half 0xeaa2  # sd	s0,336(sp)
    .half 0xee86  # sd	ra,344(sp)
    .half 0xe6a6  # sd	s1,328(sp)
    .half 0xe2ca  # sd	s2,320(sp)
    .half 0xfe4e  # sd	s3,312(sp)
    .half 0xfa52  # sd	s4,304(sp)
    .half 0xf656  # sd	s5,296(sp)
    .half 0xf25a  # sd	s6,288(sp)
    .half 0xee5e  # sd	s7,280(sp)
    .half 0x1280  # addi	s0,sp,352
    .word 0x00001517  # auipc	a0,0x1
    .word 0x58850513  # addi	a0,a0,1416 # 800018c0 <printf_+0xc4>
    .word 0x4bc010ef  # jal	800017fc <printf_>
    .word 0x320025f3  # csrr	a1,mcountinhibit
    .word 0x30302673  # csrr	a2,mideleg
    .word 0x304026f3  # csrr	a3,mie
    .word 0x34402773  # csrr	a4,mip
    .word 0xda0027f3  # csrr	a5,scountovf
    .word 0x00001517  # auipc	a0,0x1
    .word 0x59850513  # addi	a0,a0,1432 # 800018f0 <printf_+0xf4>
    .word 0x49c010ef  # jal	800017fc <printf_>
    .half 0x4781  # li	a5,0
    .word 0x30479073  # csrw	mie,a5
    .word 0x32079073  # csrw	mcountinhibit,a5
    .half 0x4799  # li	a5,6
    .half 0x4a11  # li	s4,4
    .half 0x4909  # li	s2,2
    .word 0xeaf43823  # sd	a5,-336(s0)
    .word 0xeb443423  # sd	s4,-344(s0)
    .word 0xeb243c23  # sd	s2,-328(s0)
    .word 0xea840493  # addi	s1,s0,-344
    .word 0xec040b93  # addi	s7,s0,-320
    .half 0x4b01  # li	s6,0
    .half 0x609c  # ld	a5,0(s1)
    .half 0x4701  # li	a4,0
    .word 0x34401073  # csrw	mip,zero
    .word 0x32b79073  # csrw	mhpmevent11,a5
    .word 0xb0b71073  # csrw	mhpmcounter11,a4
    .word 0x34493073  # csrc	mip,s2
    .word 0x34493073  # csrc	mip,s2
    .word 0x34493073  # csrc	mip,s2
    .word 0x34493073  # csrc	mip,s2
    .word 0xb0b029f3  # csrr	s3,mhpmcounter11
    .word 0x32b026f3  # csrr	a3,mhpmevent11
    .word 0x34402673  # csrr	a2,mip
    .word 0x0004ba83  # ld	s5,0(s1)
    .half 0x864e  # mv	a2,s3
    .word 0x00001517  # auipc	a0,0x1
    .word 0x57450513  # addi	a0,a0,1396 # 80001930 <printf_+0x134>
    .half 0x85d6  # mv	a1,s5
    .word 0x436010ef  # jal	800017fc <printf_>
    .half 0x04a1  # addi	s1,s1,8
    .word 0x013b7463  # bgeu	s6,s3,800003d4 <main+0xb2>
    .half 0x8b4e  # mv	s6,s3
    .half 0x8a56  # mv	s4,s5
    .word 0xfa9b9be3  # bne	s7,s1,8000038a <main+0x68>
    .word 0x1c0b0263  # beqz	s6,8000059c <main+0x27a>
    .half 0x85d2  # mv	a1,s4
    .word 0x00001517  # auipc	a0,0x1
    .word 0x5da50513  # addi	a0,a0,1498 # 800019b8 <printf_+0x1bc>
    .word 0x416010ef  # jal	800017fc <printf_>
    .half 0x865e  # mv	a2,s7
    .half 0x85d2  # mv	a1,s4
    .word 0x00000517  # auipc	a0,0x0
    .word 0xd3c50513  # addi	a0,a0,-708 # 8000012a <run_csrrc_mip_c11>
    .word 0xee043423  # sd	zero,-280(s0)
    .word 0xe39ff0ef  # jal	80000232 <sweep>
    .half 0x85de  # mv	a1,s7
    .word 0x00001517  # auipc	a0,0x1
    .word 0x5d850513  # addi	a0,a0,1496 # 800019d8 <printf_+0x1dc>
    .word 0xee843483  # ld	s1,-280(s0)
    .word 0xeebff0ef  # jal	800002f6 <report>
    .word 0xef040613  # addi	a2,s0,-272
    .half 0x4599  # li	a1,6
    .word 0x00000517  # auipc	a0,0x0
    .word 0xd1450513  # addi	a0,a0,-748 # 8000012a <run_csrrc_mip_c11>
    .word 0xe15ff0ef  # jal	80000232 <sweep>
    .word 0xef040593  # addi	a1,s0,-272
    .word 0x00001517  # auipc	a0,0x1
    .word 0x5ca50513  # addi	a0,a0,1482 # 800019f0 <printf_+0x1f4>
    .word 0xec9ff0ef  # jal	800002f6 <report>
    .half 0x6789  # lui	a5,0x2
    .half 0x0789  # addi	a5,a5,2 # 2002 <i+0x1fe2>
    .word 0x30379073  # csrw	mideleg,a5
    .word 0x00000517  # auipc	a0,0x0
    .word 0xd3450513  # addi	a0,a0,-716 # 8000016e <run_csrrc_sip_c11>
    .word 0xf2040613  # addi	a2,s0,-224
    .half 0x85d2  # mv	a1,s4
    .word 0xdebff0ef  # jal	80000232 <sweep>
    .word 0xf2040593  # addi	a1,s0,-224
    .word 0x00001517  # auipc	a0,0x1
    .word 0x5b850513  # addi	a0,a0,1464 # 80001a08 <printf_+0x20c>
    .word 0xe9fff0ef  # jal	800002f6 <report>
    .half 0x4781  # li	a5,0
    .word 0x30379073  # csrw	mideleg,a5
    .word 0x00000517  # auipc	a0,0x0
    .word 0xd5050513  # addi	a0,a0,-688 # 800001b2 <run_csrrc_mscr_c11>
    .word 0xf5040613  # addi	a2,s0,-176
    .half 0x85d2  # mv	a1,s4
    .word 0xdc3ff0ef  # jal	80000232 <sweep>
    .word 0xf5040593  # addi	a1,s0,-176
    .word 0x00001517  # auipc	a0,0x1
    .word 0x5a850513  # addi	a0,a0,1448 # 80001a20 <printf_+0x224>
    .word 0xe77ff0ef  # jal	800002f6 <report>
    .half 0x85d2  # mv	a1,s4
    .word 0x00000517  # auipc	a0,0x0
    .word 0xd7050513  # addi	a0,a0,-656 # 800001f6 <run_nop_c11>
    .word 0xf8040613  # addi	a2,s0,-128
    .word 0xda1ff0ef  # jal	80000232 <sweep>
    .word 0xf8040593  # addi	a1,s0,-128
    .word 0x00001517  # auipc	a0,0x1
    .word 0x59e50513  # addi	a0,a0,1438 # 80001a38 <printf_+0x23c>
    .word 0xe55ff0ef  # jal	800002f6 <report>
    .half 0xe8b9  # bnez	s1,800004fc <main+0x1da>
    .word 0xf6843583  # ld	a1,-152(s0)
    .word 0xf9843783  # ld	a5,-104(s0)
    .half 0x95be  # add	a1,a1,a5
    .word 0x0e059d63  # bnez	a1,800005ac <main+0x28a>
    .word 0xed843583  # ld	a1,-296(s0)
    .word 0xf0843703  # ld	a4,-248(s0)
    .word 0xf3843783  # ld	a5,-200(s0)
    .half 0x95ba  # add	a1,a1,a4
    .half 0x95be  # add	a1,a1,a5
    .half 0xe19d  # bnez	a1,800004ec <main+0x1ca>
    .word 0x00001517  # auipc	a0,0x1
    .word 0x69050513  # addi	a0,a0,1680 # 80001b58 <printf_+0x35c>
    .word 0x32c010ef  # jal	800017fc <printf_>
    .half 0x4501  # li	a0,0
    .half 0x60f6  # ld	ra,344(sp)
    .half 0x6456  # ld	s0,336(sp)
    .half 0x64b6  # ld	s1,328(sp)
    .half 0x6916  # ld	s2,320(sp)
    .half 0x79f2  # ld	s3,312(sp)
    .half 0x7a52  # ld	s4,304(sp)
    .half 0x7ab2  # ld	s5,296(sp)
    .half 0x7b12  # ld	s6,288(sp)
    .half 0x6bf2  # ld	s7,280(sp)
    .half 0x6135  # addi	sp,sp,352
    .half 0x8082  # ret
    .word 0x00001517  # auipc	a0,0x1
    .word 0x61c50513  # addi	a0,a0,1564 # 80001b08 <printf_+0x30c>
    .word 0x308010ef  # jal	800017fc <printf_>
    .half 0x4505  # li	a0,1
    .half 0xbff1  # j	800004d6 <main+0x1b4>
    .word 0x409007b3  # neg	a5,s1
    .half 0x4709  # li	a4,2
    .word 0x34401073  # csrw	mip,zero
    .word 0x32ba1073  # csrw	mhpmevent11,s4
    .word 0xb0b79073  # csrw	mhpmcounter11,a5
    .word 0x34473073  # csrc	mip,a4
    .word 0x34473073  # csrc	mip,a4
    .word 0x34473073  # csrc	mip,a4
    .word 0x34473073  # csrc	mip,a4
    .word 0xb0b025f3  # csrr	a1,mhpmcounter11
    .word 0x32b02673  # csrr	a2,mhpmevent11
    .word 0x344026f3  # csrr	a3,mip
    .word 0x00001517  # auipc	a0,0x1
    .word 0x51e50513  # addi	a0,a0,1310 # 80001a48 <printf_+0x24c>
    .word 0x48d6d693  # bexti	a3,a3,0xd
    .half 0x927d  # srli	a2,a2,0x3f
    .half 0x85a6  # mv	a1,s1
    .word 0x2c2010ef  # jal	800017fc <printf_>
    .word 0xea042223  # sw	zero,-348(s0)
    .word 0xea442783  # lw	a5,-348(s0)
    .word 0x7cf00713  # li	a4,1999
    .word 0x00f74b63  # blt	a4,a5,80000560 <main+0x23e>
    .word 0xea442783  # lw	a5,-348(s0)
    .half 0x2785  # addiw	a5,a5,1
    .word 0xeaf42223  # sw	a5,-348(s0)
    .word 0xea442783  # lw	a5,-348(s0)
    .word 0xfef759e3  # bge	a4,a5,8000054e <main+0x22c>
    .word 0x344027f3  # csrr	a5,mip
    .word 0xda002673  # csrr	a2,scountovf
    .word 0x32b026f3  # csrr	a3,mhpmevent11
    .word 0x03279513  # slli	a0,a5,0x32
    .word 0x00001717  # auipc	a4,0x1
    .word 0x33870713  # addi	a4,a4,824 # 800018a8 <printf_+0xac>
    .word 0x48b65613  # bexti	a2,a2,0xb
    .half 0x92fd  # srli	a3,a3,0x3f
    .word 0x48d7d593  # bexti	a1,a5,0xd
    .word 0x00055663  # bgez	a0,8000058e <main+0x26c>
    .word 0x00001717  # auipc	a4,0x1
    .word 0x31270713  # addi	a4,a4,786 # 80001898 <printf_+0x9c>
    .word 0x00001517  # auipc	a0,0x1
    .word 0x4f250513  # addi	a0,a0,1266 # 80001a80 <printf_+0x284>
    .word 0x266010ef  # jal	800017fc <printf_>
    .half 0xb739  # j	800004a8 <main+0x186>
    .word 0x00001517  # auipc	a0,0x1
    .word 0x3d450513  # addi	a0,a0,980 # 80001970 <printf_+0x174>
    .word 0x258010ef  # jal	800017fc <printf_>
    .half 0x450d  # li	a0,3
    .half 0xb735  # j	800004d6 <main+0x1b4>
    .word 0x00001517  # auipc	a0,0x1
    .word 0x51c50513  # addi	a0,a0,1308 # 80001ac8 <printf_+0x2cc>
    .word 0x248010ef  # jal	800017fc <printf_>
    .half 0x450d  # li	a0,3
    .half 0xbf31  # j	800004d6 <main+0x1b4>
    .section .text._putc, "ax", @progbits
    .balign 2
_putc:
    .half 0xa091  # j	80000600 <__am_uartlite_putchar>
    .section .text._halt, "ax", @progbits
    .balign 2
_halt:
    .half 0x1141  # addi	sp,sp,-16
    .half 0xe406  # sd	ra,8(sp)
    .half 0x85aa  # mv	a1,a0
    .half 0x852a  # mv	a0,a0
    .word 0x0005006b  # .word	0x0005006b
    .word 0x00001517  # auipc	a0,0x1
    .word 0x5b650513  # addi	a0,a0,1462 # 80001b80 <printf_+0x384>
    .word 0x22a010ef  # jal	800017fc <printf_>
    .half 0xa001  # j	800005d6 <_halt+0x18>
    .section .text._trm_init, "ax", @progbits
    .balign 2
_trm_init:
    .half 0x1141  # addi	sp,sp,-16
    .half 0xe406  # sd	ra,8(sp)
    .word 0x014000ef  # jal	800005f0 <__am_init_uartlite>
    .word 0x00001517  # auipc	a0,0x1
    .word 0x5d550513  # addi	a0,a0,1493 # 80001bb5 <__am_mainargs>
    .word 0xd3bff0ef  # jal	80000322 <main>
    .word 0xfd3ff0ef  # jal	800005be <_halt>
    .section .text.__am_init_uartlite, "ax", @progbits
    .balign 2
__am_init_uartlite:
    .word 0x406007b7  # lui	a5,0x40600
    .half 0x470d  # li	a4,3
    .word 0x00e78623  # sb	a4,12(a5) # 4060000c <i+0x405fffec>
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x8082  # ret
    .section .text.__am_uartlite_putchar, "ax", @progbits
    .balign 2
__am_uartlite_putchar:
    .half 0x47a9  # li	a5,10
    .word 0x02f50163  # beq	a0,a5,80000624 <__am_uartlite_putchar+0x24>
    .word 0x40600737  # lui	a4,0x40600
    .half 0x0721  # addi	a4,a4,8 # 40600008 <i+0x405fffe8>
    .word 0x00074783  # lbu	a5,0(a4)
    .half 0x8ba1  # andi	a5,a5,8
    .half 0xffed  # bnez	a5,8000060c <__am_uartlite_putchar+0xc>
    .word 0x406007b7  # lui	a5,0x40600
    .word 0x00a78223  # sb	a0,4(a5) # 40600004 <i+0x405fffe4>
    .half 0x4501  # li	a0,0
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x8082  # ret
    .word 0x40600737  # lui	a4,0x40600
    .half 0x0721  # addi	a4,a4,8 # 40600008 <i+0x405fffe8>
    .word 0x00074783  # lbu	a5,0(a4)
    .half 0x8ba1  # andi	a5,a5,8
    .half 0xffed  # bnez	a5,8000062a <__am_uartlite_putchar+0x2a>
    .word 0x406007b7  # lui	a5,0x40600
    .half 0x4735  # li	a4,13
    .word 0x00e78223  # sb	a4,4(a5) # 40600004 <i+0x405fffe4>
    .half 0xb7e9  # j	80000606 <__am_uartlite_putchar+0x6>
    .section .text._out_null, "ax", @progbits
    .balign 2
_out_null:
    .half 0x8082  # ret
    .section .text._out_rev, "ax", @progbits
    .balign 2
_out_rev:
    .half 0x711d  # addi	sp,sp,-96
    .half 0xe8a2  # sd	s0,80(sp)
    .half 0xfc4e  # sd	s3,56(sp)
    .half 0xf852  # sd	s4,48(sp)
    .half 0xf456  # sd	s5,40(sp)
    .half 0xf05a  # sd	s6,32(sp)
    .half 0xec5e  # sd	s7,24(sp)
    .half 0xe862  # sd	s8,16(sp)
    .half 0xe466  # sd	s9,8(sp)
    .half 0xec86  # sd	ra,88(sp)
    .half 0x8cc6  # mv	s9,a7
    .half 0xe4a6  # sd	s1,72(sp)
    .half 0xe0ca  # sd	s2,64(sp)
    .word 0x0038f893  # andi	a7,a7,3
    .half 0x89aa  # mv	s3,a0
    .half 0x8a2e  # mv	s4,a1
    .half 0x8b32  # mv	s6,a2
    .half 0x8ab6  # mv	s5,a3
    .half 0x8bba  # mv	s7,a4
    .half 0x843e  # mv	s0,a5
    .half 0x8c42  # mv	s8,a6
    .word 0x08089a63  # bnez	a7,80000700 <_out_rev+0xc0>
    .word 0x080807bb  # zext.w	a5,a6
    .word 0x40878933  # sub	s2,a5,s0
    .half 0x9932  # add	s2,s2,a2
    .half 0x84b2  # mv	s1,a2
    .word 0x08f47663  # bgeu	s0,a5,80000708 <_out_rev+0xc8>
    .half 0x8626  # mv	a2,s1
    .half 0x86d6  # mv	a3,s5
    .half 0x0485  # addi	s1,s1,1
    .half 0x85d2  # mv	a1,s4
    .word 0x02000513  # li	a0,32
    .half 0x9982  # jalr	s3
    .word 0xff2499e3  # bne	s1,s2,80000680 <_out_rev+0x40>
    .half 0xc031  # beqz	s0,800006d6 <_out_rev+0x96>
    .half 0x9922  # add	s2,s2,s0
    .word 0x40890633  # sub	a2,s2,s0
    .half 0x147d  # addi	s0,s0,-1
    .word 0x008b87b3  # add	a5,s7,s0
    .word 0x0007c503  # lbu	a0,0(a5)
    .half 0x86d6  # mv	a3,s5
    .half 0x85d2  # mv	a1,s4
    .half 0x84ca  # mv	s1,s2
    .half 0x9982  # jalr	s3
    .half 0xf46d  # bnez	s0,80000696 <_out_rev+0x56>
    .word 0x002cfc93  # andi	s9,s9,2
    .word 0x020c8263  # beqz	s9,800006d6 <_out_rev+0x96>
    .word 0x41648b33  # sub	s6,s1,s6
    .word 0x080c0c3b  # zext.w	s8,s8
    .word 0x018b7c63  # bgeu	s6,s8,800006d6 <_out_rev+0x96>
    .half 0x8626  # mv	a2,s1
    .half 0x86d6  # mv	a3,s5
    .half 0x85d2  # mv	a1,s4
    .word 0x02000513  # li	a0,32
    .half 0x0b05  # addi	s6,s6,1
    .half 0x0485  # addi	s1,s1,1
    .half 0x9982  # jalr	s3
    .word 0xff8b68e3  # bltu	s6,s8,800006c2 <_out_rev+0x82>
    .half 0x60e6  # ld	ra,88(sp)
    .half 0x6446  # ld	s0,80(sp)
    .half 0x6906  # ld	s2,64(sp)
    .half 0x79e2  # ld	s3,56(sp)
    .half 0x7a42  # ld	s4,48(sp)
    .half 0x7aa2  # ld	s5,40(sp)
    .half 0x7b02  # ld	s6,32(sp)
    .half 0x6be2  # ld	s7,24(sp)
    .half 0x6c42  # ld	s8,16(sp)
    .half 0x6ca2  # ld	s9,8(sp)
    .half 0x8526  # mv	a0,s1
    .half 0x64a6  # ld	s1,72(sp)
    .half 0x6125  # addi	sp,sp,96
    .half 0x4581  # li	a1,0
    .half 0x4601  # li	a2,0
    .half 0x4681  # li	a3,0
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x4801  # li	a6,0
    .half 0x4881  # li	a7,0
    .half 0x8082  # ret
    .half 0x8932  # mv	s2,a2
    .half 0x84b2  # mv	s1,a2
    .half 0xfbc1  # bnez	a5,80000694 <_out_rev+0x54>
    .half 0xb765  # j	800006ae <_out_rev+0x6e>
    .half 0x8932  # mv	s2,a2
    .half 0xf449  # bnez	s0,80000694 <_out_rev+0x54>
    .half 0xb7e9  # j	800006d6 <_out_rev+0x96>
    .section .text._ntoa_long, "ax", @progbits
    .balign 2
_ntoa_long:
_ntoa_long_long:
    .half 0x711d  # addi	sp,sp,-96
    .half 0xe4a6  # sd	s1,72(sp)
    .half 0x54a6  # lw	s1,104(sp)
    .half 0xe0ca  # sd	s2,64(sp)
    .half 0xfc4e  # sd	s3,56(sp)
    .half 0xf852  # sd	s4,48(sp)
    .half 0xf456  # sd	s5,40(sp)
    .half 0xec86  # sd	ra,88(sp)
    .half 0xe8a2  # sd	s0,80(sp)
    .half 0x8ec2  # mv	t4,a6
    .half 0x8e3a  # mv	t3,a4
    .half 0x5806  # lw	a6,96(sp)
    .half 0x89be  # mv	s3,a5
    .half 0x8946  # mv	s2,a7
    .word 0x4004fa93  # andi	s5,s1,1024
    .word 0x0104fa13  # andi	s4,s1,16
    .half 0xeb01  # bnez	a4,80000742 <_ntoa_long+0x34>
    .word 0xfef4f893  # andi	a7,s1,-17
    .half 0x2881  # sext.w	a7,a7
    .word 0x0a0a9163  # bnez	s5,800007dc <_ntoa_long+0xce>
    .half 0x84c6  # mv	s1,a7
    .half 0x4a01  # li	s4,0
    .word 0x4854d793  # bexti	a5,s1,0x5
    .word 0x06100293  # li	t0,97
    .half 0xe7d1  # bnez	a5,800007d6 <_ntoa_long+0xc8>
    .half 0x32d9  # addiw	t0,t0,-10
    .half 0x4781  # li	a5,0
    .half 0x870a  # mv	a4,sp
    .half 0x43a5  # li	t2,9
    .word 0x02000413  # li	s0,32
    .half 0xa021  # j	80000760 <_ntoa_long+0x52>
    .word 0x0c878b63  # beq	a5,s0,80000830 <_ntoa_long+0x122>
    .half 0x8e1a  # mv	t3,t1
    .word 0x03de7f33  # remu	t5,t3,t4
    .word 0x604f1313  # sext.b	t1,t5
    .word 0x03030f9b  # addiw	t6,t1,48
    .word 0x0062833b  # addw	t1,t0,t1
    .word 0x60431313  # sext.b	t1,t1
    .word 0x01e3e463  # bltu	t2,t5,8000077c <_ntoa_long+0x6e>
    .word 0x604f9313  # sext.b	t1,t6
    .half 0x0785  # addi	a5,a5,1
    .word 0x00f70f33  # add	t5,a4,a5
    .word 0xfe6f0fa3  # sb	t1,-1(t5)
    .word 0x03de5333  # divu	t1,t3,t4
    .word 0xfdde78e3  # bgeu	t3,t4,8000075a <_ntoa_long+0x4c>
    .word 0x0024f893  # andi	a7,s1,2
    .word 0x12088163  # beqz	a7,800008b4 <_ntoa_long+0x1a6>
    .word 0x160a1863  # bnez	s4,80000906 <_ntoa_long+0x1f8>
    .half 0x88a6  # mv	a7,s1
    .word 0x02000313  # li	t1,32
    .word 0x06679a63  # bne	a5,t1,80000814 <_ntoa_long+0x106>
    .word 0xe9dff0ef  # jal	80000640 <_out_rev>
    .half 0x60e6  # ld	ra,88(sp)
    .half 0x6446  # ld	s0,80(sp)
    .half 0x64a6  # ld	s1,72(sp)
    .half 0x6906  # ld	s2,64(sp)
    .half 0x79e2  # ld	s3,56(sp)
    .half 0x7a42  # ld	s4,48(sp)
    .half 0x7aa2  # ld	s5,40(sp)
    .half 0x6125  # addi	sp,sp,96
    .half 0x4281  # li	t0,0
    .half 0x4301  # li	t1,0
    .half 0x4381  # li	t2,0
    .half 0x4581  # li	a1,0
    .half 0x4601  # li	a2,0
    .half 0x4681  # li	a3,0
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x4801  # li	a6,0
    .half 0x4881  # li	a7,0
    .half 0x4e01  # li	t3,0
    .half 0x4e81  # li	t4,0
    .half 0x4f01  # li	t5,0
    .half 0x4f81  # li	t6,0
    .half 0x8082  # ret
    .word 0x04100293  # li	t0,65
    .half 0xbf8d  # j	8000074c <_ntoa_long+0x3e>
    .half 0x87a6  # mv	a5,s1
    .word 0x0027fa13  # andi	s4,a5,2
    .word 0x020a1763  # bnez	s4,80000810 <_ntoa_long+0x102>
    .word 0x08090e3b  # zext.w	t3,s2
    .word 0x1e080863  # beqz	a6,800009da <_ntoa_long+0x2cc>
    .word 0x0017ff93  # andi	t6,a5,1
    .word 0x000f8d63  # beqz	t6,8000080c <_ntoa_long+0xfe>
    .word 0x26098463  # beqz	s3,80000a5e <_ntoa_long+0x350>
    .half 0x387d  # addiw	a6,a6,-1
    .word 0x200e0e63  # beqz	t3,80000a18 <_ntoa_long+0x30a>
    .half 0x84c6  # mv	s1,a7
    .half 0x4781  # li	a5,0
    .word 0x40000a93  # li	s5,1024
    .half 0x870a  # mv	a4,sp
    .half 0xa081  # j	8000084a <_ntoa_long+0x13c>
    .word 0xfe0e1ae3  # bnez	t3,80000800 <_ntoa_long+0xf2>
    .half 0x4781  # li	a5,0
    .half 0x870a  # mv	a4,sp
    .word 0x0c099663  # bnez	s3,800008e0 <_ntoa_long+0x1d2>
    .word 0x0048f313  # andi	t1,a7,4
    .word 0x16030463  # beqz	t1,80000984 <_ntoa_long+0x276>
    .word 0x00278333  # add	t1,a5,sp
    .word 0x02b00e13  # li	t3,43
    .word 0x01c30023  # sb	t3,0(t1)
    .half 0x0785  # addi	a5,a5,1
    .half 0xbf9d  # j	800007a4 <_ntoa_long+0x96>
    .word 0x0024f893  # andi	a7,s1,2
    .word 0x0a089e63  # bnez	a7,800008f0 <_ntoa_long+0x1e2>
    .word 0x08090e3b  # zext.w	t3,s2
    .word 0x08081063  # bnez	a6,800008bc <_ntoa_long+0x1ae>
    .word 0x27c7f663  # bgeu	a5,t3,80000aac <_ntoa_long+0x39e>
    .word 0x0014ff93  # andi	t6,s1,1
    .half 0x4801  # li	a6,0
    .word 0x02000313  # li	t1,32
    .word 0x03000f13  # li	t5,48
    .word 0x00678963  # beq	a5,t1,80000864 <_ntoa_long+0x156>
    .half 0x0785  # addi	a5,a5,1
    .word 0x00f708b3  # add	a7,a4,a5
    .word 0xffe88fa3  # sb	t5,-1(a7)
    .word 0xffc7e9e3  # bltu	a5,t3,80000852 <_ntoa_long+0x144>
    .word 0x0c0f8a63  # beqz	t6,80000938 <_ntoa_long+0x22a>
    .word 0x08080f3b  # zext.w	t5,a6
    .word 0x0de7f663  # bgeu	a5,t5,80000938 <_ntoa_long+0x22a>
    .word 0x02000893  # li	a7,32
    .word 0x03000f93  # li	t6,48
    .word 0x0f178a63  # beq	a5,a7,8000096c <_ntoa_long+0x25e>
    .half 0x0785  # addi	a5,a5,1
    .word 0x00f70333  # add	t1,a4,a5
    .word 0xfff30fa3  # sb	t6,-1(t1)
    .word 0xffe799e3  # bne	a5,t5,80000878 <_ntoa_long+0x16a>
    .word 0x0c0a0e63  # beqz	s4,80000966 <_ntoa_long+0x258>
    .word 0x180a9363  # bnez	s5,80000a14 <_ntoa_long+0x306>
    .word 0x220f1463  # bnez	t5,80000aba <_ntoa_long+0x3ac>
    .half 0x47c1  # li	a5,16
    .word 0x18fe8b63  # beq	t4,a5,80000a2e <_ntoa_long+0x320>
    .half 0x4789  # li	a5,2
    .word 0x1afe8a63  # beq	t4,a5,80000a52 <_ntoa_long+0x344>
    .word 0x03000793  # li	a5,48
    .word 0x00f10023  # sb	a5,0(sp)
    .half 0x88a6  # mv	a7,s1
    .half 0x4785  # li	a5,1
    .word 0xf60985e3  # beqz	s3,80000818 <_ntoa_long+0x10a>
    .half 0xa03d  # j	800008e0 <_ntoa_long+0x1d2>
    .word 0x08090e3b  # zext.w	t3,s2
    .word 0x06080e63  # beqz	a6,80000934 <_ntoa_long+0x226>
    .word 0x0014ff93  # andi	t6,s1,1
    .half 0x88a6  # mv	a7,s1
    .word 0x0a0f8e63  # beqz	t6,8000097e <_ntoa_long+0x270>
    .word 0x12098263  # beqz	s3,800009ea <_ntoa_long+0x2dc>
    .half 0x387d  # addiw	a6,a6,-1
    .word 0xf7c7efe3  # bltu	a5,t3,8000084a <_ntoa_long+0x13c>
    .word 0x08080f3b  # zext.w	t5,a6
    .word 0xf9e7eee3  # bltu	a5,t5,80000870 <_ntoa_long+0x162>
    .half 0x8f3e  # mv	t5,a5
    .word 0xfa0a1ae3  # bnez	s4,8000088e <_ntoa_long+0x180>
    .half 0xa061  # j	80000966 <_ntoa_long+0x258>
    .word 0x00278333  # add	t1,a5,sp
    .word 0x02d00e13  # li	t3,45
    .word 0x01c30023  # sb	t3,0(t1)
    .half 0x0785  # addi	a5,a5,1
    .half 0xbd5d  # j	800007a4 <_ntoa_long+0x96>
    .half 0x88a6  # mv	a7,s1
    .word 0xea0a09e3  # beqz	s4,800007a4 <_ntoa_long+0x96>
    .word 0xea0a97e3  # bnez	s5,800007a4 <_ntoa_long+0x96>
    .word 0x00f90463  # beq	s2,a5,80000902 <_ntoa_long+0x1f4>
    .word 0x04f81263  # bne	a6,a5,80000942 <_ntoa_long+0x234>
    .half 0x437d  # li	t1,31
    .half 0xa005  # j	80000924 <_ntoa_long+0x216>
    .word 0x08090e3b  # zext.w	t3,s2
    .word 0x020a9b63  # bnez	s5,80000940 <_ntoa_long+0x232>
    .word 0x00fe0763  # beq	t3,a5,8000091c <_ntoa_long+0x20e>
    .word 0x0808033b  # zext.w	t1,a6
    .half 0x88a6  # mv	a7,s1
    .word 0x02f31563  # bne	t1,a5,80000942 <_ntoa_long+0x234>
    .word 0xfff78313  # addi	t1,a5,-1
    .word 0xf6030be3  # beqz	t1,80000896 <_ntoa_long+0x188>
    .half 0x48c1  # li	a7,16
    .word 0x151e8763  # beq	t4,a7,80000a74 <_ntoa_long+0x366>
    .half 0x4889  # li	a7,2
    .word 0x171e8363  # beq	t4,a7,80000a92 <_ntoa_long+0x384>
    .half 0x88a6  # mv	a7,s1
    .half 0xa025  # j	8000095a <_ntoa_long+0x24c>
    .word 0xf1c7e8e3  # bltu	a5,t3,80000844 <_ntoa_long+0x136>
    .word 0xe60a01e3  # beqz	s4,8000079a <_ntoa_long+0x8c>
    .word 0xfc0a89e3  # beqz	s5,8000090e <_ntoa_long+0x200>
    .half 0x88a6  # mv	a7,s1
    .half 0x4341  # li	t1,16
    .word 0x046e8e63  # beq	t4,t1,800009a0 <_ntoa_long+0x292>
    .half 0x4309  # li	t1,2
    .word 0x066e8c63  # beq	t4,t1,800009c2 <_ntoa_long+0x2b4>
    .word 0x02000313  # li	t1,32
    .word 0xe46789e3  # beq	a5,t1,800007a4 <_ntoa_long+0x96>
    .half 0x833e  # mv	t1,a5
    .half 0x0785  # addi	a5,a5,1
    .half 0x930a  # add	t1,t1,sp
    .word 0x03000e13  # li	t3,48
    .word 0x01c30023  # sb	t3,0(t1)
    .half 0xbd25  # j	8000079c <_ntoa_long+0x8e>
    .half 0x88a6  # mv	a7,s1
    .half 0x87fa  # mv	a5,t5
    .half 0xbd0d  # j	8000079c <_ntoa_long+0x8e>
    .half 0x88a6  # mv	a7,s1
    .word 0xe20a0be3  # beqz	s4,800007a4 <_ntoa_long+0x96>
    .word 0xe20a99e3  # bnez	s5,800007a4 <_ntoa_long+0x96>
    .word 0xf8f91ee3  # bne	s2,a5,80000912 <_ntoa_long+0x204>
    .half 0x437d  # li	t1,31
    .half 0xb765  # j	80000924 <_ntoa_long+0x216>
    .word 0xedc7e6e3  # bltu	a5,t3,8000084a <_ntoa_long+0x13c>
    .half 0xbf5d  # j	80000938 <_ntoa_long+0x22a>
    .word 0x0088f313  # andi	t1,a7,8
    .word 0xe0030ee3  # beqz	t1,800007a4 <_ntoa_long+0x96>
    .word 0x02000e13  # li	t3,32
    .word 0x01c78433  # add	s0,a5,t3
    .word 0x00240333  # add	t1,s0,sp
    .word 0xffc30023  # sb	t3,-32(t1)
    .half 0x0785  # addi	a5,a5,1
    .half 0xb519  # j	800007a4 <_ntoa_long+0x96>
    .word 0x0204f493  # andi	s1,s1,32
    .word 0x02000313  # li	t1,32
    .half 0xe8b1  # bnez	s1,800009fc <_ntoa_long+0x2ee>
    .word 0xde678de3  # beq	a5,t1,800007a4 <_ntoa_long+0x96>
    .word 0x00678433  # add	s0,a5,t1
    .word 0x07800e13  # li	t3,120
    .word 0x00240333  # add	t1,s0,sp
    .word 0xffc30023  # sb	t3,-32(t1)
    .half 0x0785  # addi	a5,a5,1
    .half 0xb779  # j	8000094e <_ntoa_long+0x240>
    .word 0x02000313  # li	t1,32
    .word 0xdc678fe3  # beq	a5,t1,800007a4 <_ntoa_long+0x96>
    .half 0x833e  # mv	t1,a5
    .half 0x0785  # addi	a5,a5,1
    .half 0x930a  # add	t1,t1,sp
    .word 0x06200e13  # li	t3,98
    .word 0x01c30023  # sb	t3,0(t1)
    .half 0xbf9d  # j	8000094e <_ntoa_long+0x240>
    .word 0xe20e0be3  # beqz	t3,80000810 <_ntoa_long+0x102>
    .half 0x84c6  # mv	s1,a7
    .half 0x4781  # li	a5,0
    .word 0x40000a93  # li	s5,1024
    .half 0x870a  # mv	a4,sp
    .half 0xbdb1  # j	80000844 <_ntoa_long+0x136>
    .word 0x00c8f893  # andi	a7,a7,12
    .word 0x00088363  # beqz	a7,800009f4 <_ntoa_long+0x2e6>
    .half 0x387d  # addiw	a6,a6,-1
    .half 0x4f85  # li	t6,1
    .word 0xe5c7eae3  # bltu	a5,t3,8000084a <_ntoa_long+0x13c>
    .half 0xbdd9  # j	800008d0 <_ntoa_long+0x1c2>
    .word 0xda6784e3  # beq	a5,t1,800007a4 <_ntoa_long+0x96>
    .word 0x00678433  # add	s0,a5,t1
    .word 0x05800e13  # li	t3,88
    .word 0x00240333  # add	t1,s0,sp
    .word 0xffc30023  # sb	t3,-32(t1)
    .half 0x0785  # addi	a5,a5,1
    .half 0xbf35  # j	8000094e <_ntoa_long+0x240>
    .half 0x87fa  # mv	a5,t5
    .half 0xb72d  # j	80000940 <_ntoa_long+0x232>
    .word 0x08080f3b  # zext.w	t5,a6
    .half 0x4781  # li	a5,0
    .half 0x870a  # mv	a4,sp
    .word 0xd6080ee3  # beqz	a6,8000079c <_ntoa_long+0x8e>
    .half 0x84c6  # mv	s1,a7
    .half 0x4781  # li	a5,0
    .word 0x40000a93  # li	s5,1024
    .half 0xb591  # j	80000870 <_ntoa_long+0x162>
    .word 0x4854d793  # bexti	a5,s1,0x5
    .word 0x40f007b3  # neg	a5,a5
    .half 0x9b81  # andi	a5,a5,-32
    .word 0x07878793  # addi	a5,a5,120
    .word 0x03000893  # li	a7,48
    .word 0x00f10023  # sb	a5,0(sp)
    .word 0x011100a3  # sb	a7,1(sp)
    .half 0x88a6  # mv	a7,s1
    .half 0x4789  # li	a5,2
    .word 0xdc0986e3  # beqz	s3,80000818 <_ntoa_long+0x10a>
    .half 0xbd41  # j	800008e0 <_ntoa_long+0x1d2>
    .half 0x678d  # lui	a5,0x3
    .word 0x06278793  # addi	a5,a5,98 # 3062 <i+0x3042>
    .word 0x00f11023  # sh	a5,0(sp)
    .half 0xb7f5  # j	80000a48 <_ntoa_long+0x33a>
    .half 0x8bb1  # andi	a5,a5,12
    .half 0x84c6  # mv	s1,a7
    .half 0xeb95  # bnez	a5,80000a96 <_ntoa_long+0x388>
    .word 0x08080f3b  # zext.w	t5,a6
    .word 0x40000a93  # li	s5,1024
    .half 0x870a  # mv	a4,sp
    .word 0xd80e1ae3  # bnez	t3,80000802 <_ntoa_long+0xf4>
    .half 0xbbfd  # j	80000870 <_ntoa_long+0x162>
    .half 0x17f9  # addi	a5,a5,-2
    .word 0x02078793  # addi	a5,a5,32
    .word 0x0204f893  # andi	a7,s1,32
    .half 0x978a  # add	a5,a5,sp
    .word 0x02088163  # beqz	a7,80000aa2 <_ntoa_long+0x394>
    .word 0x05800893  # li	a7,88
    .word 0xff178023  # sb	a7,-32(a5)
    .half 0x88a6  # mv	a7,s1
    .half 0x879a  # mv	a5,t1
    .half 0xb5d9  # j	80000956 <_ntoa_long+0x248>
    .half 0x88a6  # mv	a7,s1
    .half 0xbf2d  # j	800009ce <_ntoa_long+0x2c0>
    .half 0x4781  # li	a5,0
    .word 0x40000a93  # li	s5,1024
    .half 0x870a  # mv	a4,sp
    .half 0x387d  # addiw	a6,a6,-1
    .half 0xbf91  # j	800009f4 <_ntoa_long+0x2e6>
    .word 0x07800893  # li	a7,120
    .word 0xff178023  # sb	a7,-32(a5)
    .half 0xb7cd  # j	80000a8c <_ntoa_long+0x37e>
    .half 0x8f3e  # mv	t5,a5
    .half 0x88a6  # mv	a7,s1
    .word 0xce0a0ae3  # beqz	s4,800007a4 <_ntoa_long+0x96>
    .word 0xdc0a8fe3  # beqz	s5,80000892 <_ntoa_long+0x184>
    .half 0xbfb1  # j	80000a14 <_ntoa_long+0x306>
    .half 0x87fa  # mv	a5,t5
    .half 0xbd89  # j	8000090e <_ntoa_long+0x200>
    .section .text._etoa, "ax", @progbits
    .balign 2
_etoa:
    .half 0x711d  # addi	sp,sp,-96
    .half 0xf852  # sd	s4,48(sp)
    .half 0x8a3e  # mv	s4,a5
    .word 0xa2a527d3  # feq.d	a5,fa0,fa0
    .half 0xe8a2  # sd	s0,80(sp)
    .half 0xe4a6  # sd	s1,72(sp)
    .half 0xe0ca  # sd	s2,64(sp)
    .half 0xfc4e  # sd	s3,56(sp)
    .half 0xf456  # sd	s5,40(sp)
    .half 0xec86  # sd	ra,88(sp)
    .half 0x8aaa  # mv	s5,a0
    .half 0x842e  # mv	s0,a1
    .half 0x89b2  # mv	s3,a2
    .half 0x84b6  # mv	s1,a3
    .half 0x8942  # mv	s2,a6
    .word 0x1c078863  # beqz	a5,80000cae <_etoa+0x1f0>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2c67b787  # fld	fa5,710(a5) # 80001da8 <pow10.0+0x50>
    .word 0xa2a797d3  # flt.d	a5,fa5,fa0
    .word 0x1c079063  # bnez	a5,80000cae <_etoa+0x1f0>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2be7b787  # fld	fa5,702(a5) # 80001db0 <pow10.0+0x58>
    .word 0xa2f517d3  # flt.d	a5,fa0,fa5
    .word 0x1a079863  # bnez	a5,80000cae <_etoa+0x1f0>
    .word 0xf20007d3  # fmv.d.x	fa5,zero
    .half 0xf05a  # sd	s6,32(sp)
    .half 0xec5e  # sd	s7,24(sp)
    .word 0xa2f517d3  # flt.d	a5,fa0,fa5
    .half 0xe862  # sd	s8,16(sp)
    .word 0xe2050653  # fmv.x.d	a2,fa0
    .half 0xc789  # beqz	a5,80000b1e <_etoa+0x60>
    .word 0x22a517d3  # fneg.d	fa5,fa0
    .word 0xe2078653  # fmv.x.d	a2,fa5
    .word 0x40097593  # andi	a1,s2,1024
    .half 0xe191  # bnez	a1,80000b26 <_etoa+0x68>
    .half 0x4719  # li	a4,6
    .word 0x03465793  # srli	a5,a2,0x34
    .word 0x7ff7f793  # andi	a5,a5,2047
    .word 0xc017879b  # addiw	a5,a5,-1023
    .word 0xd2078653  # fcvt.d.w	fa2,a5
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2827b687  # fld	fa3,642(a5) # 80001db8 <pow10.0+0x60>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2827b707  # fld	fa4,642(a5) # 80001dc0 <pow10.0+0x68>
    .word 0x00c61693  # slli	a3,a2,0xc
    .word 0x3ff00793  # li	a5,1023
    .half 0x17d2  # slli	a5,a5,0x34
    .half 0x82b1  # srli	a3,a3,0xc
    .half 0x8edd  # or	a3,a3,a5
    .word 0x72d67643  # fmadd.d	fa2,fa2,fa3,fa4
    .word 0x00001517  # auipc	a0,0x1
    .word 0x27053787  # fld	fa5,624(a0) # 80001dc8 <pow10.0+0x70>
    .word 0xf2068753  # fmv.d.x	fa4,a3
    .word 0x00001797  # auipc	a5,0x1
    .word 0x26c7b587  # fld	fa1,620(a5) # 80001dd0 <pow10.0+0x78>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x26c7b687  # fld	fa3,620(a5) # 80001dd8 <pow10.0+0x80>
    .word 0x0af777d3  # fsub.d	fa5,fa4,fa5
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2687b207  # fld	ft4,616(a5) # 80001de0 <pow10.0+0x88>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2687b187  # fld	ft3,616(a5) # 80001de8 <pow10.0+0x90>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2687b107  # fld	ft2,616(a5) # 80001df0 <pow10.0+0x98>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2687b707  # fld	fa4,616(a5) # 80001df8 <pow10.0+0xa0>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2707b087  # fld	ft1,624(a5) # 80001e08 <pow10.0+0xb0>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2787b007  # fld	ft0,632(a5) # 80001e18 <pow10.0+0xc0>
    .word 0x62b7f7c3  # fmadd.d	fa5,fa5,fa1,fa2
    .word 0x00001797  # auipc	a5,0x1
    .word 0x2547b587  # fld	fa1,596(a5) # 80001e00 <pow10.0+0xa8>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x25c7b607  # fld	fa2,604(a5) # 80001e10 <pow10.0+0xb8>
    .word 0xc20797d3  # fcvt.w.d	a5,fa5,rtz
    .word 0xd20787d3  # fcvt.d.w	fa5,a5
    .word 0x00078b9b  # sext.w	s7,a5
    .word 0x22d7f6c3  # fmadd.d	fa3,fa5,fa3,ft4
    .word 0xc20696d3  # fcvt.w.d	a3,fa3,rtz
    .word 0xd20686d3  # fcvt.d.w	fa3,a3
    .word 0x3ff6869b  # addiw	a3,a3,1023
    .half 0x16d2  # slli	a3,a3,0x34
    .word 0x1236f6d3  # fmul.d	fa3,fa3,ft3
    .word 0x6a27f7c7  # fmsub.d	fa5,fa5,ft2,fa3
    .word 0x12f7f6d3  # fmul.d	fa3,fa5,fa5
    .word 0x0af67653  # fsub.d	fa2,fa2,fa5
    .word 0x02f7f7d3  # fadd.d	fa5,fa5,fa5
    .word 0x1ae6f753  # fdiv.d	fa4,fa3,fa4
    .word 0x02b77753  # fadd.d	fa4,fa4,fa1
    .word 0x1ae6f753  # fdiv.d	fa4,fa3,fa4
    .word 0x02177753  # fadd.d	fa4,fa4,ft1
    .word 0x1ae6f6d3  # fdiv.d	fa3,fa3,fa4
    .word 0xf2068753  # fmv.d.x	fa4,a3
    .word 0x02c6f6d3  # fadd.d	fa3,fa3,fa2
    .word 0x1ad7f7d3  # fdiv.d	fa5,fa5,fa3
    .word 0x0207f7d3  # fadd.d	fa5,fa5,ft0
    .word 0x12e7f7d3  # fmul.d	fa5,fa5,fa4
    .word 0xf2060753  # fmv.d.x	fa4,a2
    .word 0xa2f716d3  # flt.d	a3,fa4,fa5
    .word 0xe20788d3  # fmv.x.d	a7,fa5
    .half 0xc699  # beqz	a3,80000c30 <_etoa+0x172>
    .word 0x1ab7f7d3  # fdiv.d	fa5,fa5,fa1
    .word 0xfff78b9b  # addiw	s7,a5,-1
    .word 0xe20788d3  # fmv.x.d	a7,fa5
    .word 0x063b8b1b  # addiw	s6,s7,99
    .word 0x0c600693  # li	a3,198
    .word 0x28b01793  # bseti	a5,zero,0xb
    .word 0x0166bb33  # sltu	s6,a3,s6
    .word 0x00f977b3  # and	a5,s2,a5
    .half 0x0b11  # addi	s6,s6,4
    .word 0x00297c13  # andi	s8,s2,2
    .half 0xc3c9  # beqz	a5,80000ccc <_etoa+0x20e>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x1d47b787  # fld	fa5,468(a5) # 80001e20 <pow10.0+0xc8>
    .word 0xf2060753  # fmv.d.x	fa4,a2
    .word 0xa2e787d3  # fle.d	a5,fa5,fa4
    .word 0x12078e63  # beqz	a5,80000d98 <_etoa+0x2da>
    .word 0x00001797  # auipc	a5,0x1
    .word 0x1c87b787  # fld	fa5,456(a5) # 80001e28 <pow10.0+0xd0>
    .word 0xa2f717d3  # flt.d	a5,fa4,fa5
    .word 0x12078663  # beqz	a5,80000d98 <_etoa+0x2da>
    .half 0x4681  # li	a3,0
    .word 0x00ebd663  # bge	s7,a4,80000c7e <_etoa+0x1c0>
    .word 0xfff7069b  # addiw	a3,a4,-1
    .word 0x417686bb  # subw	a3,a3,s7
    .word 0xf20007d3  # fmv.d.x	fa5,zero
    .word 0xa2f517d3  # flt.d	a5,fa0,fa5
    .word 0x14079363  # bnez	a5,80000dcc <_etoa+0x30e>
    .word 0xf2060553  # fmv.d.x	fa0,a2
    .word 0xfff97813  # andi	a6,s2,-1
    .word 0x48b81813  # bclri	a6,a6,0xb
    .half 0x8736  # mv	a4,a3
    .half 0x7b02  # ld	s6,32(sp)
    .half 0x6be2  # ld	s7,24(sp)
    .half 0x6c42  # ld	s8,16(sp)
    .word 0x40086813  # ori	a6,a6,1024
    .half 0x87d2  # mv	a5,s4
    .half 0x86a6  # mv	a3,s1
    .half 0x864e  # mv	a2,s3
    .half 0x85a2  # mv	a1,s0
    .half 0x8556  # mv	a0,s5
    .half 0xa039  # j	80000cba <_etoa+0x1fc>
    .half 0x884a  # mv	a6,s2
    .half 0x87d2  # mv	a5,s4
    .half 0x86a6  # mv	a3,s1
    .half 0x864e  # mv	a2,s3
    .half 0x85a2  # mv	a1,s0
    .half 0x8556  # mv	a0,s5
    .half 0x6446  # ld	s0,80(sp)
    .half 0x60e6  # ld	ra,88(sp)
    .half 0x64a6  # ld	s1,72(sp)
    .half 0x6906  # ld	s2,64(sp)
    .half 0x79e2  # ld	s3,56(sp)
    .half 0x7a42  # ld	s4,48(sp)
    .half 0x7aa2  # ld	s5,40(sp)
    .half 0x6125  # addi	sp,sp,96
    .half 0xaa09  # j	80000ddc <_ftoa>
    .word 0x014b7563  # bgeu	s6,s4,80000cd6 <_etoa+0x218>
    .word 0x0c0c0f63  # beqz	s8,80000dae <_etoa+0x2f0>
    .half 0x4c09  # li	s8,2
    .word 0x000b8a63  # beqz	s7,80000cea <_etoa+0x22c>
    .word 0xf20607d3  # fmv.d.x	fa5,a2
    .word 0xf2088753  # fmv.d.x	fa4,a7
    .word 0x1ae7f7d3  # fdiv.d	fa5,fa5,fa4
    .word 0xe2078653  # fmv.x.d	a2,fa5
    .word 0xf20007d3  # fmv.d.x	fa5,zero
    .word 0xa2f516d3  # flt.d	a3,fa0,fa5
    .word 0xf2060553  # fmv.d.x	fa0,a2
    .half 0xe2e5  # bnez	a3,80000dd6 <_etoa+0x318>
    .word 0xfff97813  # andi	a6,s2,-1
    .word 0x48b81813  # bclri	a6,a6,0xb
    .half 0x86a6  # mv	a3,s1
    .half 0x864e  # mv	a2,s3
    .half 0x85a2  # mv	a1,s0
    .half 0x8556  # mv	a0,s5
    .word 0x0d4000ef  # jal	80000ddc <_ftoa>
    .word 0x48595813  # bexti	a6,s2,0x5
    .half 0x187d  # addi	a6,a6,-1
    .word 0x02087813  # andi	a6,a6,32
    .half 0x862a  # mv	a2,a0
    .half 0x86a6  # mv	a3,s1
    .word 0x04580513  # addi	a0,a6,69
    .half 0x85a2  # mv	a1,s0
    .word 0x00160913  # addi	s2,a2,1
    .half 0x9a82  # jalr	s5
    .half 0x4795  # li	a5,5
    .half 0x3b7d  # addiw	s6,s6,-1
    .word 0x4170073b  # negw	a4,s7
    .half 0x864a  # mv	a2,s2
    .half 0xe43e  # sd	a5,8(sp)
    .half 0xe05a  # sd	s6,0(sp)
    .word 0x0b776733  # max	a4,a4,s7
    .word 0x01fbd79b  # srliw	a5,s7,0x1f
    .half 0x86a6  # mv	a3,s1
    .half 0x85a2  # mv	a1,s0
    .half 0x8556  # mv	a0,s5
    .half 0x4881  # li	a7,0
    .half 0x4829  # li	a6,10
    .word 0x9c9ff0ef  # jal	8000070e <_ntoa_long>
    .half 0x892a  # mv	s2,a0
    .word 0x020c0263  # beqz	s8,80000d70 <_etoa+0x2b2>
    .word 0x413509b3  # sub	s3,a0,s3
    .word 0x080a0a3b  # zext.w	s4,s4
    .word 0x0149fc63  # bgeu	s3,s4,80000d70 <_etoa+0x2b2>
    .half 0x864a  # mv	a2,s2
    .half 0x86a6  # mv	a3,s1
    .half 0x85a2  # mv	a1,s0
    .word 0x02000513  # li	a0,32
    .half 0x0985  # addi	s3,s3,1
    .half 0x0905  # addi	s2,s2,1
    .half 0x9a82  # jalr	s5
    .word 0xff49e8e3  # bltu	s3,s4,80000d5c <_etoa+0x29e>
    .half 0x60e6  # ld	ra,88(sp)
    .half 0x6446  # ld	s0,80(sp)
    .half 0x7b02  # ld	s6,32(sp)
    .half 0x6be2  # ld	s7,24(sp)
    .half 0x6c42  # ld	s8,16(sp)
    .half 0x64a6  # ld	s1,72(sp)
    .half 0x79e2  # ld	s3,56(sp)
    .half 0x7a42  # ld	s4,48(sp)
    .half 0x7aa2  # ld	s5,40(sp)
    .half 0x854a  # mv	a0,s2
    .half 0x6906  # ld	s2,64(sp)
    .half 0x6125  # addi	sp,sp,96
    .half 0x4581  # li	a1,0
    .half 0x4601  # li	a2,0
    .half 0x4681  # li	a3,0
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x4801  # li	a6,0
    .half 0x4881  # li	a7,0
    .half 0x8082  # ret
    .half 0xcf11  # beqz	a4,80000db4 <_etoa+0x2f6>
    .half 0xc58d  # beqz	a1,80000dc4 <_etoa+0x306>
    .half 0x377d  # addiw	a4,a4,-1
    .half 0x4781  # li	a5,0
    .word 0xf34b7be3  # bgeu	s6,s4,80000cd6 <_etoa+0x218>
    .word 0x000c0563  # beqz	s8,80000dae <_etoa+0x2f0>
    .half 0x4c09  # li	s8,2
    .half 0x4781  # li	a5,0
    .half 0xb72d  # j	80000cd6 <_etoa+0x218>
    .word 0x416a07bb  # subw	a5,s4,s6
    .half 0xb715  # j	80000cd6 <_etoa+0x218>
    .half 0x4781  # li	a5,0
    .word 0xf34b70e3  # bgeu	s6,s4,80000cd6 <_etoa+0x218>
    .word 0xfe0c0ae3  # beqz	s8,80000dae <_etoa+0x2f0>
    .half 0x4781  # li	a5,0
    .half 0x4c09  # li	s8,2
    .half 0xbf11  # j	80000cd6 <_etoa+0x218>
    .word 0xff4b6be3  # bltu	s6,s4,80000dba <_etoa+0x2fc>
    .half 0x4781  # li	a5,0
    .half 0xb731  # j	80000cd6 <_etoa+0x218>
    .word 0xf20607d3  # fmv.d.x	fa5,a2
    .word 0x22f79553  # fneg.d	fa0,fa5
    .half 0xbd6d  # j	80000c8e <_etoa+0x1d0>
    .word 0x22a51553  # fneg.d	fa0,fa0
    .half 0xbf39  # j	80000cf8 <_etoa+0x23a>
    .section .text._ftoa, "ax", @progbits
    .balign 2
_ftoa:
    .half 0x88c2  # mv	a7,a6
    .word 0xa2a52853  # feq.d	a6,fa0,fa0
    .word 0x14080863  # beqz	a6,80000f32 <_ftoa+0x156>
    .half 0x7139  # addi	sp,sp,-64
    .half 0xf426  # sd	s1,40(sp)
    .word 0x00001497  # auipc	s1,0x1
    .word 0xfc64b787  # fld	fa5,-58(s1) # 80001db0 <pow10.0+0x58>
    .half 0xfc06  # sd	ra,56(sp)
    .word 0xa2f51853  # flt.d	a6,fa0,fa5
    .word 0x20081863  # bnez	a6,80001008 <_ftoa+0x22c>
    .half 0xf822  # sd	s0,48(sp)
    .half 0x8436  # mv	s0,a3
    .word 0x00001697  # auipc	a3,0x1
    .word 0xfa86b787  # fld	fa5,-88(a3) # 80001da8 <pow10.0+0x50>
    .half 0x8faa  # mv	t6,a0
    .half 0x82ae  # mv	t0,a1
    .word 0xa2a796d3  # flt.d	a3,fa5,fa0
    .half 0x83b2  # mv	t2,a2
    .half 0xeee5  # bnez	a3,80000f0a <_ftoa+0x12e>
    .word 0x00001697  # auipc	a3,0x1
    .word 0x01c6b787  # fld	fa5,28(a3) # 80001e30 <pow10.0+0xd8>
    .word 0xa2a796d3  # flt.d	a3,fa5,fa0
    .word 0x1c069a63  # bnez	a3,80000ff4 <_ftoa+0x218>
    .word 0x00001697  # auipc	a3,0x1
    .word 0x0146b787  # fld	fa5,20(a3) # 80001e38 <pow10.0+0xe0>
    .word 0xa2f516d3  # flt.d	a3,fa0,fa5
    .word 0x1c069263  # bnez	a3,80000ff4 <_ftoa+0x218>
    .word 0xf20007d3  # fmv.d.x	fa5,zero
    .half 0x4581  # li	a1,0
    .word 0xa2f516d3  # flt.d	a3,fa0,fa5
    .word 0x1a069763  # bnez	a3,80000fec <_ftoa+0x210>
    .word 0x4008f693  # andi	a3,a7,1024
    .half 0xe291  # bnez	a3,80000e4a <_ftoa+0x6e>
    .half 0x4719  # li	a4,6
    .half 0x4301  # li	t1,0
    .half 0x868a  # mv	a3,sp
    .half 0x4525  # li	a0,9
    .word 0x03000e13  # li	t3,48
    .word 0x02000813  # li	a6,32
    .word 0x00e57a63  # bgeu	a0,a4,80000e6c <_ftoa+0x90>
    .half 0x0305  # addi	t1,t1,1
    .word 0x00668633  # add	a2,a3,t1
    .word 0xffc60fa3  # sb	t3,-1(a2)
    .half 0x377d  # addiw	a4,a4,-1
    .word 0xff0318e3  # bne	t1,a6,80000e58 <_ftoa+0x7c>
    .word 0xc2051853  # fcvt.w.d	a6,fa0,rtz
    .word 0x00001617  # auipc	a2,0x1
    .word 0xee860613  # addi	a2,a2,-280 # 80001d58 <pow10.0>
    .word 0x20c7663b  # sh3add.uw	a2,a4,a2
    .word 0xd20807d3  # fcvt.d.w	fa5,a6
    .half 0x2214  # fld	fa3,0(a2)
    .word 0x00001617  # auipc	a2,0x1
    .word 0xf5e63707  # fld	fa4,-162(a2) # 80001de0 <pow10.0+0x88>
    .word 0x0af577d3  # fsub.d	fa5,fa0,fa5
    .word 0x00080f1b  # sext.w	t5,a6
    .word 0x12d7f7d3  # fmul.d	fa5,fa5,fa3
    .word 0xc2379553  # fcvt.lu.d	a0,fa5,rtz
    .word 0xd2357653  # fcvt.d.lu	fa2,a0
    .word 0x0ac7f7d3  # fsub.d	fa5,fa5,fa2
    .word 0xa2f71653  # flt.d	a2,fa4,fa5
    .half 0xce51  # beqz	a2,80000f42 <_ftoa+0x166>
    .half 0x0505  # addi	a0,a0,1
    .word 0xd23577d3  # fcvt.d.lu	fa5,a0
    .word 0xa2f68653  # fle.d	a2,fa3,fa5
    .half 0xc601  # beqz	a2,80000eba <_ftoa+0xde>
    .word 0x00180f1b  # addiw	t5,a6,1
    .half 0x4501  # li	a0,0
    .half 0xcb59  # beqz	a4,80000f50 <_ftoa+0x174>
    .word 0xccccd637  # lui	a2,0xccccd
    .word 0xccd60613  # addi	a2,a2,-819 # ffffffffcccccccd <_pmem_end+0xffffffff0ccccccd>
    .word 0x02061493  # slli	s1,a2,0x20
    .word 0xfe070e9b  # addiw	t4,a4,-32
    .half 0xf04a  # sd	s2,32(sp)
    .half 0x94b2  # add	s1,s1,a2
    .word 0x006e8ebb  # addw	t4,t4,t1
    .half 0x4925  # li	s2,9
    .half 0xa00d  # j	80000ef8 <_ftoa+0x11c>
    .word 0x02953633  # mulhu	a2,a0,s1
    .half 0x377d  # addiw	a4,a4,-1
    .half 0x820d  # srli	a2,a2,0x3
    .word 0x20c64e33  # sh2add	t3,a2,a2
    .half 0x0e06  # slli	t3,t3,0x1
    .word 0x41c50e33  # sub	t3,a0,t3
    .word 0x030e0e1b  # addiw	t3,t3,48
    .word 0xffc80fa3  # sb	t3,-1(a6)
    .word 0x18a97363  # bgeu	s2,a0,80001078 <_ftoa+0x29c>
    .half 0x8532  # mv	a0,a2
    .half 0x0305  # addi	t1,t1,1
    .word 0x00668833  # add	a6,a3,t1
    .word 0xfdd71de3  # bne	a4,t4,80000ed8 <_ftoa+0xfc>
    .half 0x7902  # ld	s2,32(sp)
    .word 0x02000313  # li	t1,32
    .half 0xa8b1  # j	80000f64 <_ftoa+0x188>
    .word 0x0048f713  # andi	a4,a7,4
    .half 0xeb69  # bnez	a4,80000fe0 <_ftoa+0x204>
    .word 0x00001717  # auipc	a4,0x1
    .word 0xc9070713  # addi	a4,a4,-880 # 80001ba0 <printf_+0x3a4>
    .half 0x468d  # li	a3,3
    .half 0x883e  # mv	a6,a5
    .half 0x87b6  # mv	a5,a3
    .half 0x86a2  # mv	a3,s0
    .half 0x7442  # ld	s0,48(sp)
    .half 0x70e2  # ld	ra,56(sp)
    .half 0x74a2  # ld	s1,40(sp)
    .half 0x861e  # mv	a2,t2
    .half 0x8596  # mv	a1,t0
    .half 0x857e  # mv	a0,t6
    .half 0x6121  # addi	sp,sp,64
    .word 0xf12ff06f  # j	80000640 <_out_rev>
    .half 0x883e  # mv	a6,a5
    .word 0x00001717  # auipc	a4,0x1
    .word 0xc7470713  # addi	a4,a4,-908 # 80001ba8 <printf_+0x3ac>
    .half 0x478d  # li	a5,3
    .word 0xf02ff06f  # j	80000640 <_out_rev>
    .word 0xa2e79653  # flt.d	a2,fa5,fa4
    .half 0xfa35  # bnez	a2,80000eba <_ftoa+0xde>
    .word 0x1a051563  # bnez	a0,800010f2 <_ftoa+0x316>
    .half 0x0505  # addi	a0,a0,1
    .half 0xf73d  # bnez	a4,80000ebc <_ftoa+0xe0>
    .word 0xd20f07d3  # fcvt.d.w	fa5,t5
    .word 0x0af57553  # fsub.d	fa0,fa0,fa5
    .word 0xa2e51753  # flt.d	a4,fa0,fa4
    .half 0xe701  # bnez	a4,80000f64 <_ftoa+0x188>
    .half 0x2f05  # addiw	t5,t5,1
    .word 0xffef7f13  # andi	t5,t5,-2
    .word 0x66666537  # lui	a0,0x66666
    .word 0x66750513  # addi	a0,a0,1639 # 66666667 <i+0x66666647>
    .word 0x02000813  # li	a6,32
    .half 0xa80d  # j	80000fa2 <_ftoa+0x1c6>
    .word 0x02af0eb3  # mul	t4,t5,a0
    .half 0x0305  # addi	t1,t1,1
    .word 0x00668633  # add	a2,a3,t1
    .word 0x422ede93  # srai	t4,t4,0x22
    .word 0x40ee8ebb  # subw	t4,t4,a4
    .word 0x002e9e1b  # slliw	t3,t4,0x2
    .word 0x01de0e3b  # addw	t3,t3,t4
    .word 0x001e1e1b  # slliw	t3,t3,0x1
    .word 0x41cf0e3b  # subw	t3,t5,t3
    .word 0x030e0e1b  # addiw	t3,t3,48
    .word 0xffc60fa3  # sb	t3,-1(a2)
    .half 0x8f76  # mv	t5,t4
    .word 0x080e8063  # beqz	t4,8000101e <_ftoa+0x242>
    .word 0x41ff571b  # sraiw	a4,t5,0x1f
    .word 0xfd0316e3  # bne	t1,a6,80000f72 <_ftoa+0x196>
    .word 0x0038f713  # andi	a4,a7,3
    .half 0x4605  # li	a2,1
    .word 0x08c71863  # bne	a4,a2,80001040 <_ftoa+0x264>
    .half 0xc7d1  # beqz	a5,80001040 <_ftoa+0x264>
    .word 0x0e058b63  # beqz	a1,800010ac <_ftoa+0x2d0>
    .half 0x37fd  # addiw	a5,a5,-1
    .word 0x08f37263  # bgeu	t1,a5,80001040 <_ftoa+0x264>
    .word 0x02000613  # li	a2,32
    .word 0x03000813  # li	a6,48
    .word 0x0807853b  # zext.w	a0,a5
    .word 0x06c30a63  # beq	t1,a2,80001040 <_ftoa+0x264>
    .half 0x0305  # addi	t1,t1,1
    .word 0x00668733  # add	a4,a3,t1
    .word 0xff070fa3  # sb	a6,-1(a4)
    .word 0xfea369e3  # bltu	t1,a0,80000fcc <_ftoa+0x1f0>
    .half 0xa0a9  # j	80001028 <_ftoa+0x24c>
    .word 0x00001717  # auipc	a4,0x1
    .word 0xbb870713  # addi	a4,a4,-1096 # 80001b98 <printf_+0x39c>
    .half 0x4691  # li	a3,4
    .half 0xbf05  # j	80000f1a <_ftoa+0x13e>
    .word 0x0aa7f553  # fsub.d	fa0,fa5,fa0
    .half 0x4585  # li	a1,1
    .half 0xbd81  # j	80000e42 <_ftoa+0x66>
    .half 0x86a2  # mv	a3,s0
    .half 0x7442  # ld	s0,48(sp)
    .half 0x70e2  # ld	ra,56(sp)
    .half 0x74a2  # ld	s1,40(sp)
    .half 0x8846  # mv	a6,a7
    .half 0x861e  # mv	a2,t2
    .half 0x8596  # mv	a1,t0
    .half 0x857e  # mv	a0,t6
    .half 0x6121  # addi	sp,sp,64
    .half 0xbc65  # j	80000abe <_etoa>
    .half 0x70e2  # ld	ra,56(sp)
    .half 0x74a2  # ld	s1,40(sp)
    .half 0x883e  # mv	a6,a5
    .half 0x4791  # li	a5,4
    .word 0x00001717  # auipc	a4,0x1
    .word 0xba070713  # addi	a4,a4,-1120 # 80001bb0 <printf_+0x3b4>
    .half 0x6121  # addi	sp,sp,64
    .word 0xe26ff06f  # j	80000640 <_out_rev>
    .word 0x0038f713  # andi	a4,a7,3
    .half 0x4605  # li	a2,1
    .word 0x0ec70263  # beq	a4,a2,80001108 <_ftoa+0x32c>
    .word 0x02000713  # li	a4,32
    .word 0x00e30a63  # beq	t1,a4,80001040 <_ftoa+0x264>
    .half 0xc9d1  # beqz	a1,800010c4 <_ftoa+0x2e8>
    .word 0x00230733  # add	a4,t1,sp
    .word 0x02d00613  # li	a2,45
    .word 0x00c70023  # sb	a2,0(a4)
    .half 0x0305  # addi	t1,t1,1
    .half 0x883e  # mv	a6,a5
    .half 0x8736  # mv	a4,a3
    .half 0x879a  # mv	a5,t1
    .half 0x86a2  # mv	a3,s0
    .half 0x861e  # mv	a2,t2
    .half 0x8596  # mv	a1,t0
    .half 0x857e  # mv	a0,t6
    .word 0xdf2ff0ef  # jal	80000640 <_out_rev>
    .half 0x70e2  # ld	ra,56(sp)
    .half 0x7442  # ld	s0,48(sp)
    .half 0x74a2  # ld	s1,40(sp)
    .half 0x6121  # addi	sp,sp,64
    .half 0x4281  # li	t0,0
    .half 0x4301  # li	t1,0
    .half 0x4381  # li	t2,0
    .half 0x4581  # li	a1,0
    .half 0x4601  # li	a2,0
    .half 0x4681  # li	a3,0
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x4801  # li	a6,0
    .half 0x4881  # li	a7,0
    .half 0x4e01  # li	t3,0
    .half 0x4e81  # li	t4,0
    .half 0x4f01  # li	t5,0
    .half 0x4f81  # li	t6,0
    .half 0x8082  # ret
    .word 0x02000613  # li	a2,32
    .word 0xe8c303e3  # beq	t1,a2,80000f02 <_ftoa+0x126>
    .word 0x08670e3b  # add.uw	t3,a4,t1
    .word 0x03000513  # li	a0,48
    .word 0x01c30a63  # beq	t1,t3,8000109c <_ftoa+0x2c0>
    .half 0x0305  # addi	t1,t1,1
    .word 0x00668733  # add	a4,a3,t1
    .word 0xfea70fa3  # sb	a0,-1(a4)
    .word 0xfec319e3  # bne	t1,a2,80001088 <_ftoa+0x2ac>
    .half 0xb5a5  # j	80000f02 <_ftoa+0x126>
    .half 0x9e0a  # add	t3,t3,sp
    .word 0x02e00713  # li	a4,46
    .word 0x00ee0023  # sb	a4,0(t3)
    .half 0x7902  # ld	s2,32(sp)
    .half 0x0305  # addi	t1,t1,1
    .half 0xbd6d  # j	80000f64 <_ftoa+0x188>
    .word 0x00c8f713  # andi	a4,a7,12
    .half 0xc739  # beqz	a4,800010fe <_ftoa+0x322>
    .half 0x37fd  # addiw	a5,a5,-1
    .word 0x0807873b  # zext.w	a4,a5
    .word 0xf0e364e3  # bltu	t1,a4,80000fc0 <_ftoa+0x1e4>
    .word 0x02000713  # li	a4,32
    .word 0xf8e300e3  # beq	t1,a4,80001040 <_ftoa+0x264>
    .word 0x0048f713  # andi	a4,a7,4
    .half 0xcb09  # beqz	a4,800010da <_ftoa+0x2fe>
    .word 0x00230733  # add	a4,t1,sp
    .word 0x02b00613  # li	a2,43
    .word 0x00c70023  # sb	a2,0(a4)
    .half 0x0305  # addi	t1,t1,1
    .half 0xb7a5  # j	80001040 <_ftoa+0x264>
    .word 0x0088f713  # andi	a4,a7,8
    .half 0xd32d  # beqz	a4,80001040 <_ftoa+0x264>
    .word 0x02000613  # li	a2,32
    .word 0x00c30733  # add	a4,t1,a2
    .half 0x970a  # add	a4,a4,sp
    .word 0xfec70023  # sb	a2,-32(a4)
    .half 0x0305  # addi	t1,t1,1
    .half 0xbf81  # j	80001040 <_ftoa+0x264>
    .word 0x00157613  # andi	a2,a0,1
    .word 0xdc0602e3  # beqz	a2,80000eba <_ftoa+0xde>
    .half 0x0505  # addi	a0,a0,1
    .half 0xbd89  # j	80000f4e <_ftoa+0x172>
    .word 0x0807873b  # zext.w	a4,a5
    .word 0xeae36fe3  # bltu	t1,a4,80000fc0 <_ftoa+0x1e4>
    .half 0xbf2d  # j	80001040 <_ftoa+0x264>
    .half 0xd385  # beqz	a5,80001028 <_ftoa+0x24c>
    .half 0xd1cd  # beqz	a1,800010ac <_ftoa+0x2d0>
    .half 0x37fd  # addiw	a5,a5,-1
    .word 0x0807873b  # zext.w	a4,a5
    .word 0xeae367e3  # bltu	t1,a4,80000fc0 <_ftoa+0x1e4>
    .word 0xf1031ee3  # bne	t1,a6,80001032 <_ftoa+0x256>
    .half 0xb71d  # j	80001040 <_ftoa+0x264>
    .section .text._out_char, "ax", @progbits
    .balign 2
_out_char:
    .half 0xe119  # bnez	a0,80001122 <_out_char+0x6>
    .half 0x4501  # li	a0,0
    .half 0x8082  # ret
    .word 0xc9aff06f  # j	800005bc <_putc>
    .section .text._vsnprintf, "ax", @progbits
    .balign 2
_vsnprintf:
    .half 0x7171  # addi	sp,sp,-176
    .half 0xe94a  # sd	s2,144(sp)
    .half 0xe54e  # sd	s3,136(sp)
    .half 0xe152  # sd	s4,128(sp)
    .half 0xf4de  # sd	s7,104(sp)
    .half 0xece6  # sd	s9,88(sp)
    .half 0xf506  # sd	ra,168(sp)
    .half 0xf122  # sd	s0,160(sp)
    .half 0xe8ea  # sd	s10,80(sp)
    .half 0x89ae  # mv	s3,a1
    .half 0x8932  # mv	s2,a2
    .half 0x8cb6  # mv	s9,a3
    .half 0x8bba  # mv	s7,a4
    .half 0x8a2a  # mv	s4,a0
    .word 0x38058863  # beqz	a1,800014d2 <_vsnprintf+0x3ac>
    .word 0x000cc503  # lbu	a0,0(s9)
    .half 0x4d01  # li	s10,0
    .word 0x38050c63  # beqz	a0,800014e4 <_vsnprintf+0x3be>
    .half 0xed26  # sd	s1,152(sp)
    .half 0xfcd6  # sd	s5,120(sp)
    .half 0xf8da  # sd	s6,112(sp)
    .half 0xe4ee  # sd	s11,72(sp)
    .word 0x02500b13  # li	s6,37
    .half 0x44c1  # li	s1,16
    .word 0x00001d97  # auipc	s11,0x1
    .word 0xa5ad8d93  # addi	s11,s11,-1446 # 80001bb8 <__am_mainargs+0x3>
    .half 0x4aa5  # li	s5,9
    .half 0xa811  # j	8000117c <_vsnprintf+0x56>
    .half 0x866a  # mv	a2,s10
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x0d05  # addi	s10,s10,1
    .half 0x9a02  # jalr	s4
    .word 0x000cc503  # lbu	a0,0(s9)
    .word 0x12050a63  # beqz	a0,800012ac <_vsnprintf+0x186>
    .half 0x0c85  # addi	s9,s9,1
    .word 0xff6516e3  # bne	a0,s6,8000116a <_vsnprintf+0x44>
    .half 0x4401  # li	s0,0
    .word 0x000cc503  # lbu	a0,0(s9)
    .word 0x001c8693  # addi	a3,s9,1
    .word 0xfe05079b  # addiw	a5,a0,-32
    .word 0x0ff7f793  # zext.b	a5,a5
    .word 0x00f4e763  # bltu	s1,a5,800011a2 <_vsnprintf+0x7c>
    .word 0x21b7c7b3  # sh2add	a5,a5,s11
    .half 0x439c  # lw	a5,0(a5)
    .half 0x97ee  # add	a5,a5,s11
    .half 0x8782  # jr	a5
    .word 0xfd05079b  # addiw	a5,a0,-48
    .word 0x0ff7f793  # zext.b	a5,a5
    .word 0x0afaf563  # bgeu	s5,a5,80001254 <_vsnprintf+0x12e>
    .word 0x02a00713  # li	a4,42
    .half 0x4781  # li	a5,0
    .word 0x18e50463  # beq	a0,a4,8000133c <_vsnprintf+0x216>
    .word 0x02e00713  # li	a4,46
    .half 0x4881  # li	a7,0
    .word 0x0ce50363  # beq	a0,a4,80001284 <_vsnprintf+0x15e>
    .word 0xf985071b  # addiw	a4,a0,-104
    .word 0x0ff77713  # zext.b	a4,a4
    .half 0x4649  # li	a2,18
    .word 0x04e66a63  # bltu	a2,a4,80001220 <_vsnprintf+0xfa>
    .word 0x00001617  # auipc	a2,0x1
    .word 0xa2c60613  # addi	a2,a2,-1492 # 80001bfc <__am_mainargs+0x47>
    .word 0x20c74733  # sh2add	a4,a4,a2
    .half 0x4318  # lw	a4,0(a4)
    .half 0x9732  # add	a4,a4,a2
    .half 0x8702  # jr	a4
    .word 0x00146413  # ori	s0,s0,1
    .half 0x2401  # sext.w	s0,s0
    .half 0x8cb6  # mv	s9,a3
    .half 0xbf69  # j	80001184 <_vsnprintf+0x5e>
    .word 0x00246413  # ori	s0,s0,2
    .half 0x2401  # sext.w	s0,s0
    .half 0x8cb6  # mv	s9,a3
    .half 0xbf41  # j	80001184 <_vsnprintf+0x5e>
    .word 0x00446413  # ori	s0,s0,4
    .half 0x2401  # sext.w	s0,s0
    .half 0x8cb6  # mv	s9,a3
    .half 0xb759  # j	80001184 <_vsnprintf+0x5e>
    .word 0x01046413  # ori	s0,s0,16
    .half 0x2401  # sext.w	s0,s0
    .half 0x8cb6  # mv	s9,a3
    .half 0xbfb5  # j	80001184 <_vsnprintf+0x5e>
    .word 0x00846413  # ori	s0,s0,8
    .half 0x2401  # sext.w	s0,s0
    .half 0x8cb6  # mv	s9,a3
    .half 0xbf8d  # j	80001184 <_vsnprintf+0x5e>
    .word 0x001cc503  # lbu	a0,1(s9)
    .word 0x10046413  # ori	s0,s0,256
    .half 0x2401  # sext.w	s0,s0
    .half 0x0685  # addi	a3,a3,1
    .word 0x06700713  # li	a4,103
    .half 0x8cb6  # mv	s9,a3
    .word 0x0ca76563  # bltu	a4,a0,800012f0 <_vsnprintf+0x1ca>
    .word 0x02400713  # li	a4,36
    .word 0xf2a77ee3  # bgeu	a4,a0,8000116a <_vsnprintf+0x44>
    .word 0xfdb5071b  # addiw	a4,a0,-37
    .word 0x0ff77713  # zext.b	a4,a4
    .word 0x04200693  # li	a3,66
    .word 0xf2e6e6e3  # bltu	a3,a4,8000116a <_vsnprintf+0x44>
    .word 0x00001697  # auipc	a3,0x1
    .word 0xa0668693  # addi	a3,a3,-1530 # 80001c48 <__am_mainargs+0x93>
    .word 0x20d74733  # sh2add	a4,a4,a3
    .half 0x4318  # lw	a4,0(a4)
    .half 0x9736  # add	a4,a4,a3
    .half 0x8702  # jr	a4
    .half 0x4781  # li	a5,0
    .word 0x0027971b  # slliw	a4,a5,0x2
    .half 0x9f3d  # addw	a4,a4,a5
    .word 0x0017171b  # slliw	a4,a4,0x1
    .half 0x9f29  # addw	a4,a4,a0
    .word 0x0006c503  # lbu	a0,0(a3)
    .word 0xfd07079b  # addiw	a5,a4,-48
    .half 0x8cb6  # mv	s9,a3
    .word 0xfd05071b  # addiw	a4,a0,-48
    .word 0x0ff77713  # zext.b	a4,a4
    .half 0x0685  # addi	a3,a3,1
    .word 0xfeeaf0e3  # bgeu	s5,a4,80001256 <_vsnprintf+0x130>
    .word 0x02e00713  # li	a4,46
    .half 0x4881  # li	a7,0
    .word 0xf4e511e3  # bne	a0,a4,800011c2 <_vsnprintf+0x9c>
    .word 0x001cc503  # lbu	a0,1(s9)
    .word 0x40046413  # ori	s0,s0,1024
    .half 0x4725  # li	a4,9
    .word 0xfd05059b  # addiw	a1,a0,-48
    .word 0x0ff5f593  # zext.b	a1,a1
    .half 0x2401  # sext.w	s0,s0
    .half 0x8636  # mv	a2,a3
    .word 0x24b77963  # bgeu	a4,a1,800014ec <_vsnprintf+0x3c6>
    .word 0x02a00713  # li	a4,42
    .word 0x28e50b63  # beq	a0,a4,80001538 <_vsnprintf+0x412>
    .half 0x8cb6  # mv	s9,a3
    .half 0x0685  # addi	a3,a3,1
    .half 0xbf21  # j	800011c2 <_vsnprintf+0x9c>
    .half 0x64ea  # ld	s1,152(sp)
    .half 0x7ae6  # ld	s5,120(sp)
    .half 0x7b46  # ld	s6,112(sp)
    .half 0x6da6  # ld	s11,72(sp)
    .word 0x000d041b  # sext.w	s0,s10
    .word 0x012d6463  # bltu	s10,s2,800012c0 <_vsnprintf+0x19a>
    .word 0xfff90d13  # addi	s10,s2,-1
    .half 0x86ca  # mv	a3,s2
    .half 0x866a  # mv	a2,s10
    .half 0x85ce  # mv	a1,s3
    .half 0x4501  # li	a0,0
    .half 0x9a02  # jalr	s4
    .half 0x70aa  # ld	ra,168(sp)
    .half 0x8522  # mv	a0,s0
    .half 0x740a  # ld	s0,160(sp)
    .half 0x694a  # ld	s2,144(sp)
    .half 0x69aa  # ld	s3,136(sp)
    .half 0x6a0a  # ld	s4,128(sp)
    .half 0x7ba6  # ld	s7,104(sp)
    .half 0x6ce6  # ld	s9,88(sp)
    .half 0x6d46  # ld	s10,80(sp)
    .half 0x614d  # addi	sp,sp,176
    .half 0x4581  # li	a1,0
    .half 0x4601  # li	a2,0
    .half 0x4681  # li	a3,0
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x4801  # li	a6,0
    .half 0x4881  # li	a7,0
    .half 0x4e01  # li	t3,0
    .half 0x8082  # ret
    .word 0xf975071b  # addiw	a4,a0,-105
    .word 0x0ff77713  # zext.b	a4,a4
    .half 0x46bd  # li	a3,15
    .word 0xe6e6e8e3  # bltu	a3,a4,8000116a <_vsnprintf+0x44>
    .half 0x66a5  # lui	a3,0x9
    .word 0x04168693  # addi	a3,a3,65 # 9041 <i+0x9021>
    .word 0x48e6d6b3  # bext	a3,a3,a4
    .word 0x20069963  # bnez	a3,8000151a <_vsnprintf+0x3f4>
    .half 0x46a9  # li	a3,10
    .word 0x04d70163  # beq	a4,a3,80001350 <_vsnprintf+0x22a>
    .half 0x479d  # li	a5,7
    .word 0xe4f71be3  # bne	a4,a5,8000116a <_vsnprintf+0x44>
    .word 0x000bb703  # ld	a4,0(s7)
    .word 0x02146793  # ori	a5,s0,33
    .half 0x2781  # sext.w	a5,a5
    .half 0x4841  # li	a6,16
    .half 0x866a  # mv	a2,s10
    .half 0xe43e  # sd	a5,8(sp)
    .half 0xe042  # sd	a6,0(sp)
    .half 0x4781  # li	a5,0
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x8552  # mv	a0,s4
    .word 0xbdcff0ef  # jal	8000070e <_ntoa_long>
    .half 0x0ba1  # addi	s7,s7,8
    .half 0x8d2a  # mv	s10,a0
    .half 0xbd2d  # j	80001174 <_vsnprintf+0x4e>
    .word 0x000ba783  # lw	a5,0(s7)
    .half 0x0ba1  # addi	s7,s7,8
    .word 0x0807cd63  # bltz	a5,800013dc <_vsnprintf+0x2b6>
    .word 0x001cc503  # lbu	a0,1(s9)
    .half 0x8cb6  # mv	s9,a3
    .half 0x0685  # addi	a3,a3,1
    .half 0xb5ad  # j	800011b8 <_vsnprintf+0x92>
    .word 0x008b8713  # addi	a4,s7,8
    .half 0xfc3a  # sd	a4,56(sp)
    .word 0x000bb703  # ld	a4,0(s7)
    .half 0xf0e2  # sd	s8,96(sp)
    .half 0x5bfd  # li	s7,-1
    .half 0xf43a  # sd	a4,40(sp)
    .word 0x00088463  # beqz	a7,80001368 <_vsnprintf+0x242>
    .word 0x08088bbb  # zext.w	s7,a7
    .half 0x7722  # ld	a4,40(sp)
    .word 0x00074503  # lbu	a0,0(a4)
    .half 0x9bba  # add	s7,s7,a4
    .word 0x3e050463  # beqz	a0,80001758 <_vsnprintf+0x632>
    .word 0x2aeb8e63  # beq	s7,a4,80001630 <_vsnprintf+0x50a>
    .word 0x00174683  # lbu	a3,1(a4)
    .half 0x0705  # addi	a4,a4,1
    .half 0xfafd  # bnez	a3,80001374 <_vsnprintf+0x24e>
    .half 0x76a2  # ld	a3,40(sp)
    .half 0x9f15  # subw	a4,a4,a3
    .half 0xf83a  # sd	a4,48(sp)
    .word 0x40047b93  # andi	s7,s0,1024
    .word 0x000b8763  # beqz	s7,80001398 <_vsnprintf+0x272>
    .half 0x7742  # ld	a4,48(sp)
    .word 0x0ae8d733  # minu	a4,a7,a4
    .half 0x2701  # sext.w	a4,a4
    .half 0xf83a  # sd	a4,48(sp)
    .half 0x8809  # andi	s0,s0,2
    .word 0x2e040e63  # beqz	s0,80001696 <_vsnprintf+0x570>
    .half 0x4409  # li	s0,2
    .half 0x8c6a  # mv	s8,s10
    .word 0x000b8763  # beqz	s7,800013b0 <_vsnprintf+0x28a>
    .word 0xfff8871b  # addiw	a4,a7,-1
    .word 0x02088363  # beqz	a7,800013d0 <_vsnprintf+0x2aa>
    .half 0x88ba  # mv	a7,a4
    .half 0xf046  # sd	a7,32(sp)
    .half 0xec3e  # sd	a5,24(sp)
    .half 0x8662  # mv	a2,s8
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x9a02  # jalr	s4
    .half 0x77a2  # ld	a5,40(sp)
    .half 0x0c05  # addi	s8,s8,1
    .word 0x41ac0733  # sub	a4,s8,s10
    .half 0x973e  # add	a4,a4,a5
    .word 0x00074503  # lbu	a0,0(a4)
    .half 0x67e2  # ld	a5,24(sp)
    .half 0x7882  # ld	a7,32(sp)
    .half 0xf971  # bnez	a0,800013a2 <_vsnprintf+0x27c>
    .word 0x30041963  # bnez	s0,800016e2 <_vsnprintf+0x5bc>
    .half 0x8d62  # mv	s10,s8
    .half 0x7be2  # ld	s7,56(sp)
    .half 0x7c06  # ld	s8,96(sp)
    .half 0xbb69  # j	80001174 <_vsnprintf+0x4e>
    .word 0x00246413  # ori	s0,s0,2
    .word 0x001cc503  # lbu	a0,1(s9)
    .half 0x2401  # sext.w	s0,s0
    .half 0x8cb6  # mv	s9,a3
    .word 0x40f007bb  # negw	a5,a5
    .half 0x0685  # addi	a3,a3,1
    .half 0xb3e9  # j	800011b8 <_vsnprintf+0x92>
    .word 0x001cc503  # lbu	a0,1(s9)
    .word 0x06c00713  # li	a4,108
    .word 0xe2e510e3  # bne	a0,a4,80001218 <_vsnprintf+0xf2>
    .word 0x30046413  # ori	s0,s0,768
    .word 0x002cc503  # lbu	a0,2(s9)
    .half 0x2401  # sext.w	s0,s0
    .word 0x003c8693  # addi	a3,s9,3
    .half 0xbd19  # j	80001220 <_vsnprintf+0xfa>
    .word 0x001cc503  # lbu	a0,1(s9)
    .word 0x06800713  # li	a4,104
    .word 0x22e50363  # beq	a0,a4,8000163a <_vsnprintf+0x514>
    .word 0x08046413  # ori	s0,s0,128
    .half 0x2401  # sext.w	s0,s0
    .half 0x0685  # addi	a3,a3,1
    .half 0xb501  # j	80001220 <_vsnprintf+0xfa>
    .word 0x06700713  # li	a4,103
    .word 0x12e50863  # beq	a0,a4,80001556 <_vsnprintf+0x430>
    .word 0x04700713  # li	a4,71
    .word 0x1ee50a63  # beq	a0,a4,80001622 <_vsnprintf+0x4fc>
    .word 0x04500713  # li	a4,69
    .word 0x1ee50963  # beq	a0,a4,80001628 <_vsnprintf+0x502>
    .word 0x000bb507  # fld	fa0,0(s7)
    .half 0x866a  # mv	a2,s10
    .half 0x8822  # mv	a6,s0
    .half 0x8746  # mv	a4,a7
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x8552  # mv	a0,s4
    .word 0xe74ff0ef  # jal	80000abe <_etoa>
    .half 0x0ba1  # addi	s7,s7,8
    .half 0x8d2a  # mv	s10,a0
    .half 0xb30d  # j	80001174 <_vsnprintf+0x4e>
    .word 0x04600713  # li	a4,70
    .word 0x0ee50b63  # beq	a0,a4,8000154e <_vsnprintf+0x428>
    .word 0x000bb507  # fld	fa0,0(s7)
    .half 0x866a  # mv	a2,s10
    .half 0x8822  # mv	a6,s0
    .half 0x8746  # mv	a4,a7
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x8552  # mv	a0,s4
    .word 0x971ff0ef  # jal	80000ddc <_ftoa>
    .half 0x0ba1  # addi	s7,s7,8
    .half 0x8d2a  # mv	s10,a0
    .half 0xb301  # j	80001174 <_vsnprintf+0x4e>
    .word 0x008b8713  # addi	a4,s7,8
    .half 0xf0e2  # sd	s8,96(sp)
    .word 0x00247813  # andi	a6,s0,2
    .half 0xec3a  # sd	a4,24(sp)
    .word 0x001d0c13  # addi	s8,s10,1
    .word 0x1c080763  # beqz	a6,80001654 <_vsnprintf+0x52e>
    .word 0x000bc503  # lbu	a0,0(s7)
    .half 0xf03e  # sd	a5,32(sp)
    .half 0x86ca  # mv	a3,s2
    .half 0x866a  # mv	a2,s10
    .half 0x85ce  # mv	a1,s3
    .half 0x9a02  # jalr	s4
    .half 0x7782  # ld	a5,32(sp)
    .half 0x4705  # li	a4,1
    .word 0x2cf77e63  # bgeu	a4,a5,80001778 <_vsnprintf+0x652>
    .half 0x37f9  # addiw	a5,a5,-2
    .word 0x002d0e13  # addi	t3,s10,2
    .word 0x09c78d3b  # add.uw	s10,a5,t3
    .half 0x8662  # mv	a2,s8
    .half 0x86ca  # mv	a3,s2
    .half 0x0c05  # addi	s8,s8,1
    .half 0x85ce  # mv	a1,s3
    .word 0x02000513  # li	a0,32
    .half 0x9a02  # jalr	s4
    .word 0xff8d19e3  # bne	s10,s8,800014aa <_vsnprintf+0x384>
    .half 0x6be2  # ld	s7,24(sp)
    .half 0x7c06  # ld	s8,96(sp)
    .half 0xb955  # j	80001174 <_vsnprintf+0x4e>
    .half 0x866a  # mv	a2,s10
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .word 0x02500513  # li	a0,37
    .half 0x0d05  # addi	s10,s10,1
    .half 0x9a02  # jalr	s4
    .half 0xb155  # j	80001174 <_vsnprintf+0x4e>
    .word 0x000cc503  # lbu	a0,0(s9)
    .word 0xfffffa17  # auipc	s4,0xfffff
    .word 0x168a0a13  # addi	s4,s4,360 # 8000063e <_out_null>
    .half 0x4d01  # li	s10,0
    .word 0xc60518e3  # bnez	a0,80001150 <_vsnprintf+0x2a>
    .half 0x4401  # li	s0,0
    .word 0xdd2d6de3  # bltu	s10,s2,800012c0 <_vsnprintf+0x19a>
    .half 0xbbc9  # j	800012bc <_vsnprintf+0x196>
    .half 0x86ba  # mv	a3,a4
    .word 0x0028971b  # slliw	a4,a7,0x2
    .word 0x0117073b  # addw	a4,a4,a7
    .half 0x0605  # addi	a2,a2,1
    .word 0x0017171b  # slliw	a4,a4,0x1
    .half 0x9f29  # addw	a4,a4,a0
    .word 0x00064503  # lbu	a0,0(a2)
    .word 0xfd07089b  # addiw	a7,a4,-48
    .word 0xfd05071b  # addiw	a4,a0,-48
    .word 0x0ff77713  # zext.b	a4,a4
    .word 0xfee6f0e3  # bgeu	a3,a4,800014ee <_vsnprintf+0x3c8>
    .half 0x8cb2  # mv	s9,a2
    .word 0x00160693  # addi	a3,a2,1
    .half 0xb16d  # j	800011c2 <_vsnprintf+0x9c>
    .word 0x06f00713  # li	a4,111
    .word 0x04e50063  # beq	a0,a4,8000155e <_vsnprintf+0x438>
    .word 0x28a77163  # bgeu	a4,a0,800017a4 <_vsnprintf+0x67e>
    .word 0x07800713  # li	a4,120
    .half 0x4841  # li	a6,16
    .word 0x02e50a63  # beq	a0,a4,80001560 <_vsnprintf+0x43a>
    .half 0x983d  # andi	s0,s0,-17
    .half 0x2401  # sext.w	s0,s0
    .half 0x4829  # li	a6,10
    .half 0xa02d  # j	80001560 <_vsnprintf+0x43a>
    .word 0x000ba883  # lw	a7,0(s7)
    .word 0x002cc503  # lbu	a0,2(s9)
    .half 0x0c89  # addi	s9,s9,2
    .word 0x001c8693  # addi	a3,s9,1
    .word 0x0a08e8b3  # max	a7,a7,zero
    .half 0x0ba1  # addi	s7,s7,8
    .half 0xb99d  # j	800011c2 <_vsnprintf+0x9c>
    .word 0x02046413  # ori	s0,s0,32
    .half 0x2401  # sext.w	s0,s0
    .half 0xb721  # j	8000145c <_vsnprintf+0x336>
    .word 0x28b41413  # bseti	s0,s0,0xb
    .half 0x2401  # sext.w	s0,s0
    .half 0xbdf9  # j	8000143a <_vsnprintf+0x314>
    .half 0x4821  # li	a6,8
    .word 0x40047713  # andi	a4,s0,1024
    .word 0x1a070763  # beqz	a4,80001712 <_vsnprintf+0x5ec>
    .word 0xff247693  # andi	a3,s0,-14
    .half 0x2681  # sext.w	a3,a3
    .word 0x2006f713  # andi	a4,a3,512
    .word 0x008b8413  # addi	s0,s7,8
    .half 0x85b6  # mv	a1,a3
    .word 0x20071263  # bnez	a4,8000177c <_vsnprintf+0x656>
    .word 0x1006f713  # andi	a4,a3,256
    .word 0x22071e63  # bnez	a4,800017bc <_vsnprintf+0x696>
    .word 0x0406f713  # andi	a4,a3,64
    .word 0x1c071563  # bnez	a4,80001752 <_vsnprintf+0x62c>
    .word 0x0805f593  # andi	a1,a1,128
    .word 0x24058063  # beqz	a1,800017d0 <_vsnprintf+0x6aa>
    .word 0x000bd703  # lhu	a4,0(s7)
    .half 0xe436  # sd	a3,8(sp)
    .half 0xe03e  # sd	a5,0(sp)
    .word 0x0807073b  # zext.w	a4,a4
    .half 0x866a  # mv	a2,s10
    .half 0x4781  # li	a5,0
    .half 0xa0bd  # j	80001612 <_vsnprintf+0x4ec>
    .word 0x05800713  # li	a4,88
    .word 0x0ae50063  # beq	a0,a4,8000164a <_vsnprintf+0x524>
    .word 0x06200713  # li	a4,98
    .half 0x4809  # li	a6,2
    .word 0xfae506e3  # beq	a0,a4,80001560 <_vsnprintf+0x43a>
    .word 0x40047713  # andi	a4,s0,1024
    .word 0x18070763  # beqz	a4,8000174a <_vsnprintf+0x624>
    .word 0xfee47693  # andi	a3,s0,-18
    .half 0x2681  # sext.w	a3,a3
    .word 0x2006f713  # andi	a4,a3,512
    .word 0x008b8413  # addi	s0,s7,8
    .half 0x85b6  # mv	a1,a3
    .word 0x14071563  # bnez	a4,8000171a <_vsnprintf+0x5f4>
    .word 0x1006f713  # andi	a4,a3,256
    .word 0x1a071963  # bnez	a4,8000178a <_vsnprintf+0x664>
    .word 0x0406f713  # andi	a4,a3,64
    .word 0x000ba603  # lw	a2,0(s7)
    .word 0x14071f63  # bnez	a4,80001742 <_vsnprintf+0x61c>
    .word 0x0805f593  # andi	a1,a1,128
    .word 0x1c058d63  # beqz	a1,800017c6 <_vsnprintf+0x6a0>
    .word 0x60561613  # sext.h	a2,a2
    .word 0x40f6559b  # sraiw	a1,a2,0xf
    .word 0x00b64733  # xor	a4,a2,a1
    .half 0x9f0d  # subw	a4,a4,a1
    .word 0x0807473b  # zext.h	a4,a4
    .half 0xe03e  # sd	a5,0(sp)
    .half 0xe436  # sd	a3,8(sp)
    .word 0x01f6579b  # srliw	a5,a2,0x1f
    .word 0x0807073b  # zext.w	a4,a4
    .half 0x866a  # mv	a2,s10
    .half 0x4829  # li	a6,10
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x8552  # mv	a0,s4
    .word 0x8f6ff0ef  # jal	8000070e <_ntoa_long>
    .half 0x8ba2  # mv	s7,s0
    .half 0x8d2a  # mv	s10,a0
    .half 0xbe91  # j	80001174 <_vsnprintf+0x4e>
    .word 0x28b41413  # bseti	s0,s0,0xb
    .half 0x2401  # sext.w	s0,s0
    .word 0x02046413  # ori	s0,s0,32
    .half 0x2401  # sext.w	s0,s0
    .half 0xb531  # j	8000143a <_vsnprintf+0x314>
    .half 0x7722  # ld	a4,40(sp)
    .word 0x40eb873b  # subw	a4,s7,a4
    .half 0xf83a  # sd	a4,48(sp)
    .half 0xb3b9  # j	80001386 <_vsnprintf+0x260>
    .word 0x0c046413  # ori	s0,s0,192
    .word 0x002cc503  # lbu	a0,2(s9)
    .half 0x2401  # sext.w	s0,s0
    .word 0x003c8693  # addi	a3,s9,3
    .half 0xbee1  # j	80001220 <_vsnprintf+0xfa>
    .word 0x02046413  # ori	s0,s0,32
    .half 0x2401  # sext.w	s0,s0
    .half 0x4841  # li	a6,16
    .half 0xb739  # j	80001560 <_vsnprintf+0x43a>
    .half 0x4705  # li	a4,1
    .word 0x10f77b63  # bgeu	a4,a5,8000176c <_vsnprintf+0x646>
    .half 0x37f9  # addiw	a5,a5,-2
    .word 0x09878c3b  # add.uw	s8,a5,s8
    .word 0x080787bb  # zext.w	a5,a5
    .half 0xf03e  # sd	a5,32(sp)
    .half 0x846a  # mv	s0,s10
    .half 0x8622  # mv	a2,s0
    .half 0x86ca  # mv	a3,s2
    .half 0x0405  # addi	s0,s0,1
    .half 0x85ce  # mv	a1,s3
    .word 0x02000513  # li	a0,32
    .half 0x9a02  # jalr	s4
    .word 0xfe8c19e3  # bne	s8,s0,80001668 <_vsnprintf+0x542>
    .word 0x000bc503  # lbu	a0,0(s7)
    .half 0x7782  # ld	a5,32(sp)
    .word 0x002d0e13  # addi	t3,s10,2
    .half 0x8662  # mv	a2,s8
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .word 0x01c78d33  # add	s10,a5,t3
    .half 0x9a02  # jalr	s4
    .half 0x6be2  # ld	s7,24(sp)
    .half 0x7c06  # ld	s8,96(sp)
    .half 0xb4c5  # j	80001174 <_vsnprintf+0x4e>
    .half 0x7742  # ld	a4,48(sp)
    .word 0x14f77b63  # bgeu	a4,a5,800017ee <_vsnprintf+0x6c8>
    .half 0x7742  # ld	a4,48(sp)
    .word 0xfff7881b  # addiw	a6,a5,-1
    .word 0x001d0413  # addi	s0,s10,1
    .word 0x40e8083b  # subw	a6,a6,a4
    .word 0x08880c3b  # add.uw	s8,a6,s0
    .half 0xa011  # j	800016b2 <_vsnprintf+0x58c>
    .half 0x0405  # addi	s0,s0,1
    .half 0xf046  # sd	a7,32(sp)
    .half 0xec3e  # sd	a5,24(sp)
    .half 0x866a  # mv	a2,s10
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .word 0x02000513  # li	a0,32
    .half 0x9a02  # jalr	s4
    .half 0x67e2  # ld	a5,24(sp)
    .half 0x7882  # ld	a7,32(sp)
    .half 0x8d22  # mv	s10,s0
    .word 0xff8414e3  # bne	s0,s8,800016b0 <_vsnprintf+0x58a>
    .half 0x7722  # ld	a4,40(sp)
    .word 0x00074503  # lbu	a0,0(a4)
    .word 0x0017871b  # addiw	a4,a5,1
    .half 0xf83a  # sd	a4,48(sp)
    .word 0xce050ee3  # beqz	a0,800013d4 <_vsnprintf+0x2ae>
    .half 0x4401  # li	s0,0
    .half 0x8c6a  # mv	s8,s10
    .half 0xb1c9  # j	800013a2 <_vsnprintf+0x27c>
    .half 0x8d62  # mv	s10,s8
    .half 0x7742  # ld	a4,48(sp)
    .word 0x10f77263  # bgeu	a4,a5,800017ea <_vsnprintf+0x6c4>
    .word 0xfff7881b  # addiw	a6,a5,-1
    .word 0x40e8083b  # subw	a6,a6,a4
    .word 0x001d0413  # addi	s0,s10,1
    .word 0x08880c3b  # add.uw	s8,a6,s0
    .half 0xa011  # j	800016fe <_vsnprintf+0x5d8>
    .half 0x0405  # addi	s0,s0,1
    .half 0x866a  # mv	a2,s10
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .word 0x02000513  # li	a0,32
    .half 0x8d22  # mv	s10,s0
    .half 0x9a02  # jalr	s4
    .word 0xff8418e3  # bne	s0,s8,800016fc <_vsnprintf+0x5d6>
    .half 0xb1d1  # j	800013d4 <_vsnprintf+0x2ae>
    .word 0xff347693  # andi	a3,s0,-13
    .half 0x2681  # sext.w	a3,a3
    .half 0xbd99  # j	8000156e <_vsnprintf+0x448>
    .word 0x000bb583  # ld	a1,0(s7)
    .half 0x866a  # mv	a2,s10
    .half 0xe03e  # sd	a5,0(sp)
    .word 0x40b00733  # neg	a4,a1
    .half 0xe436  # sd	a3,8(sp)
    .word 0x0ae5e733  # max	a4,a1,a4
    .word 0x03f5d793  # srli	a5,a1,0x3f
    .half 0x4829  # li	a6,10
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x8552  # mv	a0,s4
    .word 0xfd7fe0ef  # jal	8000070e <_ntoa_long>
    .half 0x8ba2  # mv	s7,s0
    .half 0x8d2a  # mv	s10,a0
    .half 0xbc15  # j	80001174 <_vsnprintf+0x4e>
    .word 0x0ff67613  # zext.b	a2,a2
    .half 0x8732  # mv	a4,a2
    .half 0xbd6d  # j	80001602 <_vsnprintf+0x4dc>
    .word 0xfef47693  # andi	a3,s0,-17
    .half 0x2681  # sext.w	a3,a3
    .half 0xbd9d  # j	800015c6 <_vsnprintf+0x4a0>
    .word 0x000bc703  # lbu	a4,0(s7)
    .half 0xb589  # j	80001598 <_vsnprintf+0x472>
    .word 0x40047713  # andi	a4,s0,1024
    .half 0xf83a  # sd	a4,48(sp)
    .half 0xcf3d  # beqz	a4,800017dc <_vsnprintf+0x6b6>
    .word 0x00247813  # andi	a6,s0,2
    .word 0x08080963  # beqz	a6,800017f6 <_vsnprintf+0x6d0>
    .half 0xf802  # sd	zero,48(sp)
    .half 0xbfad  # j	800016e4 <_vsnprintf+0x5be>
    .word 0x000bc503  # lbu	a0,0(s7)
    .half 0x866a  # mv	a2,s10
    .half 0x86ca  # mv	a3,s2
    .half 0x85ce  # mv	a1,s3
    .half 0x9a02  # jalr	s4
    .half 0x8d62  # mv	s10,s8
    .half 0xb389  # j	800014bc <_vsnprintf+0x396>
    .word 0x000bb703  # ld	a4,0(s7)
    .half 0x866a  # mv	a2,s10
    .half 0xe03e  # sd	a5,0(sp)
    .half 0xe436  # sd	a3,8(sp)
    .half 0x4781  # li	a5,0
    .half 0xb76d  # j	80001732 <_vsnprintf+0x60c>
    .word 0x000bb583  # ld	a1,0(s7)
    .half 0x866a  # mv	a2,s10
    .half 0xe03e  # sd	a5,0(sp)
    .word 0x40b00733  # neg	a4,a1
    .half 0xe436  # sd	a3,8(sp)
    .word 0x0ae5e733  # max	a4,a1,a4
    .word 0x03f5d793  # srli	a5,a1,0x3f
    .half 0x4829  # li	a6,10
    .half 0xbd85  # j	80001612 <_vsnprintf+0x4ec>
    .word 0xfef47693  # andi	a3,s0,-17
    .word 0x06900713  # li	a4,105
    .half 0x2681  # sext.w	a3,a3
    .word 0x02e51463  # bne	a0,a4,800017d6 <_vsnprintf+0x6b0>
    .word 0x40047713  # andi	a4,s0,1024
    .word 0xe00708e3  # beqz	a4,800015c6 <_vsnprintf+0x4a0>
    .half 0xb519  # j	800015c0 <_vsnprintf+0x49a>
    .word 0x000bb703  # ld	a4,0(s7)
    .half 0xe436  # sd	a3,8(sp)
    .half 0xe03e  # sd	a5,0(sp)
    .half 0xbbf1  # j	800015a0 <_vsnprintf+0x47a>
    .word 0x40c0073b  # negw	a4,a2
    .word 0x0ac76733  # max	a4,a4,a2
    .half 0xbd15  # j	80001602 <_vsnprintf+0x4dc>
    .word 0x000ba703  # lw	a4,0(s7)
    .half 0xb3d1  # j	80001598 <_vsnprintf+0x472>
    .half 0x8436  # mv	s0,a3
    .half 0x4829  # li	a6,10
    .half 0xb359  # j	80001560 <_vsnprintf+0x43a>
    .word 0x00247b93  # andi	s7,s0,2
    .word 0xf00b92e3  # bnez	s7,800016e4 <_vsnprintf+0x5be>
    .half 0xf802  # sd	zero,48(sp)
    .word 0xea079be3  # bnez	a5,8000169c <_vsnprintf+0x576>
    .half 0x8c6a  # mv	s8,s10
    .half 0xb6e5  # j	800013d4 <_vsnprintf+0x2ae>
    .half 0x2705  # addiw	a4,a4,1
    .half 0xf83a  # sd	a4,48(sp)
    .half 0x8c6a  # mv	s8,s10
    .half 0xb67d  # j	800013a2 <_vsnprintf+0x27c>
    .word 0x40000b93  # li	s7,1024
    .half 0xb7ed  # j	800017e4 <_vsnprintf+0x6be>
    .section .text.printf_, "ax", @progbits
    .balign 2
printf_:
    .half 0x711d  # addi	sp,sp,-96
    .word 0x02810313  # addi	t1,sp,40
    .half 0xf42e  # sd	a1,40(sp)
    .half 0xf832  # sd	a2,48(sp)
    .half 0xfc36  # sd	a3,56(sp)
    .half 0xe0ba  # sd	a4,64(sp)
    .half 0x86aa  # mv	a3,a0
    .half 0x858a  # mv	a1,sp
    .half 0x871a  # mv	a4,t1
    .half 0x567d  # li	a2,-1
    .word 0x00000517  # auipc	a0,0x0
    .word 0x90a50513  # addi	a0,a0,-1782 # 8000111c <_out_char>
    .half 0xec06  # sd	ra,24(sp)
    .half 0xe4be  # sd	a5,72(sp)
    .half 0xe8c2  # sd	a6,80(sp)
    .half 0xecc6  # sd	a7,88(sp)
    .half 0xe41a  # sd	t1,8(sp)
    .word 0x903ff0ef  # jal	80001126 <_vsnprintf>
    .half 0x60e2  # ld	ra,24(sp)
    .half 0x6125  # addi	sp,sp,96
    .half 0x4301  # li	t1,0
    .half 0x4581  # li	a1,0
    .half 0x4601  # li	a2,0
    .half 0x4681  # li	a3,0
    .half 0x4701  # li	a4,0
    .half 0x4781  # li	a5,0
    .half 0x4801  # li	a6,0
    .half 0x4881  # li	a7,0
    .half 0x8082  # ret
    .section .rodata, "a", @progbits
    .balign 8
    .byte 0x25, 0x2d, 0x32, 0x32, 0x73, 0x20, 0x45, 0x3d, 0x25, 0x6c, 0x75, 0x20, 0x73, 0x77, 0x65, 0x70  # 80001840
    .byte 0x74, 0x20, 0x6b, 0x3d, 0x31, 0x2e, 0x2e, 0x25, 0x6c, 0x75, 0x20, 0x20, 0x6f, 0x76, 0x65, 0x72  # 80001850
    .byte 0x66, 0x6c, 0x6f, 0x77, 0x3d, 0x25, 0x6c, 0x75, 0x20, 0x20, 0x4c, 0x4f, 0x53, 0x54, 0x3d, 0x25  # 80001860
    .byte 0x6c, 0x75, 0x20, 0x20, 0x77, 0x65, 0x69, 0x72, 0x64, 0x3d, 0x25, 0x6c, 0x75, 0x20, 0x20, 0x66  # 80001870
    .byte 0x69, 0x72, 0x73, 0x74, 0x5f, 0x6c, 0x6f, 0x73, 0x74, 0x5f, 0x6b, 0x3d, 0x25, 0x6c, 0x75, 0x0a  # 80001880
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x72, 0x65, 0x63, 0x6f, 0x76, 0x65, 0x72, 0x65  # 80001890
    .byte 0x64, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x50, 0x45, 0x52, 0x4d, 0x41, 0x4e, 0x45, 0x4e  # 800018a0
    .byte 0x54, 0x4c, 0x59, 0x20, 0x4c, 0x4f, 0x53, 0x54, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800018b0
    .byte 0x3d, 0x3d, 0x3d, 0x20, 0x6d, 0x69, 0x70, 0x2e, 0x4c, 0x43, 0x4f, 0x46, 0x49, 0x50, 0x20, 0x6c  # 800018c0
    .byte 0x6f, 0x73, 0x74, 0x2d, 0x6f, 0x6e, 0x2d, 0x43, 0x53, 0x52, 0x2d, 0x77, 0x72, 0x69, 0x74, 0x65  # 800018d0
    .byte 0x20, 0x50, 0x6f, 0x43, 0x20, 0x3d, 0x3d, 0x3d, 0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800018e0
    .byte 0x6d, 0x63, 0x6f, 0x75, 0x6e, 0x74, 0x69, 0x6e, 0x68, 0x69, 0x62, 0x69, 0x74, 0x3d, 0x25, 0x6c  # 800018f0
    .byte 0x78, 0x20, 0x6d, 0x69, 0x64, 0x65, 0x6c, 0x65, 0x67, 0x3d, 0x25, 0x6c, 0x78, 0x20, 0x6d, 0x69  # 80001900
    .byte 0x65, 0x3d, 0x25, 0x6c, 0x78, 0x20, 0x6d, 0x69, 0x70, 0x3d, 0x25, 0x6c, 0x78, 0x20, 0x73, 0x63  # 80001910
    .byte 0x6f, 0x75, 0x6e, 0x74, 0x6f, 0x76, 0x66, 0x3d, 0x25, 0x6c, 0x78, 0x0a, 0x00, 0x00, 0x00, 0x00  # 80001920
    .byte 0x70, 0x72, 0x6f, 0x62, 0x65, 0x20, 0x62, 0x61, 0x63, 0x6b, 0x65, 0x6e, 0x64, 0x20, 0x65, 0x76  # 80001930
    .byte 0x65, 0x6e, 0x74, 0x20, 0x25, 0x6c, 0x75, 0x3a, 0x20, 0x25, 0x6c, 0x75, 0x20, 0x65, 0x76, 0x65  # 80001940
    .byte 0x6e, 0x74, 0x73, 0x20, 0x64, 0x75, 0x72, 0x69, 0x6e, 0x67, 0x20, 0x34, 0x78, 0x20, 0x63, 0x73  # 80001950
    .byte 0x72, 0x72, 0x63, 0x20, 0x6d, 0x69, 0x70, 0x20, 0x62, 0x75, 0x72, 0x73, 0x74, 0x0a, 0x00, 0x00  # 80001960
    .byte 0x3d, 0x3d, 0x3d, 0x20, 0x55, 0x4e, 0x45, 0x58, 0x50, 0x45, 0x43, 0x54, 0x45, 0x44, 0x3a, 0x20  # 80001970
    .byte 0x6e, 0x6f, 0x20, 0x62, 0x61, 0x63, 0x6b, 0x65, 0x6e, 0x64, 0x20, 0x65, 0x76, 0x65, 0x6e, 0x74  # 80001980
    .byte 0x20, 0x63, 0x6f, 0x75, 0x6e, 0x74, 0x65, 0x64, 0x3b, 0x20, 0x63, 0x61, 0x6e, 0x6e, 0x6f, 0x74  # 80001990
    .byte 0x20, 0x61, 0x72, 0x6d, 0x20, 0x6f, 0x76, 0x65, 0x72, 0x66, 0x6c, 0x6f, 0x77, 0x20, 0x3d, 0x3d  # 800019a0
    .byte 0x3d, 0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x75, 0x73, 0x69, 0x6e, 0x67, 0x20, 0x6d, 0x68  # 800019b0
    .byte 0x70, 0x6d, 0x65, 0x76, 0x65, 0x6e, 0x74, 0x31, 0x31, 0x20, 0x3d, 0x20, 0x65, 0x76, 0x65, 0x6e  # 800019c0
    .byte 0x74, 0x20, 0x25, 0x6c, 0x75, 0x0a, 0x00, 0x00, 0x63, 0x73, 0x72, 0x72, 0x63, 0x20, 0x78, 0x30  # 800019d0
    .byte 0x2c, 0x6d, 0x69, 0x70, 0x2c, 0x53, 0x53, 0x49, 0x50, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 800019e0
    .byte 0x63, 0x73, 0x72, 0x72, 0x63, 0x20, 0x6d, 0x69, 0x70, 0x20, 0x28, 0x31, 0x2f, 0x63, 0x79, 0x63  # 800019f0
    .byte 0x6c, 0x65, 0x20, 0x65, 0x76, 0x29, 0x00, 0x00, 0x63, 0x73, 0x72, 0x72, 0x63, 0x20, 0x78, 0x30  # 80001a00
    .byte 0x2c, 0x73, 0x69, 0x70, 0x2c, 0x53, 0x53, 0x49, 0x50, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001a10
    .byte 0x63, 0x74, 0x72, 0x6c, 0x20, 0x63, 0x73, 0x72, 0x72, 0x63, 0x20, 0x6d, 0x73, 0x63, 0x72, 0x61  # 80001a20
    .byte 0x74, 0x63, 0x68, 0x00, 0x00, 0x00, 0x00, 0x00, 0x63, 0x74, 0x72, 0x6c, 0x20, 0x6e, 0x6f, 0x70  # 80001a30
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x72, 0x65, 0x70, 0x6c, 0x61, 0x79, 0x20, 0x6b  # 80001a40
    .byte 0x3d, 0x25, 0x6c, 0x75, 0x3a, 0x20, 0x6d, 0x68, 0x70, 0x6d, 0x65, 0x76, 0x65, 0x6e, 0x74, 0x31  # 80001a50
    .byte 0x31, 0x2e, 0x4f, 0x46, 0x3d, 0x25, 0x6c, 0x75, 0x20, 0x6d, 0x69, 0x70, 0x2e, 0x4c, 0x43, 0x4f  # 80001a60
    .byte 0x46, 0x49, 0x50, 0x3d, 0x25, 0x6c, 0x75, 0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001a70
    .byte 0x61, 0x66, 0x74, 0x65, 0x72, 0x20, 0x64, 0x65, 0x6c, 0x61, 0x79, 0x3a, 0x20, 0x6d, 0x69, 0x70  # 80001a80
    .byte 0x2e, 0x4c, 0x43, 0x4f, 0x46, 0x49, 0x50, 0x3d, 0x25, 0x6c, 0x75, 0x20, 0x73, 0x63, 0x6f, 0x75  # 80001a90
    .byte 0x6e, 0x74, 0x6f, 0x76, 0x66, 0x5b, 0x31, 0x31, 0x5d, 0x3d, 0x25, 0x6c, 0x75, 0x20, 0x6d, 0x68  # 80001aa0
    .byte 0x70, 0x6d, 0x65, 0x76, 0x65, 0x6e, 0x74, 0x31, 0x31, 0x2e, 0x4f, 0x46, 0x3d, 0x25, 0x6c, 0x75  # 80001ab0
    .byte 0x20, 0x2d, 0x3e, 0x20, 0x25, 0x73, 0x0a, 0x00, 0x3d, 0x3d, 0x3d, 0x20, 0x55, 0x4e, 0x45, 0x58  # 80001ac0
    .byte 0x50, 0x45, 0x43, 0x54, 0x45, 0x44, 0x3a, 0x20, 0x63, 0x6f, 0x6e, 0x74, 0x72, 0x6f, 0x6c, 0x20  # 80001ad0
    .byte 0x62, 0x75, 0x72, 0x73, 0x74, 0x73, 0x20, 0x6c, 0x6f, 0x73, 0x74, 0x20, 0x72, 0x65, 0x71, 0x75  # 80001ae0
    .byte 0x65, 0x73, 0x74, 0x73, 0x20, 0x74, 0x6f, 0x6f, 0x20, 0x28, 0x25, 0x6c, 0x75, 0x29, 0x20, 0x3d  # 80001af0
    .byte 0x3d, 0x3d, 0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3d, 0x3d, 0x3d, 0x20, 0x42, 0x55, 0x47, 0x20  # 80001b00
    .byte 0x43, 0x4f, 0x4e, 0x46, 0x49, 0x52, 0x4d, 0x45, 0x44, 0x3a, 0x20, 0x25, 0x6c, 0x75, 0x20, 0x6f  # 80001b10
    .byte 0x76, 0x65, 0x72, 0x66, 0x6c, 0x6f, 0x77, 0x20, 0x72, 0x65, 0x71, 0x75, 0x65, 0x73, 0x74, 0x73  # 80001b20
    .byte 0x20, 0x6c, 0x6f, 0x73, 0x74, 0x20, 0x74, 0x6f, 0x20, 0x73, 0x61, 0x6d, 0x65, 0x2d, 0x63, 0x79  # 80001b30
    .byte 0x63, 0x6c, 0x65, 0x20, 0x6d, 0x69, 0x70, 0x2f, 0x73, 0x69, 0x70, 0x20, 0x77, 0x72, 0x69, 0x74  # 80001b40
    .byte 0x65, 0x73, 0x20, 0x3d, 0x3d, 0x3d, 0x0a, 0x00, 0x3d, 0x3d, 0x3d, 0x20, 0x50, 0x41, 0x53, 0x53  # 80001b50
    .byte 0x3a, 0x20, 0x6e, 0x6f, 0x20, 0x6f, 0x76, 0x65, 0x72, 0x66, 0x6c, 0x6f, 0x77, 0x20, 0x72, 0x65  # 80001b60
    .byte 0x71, 0x75, 0x65, 0x73, 0x74, 0x20, 0x6c, 0x6f, 0x73, 0x74, 0x20, 0x3d, 0x3d, 0x3d, 0x0a, 0x00  # 80001b70
    .byte 0x45, 0x78, 0x69, 0x74, 0x20, 0x77, 0x69, 0x74, 0x68, 0x20, 0x63, 0x6f, 0x64, 0x65, 0x20, 0x3d  # 80001b80
    .byte 0x20, 0x25, 0x64, 0x0a, 0x00, 0x00, 0x00, 0x00, 0x66, 0x6e, 0x69, 0x2b, 0x00, 0x00, 0x00, 0x00  # 80001b90
    .byte 0x66, 0x6e, 0x69, 0x00, 0x00, 0x00, 0x00, 0x00, 0x6e, 0x61, 0x6e, 0x00, 0x00, 0x00, 0x00, 0x00  # 80001ba0
    .balign 8
__am_mainargs:
    .byte 0x66, 0x6e, 0x69, 0x2d, 0x00, 0x00, 0x00, 0x00, 0x52, 0xf6, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff  # 80001bb0
    .byte 0xea, 0xf5, 0xff, 0xff, 0x48, 0xf6, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff  # 80001bc0
    .byte 0xea, 0xf5, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff  # 80001bd0
    .byte 0xea, 0xf5, 0xff, 0xff, 0x3e, 0xf6, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff, 0x34, 0xf6, 0xff, 0xff  # 80001be0
    .byte 0xea, 0xf5, 0xff, 0xff, 0xea, 0xf5, 0xff, 0xff, 0x2a, 0xf6, 0xff, 0xff, 0x10, 0xf8, 0xff, 0xff  # 80001bf0
    .byte 0x24, 0xf6, 0xff, 0xff, 0x18, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff, 0xf4, 0xf7, 0xff, 0xff  # 80001c00
    .byte 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff  # 80001c10
    .byte 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff, 0x18, 0xf6, 0xff, 0xff  # 80001c20
    .byte 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff, 0x24, 0xf6, 0xff, 0xff  # 80001c30
    .byte 0x24, 0xf6, 0xff, 0xff, 0x18, 0xf6, 0xff, 0xff, 0x7a, 0xf8, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001c40
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001c50
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001c60
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001c70
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001c80
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001c90
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001ca0
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001cb0
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0xda, 0xf7, 0xff, 0xff, 0x0c, 0xf8, 0xff, 0xff  # 80001cc0
    .byte 0xda, 0xf7, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001cd0
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001ce0
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001cf0
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001d00
    .byte 0x22, 0xf5, 0xff, 0xff, 0x5e, 0xf9, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001d10
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff  # 80001d20
    .byte 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x22, 0xf5, 0xff, 0xff, 0x5e, 0xf9, 0xff, 0xff  # 80001d30
    .byte 0x2e, 0xf8, 0xff, 0xff, 0x5e, 0xf9, 0xff, 0xff, 0xda, 0xf7, 0xff, 0xff, 0x0c, 0xf8, 0xff, 0xff  # 80001d40
    .balign 8
pow10.0:
    .byte 0xda, 0xf7, 0xff, 0xff, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f  # 80001d50
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x24, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40  # 80001d60
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x8f, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x88, 0xc3, 0x40  # 80001d70
    .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x6a, 0xf8, 0x40, 0x00, 0x00, 0x00, 0x00, 0x80, 0x84, 0x2e, 0x41  # 80001d80
    .byte 0x00, 0x00, 0x00, 0x00, 0xd0, 0x12, 0x63, 0x41, 0x00, 0x00, 0x00, 0x00, 0x84, 0xd7, 0x97, 0x41  # 80001d90
    .byte 0x00, 0x00, 0x00, 0x00, 0x65, 0xcd, 0xcd, 0x41  # 80001da0
    .section .srodata.cst8, "aM", @progbits, 8
    .balign 8
    .word 0xffffffff, 0x7fefffff  # 80001da8
    .word 0xffffffff, 0xffefffff  # 80001db0
    .word 0x509f79fb, 0x3fd34413  # 80001db8
    .word 0x8b60c8b3, 0x3fc68a28  # 80001dc0
    .word 0x00000000, 0x3ff80000  # 80001dc8
    .word 0x636f4361, 0x3fd287a7  # 80001dd0
    .word 0x0979a371, 0x400a934f  # 80001dd8
    .word 0x00000000, 0x3fe00000  # 80001de0
    .word 0xfefa39ef, 0x3fe62e42  # 80001de8
    .word 0xbbb55516, 0x40026bb1  # 80001df0
    .word 0x00000000, 0x402c0000  # 80001df8
    .word 0x00000000, 0x40240000  # 80001e00
    .word 0x00000000, 0x40180000  # 80001e08
    .word 0x00000000, 0x40000000  # 80001e10
    .word 0x00000000, 0x3ff00000  # 80001e18
    .word 0xeb1c432d, 0x3f1a36e2  # 80001e20
    .word 0x00000000, 0x412e8480  # 80001e28
    .word 0x00000000, 0x41cdcd65  # 80001e30
    .word 0x00000000, 0xc1cdcd65  # 80001e38
