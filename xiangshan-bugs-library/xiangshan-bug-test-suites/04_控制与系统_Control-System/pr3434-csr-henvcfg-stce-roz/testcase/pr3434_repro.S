# #3434 NewCSR: menvcfg.STCE=0 时 henvcfg.STCE 没有按“只读零”屏蔽
#
# 修复提交 8dd837d83ad8bbf105093aabde7a0073fa694dfe（2024-09-02 11:48，
# "NewCSR: when STCE in menvcfg is zero, STCE in henvcfg is read-only zero"，
# PR #3434）
# 改动：src/main/scala/xiangshan/backend/fu/NewCSR/HypervisorLevel.scala，+1/−1
#
#   改前：
#     when (!menvcfg.STCE.asBool && !privState.isModeM && accessStimecmp) {
#       regOut.STCE := 0.U
#     }
#   改后：
#     when (!menvcfg.STCE.asBool) {
#       regOut.STCE := 0.U
#     }
#
# 其中 accessStimecmp 只在“当前 CSR 访问的地址是 stimecmp/vstimecmp”时为真
# （NewCSR.scala：m.accessStimecmp := (ren || wen) &&
#   (addr === stimecmp || addr === vstimecmp)）。也就是说改前只有“非 M 模式
# 访问 stimecmp”这一条窄路径会把 henvcfg 读出数据里的 STCE 清 0；普通地
# 读写 henvcfg 本身（addr=0x60a）时 accessStimecmp=0，屏蔽不生效，读到的是
# henvcfg 寄存器里真实存的值。
#
# 本 RTL 打开 EXT_SSTC（CSRConfig.EXT_SSTC = true），所以
#   MenvCfg.STCE / HEnvCfg.STCE 都是 RW、复位值 1（MachineLevel.scala /
#   HypervisorLevel.scala 里 setRW().withReset(1.U)）。
# 规范要求：menvcfg.STCE=0 时 henvcfg.STCE 是只读零（读必须得 0，写不生效）。
# 改前从 M/S 模式普通读 henvcfg 会得到 1；先写 1 再读也得到 1（写“生效”）。
# 改后只要 menvcfg.STCE=0，任何模式下读 henvcfg.STCE 都是 0。
#
# 程序（M 模式启动，两个 S 模式阶段）：
#   阶段 A（menvcfg.STCE=1，复位值）：
#     s0  = S 模式读 henvcfg           期望 bit63=1（对照：读通路本身正常）
#   回 M：清 menvcfg.STCE（bit63=0）
#     s8  = M 模式读 menvcfg           期望 bit63=0（确认清成功）
#     s11 = M 模式读 henvcfg           期望 bit63=0（改前这里会读到 1）
#   阶段 B（menvcfg.STCE=0）：
#     s1  = S 模式读 henvcfg           期望 bit63=0
#     s6  = S 模式写 henvcfg.STCE=0 后读回  期望 0（先把寄存器清 0 的对照）
#     s3  = S 模式再写 henvcfg.STCE=1 后读回 期望 bit63=0（写应不生效；
#           改前这里读到 1，证明写确实进了寄存器，而不是残留复位值）
#     s4  = stimecmp 访问是否被拒      期望 0（被拒，mcause=2，s5 记录）
# 全部符合规范时打印 PASS，否则打印 BUG。
#
# 说明：stimecmp 访问本身由 menvcfg.STCE 控制（CSRPermitModule 的
# rwStimecmp_EX_II），与 henvcfg.STCE 寄存器值无关，两版都应触发非法指令；
# 本程序把这条也测了，用于说明“henvcfg.STCE 可写”并不会真的放开 stimecmp。

#include "common.inc"

.equ CSR_MENVCFG,  0x30a
.equ CSR_HENVCFG,  0x60a
.equ CSR_STIMECMP, 0x14d

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero

  # ---- 阶段 A：menvcfg.STCE 保持复位值 1 ----
  csrr s7, menvcfg              # 期望 bit63=1
  li s10, 0                     # 0 = 阶段 A 的 ecall
  li t0, (1 << 11)              # mstatus.MPP = S
  csrw mstatus, t0
  la t0, s_phaseA
  csrw mepc, t0
  mret

s_phaseA:
  csrr s0, henvcfg              # 对照：menvcfg.STCE=1 时读得到 STCE=1
s_ecallA:
  ecall
  j bad                         # ecall 不会返回

