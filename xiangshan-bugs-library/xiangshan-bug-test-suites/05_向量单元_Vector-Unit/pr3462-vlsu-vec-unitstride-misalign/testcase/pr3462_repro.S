# #3462 VLSU / VSplit / LoadUnit / StoreUnit：
#       向量单元步长（unit-stride）访问的地址按“元素宽度”非对齐时，
#       必须触发 load/store address misaligned（cause 4 / 6），
#       mepc = 该向量访存指令 PC、mtval = 非对齐地址。
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3462
# 修复提交：4a84d16090 "fix(VLSU): Vector Unit-Stride instr should trigger
#           misaligned exception (#3462)"（2024-09-02 09:55）
#   VSplit.scala        拆分缓冲按 issueEew 计算 addrAligned，给拆分后的
#                       LSU uop 补上 exceptionVec(store/loadAddrMisaligned)
#   StoreUnit.scala     s0_out 的 storeAddrMisaligned 不再只看本 uop 地址，
#                       而是 OR 上 vecstin 带来的异常位
#   LoadUnit.scala      同上（load 侧）
#   VSegmentUnit.scala  store 侧异常判据由 !isVLoad 改为 isVStore
# 缺陷本质：拆分后的 LSU uop 地址是 32B/16B 对齐的（拆分粒度），
#   Load/StoreUnit 在 s0 用“当前 uop 地址”重算非对齐异常 → 恒为对齐；
#   而 VSplit 又没把按元素宽度算出的异常位放到拆分 uop 上 → 异常彻底丢失。
#
# 触发：mstatus.VS=Dirty → vsetvli e64,m1,vl=4 →
#   (1) vse64.v 到 BASE+4（期望 cause 6）
#   (2) vle64.v 从 BASE+4（期望 cause 4）
# 对照：对齐的 vse64.v/vle64.v 到 CTL（BASE+32 对齐区），回读应为 7。
#
# 改前：两条指令都不触发异常，程序直接落到 "NOFAULT" 分支；
# 改后：两条指令分别以 cause 6 / cause 4 进入 handler，mepc/mtval 正确。
#
# 注意（emu 行为）：进入 trap 时 x8(s0) 会被覆盖，自检量放 s1..s6 或内存。
#include "common.inc"

.equ BASE, 0x80100000           # 向量数据区（64B），触发地址 BASE+4
.equ CTL,  0x80101000           # 对齐对照缓冲区

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0
  li t0, 0x600
  csrs mstatus, t0              # VS = Dirty，否则 vsetvli 触发 illegal
  li s6, 0                      # 失败计数（跨 trap 保留）

  # --- 清零 BASE(64B) ---
  li s4, BASE
  sd zero,  0(s4)
  sd zero,  8(s4)
  sd zero, 16(s4)
  sd zero, 24(s4)
  sd zero, 32(s4)
  sd zero, 40(s4)
  sd zero, 48(s4)
  sd zero, 56(s4)

  # --- 向量准备：e64 x 4 元素，全 7 ---
  li a0, 4
  vsetvli t0, a0, e64, m1, ta, ma
  vmv.v.i v1, 7

  # --- 对照：对齐向量 store + 回读（ctl_res 应为 7） ---
  li a1, CTL
  vse64.v v1, (a1)
  fence
  ld t1, 0(a1)
  la t2, ctl_res
  sd t1, 0(t2)
  li t3, 7
  beq t1, t3, 1f
  addi s6, s6, 1
1:
  la a0, msg_pre
  call puts
  call wave_begin

  # --- 阶段 1：非对齐向量单元步长 store，期望 cause 6 ---
  li t0, 1
  la t1, phase
  sd t0, 0(t1)
  li a1, BASE + 4
p1_st:
  vse64.v v1, (a1)
p1_nofault:                     # 只有“没触发异常”才会顺序落到这里
  la a0, msg_nst
  call puts
  addi s6, s6, 1
p1_resume:                      # handler 校验通过后跳到这里
  j p2

  # --- 阶段 2：非对齐向量单元步长 load，期望 cause 4 ---
p2:
  li t0, 2
  la t1, phase
  sd t0, 0(t1)
  li a1, BASE + 4
p2_ld:
  vle64.v v2, (a1)
p2_nofault:                     # 只有“没触发异常”才会顺序落到这里
  la a0, msg_nld
  call puts
  addi s6, s6, 1
p2_resume:                      # handler 校验通过后跳到这里
  # --- 汇总 ---
fin:
  la t0, ctl_res
  ld s5, 0(t0)
  la a0, msg_sum
  call puts
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex
  call wave_end
  li t0, 7
  bne s5, t0, bad
  bnez s6, bad
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  j halt

# ---------------------------------------------------------------------------
# trap handler：按 phase 校验 cause/mepc/mtval，然后跳到该阶段的 after 标签
# ---------------------------------------------------------------------------
trap_m:
  csrr s1, mcause
  csrr s2, mepc
  csrr s3, mtval
  li t0, CTL + 64
  sd zero, 0(t0)                # 先做一条 cached store，释放 uncache FSM
  la a0, msg_tr
  call puts
  mv a0, s1
  call puthex
  mv a0, s2
  call puthex
  mv a0, s3
  call puthex
  la t0, phase
  ld s4, 0(t0)
  mv a0, s4
  call puthex

  li t0, 1
  beq s4, t0, h1
  li t0, 2
  beq s4, t0, h2
  j bad                         # 其他阶段不该有 trap

h1:                             # 阶段 1：store address misaligned
  li t0, 6
  bne s1, t0, h1b
  li t0, BASE + 4
  bne s3, t0, h1b
  la t0, p1_st
  bne s2, t0, h1b
  j p1_resume
h1b:
  addi s6, s6, 1
  j p1_resume

h2:                             # 阶段 2：load address misaligned
  li t0, 4
  bne s1, t0, h2b
  li t0, BASE + 4
  bne s3, t0, h2b
  la t0, p2_ld
  bne s2, t0, h2b
  j p2_resume
h2b:
  addi s6, s6, 1
  j p2_resume

.section .rodata
msg_pre:  .asciz "PRE pr3462\n"
msg_tr:   .asciz "TRAP cause/mepc/mtval/phase:\n"
msg_nst:  .asciz "NOFAULT vector-store\n"
msg_nld:  .asciz "NOFAULT vector-load\n"
msg_sum:  .asciz "SUM ctl/err:\n"
msg_pass: .asciz "PASS pr3462\n"
msg_bug:  .asciz "BUG pr3462 fails!=0\n"

.section .bss
.balign 8
ctl_res: .zero 8
phase:   .zero 8
