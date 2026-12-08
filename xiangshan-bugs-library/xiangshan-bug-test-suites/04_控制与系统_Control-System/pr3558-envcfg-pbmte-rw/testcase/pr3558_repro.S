# pr3558_repro.S -- #3558：menvcfg/henvcfg 的 PBMTE（Svpbmt 使能）被硬连成
#                   只读 1，而且复位值应为 0。
#
# 背景：Svpbmt 规定 menvcfg.PBMTE（bit62）和 henvcfg.PBMTE 是 RW 字段，
# 复位值 0；只有 PBMTE=1 时 PTE 里的 PBMT 位才生效，PBMTE=0 时带 PBMT 的
# 叶子 PTE 必须报页错误（MMUBundle.isPf：!pbmte && pbmt =/= 0 -> pf）。
# 本版本（fix 39db506b 之前）在两个类里把字段覆盖成
#   this.PBMTE.setRO().withReset(1.U)   // "Always enable PBMT"
# 于是：
#   1) 复位后 menvcfg/henvcfg 的 bit62 读到 1（应为 0）；
#   2) 对 bit62 的写被忽略（应为 RW）。
# 另外 henvcfg 模块里还有一条门控：
#   when (!menvcfg.PBMTE) { regOut.PBMTE := 0.U }
# 即 menvcfg.PBMTE=0 时 henvcfg.PBMTE 被强制 0。bug 版 menvcfg.PBMTE 恒 1，
# 这条门控永远不生效。
#
# 本程序（M 模式，只读写 CSR）：
#   A：复位后读 menvcfg/henvcfg           -> 期望 bit62 = 0
#   B：menvcfg 写 bit62=1 再写 0          -> 期望读回 1 / 0（RW）
#   C：menvcfg.PBMTE=1 时 henvcfg 写 0/1/0 -> 期望读回 0 / 1 / 0（RW）
#   D：再清 menvcfg                       -> 期望 henvcfg.PBMTE 被门控成 0
# bug 版 PBMTE 恒 1，A、B(第二次)、C(第 1、3 次)、D 全部不符。
#include "common.inc"
.option norvc

.equ MENVCFG, 0x30a
.equ HENVCFG, 0x60a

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
  csrw 0x303, zero          # mideleg = 0
  csrw 0x300, zero          # mstatus.MIE = 0
  li s0, 1                  # 判定标志：1 = 与修复版行为一致

  # ---- A：复位值 ----
  csrr s2, MENVCFG
  la a0, msg_m0
  call puts
  mv a0, s2
  call puthex
  csrr s3, HENVCFG
  la a0, msg_h0
  call puts
  mv a0, s3
  call puthex
  srli t0, s2, 62
  andi t0, t0, 1
  bnez t0, 1f               # menvcfg.PBMTE 复位应为 0
  srli t0, s3, 62
  andi t0, t0, 1
  beqz t0, 2f               # henvcfg.PBMTE 复位应为 0
1:
  li s0, 0
2:

  # ---- B：menvcfg.PBMTE 写 1 再写 0 ----
  li t0, 0x4000000000000000
  csrw MENVCFG, t0
  csrr s4, MENVCFG
  la a0, msg_m1
  call puts
  mv a0, s4
  call puthex
  csrw MENVCFG, zero
  csrr s5, MENVCFG
  la a0, msg_m2
  call puts
  mv a0, s5
  call puthex
  srli t0, s4, 62
  andi t0, t0, 1
  beqz t0, 3f               # 写 1 后应读到 1
  srli t0, s5, 62
  andi t0, t0, 1
  beqz t0, 4f               # 写 0 后应读到 0
3:
  li s0, 0
4:

  # ---- C：henvcfg.PBMTE 写 0 / 1 / 0（先让 menvcfg.PBMTE=1 解除门控）----
  li t0, 0x4000000000000000
  csrw MENVCFG, t0
  csrw HENVCFG, zero
  csrr s6, HENVCFG
  la a0, msg_h1
  call puts
  mv a0, s6
  call puthex
  li t0, 0x4000000000000000
  csrw HENVCFG, t0
  csrr s7, HENVCFG
  la a0, msg_h2
  call puts
  mv a0, s7
  call puthex
  csrw HENVCFG, zero
  csrr s8, HENVCFG
  la a0, msg_h3
  call puts
  mv a0, s8
  call puthex
  srli t0, s6, 62
  andi t0, t0, 1
  bnez t0, 5f               # 写 0 后应读到 0
  srli t0, s7, 62
  andi t0, t0, 1
  beqz t0, 5f               # 写 1 后应读到 1
  srli t0, s8, 62
  andi t0, t0, 1
  beqz t0, 6f               # 再写 0 后应读到 0
5:
  li s0, 0
6:

  # ---- D：清 menvcfg，henvcfg.PBMTE 应被门控成 0 ----
  li t0, 0x4000000000000000
  csrw HENVCFG, t0          # 先让 henvcfg.PBMTE=1
  csrw MENVCFG, zero        # 再清 menvcfg.PBMTE
  csrr s9, HENVCFG
  la a0, msg_h4
  call puts
  mv a0, s9
  call puthex
  srli t0, s9, 62
  andi t0, t0, 1
  beqz t0, 7f
  li s0, 0
7:

  la a0, msg_fail
  beqz s0, 8f
  la a0, msg_pass
8:
  call puts
  j halt

.align 2
m_trap:
  la a0, msg_trap
  call puts
  csrr t0, mcause
  mv a0, t0
  call puthex
  j halt

.section .rodata
msg_m0:   .asciz "menvcfg0 "
msg_h0:   .asciz "henvcfg0 "
msg_m1:   .asciz "menvcfg1 "
msg_m2:   .asciz "menvcfg2 "
msg_h1:   .asciz "henvcfg1 "
msg_h2:   .asciz "henvcfg2 "
msg_h3:   .asciz "henvcfg3 "
msg_h4:   .asciz "henvcfg4 "
msg_trap: .asciz "TRAP     "
msg_pass: .asciz "PASS pr3558\n"
msg_fail: .asciz "FAIL pr3558\n"
