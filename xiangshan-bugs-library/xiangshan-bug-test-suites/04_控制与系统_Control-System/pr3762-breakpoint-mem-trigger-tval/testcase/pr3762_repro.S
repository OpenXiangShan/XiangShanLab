# PR #3762: 访存触发点（mcontrol ACTION=BreakpointExp）命中时，
#           {m|s|vs}tval 原来一律填 pc（tvalFillPc = ... || isBpExcp）。
#           修复引入 isFetchBkpt（Rob: isEnqExcp && EX_BP）区分
#           “取指断点”和“访存断点”：
#             tvalFillPc       = ... || isFetchBkpt
#             tvalFillMemVaddr = isMemExcp || isMemBkpt
#           访存触发点抛出的 breakpoint(cause 3) 的 tval 应为触发地址。
#
#   buggy (5abd6e41): mtval = watch_ld 的 pc
#   fixed (fe52823c): mtval = WATCH (被访问的地址)
#
# 程序：M 模式给 WATCH 地址装一个 load 地址匹配触发点
#   tdata1 type=6 mcontrol6, ACTION=0(BreakpointExp), MATCH=0(EQ)、
#   M=1, LOAD=1；tdata2=WATCH；并置 mstatus.MIE=1（M 模式断点需要）。
#   （不写 tcontrol：本 emu 上 0x7a5 未实现，写入会先触发 illegal。）
#   执行一条 lw 命中触发点，handler 检查 mcause=3、mepc=watch_ld、
#   mtval==WATCH -> PASS，否则 BUG。
#include "common.inc"

.equ WATCH,      0x80100000      # 触发地址（也是被 load 的地址）
.equ TSEL,       0x7a0
.equ TDATA1,     0x7a1
.equ TDATA2,     0x7a2

.equ TDATA1_VAL,  0x6000000000000041

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80200000
  la t0, trap_m
  csrw mtvec, t0

  li s0, WATCH
  li t1, 0xdeadbeef
  sd t1, 0(s0)                   # 哨兵数据（触发点尚未打开）

  li t0, 0
  csrw TSEL, t0
  li t0, WATCH
  csrw TDATA2, t0            # 先写 tdata2：memTriggerUpdate 广播有两拍延迟
  li t0, TDATA1_VAL
  csrw TDATA1, t0
  nop
  nop
  nop
  nop
  li t0, 8                   # mstatus.MIE = 1
  csrs mstatus, t0

  la a0, msg_pre
  call puts
  li a1, WATCH
watch_ld:
  lw a2, 0(a1)                   # 命中访存触发点：BreakpointExp
  la a0, msg_nofault
  call puts
  j bad

.balign 4
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval                 # puthex clobbers t0-t6/a0-a1
  la a0, msg_trap
  call puts
  mv a0, s4
  call puthex
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex

  li t0, 3
  bne s4, t0, bad                # breakpoint(cause=3)
  la t0, watch_ld
  bne s5, t0, bad                # mepc = 触发的那条 lw
  li t0, WATCH
  bne s6, t0, bad                # 修复后 mtval = 触发地址
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_pre:     .asciz "PRE pr3762 memory trigger armed on 0x80100000\n"
msg_trap:    .asciz "TRAP cause/mepc/mtval:\n"
msg_nofault: .asciz "NOFAULT pr3762 load passed without breakpoint\n"
msg_pass:    .asciz "PASS pr3762 memory-trigger breakpoint tval is the faulting address\n"
msg_bug:     .asciz "BUG pr3762 memory-trigger breakpoint tval is wrong\n"
