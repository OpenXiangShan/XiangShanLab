# PR #3769: EX_BP 的 {m|s|vs}tval 填 pc 还是访存地址，原来只看
#           isFetchBkpt = isEnqExcp && EX_BP。ebreak 的 EX_BP 在执行级产生
#           （isEnqExcp=0），于是 ebreak 的 tval 既不填 pc 也不填访存地址，
#           最终写 0；修复后 isPcBkpt = EX_BP && (isEnqExcp || trigger==None)，
#           普通 ebreak（trigger=None）tval = pc。
#
#   Rob.scala（改后）
#     io.exception.bits.isPcBkpt := RegEnable(
#       exceptionVec(EX_BP) && (isEnqExcp || trigger === TriggerAction.None), ...)
#   CSR.scala: trap.bits.isFetchBkpt := exception.bits.isPcBkpt
#   TrapEntryMEvent: tvalFillPc = ... || isFetchBkpt
#
# 程序：M 模式执行一条 ebreak，M handler 读 mcause/mepc/mtval。
#   buggy (78f118b0): mcause=3, mepc=ebrk_insn, mtval=0
#   fixed (25742929): mcause=3, mepc=ebrk_insn, mtval=ebrk_insn
# 判定：mtval == mepc 且 mcause==3 -> PASS，否则 BUG。
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0
  la a0, msg_pre
  call puts

ebrk_insn:
  ebreak                        # EX_BP, trigger = None

  # 没进 trap：说明 ebreak 没抛异常
  la a0, msg_nofault
  call puts
  j bad

.balign 4
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval                # puthex clobbers t0-t6/a0-a1 -> 先存 s 寄存器
  la a0, msg_trap
  call puts
  mv a0, s4
  call puthex
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex

  li t0, 3
  bne s4, t0, bad               # 必须是 breakpoint(cause=3)
  la t0, ebrk_insn
  bne s5, t0, bad               # mepc 必须指向 ebreak 本身
  bne s6, s5, bad               # 修复后 mtval 应等于 ebreak 的 pc
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_pre:     .asciz "PRE pr3769 executing ebreak in M mode\n"
msg_trap:    .asciz "TRAP cause/mepc/mtval:\n"
msg_nofault: .asciz "NOFAULT pr3769 ebreak did not raise breakpoint\n"
msg_pass:    .asciz "PASS pr3769 ebreak mtval carries the pc\n"
msg_bug:     .asciz "BUG pr3769 ebreak mtval is not the pc\n"