m_afterA:
  # ---- 清 menvcfg.STCE ----
  li t0, 0x7fffffffffffffff
  csrr t1, menvcfg
  and t1, t1, t0
  csrw menvcfg, t1
  csrr s8, menvcfg              # 期望 bit63=0
  csrr s11, henvcfg             # M 模式普通读：期望 bit63=0（改前为 1）

  # ---- 阶段 B：menvcfg.STCE=0 ----
  li s10, 1                     # 1 = 阶段 B 的 ecall
  li t0, (1 << 11)
  csrw mstatus, t0
  la t0, s_phaseB
  csrw mepc, t0
  mret

s_phaseB:
  csrr s1, henvcfg              # S 模式普通读：期望 bit63=0
  csrw henvcfg, zero            # 先写 0，把寄存器里的 STCE 清掉
  csrr s6, henvcfg              # 写 0 后读：期望 0（写 0 的对照）
  li t0, 0x8000000000000000
  csrw henvcfg, t0              # 再写 STCE=1，应当不生效
  csrr s3, henvcfg              # 期望 bit63=0（若读到 1 说明写真的生效了）
  la s9, s_stimecmp
  li s4, 0
s_stimecmp:
  csrr t0, CSR_STIMECMP         # 期望 EX_II（mcause=2）
  li s4, 1                      # 若没陷入才会执行到这里
s_resume:
  ecall
  j bad

s_back:
  la a0, l_mcfg0
  call puts
  mv a0, s7
  call puthex
  la a0, l_henvA
  call puts
  mv a0, s0
  call puthex
  la a0, l_mcfg1
  call puts
  mv a0, s8
  call puthex
  la a0, l_henvM
  call puts
  mv a0, s11
  call puthex
  la a0, l_henvS
  call puts
  mv a0, s1
  call puthex
  la a0, l_henvW
  call puts
  mv a0, s3
  call puthex
  la a0, l_trap
  call puts
  mv a0, s4
  call puthex
  la a0, l_cause
  call puts
  mv a0, s5
  call puthex
  la a0, l_henvZ
  call puts
  mv a0, s6
  call puthex

  # ---- 判定（按规范值）----
  li t0, 0x8000000000000000
  and t1, s7, t0
  bne t1, t0, bug               # menvcfg.STCE 复位应为 1
  and t1, s0, t0
  bne t1, t0, bug               # 对照：阶段 A 读得到 1
  and t1, s8, t0
  bnez t1, bug                  # menvcfg.STCE 已清 0
  and t1, s11, t0
  bnez t1, bug                  # M 读 henvcfg 应为 0
  and t1, s1, t0
  bnez t1, bug                  # S 读 henvcfg 应为 0
  and t1, s3, t0
  bnez t1, bug                  # S 写 1 后读仍应为 0
  bnez s4, bug                  # stimecmp 必须被拒
  li t0, 2
  bne s5, t0, bug               # 拒绝原因应为非法指令
  bnez s6, bug                  # 写 0 后读应为 0
  la a0, msg_pass
  call puts
  j halt

bug:
  la a0, msg_bug
  call puts
  j halt

# 陷阱入口（M 模式）：
#   mcause=2 且 mepc==s_stimecmp -> stimecmp 被拒，记录后回到 s_resume
#   mcause=9（ecall）-> 按 s10 分辨阶段 A/B
#   其它 -> 直接打印 BUG
.balign 64
trap_m:
  csrr t0, mcause
  li t1, 9
  beq t0, t1, trap_ecall
  li t1, 2
  bne t0, t1, bad
  csrr t1, mepc
  beq t1, s9, trap_stimecmp
  j bad

trap_stimecmp:
  mv s5, t0                     # s5 = mcause = 2
  la t0, s_resume
  csrw mepc, t0
  li t0, (1 << 11)              # 回 S 模式
  csrw mstatus, t0
  mret

trap_ecall:
  beqz s10, trap_to_A
  la t0, s_back                 # 阶段 B 的 ecall
  j trap_to_M
trap_to_A:
  la t0, m_afterA               # 阶段 A 的 ecall
trap_to_M:
  csrw mepc, t0
  li t0, (3 << 11)              # 回 M 模式（MPP=M）
  csrw mstatus, t0
  mret

bad:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
l_mcfg0: .asciz "menvcfg(rst)  = "
l_henvA: .asciz "henvcfg(S,A)  = "
l_mcfg1: .asciz "menvcfg(clr)  = "
l_henvM: .asciz "henvcfg(M,0)  = "
l_henvS: .asciz "henvcfg(S,0)  = "
l_henvW: .asciz "henvcfg(S,w1) = "
l_trap:  .asciz "stimecmp trap = "
l_cause: .asciz "trap mcause   = "
l_henvZ: .asciz "henvcfg(S,w0) = "
msg_pass: .asciz "\nPASS pr3434\n"
msg_bug:  .asciz "\nBUG pr3434\n"
