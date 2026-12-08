# PR #3208 / commit 9e76f4005 "Vsplit: fix bug of unit-stride split judgement"
#
# 缺陷：VSplitBuffer 判断一条 unit-stride 向量访存“要不要拆成两个 16B flow”时，
# 改前用的是
#     addrLow + PopCount(usSplitMask(0)) < 16
# 这个条件只在“掩码是连续稠密前缀”时才等价于“第二个 flow 没有要访问的字节”。
# 对 masked unit-stride（v0.t 稀疏掩码）它会把落在第二个 16B 块里的元素漏掉：
# 判定为“不用拆” -> 只发出 splitIdx=0 一个 flow（第二个 flow 被标记无效，
# usSecondInv=1） -> 第二个块里的元素永远不会被访问（load 不写回，store 不写入）。
#
# 触发条件（本程序 case1 / case2）：
#   A % 16 == 8（非 128-bit 对齐），v0 只置位元素 {0, 8}：
#     flow 的 byteMask = 0x0101（bit0、bit8）
#     usMask = byteMask << addrLow = 0x010100，低半字 0x0100、高半字 0x0001
#     改前：addrLow(8) + PopCount(0x0100)=1 -> 9 < 16 -> 误判“不用拆”
#     但 usMask 的 bit16 对应地址 A+8（元素 8），确实落在第二个 16B 块里
#   改后：usMask(31,16) = 0x0001 != 0 -> 正确拆成两个 flow，
#         第二个 flow 从 A+8 读（/写）元素 8。
#
# case0 是对照组：同一个稀疏掩码，但地址 16B 对齐（A%16==0）：
#   usMask = 0x0101，高半字为 0，两个版本都判“不用拆”，结果都应正确，
#   用来证明稀疏掩码本身（mask 位 {0,8}）在硬件上是支持的。
#
# mask 寄存器的编码：mask 第 i 位 = v0 的第 i 位（不是第 i 个字节）。
# 元素 {0,8} 对应 mask_sparse 的前两个字节 0x01,0x01。
#
# 观察点：
#   out0/out1 = v1 存回 16B 对齐缓冲区，逐字节比对；
#   dst       = case2 的写入结果，比对 24 字节。
#   改前：out1[8] 仍是 0xAA（元素 8 没被读），dst[16] 仍是 0（元素 8 没被写）
#   改后：out1[8] = 0x18，dst[16] = 0x38。

#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  la t0, m_trap_default
  csrw mtvec, t0

  la sp, _stack_top
  li t0, 0x200                     # mstatus.VS = Initial（裸机复位后 VS=Off，向量指令会非法指令）
  csrs mstatus, t0
  li t0, 16
  vsetvli x0, t0, e8, m1, tu, mu   # vl=16, e8, m1, tail/mask undisturbed

  la s0, src_base                  # A，16B 对齐
  addi s1, s0, 8                   # B = A+8，B%16 == 8
  la a0, mask_sparse
  vle8.v v0, (a0)                  # v0 的 mask 位 = {0, 8}

  # ---------------- case0：对齐 + 稀疏掩码（对照，两版都应通过） ----------------
  li t0, 0xAA
  vmv.v.x v1, t0
  vle8.v v1, (s0), v0.t
  la a0, out0
  vse8.v v1, (a0)

  # ---------------- case1：非对齐 + 稀疏掩码 load（触发缺陷） ----------------
  li t0, 0xAA
  vmv.v.x v1, t0
  vle8.v v1, (s1), v0.t
  la a0, out1
  vse8.v v1, (a0)

  # ---------------- case2：非对齐 + 稀疏掩码 store（触发缺陷） ----------------
  la a0, pat
  vle8.v v2, (a0)
  la a0, dst
  li t0, 0
  vmv.v.x v3, t0
  vse8.v v3, (a0)                  # dst[0..15] = 0
  addi a1, a0, 16
  vse8.v v3, (a1)                  # dst[16..31] = 0
  addi a0, a0, 8                   # dst+8，非 16B 对齐
  vse8.v v2, (a0), v0.t            # 只有元素 0、8 应该写入

  # ---------------- 打印 ----------------
  la a0, msg_c0
  call puts
  la a0, out0
  li a1, 16
  call dump

  la a0, msg_c1
  call puts
  la a0, out1
  li a1, 16
  call dump

  la a0, msg_c2
  call puts
  la a0, dst
  li a1, 24
  call dump

  # ---------------- 自检 ----------------
  la a0, out0
  la a1, ref0
  li a2, 16
  call cmpbytes
  bnez a0, fail0

  la a0, out1
  la a1, ref1
  li a2, 16
  call cmpbytes
  bnez a0, fail1

  la a0, dst
  la a1, ref2
  li a2, 24
  call cmpbytes
  bnez a0, fail2

  la a0, msg_pass
  call puts
  j halt

