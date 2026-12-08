# #3430 rv64v: LMUL=8 的助记（widening）归约 vfwredosum/vfwredusum 的 uop 拆分
#        里缺了“把 2 个 32 位元素折叠进 1 个 64 位累加器”的折叠标志，
#        反向还错用了 4 折 1 的 isFoldTo1_4，每 4 个元素丢 1 个。
#
# 修复提交 8bbc295cbe692839818fa1d6291da24f09c94064（2024-08-27 22:52，
# "rv64v: fix uop split for vfwredsum instructions when lmul==8 (#3430)"）
# 改动：src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala，+6/−4，
# 只动 VEC_VFREDOSUM 拆分里 vlmul=m8、vsew=e32/e16 的两个分支：
#
#   改前（m8/e32，vlmax=32）：
#     csBundle(i).lsrc(2) := i%4==0 ? src2+i/4 : (i==vlmax-1 ? dest : VEC_TMP)
#     csBundle(i).vpu.fpu.isFoldTo1_4 := i%4!=0            // 不看 isWiden
#   改后：
#     csBundle(i).lsrc(2) := i%4==0 ? src2+i/4
#                            : (i==vlmax-1 ? dest
#                               : (i%4==1 ? Mux(isWiden, src2+i/4, VEC_TMP) : VEC_TMP))
#     csBundle(i).vpu.fpu.isFoldTo1_2 := isWiden && i%4!=0
#     csBundle(i).vpu.fpu.isFoldTo1_4 := !isWiden && i%4!=0
#   m8/e16 分支同理（i%8、isFoldTo1_4/isFoldTo1_8），本程序不覆盖 e16
#   （缺陷版 emu 还没有 Zfh/FP16 支持，vfwredosum e16 会报非法指令）。
#
# 语义：vfwredosum/vfwredusum 在 SEW=32 时是“助记归约”，先把两个 f32 折成
# 一个 f64 再累加（isFoldTo1_2）；vfredosum/vfredusum 才是 4 个 f32 折成 1 个
# f32（isFoldTo1_4）。改前 m8/e32 一律发 isFoldTo1_4，并只把每 4 个元素中的
# 第 1 个喂给累加器（第 2 个元素的 lsrc(2) 也没指向 src2 组），于是每个 4 元素
# 小组的第 4 个元素被丢掉：32 个 1.0 得到 24.0，1..32 得到 528−144=384。
#
# 程序（M 模式，VLEN=128）：
#   case0  vfwredosum.vs e32,m8  over arr32（32 个 1.0）  期望 32.0
#   case1  vfwredosum.vs e32,m4  over arr32（前 16 个）   期望 16.0   ← 对照
#   case2  vfredosum.vs  e32,m8  over arr32（非助记）     期望 32.0f  ← 对照
#   case3  vfwredusum.vs e32,m8  over arr32（乱序助记）   期望 32.0
#   case4  vfwredosum.vs e32,m8  over arrseq（1..32）     期望 528.0
#   case5  vfwredosum.vs e32,m4  over arrseq（1..16）     期望 136.0  ← 对照
# 结果读法：助记归约的目的元素是 f64，用 vsetvli e64,m1 + vmv.x.s 读 64 位；
# 非助记的 case2 用 e32,m1 读 32 位（打印为 0x0000000042000000 = f32 32.0）。
#
# 判定：六项全部等于规范值时打印 PASS，否则打印 BUG。

#include "common.inc"

