# #3494 yunsuan CVT32：fp32→int16 的“负溢出”条件少算一位，
#       -32768.0 / -32768.25 这类四舍五入后仍在 int16 范围内的值被误报
#       NV（invalid），且 NX（inexact）被吞掉
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3494
# 主仓修复提交：0e43419882c10c4dadc8ba45c790ad5b1c198dad
#   （2024-09-05 10:18，“submodule(YunSuan): bump yunsuan to fix neg of
#    condition for f32toi16 (#3494)”），只有一行子模块指针：
#       yunsuan 5692f83b8f6b860f50c4c674e9892d4a80865202
#            -> f568aa01568e48dced707721af761288ca51b5de
# 改前 emu cf0e039fbc（清单第 46 行）就是修复提交的**直接父提交**，
#   yunsuan 指针 = 5692f83b。
# 改后 emu 用 052738a7cd（#3555，2024-09-12 19:52）：它的 yunsuan 指针
#   恰好就是 f568aa01（与修复提交完全相同）。不能直接用紧随修复的
#   7ffda93e，因为 #3493（a65b4ab182）把 VecExceptionGen 的 fpEewIllegal
#   写成 (!doubleFpInst || !ZvfhminInst)，使 SEW=16 的 vfncvt.x.f.w 也被
#   判成非法指令（7ffda93e 上实测 mcause=2）；#3535（3e3345d758）改回
#   && 后恢复，052738a7cd 是其后第一个 emu，也是本 PR 可用的最近改后 emu。
#
# YunSuan 侧唯一的改动（f568aa01 “vfcvt: fix neg of condition for
# fp32toint16 in CVT32”），文件
# src/main/scala/yunsuan/vector/VectorConvert/CVT32.scala：
#
#   val rpath_neg_of_reg0 = is_fp2int_reg0 && in_reg0.head(1).asBool && Mux1H(
#     Seq(fp32toint16_reg0, fp16toint8_reg0),
# -   Seq(exp === 142.U && (rounder.io.in.tail(8).orR || rounder.io.r_up),
# +   Seq(exp === 142.U && (rounder.io.in.tail(9).orR || rounder.io.r_up),
#         exp === 22.U  && (rounder.io.in.tail(17).orR || rounder.io.r_up)))
#
# 机理（fp32→int16，rpath = exp < 150 的“右移”路径）：
#   * 输入幅值 = 1.m × 2^(exp-127)，整数部分 = 尾数右移 (150-exp) 位；
#     exp==142 时幅值落在 [32768, 65536)，是 int16 负端的溢出边界区间。
#   * 24 位 rounder 输入的 bit15:0 就是截断后的整数幅值（高位补 0）。
#     改前 tail(8) 保留 bit15:0，只要幅值非 0 就算溢出；改后 tail(9) 丢掉
#     bit15，即只有在幅值 > 32768（或舍入进位 r_up）时才算溢出。
#   * 因此在 (-32769, -32768] 区间内、且舍入后恰好落在 -32768 的输入
#     （例如 -32768.0、-32768.25），改前会误置“负溢出”。
#   * 负溢出在 CVT32 里走 of_reg0 -> iv_reg0：不仅把结果饱和成
#     int16_min（0x8000，恰好等于正确结果），还把 fflags 置成
#     NV=1、NX=0（ix_reg0 被 !iv_reg0 门控）。正确行为是：
#       -32768.0  -> 结果 0x8000，fflags = 0x00（精确、不溢出）
#       -32768.25 -> 结果 0x8000，fflags = 0x01（仅 NX，不溢出）
#   注意：该缺陷**结果数据两版相同**，唯一架构可见差别在 fflags
#     （csrr fflags 读出 0x10 vs 0x00/0x01）。
#
# CVT32 的 of/iv/ix 出口（f568aa01，与 5692f83b 相同）：
#   of_reg0 = exp_of_reg0 || sel_lpath && lpath_of || !sel_lpath && rpath_of
#   iv_reg0 = is_fp2int && (of_reg0 || ...)
#   ix_reg0 = Mux(is_fp2int, !iv_reg0 && !sel_lpath && rpath_ix, ...)
#   fflags0 (is_fp2int) = Cat(iv_reg0, 0, 0, 0, ix_reg0)   # {NV,DZ,OF,UF,NX}
#   result0 = Mux(iv_reg0, max_min_int_reg0, int_reg0)
# 并且 fflags 经 VCVT.scala 的 mask 门控、ROB 提交写入 fcsr（NewCSR
# Unprivileged：NX/UF/OF/DZ/NV 粘滞或），因此 csrr fflags 可见。
#
# 触发条件：
#   * mstatus.FS = VS = Dirty（否则向量指令非法）；
#   * vsetvli e16,m1 + vfncvt.x.f.w（SEW=16 的窄化浮点->有符号整数转换，
#     源是 2*SEW=32 位的浮点）；
#   * 源值 = -32768.0 或 -32768.25（4 字节 0xc7000000 / 0xc7000040），
#     整数部分恰为 32768、舍入不前移。
#
# 本程序（两版应不同；差异只允许出现在 case 1/2 的 fflags，结果数据必须一致）：
#   case 1: -32768.0  期望 fflags=0x00 结果 0x8000（改前实测 0x10，误报 NV）
#   case 2: -32768.25 期望 fflags=0x01 结果 0x8000（改前实测 0x11，NV|NX）
#   case 3: -32767.0  对照，期望 fflags=0x00 结果 0x8001
#   case 4: -32769.0  正对照（真的越界），期望 fflags=0x10 结果 0x8000
#   case 5: +32768.0  正对照（正端溢出），期望 fflags=0x10 结果 0x7fff
#   case 6: -32768.75 正对照（负端溢出且需舍入），期望 fflags=0x10 结果 0x8000
#
# 判定：六个 case 的 fflags/结果全部符合期望 -> PASS pr3494，
#       否则 BUG pr3494（改前 emu 上 case 1/2 的 fflags=0x10）。
#include "common.inc"