fail0:
  la a0, msg_f0
  call puts
  la a0, out0
  li a1, 16
  call dump
  j halt

fail1:
  la a0, msg_f1
  call puts
  la a0, out1
  li a1, 16
  call dump
  j halt

fail2:
  la a0, msg_f2
  call puts
  la a0, dst
  li a1, 24
  call dump
  j halt

# a0 = 指针，a1 = 字节数；逐字节 puthex
dump:
  addi sp, sp, -32
  sd ra, 0(sp)
  sd s0, 8(sp)
  sd s1, 16(sp)
  mv s0, a0
  mv s1, a1
1:
  beqz s1, 2f
  lbu a0, 0(s0)
  call puthex
  addi s0, s0, 1
  addi s1, s1, -1
  j 1b
2:
  ld ra, 0(sp)
  ld s0, 8(sp)
  ld s1, 16(sp)
  addi sp, sp, 32
  ret

# a0 = p，a1 = q，a2 = n；返回 a0 = 0 相等 / 1 不等
cmpbytes:
  addi sp, sp, -32
  sd ra, 0(sp)
  sd s0, 8(sp)
  sd s1, 16(sp)
  sd s2, 24(sp)
  mv s0, a0
  mv s1, a1
  mv s2, a2
1:
  beqz s2, 2f
  lbu t0, 0(s0)
  lbu t1, 0(s1)
  bne t0, t1, 3f
  addi s0, s0, 1
  addi s1, s1, 1
  addi s2, s2, -1
  j 1b
2:
  li a0, 0
  j 4f
3:
  li a0, 1
4:
  ld ra, 0(sp)
  ld s0, 8(sp)
  ld s1, 16(sp)
  ld s2, 24(sp)
  addi sp, sp, 32
  ret

.section .rodata
msg_c0:   .asciz "CASE0 aligned sparse masked load (control) -> v1\n"
msg_c1:   .asciz "CASE1 unaligned sparse masked load, expect v1[0]=0x10 v1[8]=0x18\n"
msg_c2:   .asciz "CASE2 unaligned sparse masked store, expect dst[8]=0x30 dst[16]=0x38\n"
msg_pass: .asciz "PASS pr3208\n"
msg_f0:   .asciz "FAIL pr3208 case0 control aligned sparse masked load\n"
msg_f1:   .asciz "FAIL pr3208 case1 unaligned sparse masked load (element 8 not loaded)\n"
msg_f2:   .asciz "FAIL pr3208 case2 unaligned sparse masked store (element 8 not stored)\n"

.balign 16
src_base:                            # A = 0x...0，B = A+8
  .byte 0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07
  .byte 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17
  .byte 0x18, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f

.balign 16
mask_sparse:                         # mask 位 0 和 8（前两个字节各置 bit0）
  .byte 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00
  .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00

.balign 16
pat:
  .byte 0x30, 0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37
  .byte 0x38, 0x39, 0x3a, 0x3b, 0x3c, 0x3d, 0x3e, 0x3f

# 期望值
ref0:                                # 对齐：元素 0 <- A[0]，元素 8 <- A[8]
  .byte 0x00, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa
  .byte 0x10, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa

ref1:                                # 非对齐：元素 0 <- B[0]，元素 8 <- B[8]
  .byte 0x10, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa
  .byte 0x18, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xaa

ref2:                                # 只有 dst[8]、dst[16] 被写
  .byte 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00
  .byte 0x30, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00
  .byte 0x38, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00

.section .data,"aw",@progbits
.balign 16
out0: .zero 16
out1: .zero 16
.balign 16
dst:  .zero 32

.section .bss,"aw",@nobits
.balign 16
_stack: .zero 1024
_stack_top:
