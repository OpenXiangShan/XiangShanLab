# pr3570_repro.S -- #3570：Zcmop 的 c.mop.n（编码为 c.lui xn, 0，n 为 1..15 的奇数）
#                   被前端 RVC 解码器误判为非法指令。
#
# 背景（rocket-chip src/main/scala/rocket/RVC.scala，XiangShan 前端 PreDecode.scala
# 的 RVCExpander 直接例化它）：
#   改前 q1_ill（funct3=011 即 c.lui 项）：
#     def immz = !(x(12) | x(6, 2).orR)
#     Seq(false.B, rd0, false.B, immz, arith_res, false.B, false.B, false.B)
#   即 c.lui 只要 imm==0 就判非法，没有排除 Zcmop 的 c.mop.n。
#   改后：
#     def mop = !x(11) && x(7)        // rd ∈ {x1,x3,x5,x7,x9,x11,x13,x15}
#     def lui_res = immz && !mop
#     Seq(false.B, rd0, false.B, lui_res, arith_res, false.B, false.B, false.B)
#   c.mop.n 的规范编码（NEMU encoding.h）：0x6081(1) 0x6181(3) 0x6281(5)
#   0x6381(7) 0x6481(9) 0x6581(11) 0x6681(13) 0x6781(15)，正是 c.lui 且
#   imm=0、rd=奇数 ≤15。改前这些编码触发 ill，IFU 把未展开的 16 位原始指令
#   送进后端，后端按 32 位解码得到保留 opcode 0x01 → 非法指令异常（cause 2）。
#   改后前端把 c.mop.n 展开成 nop（andi x0,x0,0），按 HINT 正常退休。
#
# 本程序：
#   - 控制组：c.lui x16, 0（0x6401）在改前/改后都必须非法 → 陷入 cause 2，
#     处理器确认后 mret 继续（证明修复只放行 c.mop.n，没有把所有 c.lui imm=0
#     都放行）；
#   - 触发组：连续 8 条 c.mop.1/3/5/7/9/11/13/15，目的寄存器先填入已知值。
#     改前在第 1 条就陷入 cause 2（打印 BUG），改后全部当 HINT 执行、寄存器
#     不变（打印 PASS）。
#include "common.inc"
.option rvc

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80300000
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x1F
  csrw pmpcfg0, t0

  li s10, 0                  # 0 = 控制组；1 = c.mop 序列
  la a0, msg_start
  call puts

  # ---- 控制组：c.lui x16, 0（imm=0、rd=x16，mop=0，两版都必须非法）
ctrl_insn:
  .2byte 0x6401
ctrl_after:
  la a0, msg_ctrl_ok
  call puts

  # ---- c.mop.n 的目的寄存器先填已知值（这些就是 8 个 rd）
  li ra, 0x1111              # x1  c.mop.1
  li gp, 0x3333              # x3  c.mop.3
  li t0, 0x5555              # x5  c.mop.5
  li t2, 0x7777              # x7  c.mop.7
  li s1, 0x9999              # x9  c.mop.9
  li a1, 0xBBBB              # x11 c.mop.11
  li a3, 0xDDDD              # x13 c.mop.13
  li a5, 0xFFFF              # x15 c.mop.15

  # ---- 触发组：Zcmop 全部 8 个指令（HINT，不得改变架构状态）
mop_start:
  .2byte 0x6081              # c.mop.1   = c.lui x1, 0
  .2byte 0x6181              # c.mop.3   = c.lui x3, 0
  .2byte 0x6281              # c.mop.5   = c.lui x5, 0
  .2byte 0x6381              # c.mop.7   = c.lui x7, 0
  .2byte 0x6481              # c.mop.9   = c.lui x9, 0
  .2byte 0x6581              # c.mop.11  = c.lui x11, 0
  .2byte 0x6681              # c.mop.13  = c.lui x13, 0
  .2byte 0x6781              # c.mop.15  = c.lui x15, 0
mop_end:
  # ---- 全部当 HINT 执行后，8 个目的寄存器必须保持原值
  li t1, 0x1111
  bne ra, t1, reg_fail
  li t1, 0x3333
  bne gp, t1, reg_fail
  li t1, 0x5555
  bne t0, t1, reg_fail
  li t1, 0x7777
  bne t2, t1, reg_fail
  li t1, 0x9999
  bne s1, t1, reg_fail
  li t1, 0xBBBB
  bne a1, t1, reg_fail
  li t1, 0xDDDD
  bne a3, t1, reg_fail
  li t1, 0xFFFF
  bne a5, t1, reg_fail

  la a0, msg_pass
  call puts
  j halt

reg_fail:
  la a0, msg_regfail
  call puts
  j halt

# ---------------------------------------------------------------- trap
m_trap:
  csrr t0, mcause
  csrr t1, mepc
  bnez s10, bad              # c.mop 阶段仍陷入 -> 缺陷
  li t2, 2                   # 控制组必须是非法指令
  bne t0, t2, bad
  la t2, ctrl_insn
  bne t1, t2, bad
  la t2, ctrl_after
  csrw mepc, t2
  li s10, 1
  mret
bad:
  la a0, msg_bug
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt

.section .rodata
msg_start:   .asciz "START pr3570\n"
msg_ctrl_ok: .asciz "CTRL_ILLEGAL_OK\n"
msg_pass:    .asciz "PASS pr3570 (c.mop.n legal, hints leave state unchanged)\n"
msg_bug:     .asciz "BUG pr3570 (c.mop.n raised illegal instruction)\n"
msg_regfail: .asciz "FAIL pr3570 (c.mop.n changed architectural state)\n"