.equ MSTATUS_FS_VS, 0x6600        # mstatus.FS = mstatus.VS = Dirty(3)

.macro FFLAGS reg                 # 读 fflags 的 5 个粘滞位
  csrr \reg, fflags
  andi \reg, \reg, 0x1f
.endm

# CASE id, 数据标签, 期望 fflags, 期望 16 位结果
# 8 个 lane 放同一个值：e32/m2 vl=8 装入 v2:v3，e16/m1 vl=8 窄化到 v1
.macro CASE id, lbl, expff, expres
  la s2, \lbl
  vsetivli x0, 8, e32, m2, ta, ma
  vle32.v v2, (s2)
  vsetivli x0, 8, e16, m1, ta, ma
  csrw fflags, zero
  vfncvt.x.f.w v1, v2
  FFLAGS s6
  la s3, out16
  vse16.v v1, (s3)
  lhu s7, 0(s3)
  # 与期望比对（不匹配则 bad 计数 +1）
  li s9, \expff
  bne s6, s9, 1f
  li s9, \expres
  bne s7, s9, 1f
  j 2f
1:
  addi s8, s8, 1
2:
  # 证据：打印该 case 的 fflags 与结果
  la a0, msg_case
  call puts
  li a0, \id
  call putdec
  la a0, msg_ff
  call puts
  mv a0, s6
  call puthex
  la a0, msg_res
  call puts
  mv a0, s7
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap_default
  csrw mtvec, t0
  # FS/VS = Dirty：向量指令与 fflags CSR 才可访问
  li t0, MSTATUS_FS_VS
  csrs mstatus, t0
  csrr s6, mstatus
  la a0, msg_ms
  call puts
  mv a0, s6
  call puthex

  # 进入时 fflags 应为 0（复位值）
  FFLAGS s6
  la a0, msg_ff0
  call puts
  mv a0, s6
  call puthex

  # 打印一次 vtype/vl，确认 e16/m1（vtype 期望 0xc8，VL=8）
  vsetivli x0, 8, e16, m1, ta, ma
  csrr s6, vtype
  la a0, msg_vt
  call puts
  mv a0, s6
  call puthex
  csrr s7, vl
  la a0, msg_vl
  call puts
  mv a0, s7
  call puthex

  la a0, msg_begin
  call puts

  li s8, 0                        # bad 计数
  CASE 1, val_m32768_0,    0x00, 0x8000
  CASE 2, val_m32768_25,   0x01, 0x8000
  CASE 3, val_m32767_0,    0x00, 0x8001
  CASE 4, val_m32769_0,    0x10, 0x8000
  CASE 5, val_p32768_0,    0x10, 0x7fff
  CASE 6, val_m32768_75,   0x10, 0x8000

  la a0, msg_bad
  call puts
  mv a0, s8
  call putdec

  bnez s8, bad
  la a0, msg_pass
  call puts
  j halt

bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
.balign 32
# 每个 case 8 个相同的 fp32（-32768.0 / -32768.25 / -32767.0 /
# -32769.0 / +32768.0 / -32768.75）
val_m32768_0:
  .word 0xc7000000, 0xc7000000, 0xc7000000, 0xc7000000
  .word 0xc7000000, 0xc7000000, 0xc7000000, 0xc7000000
val_m32768_25:
  .word 0xc7000040, 0xc7000040, 0xc7000040, 0xc7000040
  .word 0xc7000040, 0xc7000040, 0xc7000040, 0xc7000040
val_m32767_0:
  .word 0xc6fffe00, 0xc6fffe00, 0xc6fffe00, 0xc6fffe00
  .word 0xc6fffe00, 0xc6fffe00, 0xc6fffe00, 0xc6fffe00
val_m32769_0:
  .word 0xc7000100, 0xc7000100, 0xc7000100, 0xc7000100
  .word 0xc7000100, 0xc7000100, 0xc7000100, 0xc7000100
val_p32768_0:
  .word 0x47000000, 0x47000000, 0x47000000, 0x47000000
  .word 0x47000000, 0x47000000, 0x47000000, 0x47000000
val_m32768_75:
  .word 0xc70000c0, 0xc70000c0, 0xc70000c0, 0xc70000c0
  .word 0xc70000c0, 0xc70000c0, 0xc70000c0, 0xc70000c0

msg_ms:    .asciz "MSTATUS "
msg_ff0:   .asciz "FFLAGS_IN "
msg_vt:    .asciz "VTYPE "
msg_vl:    .asciz "VL "
msg_begin: .asciz "BEGIN pr3494\n"
msg_case:  .asciz "CASE "
msg_ff:    .asciz " FF "
msg_res:   .asciz " RES "
msg_bad:   .asciz "BADCNT "
msg_pass:  .asciz "PASS pr3494\n"
msg_bug:   .asciz "BUG pr3494\n"

.section .bss
.balign 16
out16: .space 16
