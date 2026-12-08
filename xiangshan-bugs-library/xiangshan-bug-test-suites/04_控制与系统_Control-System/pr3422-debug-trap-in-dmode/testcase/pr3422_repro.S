# #3422 DebugModule: 在 debug mode 中发生的 trap 不应改写 M 态 trap CSR
#       （mepc / mcause / mtval）
#
# 修复提交 3f525d7294d74eaf345df1f1ea0d9b3cb4a264d8（2024-08-26 17:35，
# "DebugModule: fix bug, trap don't take place in dmode. (#3422)"）
# 改动文件：src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala（+3/−3）
#   trapEntryMEvent.valid := hasTrap && entryPrivState.isModeM && !entryDebugMode
#   -                        -> && !debugMode
#   （HSEvent / VSEvent 同样加 !debugMode）
#   entryDebugMode = “本条 trap 进入 debug mode”；已经在 debug mode 里时它为
#   false、debugMode 为 true，改前 M 态 trap 入口被错误触发，把 mepc/mcause/
#   mtval 覆盖成 debug ROM 里的 trap 现场。
#
# 本程序不是自己去触发 trap，而是配合主机侧 JTAG/DMI 客户端使用：
#   1) 程序启动后打印 "PR3422 ready done=<初值>"（DRAM 上电为 0，结果区在
#      镜像之外、没有任何代码去写它），随后在 poll 循环里等 +0x18 的 done；
#   2) 主机通过 DTM/DMI 写 dmcontrol.haltreq 让 hart 停在循环里，然后往
#      DM program buffer 写入若干小程序并执行（postexec），依次：
#        P0: 把结果区地址写进 mscratch
#        PA: csrw mepc/mcause/mtval 写入哨兵值，最后 ebreak
#        PB: 把 mepc/mcause/mtval 存到结果区 +0x40/+0x48/+0x50
#        PC: ecall（在 debug mode 中产生 cause=11 的 exception）
#        PD: 再把 mepc/mcause/mtval 存到结果区 +0/+8/+16
#        PE: 结果区 +0x18 写 1（done）
#      ebreak / ecall 都在 debug mode 中执行：ebreak 走 DebugEntry，ecall 走
#      DebugException，二者都结束 program buffer；
#   3) 主机 resume，程序看到 done 后打印两次抓拍值：
#        改前（bug）：PB 抓到 ebreak 现场（mcause=3），PD 抓到 ecall 现场
#                     （mcause=0xb，mepc=program buffer 地址），哨兵值被覆盖；
#        改后（fix）：两次抓拍都等于哨兵值，打印 PASS。
#
# 结果区（0x80080000）布局：
#   +0x00 mepc     +0x08 mcause  +0x10 mtval   +0x18 done
#   +0x40 mepc     +0x48 mcause  +0x50 mtval   （ebreak 之后的那次抓拍）
# 哨兵值：mepc=0x10123450  mcause=0x2B  mtval=0x0AFEB123（与 debug ROM
# 地址、真实异常 cause 都不重合，便于辨认）。

.equ RESULT_BASE, 0x80080000

.section .text
.globl _start

_start:
  li     sp, 0x80100000
  la     t0, mtrap_tramp
  csrw   mtvec, t0

  # 只打印，不写结果区：结果区完全由 debugger 的 program buffer 写入，
  # 这样无论 hart 被停在启动的哪一步，程序与 debugger 都不会互相覆盖。
  la     a0, msg_ready
  call   puts            # puts 会改 t0-t6/a0-a1
  li     t0, RESULT_BASE
  ld     a0, 24(t0)
  call   puthex

poll:
  li     t0, RESULT_BASE
  lw     t1, 24(t0)
  beqz   t1, poll

  # 第二阶段：ecall（debug mode）之后的抓拍
  ld     s0, 0(t0)
  ld     s1, 8(t0)
  ld     s2, 16(t0)
  # 第一阶段：ebreak（debug mode）之后的抓拍
  ld     s3, 0x40(t0)
  ld     s4, 0x48(t0)
  ld     s5, 0x50(t0)

  la     a0, msg_p1
  call   puts
  mv     a0, s3
  call   puthex
  la     a0, msg_mcause
  call   puts
  mv     a0, s4
  call   puthex
  la     a0, msg_mtval
  call   puts
  mv     a0, s5
  call   puthex

  la     a0, msg_p2
  call   puts
  mv     a0, s0
  call   puthex
  la     a0, msg_mcause
  call   puts
  mv     a0, s1
  call   puthex
  la     a0, msg_mtval
  call   puts
  mv     a0, s2
  call   puthex

  # 判定：debug mode 中的 ecall 不得改写 mepc/mcause/mtval
  li     t1, 0x10123450
  bne    s0, t1, fail
  li     t1, 0x2B
  bne    s1, t1, fail
  li     t1, 0x0AFEB123
  bne    s2, t1, fail

  la     a0, msg_pass
  call   puts
  j      halt

fail:
  la     a0, msg_bug
  call   puts
  j      halt

# mtvec 必须是 4 字节对齐的地址（common.inc 里的 m_trap_default 只有 2 字节
# 对齐），所以先跳到对齐的 trampoline 再进默认 handler。
.balign 4
mtrap_tramp:
  j      m_trap_default

# puts/puthex/m_trap_default/halt 等辅助例程放在入口之后，保证 _start 位于
# 0x80000000（仿真器从 0x80000000 开始取指，不读 ELF 入口）。
#include "common.inc"

.section .rodata
msg_ready:  .asciz "PR3422 ready done="
msg_p1:     .asciz "phase1(ebreak) mepc="
msg_p2:     .asciz "phase2(ecall)  mepc="
msg_mcause: .asciz " mcause="
msg_mtval:  .asciz " mtval="
msg_pass:   .asciz "PASS pr3422\n"
msg_bug:    .asciz "BUG pr3422\n"
