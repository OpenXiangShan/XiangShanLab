.file "startup.s"
.attribute priv_spec, 1
.attribute priv_spec_minor, 11

  .section .text.init,"ax",@progbits
  .option norelax
  .balign 4
.globl _start
_start:
  .insn 2, 0x4081  # 80000000: li	ra,0
  .insn 2, 0x4101  # 80000002: li	sp,0
  .insn 2, 0x4181  # 80000004: li	gp,0
  .insn 2, 0x4201  # 80000006: li	tp,0
  .insn 2, 0x4281  # 80000008: li	t0,0
  .insn 2, 0x4301  # 8000000a: li	t1,0
  .insn 2, 0x4381  # 8000000c: li	t2,0
  .insn 2, 0x4401  # 8000000e: li	s0,0
  .insn 2, 0x4481  # 80000010: li	s1,0
  .insn 2, 0x4501  # 80000012: li	a0,0
  .insn 2, 0x4581  # 80000014: li	a1,0
  .insn 2, 0x4601  # 80000016: li	a2,0
  .insn 2, 0x4681  # 80000018: li	a3,0
  .insn 2, 0x4701  # 8000001a: li	a4,0
  .insn 2, 0x4781  # 8000001c: li	a5,0
  .insn 2, 0x4801  # 8000001e: li	a6,0
  .insn 2, 0x4881  # 80000020: li	a7,0
  .insn 2, 0x4901  # 80000022: li	s2,0
  .insn 2, 0x4981  # 80000024: li	s3,0
  .insn 2, 0x4a01  # 80000026: li	s4,0
  .insn 2, 0x4a81  # 80000028: li	s5,0
  .insn 2, 0x4b01  # 8000002a: li	s6,0
  .insn 2, 0x4b81  # 8000002c: li	s7,0
  .insn 2, 0x4c01  # 8000002e: li	s8,0
  .insn 2, 0x4c81  # 80000030: li	s9,0
  .insn 2, 0x4d01  # 80000032: li	s10,0
  .insn 2, 0x4d81  # 80000034: li	s11,0
  .insn 2, 0x4e01  # 80000036: li	t3,0
  .insn 2, 0x4e81  # 80000038: li	t4,0
  .insn 2, 0x4f01  # 8000003a: li	t5,0
  .insn 2, 0x4f81  # 8000003c: li	t6,0
  .insn 4, 0x7c30106f  # 8000003e: j	0x80002000
  .insn 2, 0x0001  # 80000042: nop

.globl test_exit
test_exit:
  .insn 4, 0x00001297  # 80000044: auipc t0,0x1
  .insn 4, 0xfbc28293  # 80000048: addi t0,t0,-68 # 80001000 <tohost>
  .insn 2, 0x4305  # 8000004c: c.li t1,1
  .insn 4, 0x0062b023  # 8000004e: sd t1,0(t0)
  .insn 2, 0xa001  # 80000052: c.j 80000052 <test_exit+0xe>

  .section .tohost,"aw",@progbits
  .balign 64
  .globl tohost
tohost:
  .dword 0
  .balign 64
  .globl fromhost
fromhost:
  .dword 0
