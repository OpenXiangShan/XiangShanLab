.file "xs_ppn_high_perm_s5.s"

  .section .text,"ax",@progbits
  .option norelax
  .balign 4
.globl main
main:
  .insn 4, 0x00000297  # 80002000: auipc	t0,0x0
  .insn 4, 0x10c28293  # 80002004: addi	t0,t0,268 # 0x8000210c
  .insn 4, 0x30529073  # 80002008: csrw	mtvec,t0
  .insn 2, 0x52fd  # 8000200c: li	t0,-1
  .insn 4, 0x3b029073  # 8000200e: csrw	pmpaddr0,t0
  .insn 2, 0x42fd  # 80002012: li	t0,31
  .insn 4, 0x3a029073  # 80002014: csrw	pmpcfg0,t0
  .insn 4, 0x00001517  # 80002018: auipc	a0,0x1
  .insn 4, 0xfe850513  # 8000201c: addi	a0,a0,-24 # 0x80003000
  .insn 4, 0x00002597  # 80002020: auipc	a1,0x2
  .insn 4, 0xfe058593  # 80002024: addi	a1,a1,-32 # 0x80004000
  .insn 4, 0x00003617  # 80002028: auipc	a2,0x3
  .insn 4, 0xfd860613  # 8000202c: addi	a2,a2,-40 # 0x80005000
  .insn 4, 0x00004697  # 80002030: auipc	a3,0x4
  .insn 4, 0xfd068693  # 80002034: addi	a3,a3,-48 # 0x80006000
  .insn 4, 0x200002b7  # 80002038: lui	t0,0x20000
  .insn 4, 0x0cf2829b  # 8000203c: addiw	t0,t0,207 # 0x200000cf
  .insn 4, 0x00553823  # 80002040: sd	t0,16(a0)
  .insn 4, 0x00c5d293  # 80002044: srli	t0,a1,0xc
  .insn 2, 0x02aa  # 80002048: slli	t0,t0,0xa
  .insn 4, 0x0012e293  # 8000204a: ori	t0,t0,1
  .insn 4, 0x00553423  # 8000204e: sd	t0,8(a0)
  .insn 4, 0x00c65293  # 80002052: srli	t0,a2,0xc
  .insn 2, 0x02aa  # 80002056: slli	t0,t0,0xa
  .insn 4, 0x0012e293  # 80002058: ori	t0,t0,1
  .insn 4, 0x0055b023  # 8000205c: sd	t0,0(a1)
  .insn 4, 0x00c6d313  # 80002060: srli	t1,a3,0xc
  .insn 2, 0x032a  # 80002064: slli	t1,t1,0xa
  .insn 2, 0x4385  # 80002066: li	t2,1
  .insn 2, 0x13d6  # 80002068: slli	t2,t2,0x35
  .insn 4, 0x00736333  # 8000206a: or	t1,t1,t2
  .insn 4, 0x0c336293  # 8000206e: ori	t0,t1,195
  .insn 4, 0x00563423  # 80002072: sd	t0,8(a2)
  .insn 4, 0x0df36293  # 80002076: ori	t0,t1,223
  .insn 4, 0x00563823  # 8000207a: sd	t0,16(a2)
  .insn 4, 0x0c736293  # 8000207e: ori	t0,t1,199
  .insn 4, 0x00563c23  # 80002082: sd	t0,24(a2)
  .insn 4, 0x0cf36293  # 80002086: ori	t0,t1,207
  .insn 4, 0x02563023  # 8000208a: sd	t0,32(a2)
  .insn 4, 0x00c55293  # 8000208e: srli	t0,a0,0xc
  .insn 2, 0x43a1  # 80002092: li	t2,8
  .insn 2, 0x13f2  # 80002094: slli	t2,t2,0x3c
  .insn 4, 0x0072e2b3  # 80002096: or	t0,t0,t2
  .insn 4, 0x18029073  # 8000209a: csrw	satp,t0
  .insn 4, 0x12000073  # 8000209e: sfence.vma
  .insn 2, 0x59fd  # 800020a2: li	s3,-1
  .insn 2, 0x5a7d  # 800020a4: li	s4,-1
  .insn 2, 0x5afd  # 800020a6: li	s5,-1
  .insn 2, 0x5b7d  # 800020a8: li	s6,-1
  .insn 2, 0x6289  # 800020aa: lui	t0,0x2
  .insn 4, 0x8002829b  # 800020ac: addiw	t0,t0,-2048 # 0x1800
  .insn 4, 0x3002b073  # 800020b0: csrc	mstatus,t0
  .insn 2, 0x6285  # 800020b4: lui	t0,0x1
  .insn 4, 0x8002829b  # 800020b6: addiw	t0,t0,-2048 # 0x800
  .insn 4, 0x3002a073  # 800020ba: csrs	mstatus,t0
  .insn 4, 0x000402b7  # 800020be: lui	t0,0x40
  .insn 4, 0x3002b073  # 800020c2: csrc	mstatus,t0
  .insn 4, 0x00000297  # 800020c6: auipc	t0,0x0
  .insn 4, 0x01228293  # 800020ca: addi	t0,t0,18 # 0x800020d8
  .insn 4, 0x34129073  # 800020ce: csrw	mepc,t0
  .insn 4, 0x30200073  # 800020d2: mret
  .insn 2, 0x0001  # 800020d6: nop
  .insn 4, 0x40003737  # 800020d8: lui	a4,0x40003
  .insn 4, 0x00000d17  # 800020dc: auipc	s10,0x0
  .insn 4, 0x012d0d13  # 800020e0: addi	s10,s10,18 # 0x800020ee
  .insn 2, 0x4c81  # 800020e4: li	s9,0
  .insn 4, 0x12000073  # 800020e6: sfence.vma
  .insn 4, 0x000700e7  # 800020ea: jalr	a4 # 0x40003000
  .insn 2, 0x8ae6  # 800020ee: mv	s5,s9
  .insn 4, 0x40004737  # 800020f0: lui	a4,0x40004
  .insn 4, 0x00000d17  # 800020f4: auipc	s10,0x0
  .insn 4, 0x012d0d13  # 800020f8: addi	s10,s10,18 # 0x80002106
  .insn 2, 0x4c81  # 800020fc: li	s9,0
  .insn 4, 0x12000073  # 800020fe: sfence.vma
  .insn 4, 0x00873e03  # 80002102: ld	t3,8(a4) # 0x40004008
  .insn 2, 0x8b66  # 80002106: mv	s6,s9
  .insn 4, 0x00000073  # 80002108: ecall
  .insn 4, 0x342022f3  # 8000210c: csrr	t0,mcause
  .insn 2, 0x4325  # 80002110: li	t1,9
  .insn 4, 0x00628c63  # 80002112: beq	t0,t1,0x8000212a
  .insn 2, 0x8c96  # 80002116: mv	s9,t0
  .insn 4, 0x341d1073  # 80002118: csrw	mepc,s10
  .insn 2, 0x6285  # 8000211c: lui	t0,0x1
  .insn 4, 0x8002829b  # 8000211e: addiw	t0,t0,-2048 # 0x800
  .insn 4, 0x3002a073  # 80002122: csrs	mstatus,t0
  .insn 4, 0x30200073  # 80002126: mret
  .insn 2, 0x4781  # 8000212a: li	a5,0
  .insn 2, 0x42bd  # 8000212c: li	t0,15
  .insn 4, 0x00599463  # 8000212e: bne	s3,t0,0x80002136
  .insn 4, 0x0017e793  # 80002132: ori	a5,a5,1
  .insn 2, 0x42b5  # 80002136: li	t0,13
  .insn 4, 0x005a1463  # 80002138: bne	s4,t0,0x80002140
  .insn 4, 0x0027e793  # 8000213c: ori	a5,a5,2
  .insn 2, 0x42b1  # 80002140: li	t0,12
  .insn 4, 0x005a9463  # 80002142: bne	s5,t0,0x8000214a
  .insn 4, 0x0047e793  # 80002146: ori	a5,a5,4
  .insn 2, 0x4295  # 8000214a: li	t0,5
  .insn 4, 0x005b1463  # 8000214c: bne	s6,t0,0x80002154
  .insn 4, 0x0087e793  # 80002150: ori	a5,a5,8
  .insn 2, 0x42bd  # 80002154: li	t0,15
  .insn 4, 0x00578a63  # 80002156: beq	a5,t0,0x8000216a
  .insn 4, 0x00000297  # 8000215a: auipc	t0,0x0
  .insn 4, 0x01628293  # 8000215e: addi	t0,t0,22 # 0x80002170
  .insn 4, 0x00279313  # 80002162: slli	t1,a5,0x2
  .insn 2, 0x929a  # 80002166: add	t0,t0,t1
  .insn 2, 0x8282  # 80002168: jr	t0
  .insn 4, 0xedbfd06f  # 8000216a: j	0x80000044
  .insn 2, 0x0001  # 8000216e: nop
  .insn 4, 0x0000006f  # 80002170: j	0x80002170
  .insn 4, 0x0000006f  # 80002174: j	0x80002174
  .insn 4, 0x0000006f  # 80002178: j	0x80002178
  .insn 4, 0x0000006f  # 8000217c: j	0x8000217c
  .insn 4, 0x0000006f  # 80002180: j	0x80002180
  .insn 4, 0x0000006f  # 80002184: j	0x80002184
  .insn 4, 0x0000006f  # 80002188: j	0x80002188
  .insn 4, 0x0000006f  # 8000218c: j	0x8000218c
  .insn 4, 0x0000006f  # 80002190: j	0x80002190
  .insn 4, 0x0000006f  # 80002194: j	0x80002194
  .insn 4, 0x0000006f  # 80002198: j	0x80002198
  .insn 4, 0x0000006f  # 8000219c: j	0x8000219c
  .insn 4, 0x0000006f  # 800021a0: j	0x800021a0
  .insn 4, 0x0000006f  # 800021a4: j	0x800021a4
  .insn 4, 0x0000006f  # 800021a8: j	0x800021a8
  .word 0x00000001  # original binary has 32-bit 0x00000001 at this offset


  .section .data,"aw",@progbits
  .balign 4096
.Lroot:
  .space 4096
.Ll1:
  .space 4096
.Ll0:
  .space 4096
.Ltgt:
  .word 0x00008067
  .word 0x00000013
  .dword 0x1122334455667788
  .space 4080
  .globl _end
_end:
