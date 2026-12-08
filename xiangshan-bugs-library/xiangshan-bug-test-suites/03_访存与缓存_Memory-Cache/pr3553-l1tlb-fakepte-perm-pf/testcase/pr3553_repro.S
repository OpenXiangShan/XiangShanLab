# pr3553_repro.S -- #3553：L1TLB 对 fake pte 做 stage-1 权限检查，
#                   把 guest page fault 误报成普通 page fault。
#
# 场景：在 M 模式直接执行 hyperinst load（hlv.d）。perm_check 的
# 有效特权级取 Mux(isHyperInst, hstatus.SPVP, mode)，所以只看 SPVP。
#
#   vsatp = Sv39，根表 VS_ROOT 项 VS_ROOT[1]（VA 0x4000_0000 的 VPN[2]=1）
#   hgatp = Sv39x4，G_ROOT[2] = 1GiB 恒等映射 @0x8000_0000，叶 U=0
#
# VS 阶段 walk 要读的第一个 PTE 在 GPA 0x8010_4008，G 阶段用 G_ROOT[2]
# 翻译它。H 扩展规定 G 阶段所有访问都按 U 级检查（G 叶 U 必须为 1），
# 这里 U=0，于是 PTW 在第一个 s2xlate 就报 guest page fault，pte_valid=0，
# 回给 L1TLB 的是 fake_pte（bug 版：V=0、R/W/X/A/D=1、U=0）。
# L1TLB 的 perm_check 用这个 fake_pte 做 stage-1 检查：
#   SPVP=0（模拟 U）：mode==U && !perm.u -> modeCheck 失败 -> 报 stage-1
#                    load page fault（mcause 0xd），hasPf 又压掉了 gpf；
#   SPVP=1（模拟 S）：modeCheck 通过 -> 正确报 load guest page fault（0x15）。
# 修复版把 perm.v 带进 L1TLB，isFakePte 抑制 s1_valid，两种情况都是 0x15。
#
# 期望：bug 版 T0/T1/T4 = 0xd（mtval2=0），T2/T3 = 0x15；
#       fix 版 T0..T4 全 = 0x15。
#include "common.inc"
.option norvc

.equ G_ROOT,  0x80100000
.equ VS_ROOT, 0x80104000
.equ VS_L1,   0x80105000
.equ TLOG,    0x80201000
.equ HSTATUS, 0x600
.equ VSATP,   0x280
.equ HGATP,   0x680
# 本版本 RTL（CSRConst.scala）把 Mtval2 定义在 0x34B、Mtinst 在 0x34A，
# 与本机 binutils 的 mtval2 = 0x34b 一致；bug/fix 两个 emu 相同。
.equ MTVAL2,  0x34b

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
  csrw 0x302, zero          # medeleg = 0：异常直接进 M
  csrw 0x303, zero          # mideleg = 0
  li s11, 0

  # ---- G 阶段根表：G_ROOT[2] = 1GiB 恒等映射 @0x8000_0000 ----
  # 覆盖 VS 页表自身（GPA 0x8010_xxxx）。U=0 是触发点：G 阶段访问
  # 一律按 U 级检查，U 必须为 1，否则 guest page fault。
  li t0, G_ROOT
  li t1, 0x80000
  slli t1, t1, 10           # PPN = 0x80000000 >> 12
  ori  t1, t1, 0xCF         # D|A|X|W|R|V，U=0
  sd t1, 16(t0)             # G_ROOT[2]

  # ---- VS 阶段根表：VS_ROOT[1] -> VS_L1（VA 0x4000_0000 的 VPN[2]=1）----
  li t0, VS_ROOT
  li t1, VS_L1
  srli t1, t1, 12
  slli t1, t1, 10
  ori t1, t1, 0x1           # 非叶，V=1
  sd t1, 8(t0)              # VS_ROOT[1]

  # ---- VS 的 L1：VA 0x4000_0000 的 VPN[1]=512 ----
  # 2MiB 叶 -> GPA 0x1_0000_0000。walk 在读到这张表项之前就已经在
  # 根表项处 G 阶段缺页，此表项只用于说明意图。
  li t0, VS_L1
  li t1, 0x100000
  slli t1, t1, 10           # PPN = 0x1_0000_0000 >> 12
  ori  t1, t1, 0xDF         # D|A|X|W|R|V，U=0
  li t2, 4096
  add t2, t0, t2
  sd t1, 0(t2)              # VS_L1[512]

  # ---- 打开两阶段翻译，清 TLB ----
  li t0, VS_ROOT
  srli t0, t0, 12
  li t1, 8
  slli t1, t1, 60           # Sv39
  or t0, t0, t1
  csrw VSATP, t0
  li t0, G_ROOT
  srli t0, t0, 12
  li t1, 8
  slli t1, t1, 60           # Sv39x4
  or t0, t0, t1
  csrw HGATP, t0
  sfence.vma zero, zero
  .word 0x62000073          # hfence.gvma zero, zero

  # ---- A：SPVP=0（模拟 U）----
  li t0, 0x200              # HU=1，SPVP=0
  csrw HSTATUS, t0
  li a0, 0x40000000
  .insn r 0x73, 0x4, 0x36, s2, a0, x0   # hlv.d s2,(a0)  T0
  li a0, 0x40000000
  .insn r 0x73, 0x4, 0x36, s3, a0, x0   # hlv.d s3,(a0)  T1

  # ---- B：SPVP=1（模拟 S）—— 阴性对照 ----
  li t0, 0x300              # HU=1，SPVP=1
  csrw HSTATUS, t0
  li a0, 0x40000000
  .insn r 0x73, 0x4, 0x36, s4, a0, x0   # hlv.d s4,(a0)  T2
  li a0, 0x40000000
  .insn r 0x73, 0x4, 0x36, s5, a0, x0   # hlv.d s5,(a0)  T3

  # ---- C：回到 SPVP=0 ----
  li t0, 0x200
  csrw HSTATUS, t0
  li a0, 0x40000000
  .insn r 0x73, 0x4, 0x36, s6, a0, x0   # hlv.d s6,(a0)  T4

  # ---- 打印 trap 表并判定 ----
  la a0, msg_n
  call puts
  mv a0, s11
  call putdec
  li s10, 0
  li s9, 1                  # 判定标志：1=全部符合修复后行为
ploop:
  bge s10, s11, pdone
  li t0, 8                  # 表长上限，防异常情况下越界
  bge s10, t0, pdone
  li t0, 24
  mul t0, s10, t0
  li t1, TLOG
  add t1, t1, t0
  ld s5, 0(t1)              # mcause
  ld s6, 8(t1)              # mtval2
  ld s7, 16(t1)             # mepc
  la a0, msg_i
  call puts
  mv a0, s10
  call putdec
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex
  mv a0, s7
  call puthex
  li t0, 0x15
  beq s5, t0, 1f
  li s9, 0
1:
  addi s10, s10, 1
  j ploop
pdone:
  li t0, 5
  beq s11, t0, 2f
  li s9, 0
2:
  la a0, msg_fail
  beqz s9, 3f
  la a0, msg_pass
3:
  call puts
  j halt

# ---------------------------------------------------------------- M trap
.align 2
m_trap:
  csrr t0, mcause
  li t1, TLOG
  li t2, 24
  mul t2, s11, t2
  add t1, t1, t2
  sd t0, 0(t1)              # mcause
  csrr t0, MTVAL2
  sd t0, 8(t1)              # mtval2
  csrr t0, mepc
  sd t0, 16(t1)             # mepc
  addi s11, s11, 1
  addi t0, t0, 4            # hlv.d 是 4 字节指令
  csrw mepc, t0
  mret

.section .rodata
msg_n: .asciz "\nNTRAP "
msg_i: .asciz "T "
msg_pass: .asciz "PASS pr3553\n"
msg_fail: .asciz "FAIL pr3553\n"
