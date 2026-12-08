# PR #3778: ExceptionGen 里 current.isEnqExcp 的清除位置错了。
#           改前只要 currentValid 就每拍无条件清零：
#             when (currentValid) {
#               when (s1_out_valid && !s1_flush) { ...merge... }
#               current.isEnqExcp := false.B          // 无条件、每拍
#             }
#           改后只在 s1_out_valid（写回异常）合并时清零：
#             when (s1_out_valid && !s1_flush) {
#               ...
#               current.isEnqExcp := false.B
#             }
#           isEnqExcp 标记“这条 pending 异常来自取指/入队”（Rob.scala:1152
#           exceptionGen.io.enq(i).bits.isEnqExcp := io.enq.req(i).bits.hasException）。
#           改前它只在 current 建立后的第一拍为 1，真正提交时已变成 0，
#           于是 Rob 的 isPcBkpt（= EX_BP && (isEnqExcp || trigger==None)）
#           对“指令地址触发点”产生的 breakpoint 为 0，tval 被当成访存断点，
#           写成 mem vaddr（取指断点处为 0）而不是断点 pc。
#
#   Rob.scala（改后）
#     io.exception.bits.isPcBkpt := RegEnable(
#       exceptionVec(EX_BP) && (isEnqExcp || trigger === TriggerAction.None), ...)
#
# 程序：M 模式装一个指令地址匹配触发点（mcontrol6 type=6, EXECUTE=1, M=1,
#   ACTION=0 BreakpointExp），并置 mstatus.MIE=1，命中 tag_insn 的取指
#   → breakpoint(cause 3)；
#   handler 检查 mcause=3、mepc=tag_insn、mtval==mepc。
#     buggy (71c0165): mtval = 0（取指断点被当成访存断点）
#     fixed (ec6936cb): mtval = tag_insn 的 pc
#include "common.inc"

.equ TSEL,       0x7a0
.equ TDATA1,     0x7a1
.equ TDATA2,     0x7a2

# mcontrol6: TYPE=6, ACTION=0(BreakpointExp), MATCH=0(EQ),
#            M=1(bit6), EXECUTE=1(bit2)
.equ TDATA1_VAL,  0x6000000000000044

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0

  li t0, 0
  csrw TSEL, t0
  la t0, tag_insn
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
tag_insn:
  addi s0, s0, 1                 # 取指触发点命中，本指令不应完成
  la a0, msg_nofault
  call puts
  j bad

.balign 4
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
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
  la t0, tag_insn
  bne s5, t0, bad                # mepc = 指令地址触发点命中的指令
  bne s6, s5, bad                # 修复后 mtval = 断点 pc
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_pre:     .asciz "PRE pr3778 instruction trigger armed on tag_insn\n"
msg_trap:    .asciz "TRAP cause/mepc/mtval:\n"
msg_nofault: .asciz "NOFAULT pr3778 tag_insn completed without breakpoint\n"
msg_pass:    .asciz "PASS pr3778 fetch breakpoint tval carries the pc (isEnqExcp alive at commit)\n"
msg_bug:     .asciz "BUG pr3778 fetch breakpoint tval lost the pc (isEnqExcp cleared too early)\n"
