# pr3557_repro.S -- #3557：InterruptFilter 用 asTypeOf 把 UInt 转成 CSRBundle，
#                  VSEIP/VSEIE 字段取错，vstopi 的 SEI 候选（Candidate1/2/3）恒为 0。
#
# 背景：Smaia 规定，vsip/vsie 的 bit 9（VS 视角的 SEIP/SEIE）同时为 1 时，
# vstopi 必须给出 IID=9 的候选（IPRIO 按 hvictl/VGEIN/vstopei 分三种情况）。
# 本版本的 InterruptFilter：
#   val vsipFields = vsip.asTypeOf(new VSipBundle)   // vsip 是 UInt(64)
# chisel3 的 asTypeOf 对 Bundle 按“声明顺序、从 bit0 起紧凑拼接”做重解释，
# 而 CSRBundle 的字段是稀疏 lsb（缺 bit 0/4/8），于是 61 个字段被压缩到
# bit0..bit60：SEIP(9) 落到 bit6，VSEIP(10) 落到 bit7。Candidate1/2/3 读的是
# vsipFields.VSEIP / vsieFields.VSEIE，即原始 64 位值的 bit7——VSipBundle/
# VSieBundle 里该位是 MTIP/MTIE，恒为硬连 0，因此三个候选恒假。
# 即便按 lsb 正确取，bit10（VSEIP）在本设计里也是只读 0：AIA 要求的本来就是
# bit9。修复提交同时改成 CSRBundle 直连（Wire + :=）并用 vsip.SEIP/vsie.SEIE。
#
# 本程序（全程 M 模式，mstatus.MIE=0，不开中断，只读 CSR）：
#   mie.VSEIE=1, hideleg.VSEI=1, hvip.VSEIP=1
#   -> vsip.SEIP = originIP[10] = mip.VSEIP = 1
#   -> vsie.SEIE = originAliasIE[10] = mie.VSEIE = 1
#   用例 A：hvictl=0（VGEIN=0, IID=0）      -> Candidate3, vstopi=0x0009_00ff
#   用例 B：hvictl.IID=9, IPRIO=0x40         -> Candidate2, vstopi=0x0009_0040
#   用例 C：hvictl.VTI=1, IID=5, IPRIO=0x22  -> Candidate5, vstopi=0x0005_0001
#                                                （IPRIOM=0 时 IPRIO 恒 1，两版一致）
#   用例 D：清 hvip.VSEIP                    -> vsip=0, vstopi=0（两版一致）
#   用例 E：恢复 hvip，清 mie.VSEIE          -> vsip=0x200, vsie=0, vstopi=0（两版一致）
# 期望：bug 版 A/B 的 vstopi=0 -> FAIL；fix 版 A/B 命中 -> PASS。
#include "common.inc"
.option norvc

.equ MIE,     0x304
.equ HIDELEG, 0x603
.equ HVICTL,  0x609
.equ HVIP,    0x645
.equ VSIP,    0x244
.equ VSIE,    0x204
.equ VSTOPI,  0xeb0

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80200000
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  csrw 0x302, zero          # medeleg = 0
  csrw 0x303, zero          # mideleg：bit 2/6/10 硬件只读 1，写入无副作用
  csrw 0x300, zero          # mstatus.MIE = 0，全程不开中断
  li s0, 1                  # 判定标志：1 = 输出与修复版一致

  # ---- 构造 VS 级外部中断挂起 + 打开 ----
  li t0, 0x400
  csrw MIE, t0              # mie.VSEIE = 1
  csrw HIDELEG, t0          # hideleg.VSEI = 1（VSEI 位可写）
  csrw HVIP, t0             # hvip.VSEIP = 1

  # ---- 用例 A：hvictl 全 0 -> Candidate3 ----
  csrw HVICTL, zero
  la a0, msg_vsip
  call puts
  csrr s2, VSIP
  mv a0, s2
  call puthex
  la a0, msg_vsie
  call puts
  csrr s3, VSIE
  mv a0, s3
  call puthex
  la a0, msg_a
  call puts
  csrr s4, VSTOPI
  mv a0, s4
  call puthex

  li t0, 0x200
  bne s2, t0, 1f            # vsip 应等于 0x200
  bne s3, t0, 1f            # vsie 应等于 0x200
  li t0, 0x900ff
  beq s4, t0, 2f
1:
  li s0, 0
2:

  # ---- 用例 B：hvictl.IID=9, hvictl.IPRIO=0x40 -> Candidate2 ----
  li t0, (9 << 16) | 0x40
  csrw HVICTL, t0
  la a0, msg_b
  call puts
  csrr s5, VSTOPI
  mv a0, s5
  call puthex
  li t0, 0x90040
  beq s5, t0, 3f
  li s0, 0
3:

  # ---- 用例 C：hvictl.VTI=1, IID=5, IPRIO=0x22 -> Candidate5（对照）----
  li t0, (1 << 30) | (5 << 16) | 0x22
  csrw HVICTL, t0
  la a0, msg_c
  call puts
  csrr s6, VSTOPI
  mv a0, s6
  call puthex
  li t0, 0x50001            # IPRIOM=0：vstopi.IPRIO 固定为 1
  beq s6, t0, 4f
  li s0, 0
4:

  # ---- 用例 D：清 hvip.VSEIP -> vsip.SEIP=0，vstopi=0 ----
  csrw HVICTL, zero
  csrw HVIP, zero
  la a0, msg_dv
  call puts
  csrr s7, VSIP
  mv a0, s7
  call puthex
  la a0, msg_d
  call puts
  csrr s8, VSTOPI
  mv a0, s8
  call puthex
  bnez s7, 5f
  beqz s8, 6f
5:
  li s0, 0
6:

  # ---- 用例 E：恢复挂起位、清 mie.VSEIE -> vsip.SEIP=1 但 vsie.SEIE=0 ----
  li t0, 0x400
  csrw HVIP, t0
  csrw MIE, zero
  la a0, msg_ev
  call puts
  csrr s9, VSIP
  mv a0, s9
  call puthex
  la a0, msg_evie
  call puts
  csrr s10, VSIE
  mv a0, s10
  call puthex
  la a0, msg_e
  call puts
  csrr s1, VSTOPI
  mv a0, s1
  call puthex
  li t0, 0x200
  bne s9, t0, 7f
  bnez s10, 7f
  beqz s1, 8f
7:
  li s0, 0
8:

  la a0, msg_fail
  beqz s0, 9f
  la a0, msg_pass
9:
  call puts
  j halt

.align 2
m_trap:
  csrr t0, mcause
  la a0, msg_trap
  call puts
  mv a0, t0
  call puthex
  j halt

.section .rodata
msg_vsip:  .asciz "vsip    "
msg_vsie:  .asciz "vsie    "
msg_a:     .asciz "vstopiA "
msg_b:     .asciz "vstopiB "
msg_c:     .asciz "vstopiC "
msg_dv:    .asciz "vsipD   "
msg_d:     .asciz "vstopiD "
msg_ev:    .asciz "vsipE   "
msg_evie:  .asciz "vsieE   "
msg_e:     .asciz "vstopiE "
msg_trap:  .asciz "TRAP    "
msg_pass:  .asciz "PASS pr3557\n"
msg_fail:  .asciz "FAIL pr3557\n"
