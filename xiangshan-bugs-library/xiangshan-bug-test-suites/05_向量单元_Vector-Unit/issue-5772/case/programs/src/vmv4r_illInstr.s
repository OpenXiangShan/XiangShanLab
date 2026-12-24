.globl _start
.section .text
_start:
trap_vec_init:
  la x13, other_exp
  csrw 0x305, x13 # MTVEC
  la x13, other_exp_s
  csrw 0x105, x13 # STVEC
mepc_setup:
  la x13, init
  csrw 0x341, x13
init_env:
  li x26, 0x00000069001d6aa8
  csrw 0x300, x26 # MSTATUS (mode is 1)
  li x16, 0x2fffffff
  csrw 0x3b0, x16
  li x16, 0xf
  csrw 0x3a0, x16
  sfence.vma x0, x0
  li x26, 0x0
  csrw 0x304, x26 # MIE
  mret
init:
  fsrmi 2
  li x0, 0xdb7d548a56e8beda
  fmv.h.x f0, x0
  li x1, 0x492bf97bfac3d9cc
  fmv.w.x f1, x1
  li x2, 0x2ef73280227feeb8
  fmv.d.x f2, x2
  li x3, 0xde0ef00afaece77d
  fmv.w.x f3, x3
  li x4, 0x9614d626104fc8d0
  fmv.w.x f4, x4
  li x5, 0xcffc4c0ff56a16b3
  fmv.d.x f5, x5
  li x6, 0x05de2e9282a45444
  fmv.d.x f6, x6
  li x7, 0x7f2bed04699e7199
  fmv.h.x f7, x7
  li x8, 0xbc773336cd38c784
  fmv.h.x f8, x8
  li x9, 0xce1017aaceed3622
  fmv.w.x f9, x9
  li x10, 0xa4933cf92ed17402
  fmv.h.x f10, x10
  li x11, 0x86faabe501a7ece8
  fmv.h.x f11, x11
  li x12, 0x87eb36fffea73e95
  fmv.w.x f12, x12
  li x13, 0x3e19bb1d4c22e155
  fmv.d.x f13, x13
  li x14, 0xe408346e20068b25
  fmv.w.x f14, x14
  li x15, 0x62bbf685ef0bc4de
  fmv.w.x f15, x15
  la t6, mem_region
  j main
.align 12
other_exp:
.option norvc
  csrr x13, 0x341
  addi x13, x13, 4
  csrw 0x341, x13
  mret
.option rvc
other_exp_s:
.option norvc
  csrr x13, 0x141
  addi x13, x13, 4
  csrw 0x141, x13
  sret
.option rvc
.align 2
.option norvc
main:
  li x27, 0x600
  csrrs x0, mstatus, x27
  vsetivli s3, 25, e8, m1, ta, ma
  sh3add.uw t2, s3, s3
  fsw fa1, 1424(t6)
  vsm4r.vs v29, v10
  sh3add.uw s5, s3, s1
  vghsh.vv v12, v1, v18
  fcvt.s.h fs5, fs5
  xori a5, a2, -1662
  sc.w sp, s5, (t6)
  div s2, s5, sp
  xnor zero, s2, s2
  vsm3me.vv v7, v12, v30
  fcvt.h.lu fs7, zero, dyn
  fence.i
  vaesem.vs v22, v10
  vmv4r.v v12, v22
  cpopw a2, s11
  fmv.h.x ft11, a5
  clmulh s9, a2, zero
  vclmulh.vx v31, v29, a2
  bext s3, a2, s2
  amomax.w s11, s10, (t6)
  slli.uw a1, s3, 47
  fence.i
  amomax.d a0, s11, (t6)
  amomin.w ra, s9, (t6)
  vaeskf2.vi v30, v5, 29
  clmulh t0, a1, t0
  mul s4, a0, ra
  fence.i
  fcvt.lu.s zero, fs7
  fence.i
  vsha2ch.vv v2, v10, v24
  amomaxu.w a3, t4, (t6)
  clzw s5, t0
  add.uw s7, s4, t0
  vsha2ch.vv v15, v2, v19
  vgmul.vv v2, v1
  vlseg6e8.v v20, (gp)
  fcvt.lu.h s10, fs1, rdn
  vsm4r.vs v19, v26
  fmv.x.d a7, fs7
  fsw fs8, 1228(t6)
  vwsll.vx v24, v24, zero, v0.t
  vsha2cl.vv v31, v16, v15
  fmv.h.x fa3, a7
  vlseg6e64.v v13, (s7), v0.t
  csrrsi t1, mhpmcounter19, 1
  vsm4k.vi v28, v15, 17
  amoxor.w t0, t0, (t6)
  fence.i
  add.uw s1, t1, t1
  vclmulh.vv v18, v14, v28, v0.t
  clmulh zero, t3, zero
  vror.vv v8, v18, v31, v0.t
  andi a7, s10, 2047
  xperm4 a2, zero, s1
  flw ft1, 900(t6)
  ctzw a3, a2
  mulw ra, a2, zero
  roriw a5, a2, 0
  rori s7, a2, 63
  amomin.d s2, s7, (t6)
  vsm3c.vi v15, v22, 27
  vgmul.vv v14, v2
  vgmul.vv v3, v5
  fsw ft7, -660(t6)
  fld ft8, -648(t6)
  fcvt.s.lu fa5, s7
  fcvt.lu.s t1, ft11
  xperm4 a7, a0, a5
  fld ft10, 232(t6)
  vmseq.vx v10, v7, a6, v0.t
  fmv.x.d zero, ft11
  fcvt.h.l ft0, a5, rmm
  packw s10, a7, s2
  csrrs a6, mhpmcounter12, a7
  ctzw s0, a7
  fmul.h fs3, ft6, fa5, rtz
  bexti s11, s0, 46
  mulh a5, s0, a6
  vclmulh.vx v9, v15, a1, v0.t
  fsw ft10, -448(t6)
.4byte 0x0000006b
.option rvc
write_tohost:
  la t1, tohost
  li t2, 0x1
  sw t2, 0(t1)
_exit:
  j write_tohost
debug_rom:
  dret
debug_exception:
  dret
instr_end:
  nop
.section .data
.align 6
.global tohost
tohost:
.dword 0x0
.align 6
.global fromhost
fromhost:
.dword 0x0
.section .region_0, "aw", @progbits
region_0:
.word 0x4d93fdd5, 0x6f2c6e95, 0xade0e616, 0xe402ff8a, 0xd808a483, 0x3ad6a899, 0x19c728f2, 0x61c8198b
.section .mem_region, "aw", @progbits
.align 4
mem_region:
.space 8192
mem_region_end:
