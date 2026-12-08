# #3447 MMU, RVH: stage-1 页表遍历不检查 PTE 的 reserved / N / PBMT——
#       保留位非零、PBMT=3（保留编码）、非叶 PTE 带 N/PBMT 的页表项被当合法
#       映射接受，规范要求的 page fault 被漏报
#
# 修复提交 5ec7c9214c4a96bc2a2608cbe74dd6a64d24004f（2024-08-30 17:05:48，
#   "fix(MMU, RVH): add the check of reserverd, n & pbmt of pte (#3447)"）
# 改动：src/main/scala/xiangshan/cache/mmu/MMUBundle.scala，+6/−2
#
#   def isPf(level: UInt) = {
#     val pf = WireInit(false.B)
#     改前（8c57174e）：
#       when (isNext()) {
#         pf := (perm.u || perm.a || perm.d)
#       }.elsewhen (!perm.v || (!perm.r && perm.w)) { pf := true.B }
#        .otherwise { pf := unaligned(level) }
#     改后（5ec7c921）：
#       when (reserved =/= 0.U)          { pf := true.B }     // 新增
#       .elsewhen (pbmt === 3.U)         { pf := true.B }     // 新增
#       .elsewhen (isNext()) {
#         pf := (perm.u || perm.a || perm.d || n =/= 0.U || pbmt =/= 0.U)
#       }.elsewhen (!perm.v || (!perm.r && perm.w)) { pf := true.B }
#        .otherwise { pf := unaligned(level) }
#   }
#
# PTE 位域（Sv39）：63=N | 62:61=PBMT | 60:54=reserved | 53:46=ppn_high |
#   45:10=ppn | 9:8=RSW | 7:0=D A G U X W R V。
#
# 缺陷机理：
#   isPf 是 PTW stage-1 遍历唯一的页错误判据（PageTableWalker.scala:133
#   pageFault = pte.isPf(level)），也决定 PtwCache 是否允许 refill。改前：
#     - reserved 位根本不看：任意保留位置 1 的叶 PTE 照常翻译成功；
#     - pbmt 对叶 PTE 不看（PBMT=3 是保留编码，必须 page fault）；
#     - isNext()（非叶）分支只看 u/a/d，不看 n 与 pbmt：中间层 PTE 带
#       PBMT/N 也会被当合法指针页继续走。
#   改后这三个条件都置 pf。
#
# 本程序（S 模式 satp=Sv39，medeleg=0 全部 trap 回 M）分四段，各用独立
#   冷页（PTE 分处不同 64B 扇区）：
#   A：VA 0x40040000，叶 PTE 带 reserved bit60（0xCF | 1<<60）
#       改后：load page fault（cause 0x0d，stval=VA）；改前：load 成功
#   B：VA 0x40048000，叶 PTE 带 PBMT=3（0xCF | 3<<61）
#       改后：cause 0x0d；改前：load 成功
#   C：VA 0x60000000，中间层（VPN1=0x100）非叶 PTE 带 PBMT=1
#       改后：cause 0x0d；改前：继续走完，load 成功
#   D：VA 0x400c0000，普通叶 PTE 0xCF（对照）——两版都应 load 成功，
#       随后 S 模式 ecall（cause 0x09）回 M 报告。
#
# 期望：
#   改后：A/B/C 都是 cause 0x0d + stval=各自 VA；D 的 trap 是 0x09 -> PASS
#   改前：A/B/C 无 trap（rec 为 0），D 照常 ecall 0x09 -> BUG fails=3

#include "common.inc"

.equ VA_A, 0x40040000        # VPN2=1, VPN1=0, VPN0=0x40 -> L0t[0x40]
.equ VA_B, 0x40048000        # VPN0=0x48
.equ VA_C, 0x60000000        # VPN1=0x100 -> 非叶 PTE 带 PBMT=1
.equ VA_D, 0x400c0000        # VPN0=0xc0，普通叶（对照）

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0
  # PMP 全开
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero
  # satp = Sv39 | root PPN 0x80010
  li t0, 8
  slli t0, t0, 60
  li t1, 0x80010
  or t0, t0, t1
  csrw satp, t0
  sfence.vma zero, zero
  # phase = 0
  la t0, phase
  sd zero, 0(t0)
  call wave_begin
  la a0, s_entry
  call enter_s
  j halt

# ---------------------------------------------------------------------------
# M -> S 入口（a0 = S 模式目标 VA）
# ---------------------------------------------------------------------------
enter_s:
  mv s0, a0
  li t0, (1 << 11)           # mstatus.MPP = S
  csrw mstatus, t0
  la t0, .Lboot_s
  csrw mepc, t0
  mret
.Lboot_s:
  li t0, (1 << 8)            # sstatus.SPP = S
  csrw sstatus, t0
  csrw sepc, s0
  sret

# ---------------------------------------------------------------------------
# S 模式测试序列（VA == PA identity 映射在 0x80000000 页）
# 每个阶段先把 phase 置成本段编号，再发一次 load；成功则自己把 phase +1。
# page fault 时 phase 停在本段编号，M 侧 handler 记完账再接着下一段。
# ---------------------------------------------------------------------------
.balign 64
s_entry:
  li t0, 0
  la t1, phase
  sd t0, 0(t1)
  li t0, VA_A
  ld t1, 0(t0)               # A：reserved bit60
  li t0, 1
  la t1, phase
  sd t0, 0(t1)
s_after_a:
  li t0, VA_B
  ld t1, 0(t0)               # B：pbmt=3
  li t0, 2
  la t1, phase
  sd t0, 0(t1)
s_after_b:
  li t0, VA_C
  ld t1, 0(t0)               # C：非叶 pbmt=1
  li t0, 3
  la t1, phase
  sd t0, 0(t1)
s_after_c:
  li t0, VA_D
  ld t1, 0(t0)               # D：普通叶（两版都不应出错）
  li t0, 4
  la t1, phase
  sd t0, 0(t1)
  ecall                      # cause 0x09 -> 报告

# ---------------------------------------------------------------------------
# M 模式 trap handler
# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  la t0, phase
  ld t1, 0(t0)
  slli t2, t1, 4             # rec[i] 16 字节：cause / stval
  la t3, rec
  add t3, t3, t2
  sd s4, 0(t3)
  sd s6, 8(t3)
  addi t2, t1, 1
  sd t2, 0(t0)
  beqz t1, h_a
  li t2, 1
  beq t1, t2, h_b
  li t2, 2
  beq t1, t2, h_c
  j report

h_a:
  la a0, s_after_a
  call enter_s
  j halt
h_b:
  la a0, s_after_b
  call enter_s
  j halt
h_c:
  la a0, s_after_c
  call enter_s
  j halt

# ---------------------------------------------------------------------------
# 报告 + 判定（M 模式）
# ---------------------------------------------------------------------------
report:
  call wave_end
  la a0, msg_a
  call puts
  la t0, rec
  ld a0, 0(t0)
  call puthex                # A cause
  la a0, msg_a_s
  call puts
  la t0, rec
  ld a0, 8(t0)
  call puthex                # A stval
  la a0, msg_b
  call puts
  la t0, rec
  ld a0, 16(t0)
  call puthex
  la a0, msg_b_s
  call puts
  la t0, rec
  ld a0, 24(t0)
  call puthex
  la a0, msg_c
  call puts
  la t0, rec
  ld a0, 32(t0)
  call puthex
  la a0, msg_c_s
  call puts
  la t0, rec
  ld a0, 40(t0)
  call puthex
  la a0, msg_d
  call puts
  la t0, rec
  ld a0, 64(t0)
  call puthex                # D cause（正常应为 0x09；ecall 时 phase=4）

  # ---- 判定：s2 = 不满足的检查数 ----
  li s2, 0
  la t0, rec
  ld t1, 0(t0)
  li t2, 0x0d
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 8(t0)
  li t2, VA_A
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 16(t0)
  li t2, 0x0d
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 24(t0)
  li t2, VA_B
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 32(t0)
  li t2, 0x0d
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 40(t0)
  li t2, VA_C
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  ld t1, 64(t0)
  li t2, 0x09
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  bnez s2, bad
  la a0, msg_pass
  call puts
  j halt
bad:
  la a0, msg_bug
  call puts
  mv a0, s2
  call putdec
  j halt

.section .rodata
msg_a:   .asciz "A cause="
msg_a_s: .asciz "A stval="
msg_b:   .asciz "B cause="
msg_b_s: .asciz "B stval="
msg_c:   .asciz "C cause="
msg_c_s: .asciz "C stval="
msg_d:   .asciz "D cause="
msg_pass:.asciz "\nPASS pr3447\n"
msg_bug: .asciz "\nBUG pr3447 fails="

.section .data
.balign 64
phase:  .dword 0
.balign 64
rec:    .zero 96

# ---------------------------------------------------------------------------
# 页表（.pt 段固定在 0x80010000）
#   root 0x80010000: [1] -> L1t(VPN2=1)，[2] -> L1c(VPN2=2)
#   L1c  0x80011000: [0] -> L0c
#   L0c  0x80012000: VA 0x80000000-0x801fffff 全 identity 0xCF（代码/数据/页表）
#   L1t  0x80013000: [0] -> L0t；[0x100] = 非叶 PTE，带 PBMT=1 -> L0b
#   L0t  0x80014000: [0x40] = 叶 + reserved bit60 -> PA 0x80020000
#                    [0x48] = 叶 + PBMT=3         -> PA 0x80048000
#                    [0xc0] = 普通叶 0xCF           -> PA 0x800c0000（对照）
#   L0b  0x80015000: [0] = 普通叶 -> PA 0x80060000
# 每个测试 PTE 独占一个 64B 扇区且扇区内其余项全无效（冷页，必走 PTW）
# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
root:                               # 0x80010000
  .set k, 0
  .rept 512
    .if (k == 1)
      .quad ((0x80013 << 10) | 0x1)         # VPN2=1 -> L1t
    .elseif (k == 2)
      .quad ((0x80011 << 10) | 0x1)         # VPN2=2 -> L1c
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
.balign 4096
L1c:                                # 0x80011000
  .set k, 0
  .rept 512
    .if (k == 0)
      .quad ((0x80012 << 10) | 0x1)         # VPN1=0 -> L0c
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
.balign 4096
L0c:                                # 0x80012000：VA 0x800... identity
  .set k, 0
  .rept 512
    .quad (((0x80000 + k) << 10) | 0xCF)
    .set k, k + 1
  .endr
.balign 4096
L1t:                                # 0x80013000
  .set k, 0
  .rept 512
    .if (k == 0)
      .quad ((0x80014 << 10) | 0x1)                 # VPN1=0 -> L0t
    .elseif (k == 0x100)
      .quad ((0x80015 << 10) | (1 << 61) | 0x1)     # 非叶 + PBMT=1 -> L0b
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
.balign 4096
L0t:                                # 0x80014000
  .set k, 0
  .rept 512
    .if (k == 0x40)
      .quad ((0x80020 << 10) | (1 << 60) | 0xCF)    # A: reserved bit60
    .elseif (k == 0x48)
      .quad ((0x80048 << 10) | (3 << 61) | 0xCF)    # B: PBMT=3
    .elseif (k == 0xc0)
      .quad ((0x800c0 << 10) | 0xCF)                # D: 普通叶（对照）
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
.balign 4096
L0b:                                # 0x80015000
  .set k, 0
  .rept 512
    .if (k == 0)
      .quad ((0x80060 << 10) | 0xCF)                # VA 0x60000000 -> PA 0x80060000
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
