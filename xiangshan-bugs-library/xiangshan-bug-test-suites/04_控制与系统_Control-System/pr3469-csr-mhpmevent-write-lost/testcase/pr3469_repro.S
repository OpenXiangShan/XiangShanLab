# #3469 NewCSR / perfEvents：软件写 mhpmevent* 被后面的无条件
#       “溢出位更新”赋值覆盖，写入永久丢失
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3469
# 修复提交：87300f3d64 "fix(csr): fix wen perfEvents to wen mhpmevents
#           csr (#3469)"（2024-09-03 09:39）
#   MachineLevel.scala  mhpmevent CSRModule 去掉 MhpmeventBundle，
#                       改用默认 OneFieldBundle（读回不再只保留 bit 63..58）
#   NewCSR.scala        删掉独立的 when(mhpmevents(i).w.wen){perfEvents:=wdata}
#                       块，把写合并进唯一一处赋值：
#                       perfEvents(i) := Mux(wen, wdata,
#                           (OF || 计数器溢出) ## perfEvents(i).tail(1))
#
# 缺陷本质：原代码里 mhpmevent 的写路径是
#   when(mhpmevents(i).w.wen) { perfEvents(i) := wdata }      // 先
#   perfEvents(i) := (head || of) ## perfEvents(i).tail(1)    // 后，无条件
# Chisel 后写覆盖先写 → 软件写入永远不生效，回读永远是旧值。
# （清单里的“写出与计数器溢出同拍”只是这个覆盖的一种特例；实测是每拍都覆盖。）
#
# 触发：csrw mhpmevent3/mhpmevent4 写入带特征的值，随即 csrr 回读。
#   选值只置 bit 63..58（mhpmevent 的 6 个合法位），这样 bug 版“读回被
#   掩到 bit 63..58”的副作用不参与判定，判据只落在“写是否生效”上。
#
# 改前：两次回读都是 0，程序打印 BUG；
# 改后：回读到写入值，程序打印 PASS。
#include "common.inc"

.equ MHPMEVENT3,  0x323
.equ MHPMEVENT4,  0x324
.equ MHPMEVENT11, 0x32b

# 只使用 bit 63..58（OF/MINH/SINH/UINH/VSINH/VUINH），低 58 位为 0。
# 同时把 MINH/UINH/VSINH 置 1，使 M 模式下计数被抑制，避免计数溢出干扰。
.equ V3, 0x5a00000000000000
.equ V4, 0x5000000000000000

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0

  csrr s1, MHPMEVENT3           # 初始值：perfEvents(0) 复位为 0
  li t0, V3
  csrw MHPMEVENT3, t0           # 软件写 mhpmevent3
  csrr s2, MHPMEVENT3           # 立即回读
  li t0, V4
  csrw MHPMEVENT4, t0           # 软件写 mhpmevent4
  csrr s3, MHPMEVENT4           # 立即回读
  nop
  nop
  nop
  nop
  nop
  nop
  nop
  nop
  csrr s4, MHPMEVENT3           # 隔几条指令后再读一次，确认稳定
  csrr s5, MHPMEVENT11          # 诊断：初始非零的 perfEvents(8) 回读

  la a0, msg_pre
  call puts
  mv a0, s1
  call puthex
  mv a0, s2
  call puthex
  mv a0, s3
  call puthex
  mv a0, s4
  call puthex
  mv a0, s5
  call puthex

  bnez s1, bad                  # 初始值必须为 0
  li t0, V3
  bne s2, t0, bad               # 写后回读必须等于写入值
  li t0, V4
  bne s3, t0, bad
  li t0, V3
  bne s4, t0, bad               # 再读仍然保持
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

trap_m:                         # 不该进入；进入即打印并判 BUG
  csrr s7, mcause
  csrr s8, mepc
  la a0, msg_tr
  call puts
  mv a0, s7
  call puthex
  mv a0, s8
  call puthex
  j bad

.section .rodata
msg_pre:  .asciz "PRE pr3469 init/rd3/rd4/rd3b/m11:\n"
msg_tr:   .asciz "UNEXPECTED TRAP cause/mepc:\n"
msg_pass: .asciz "PASS pr3469\n"
msg_bug:  .asciz "BUG pr3469 mhpmevent write lost\n"

.section .bss
.balign 8