.equ EXP_M8_ONES,  0x4040000000000000   # 32.0 (f64)
.equ EXP_M4_ONES,  0x4030000000000000   # 16.0 (f64)
.equ EXP_M8_F32,   0x0000000042000000   # 32.0 (f32)
.equ EXP_M8_SEQ,   0x4080800000000000   # 528.0 (f64)
.equ EXP_M4_SEQ,   0x4061000000000000   # 136.0 (f64)

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap_default
  csrw mtvec, t0
  # mstatus.FS=3（浮点已脏）、VS=3（向量已脏），否则向量指令非法
  li t0, (3<<13)|(3<<9)
  csrs mstatus, t0

  # case0：vfwredosum.vs e32,m8 over 32 个 1.0
  vsetvli t0, zero, e32, m8, ta, ma
  la a0, arr32
  vle32.v v16, (a0)
  vmv.v.i v24, 0
  vsetvli t0, zero, e32, m8, ta, ma
  vfwredosum.vs v8, v16, v24
  vsetvli t0, zero, e64, m1, ta, ma
  vmv.x.s s0, v8

  # case1：vfwredosum.vs e32,m4 over 前 16 个 1.0（对照：m4 路径改前就是对的）
  vsetvli t0, zero, e32, m4, ta, ma
  la a0, arr32
  vle32.v v16, (a0)
  vmv.v.i v24, 0
  vsetvli t0, zero, e32, m4, ta, ma
  vfwredosum.vs v8, v16, v24
  vsetvli t0, zero, e64, m1, ta, ma
  vmv.x.s s1, v8

  # case2：vfredosum.vs e32,m8（非助记，对照：不该用 isFoldTo1_2）
  vsetvli t0, zero, e32, m8, ta, ma
  la a0, arr32
  vle32.v v16, (a0)
  vmv.v.i v24, 0
  vsetvli t0, zero, e32, m8, ta, ma
  vfredosum.vs v8, v16, v24
  vsetvli t0, zero, e32, m1, ta, ma
  vmv.x.s s2, v8

  # case3：vfwredusum.vs e32,m8（乱序助记，同样走 isWiden 路径）
  vsetvli t0, zero, e32, m8, ta, ma
  la a0, arr32
  vle32.v v16, (a0)
  vmv.v.i v24, 0
  vsetvli t0, zero, e32, m8, ta, ma
  vfwredusum.vs v8, v16, v24
  vsetvli t0, zero, e64, m1, ta, ma
  vmv.x.s s3, v8

  # case4：vfwredosum.vs e32,m8 over 1.0..32.0（丢掉 8 个元素时 384.0）
  vsetvli t0, zero, e32, m8, ta, ma
  la a0, arrseq
  vle32.v v16, (a0)
  vmv.v.i v24, 0
  vsetvli t0, zero, e32, m8, ta, ma
  vfwredosum.vs v8, v16, v24
  vsetvli t0, zero, e64, m1, ta, ma
  vmv.x.s s4, v8

  # case5：vfwredosum.vs e32,m4 over 1.0..16.0（对照）
  vsetvli t0, zero, e32, m4, ta, ma
  la a0, arrseq
  vle32.v v16, (a0)
  vmv.v.i v24, 0
  vsetvli t0, zero, e32, m4, ta, ma
  vfwredosum.vs v8, v16, v24
  vsetvli t0, zero, e64, m1, ta, ma
  vmv.x.s s5, v8

  # 打印六项结果
  la a0, m0
  call puts
  mv a0, s0
  call puthex
  la a0, m1
  call puts
  mv a0, s1
  call puthex
  la a0, m2
  call puts
  mv a0, s2
  call puthex
  la a0, m3
  call puts
  mv a0, s3
  call puthex
  la a0, m4
  call puts
  mv a0, s4
  call puthex
  la a0, m5
  call puts
  mv a0, s5
  call puthex

  # 判定
  li t0, EXP_M8_ONES
  bne s0, t0, bug
  li t0, EXP_M4_ONES
  bne s1, t0, bug
  li t0, EXP_M8_F32
  bne s2, t0, bug
  li t0, EXP_M8_ONES
  bne s3, t0, bug
  li t0, EXP_M8_SEQ
  bne s4, t0, bug
  li t0, EXP_M4_SEQ
  bne s5, t0, bug
  la a0, msg_pass
  call puts
  j halt

bug:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
m0: .asciz "case0 fwred  m8 ones = "
m1: .asciz "case1 fwred  m4 ones = "
m2: .asciz "case2 fred   m8 ones = "
m3: .asciz "case3 fwrdu  m8 ones = "
m4: .asciz "case4 fwred  m8 seq  = "
m5: .asciz "case5 fwred  m4 seq  = "
msg_pass: .asciz "\nPASS pr3430\n"
msg_bug:  .asciz "\nBUG pr3430\n"

.section .data
.balign 64
arr32:
  .rept 32
  .word 0x3f800000
  .endr
.balign 64
arrseq:
  .float 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 18.0, 19.0, 20.0, 21.0, 22.0, 23.0, 24.0, 25.0, 26.0, 27.0, 28.0, 29.0, 30.0, 31.0, 32.0
