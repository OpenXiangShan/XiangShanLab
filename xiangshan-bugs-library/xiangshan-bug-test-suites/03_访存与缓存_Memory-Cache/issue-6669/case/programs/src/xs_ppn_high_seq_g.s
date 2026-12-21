.file "cc6bSRYH.o"
.attribute priv_spec, 1
.attribute priv_spec_minor, 11

  .text
  .option norelax
  .balign 4
.globl main
main:
  .insn 4, 0x00000297  # 80002000: auipc	t0,0x0
  .insn 4, 0x14428293  # 80002004: addi	t0,t0,324 # 80002144 <handler>
  .insn 4, 0x30529073  # 80002008: csrrw	zero,mtvec,t0
  .insn 2, 0x52fd  # 8000200c: c.li	t0,-1
  .insn 4, 0x3b029073  # 8000200e: csrrw	zero,pmpaddr0,t0
  .insn 2, 0x42fd  # 80002012: c.li	t0,31
  .insn 4, 0x3a029073  # 80002014: csrrw	zero,pmpcfg0,t0
  .insn 2, 0x4401  # 80002018: c.li	s0,0
  .insn 2, 0x4481  # 8000201a: c.li	s1,0
  .insn 4, 0x00449337  # 8000201c: lui	t1,0x449
  .insn 4, 0x8cd3031b  # 80002020: addiw	t1,t1,-1843 # 4488cd <_start-0x7fbb7733>
  .insn 2, 0x033a  # 80002024: c.slli	t1,0xe
  .insn 4, 0x45530313  # 80002026: addi	t1,t1,1109
  .insn 2, 0x0332  # 8000202a: c.slli	t1,0xc
  .insn 4, 0x66730313  # 8000202c: addi	t1,t1,1639
  .insn 2, 0x0332  # 80002030: c.slli	t1,0xc
  .insn 4, 0x78830313  # 80002032: addi	t1,t1,1928
  .insn 4, 0x00001517  # 80002036: auipc	a0,0x1
  .insn 4, 0xfca50513  # 8000203a: addi	a0,a0,-54 # 80003000 <root>
  .insn 4, 0x00002597  # 8000203e: auipc	a1,0x2
  .insn 4, 0xfc258593  # 80002042: addi	a1,a1,-62 # 80004000 <l1>
  .insn 4, 0x00003617  # 80002046: auipc	a2,0x3
  .insn 4, 0xfba60613  # 8000204a: addi	a2,a2,-70 # 80005000 <l0>
  .insn 4, 0x00004697  # 8000204e: auipc	a3,0x4
  .insn 4, 0xfb268693  # 80002052: addi	a3,a3,-78 # 80006000 <tgt>
  .insn 4, 0x200002b7  # 80002056: lui	t0,0x20000
  .insn 4, 0x0cf2829b  # 8000205a: addiw	t0,t0,207 # 200000cf <_start-0x5fffff31>
  .insn 4, 0x00553823  # 8000205e: sd	t0,16(a0)
  .insn 4, 0x00c5d293  # 80002062: srli	t0,a1,0xc
  .insn 2, 0x02aa  # 80002066: c.slli	t0,0xa
  .insn 4, 0x0012e293  # 80002068: ori	t0,t0,1
  .insn 4, 0x00553423  # 8000206c: sd	t0,8(a0)
  .insn 4, 0x00c65293  # 80002070: srli	t0,a2,0xc
  .insn 2, 0x02aa  # 80002074: c.slli	t0,0xa
  .insn 4, 0x0012e293  # 80002076: ori	t0,t0,1
  .insn 4, 0x0055b023  # 8000207a: sd	t0,0(a1)
  .insn 4, 0x00c6dc93  # 8000207e: srli	s9,a3,0xc
  .insn 2, 0x0caa  # 80002082: c.slli	s9,0xa
  .insn 4, 0x0cfcec93  # 80002084: ori	s9,s9,207
  .insn 4, 0x01963023  # 80002088: sd	s9,0(a2)
  .insn 4, 0x01963423  # 8000208c: sd	s9,8(a2)
  .insn 4, 0x01963823  # 80002090: sd	s9,16(a2)
  .insn 4, 0x01963c23  # 80002094: sd	s9,24(a2)
  .insn 4, 0x03963023  # 80002098: sd	s9,32(a2)
  .insn 4, 0x03963423  # 8000209c: sd	s9,40(a2)
  .insn 4, 0x300ce293  # 800020a0: ori	t0,s9,768
  .insn 4, 0x02563823  # 800020a4: sd	t0,48(a2)
  .insn 2, 0x4385  # 800020a8: c.li	t2,1
  .insn 2, 0x13d2  # 800020aa: c.slli	t2,0x34
  .insn 4, 0x007ce2b3  # 800020ac: or	t0,s9,t2
  .insn 4, 0x02563c23  # 800020b0: sd	t0,56(a2)
  .insn 4, 0x00c55293  # 800020b4: srli	t0,a0,0xc
  .insn 2, 0x43a1  # 800020b8: c.li	t2,8
  .insn 2, 0x13f2  # 800020ba: c.slli	t2,0x3c
  .insn 4, 0x0072e2b3  # 800020bc: or	t0,t0,t2
  .insn 4, 0x18029073  # 800020c0: csrrw	zero,satp,t0
  .insn 4, 0x12000073  # 800020c4: sfence.vma	zero,zero
  .insn 2, 0x6289  # 800020c8: c.lui	t0,0x2
  .insn 4, 0x8002829b  # 800020ca: addiw	t0,t0,-2048 # 1800 <_start-0x7fffe800>
  .insn 4, 0x3002b073  # 800020ce: csrrc	zero,mstatus,t0
  .insn 2, 0x6285  # 800020d2: c.lui	t0,0x1
  .insn 4, 0x8002829b  # 800020d4: addiw	t0,t0,-2048 # 800 <_start-0x7ffff800>
  .insn 4, 0x3002a073  # 800020d8: csrrs	zero,mstatus,t0
  .insn 4, 0x00000297  # 800020dc: auipc	t0,0x0
  .insn 4, 0x01028293  # 800020e0: addi	t0,t0,16 # 800020ec <smode>
  .insn 4, 0x34129073  # 800020e4: csrrw	zero,mepc,t0
  .insn 4, 0x30200073  # 800020e8: mret
.Lsmode:
  .insn 4, 0x40000737  # 800020ec: lui	a4,0x40000
  .insn 4, 0x00073e83  # 800020f0: ld	t4,0(a4) # 40000000 <_start-0x40000000>
  .insn 4, 0x00673423  # 800020f4: sd	t1,8(a4)
  .insn 4, 0x40001737  # 800020f8: lui	a4,0x40001
  .insn 4, 0x00073e83  # 800020fc: ld	t4,0(a4) # 40001000 <_start-0x3ffff000>
  .insn 4, 0x00673423  # 80002100: sd	t1,8(a4)
  .insn 4, 0x40002737  # 80002104: lui	a4,0x40002
  .insn 4, 0x00073e83  # 80002108: ld	t4,0(a4) # 40002000 <_start-0x3fffe000>
  .insn 4, 0x00673423  # 8000210c: sd	t1,8(a4)
  .insn 4, 0x40003737  # 80002110: lui	a4,0x40003
  .insn 4, 0x00073e83  # 80002114: ld	t4,0(a4) # 40003000 <_start-0x3fffd000>
  .insn 4, 0x00673423  # 80002118: sd	t1,8(a4)
  .insn 4, 0x40004737  # 8000211c: lui	a4,0x40004
  .insn 4, 0x00073e83  # 80002120: ld	t4,0(a4) # 40004000 <_start-0x3fffc000>
  .insn 4, 0x00673423  # 80002124: sd	t1,8(a4)
  .insn 4, 0x40005737  # 80002128: lui	a4,0x40005
  .insn 4, 0x00073e83  # 8000212c: ld	t4,0(a4) # 40005000 <_start-0x3fffb000>
  .insn 4, 0x00673423  # 80002130: sd	t1,8(a4)
  .insn 2, 0x4905  # 80002134: c.li	s2,1
  .insn 4, 0x40007737  # 80002136: lui	a4,0x40007
  .insn 4, 0x00073e83  # 8000213a: ld	t4,0(a4) # 40007000 <_start-0x3fff9000>
  .insn 2, 0x4901  # 8000213e: c.li	s2,0
  .insn 4, 0x00000073  # 80002140: ecall
.Lhandler:
  .insn 4, 0x342022f3  # 80002144: csrrs	t0,mcause,zero
  .insn 2, 0x43a5  # 80002148: c.li	t2,9
  .insn 4, 0x00728e63  # 8000214a: beq	t0,t2,80002166 <check>
  .insn 4, 0x00090463  # 8000214e: beq	s2,zero,80002156 <handler+0x12>
  .insn 2, 0x8496  # 80002152: c.mv	s1,t0
  .insn 2, 0xa011  # 80002154: c.j	80002158 <handler+0x14>
  .insn 2, 0x0405  # 80002156: c.addi	s0,1
  .insn 4, 0x341022f3  # 80002158: csrrs	t0,mepc,zero
  .insn 2, 0x0291  # 8000215c: c.addi	t0,4
  .insn 4, 0x34129073  # 8000215e: csrrw	zero,mepc,t0
  .insn 4, 0x30200073  # 80002162: mret
.Lcheck:
  .insn 2, 0x4295  # 80002166: c.li	t0,5
  .insn 4, 0x00549463  # 80002168: bne	s1,t0,80002170 <fail>
.Lpass:
  .insn 4, 0xed9fd06f  # 8000216c: jal	zero,80000044 <test_exit>
.Lfail:
  .insn 2, 0xa001  # 80002170: c.j	80002170 <fail>
  .insn 2, 0x0001  # 80002172: c.addi	zero,0

  .data
  .balign 4096
.Lroot:
  .space 4096
.Ll1:
  .space 4096
.Ll0:
  .space 4096
.Ltgt:
  .dword 0x1122334455667788
  .space 4088
  .globl _end
_end:

# Preserve the original local symbol order from the linked ELF.
.set handler, .Lhandler
.set root, .Lroot
.set l1, .Ll1
.set l0, .Ll0
.set tgt, .Ltgt
.set smode, .Lsmode
.set check, .Lcheck
.set fail, .Lfail
.set pass, .Lpass
