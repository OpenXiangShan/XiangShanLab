# #3524 MMU/RVH: PTE 的 V=0 但 PPN 高位非零时，isAf()/isStage1Gpf() 不看 V 位，
#       把规范要求的 page fault 误报成 access fault（VS 阶段则是 guest page fault）。
#
# 修复提交 0709d54acf9b3f6881b09b7a3062d7adaa991fa0（2024-09-10 11:18:47，
#   "fix(MMU, RVH): fix the bug that wrong trap when high bits is nonzero and
#    pte.v is invalid (#3524)"）
# 改动：src/main/scala/xiangshan/cache/mmu/MMUBundle.scala，+2/-2
#
#   def isAf(): Bool = {
# -   !(ppn_high === 0.U)
# +   !(ppn_high === 0.U) && perm.v
#   }
#   def isStage1Gpf(mode: UInt) = {
# -   !(Mux(mode===Sv39, sv39_high, Mux(mode===Sv48, sv48_high, 0.U)) === 0.U)
# +   ... && perm.v
#   }
#
# PTE 位域（Sv39）：63=N | 62:61=PBMT | 60:54=reserved | 53:46=ppn_high |
#   45:10=ppn | 9:8=RSW | 7:0=D A G U X W R V。
# 参数（MMUConst.scala）：PAddrBits=48 -> ppnLen=36，ptePPNLen=44，
#   ppnHignLen=8（PPN[43:36]），GPAddrBitsSv39x4=41 -> Sv39 GPF 阈值 PPN>=2^29。
#
# 缺陷机理（S 模式 satp=Sv39，无两阶段翻译）：
#   PageTableWalker.scala:143
#     ppn_af   = ... pte.isAf() ...
#     find_pte = pte.isLeaf() || ppn_af || pageFault
#     pageFault = pte.isPf(level)          // V=0 时恒为真
#   PageTableWalker.scala:199
#     ptw_resp.apply(pf = pageFault && !accessFault && !ppn_af,
#                    af = accessFault || ppn_af, ...)
#   改前：V=0 的 PTE 只要 PPN[43:36]!=0，ppn_af=1 -> 返回 af=1, pf=0
#         -> TLB perm.af -> scause = 5（load access fault）
#   改后：isAf() 带 &&perm.v -> ppn_af=0 -> 返回 pf=1, af=0
#         -> scause = 0x0d（load page fault，符合规范：V=0 只看 V 位）
#   两者都在同一级停止走表，只有异常类型不同。
#
# 本程序（M 引导，S 模式执行，medeleg=0 全部 trap 回 M 记录）：
#   A：VA 0xC0000000，根表（level-2）PTE = 1<<46（V=0，ppn_high=1）
#       改后：cause 0x0d，stval=VA_A；改前：cause 0x05
#   B：VA 0x40000000，根表非叶 -> L1_B，L1_B[0] = 1<<46（level-1 上的 V=0 PTE）
#       改后：cause 0x0d，stval=VA_B；改前：cause 0x05
#   C：对照，从 identity 映射的 0x80002000 读 magic（两版都必须成功）
#   E：S 模式 ecall（cause 0x09）——把结果带回 M 模式报告
# 每段的 PTE 独占自己的表页 / 64B 扇区且扇区内其余项全无效（冷页，必走 PTW）。
#
# 判定：A/B 都是 0x0d 且 stval 正确、C 成功、ecall 为 0x09 -> PASS pr3524；
#       否则 BUG pr3524 并打印各段实测 cause/stval。
#include "common.inc"

.equ VA_A, 0xC0000000        # VPN2=3, VPN1=0, VPN0=0 -> root[3] 是 V=0 的 PTE
.equ VA_B, 0x40000000        # VPN2=1, VPN1=0, VPN0=0 -> L1_B[0] 是 V=0 的 PTE
.equ VA_C, 0x80002000        # identity 映射区内的对照页（本程序实际用 la magic）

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
  la a0, s_entry
  call enter_s
  j halt

# ---------------------------------------------------------------------------
# M -> S 入口（a0 = S 模式目标 VA）
# ---------------------------------------------------------------------------
enter_s:
  mv s0, a0
  li t0, (1 << 11)           # mstatus.MPP = S, MIE = 0
  csrw mstatus, t0
  la t0, .Lboot_s
  csrw mepc, t0
  mret
.Lboot_s:
  li t0, (1 << 8)            # sstatus.SPP = S
  csrw sstatus, t0
  csrw sepc, s0
  li t0, (1 << 1)            # sstatus.SIE = 0
  csrc sstatus, t0
  sret

# ---------------------------------------------------------------------------
# S 模式测试序列（VA == PA identity 映射在 0x80000000 的 2MB 页）
# 每个阶段先把 phase 置成本段编号，再发一次 load；成功则自己把 phase +1。
# trap 时 phase 停在本段编号，M 侧 handler 记完账再接着下一段。
# ---------------------------------------------------------------------------
.balign 64
s_entry:
  li t0, 0
  la t1, phase
  sd t0, 0(t1)
  li t0, VA_A
  ld t1, 0(t0)               # A：根表 PTE，V=0 + ppn_high!=0
  li t0, 1
  la t1, phase
  sd t0, 0(t1)
s_after_a:
  li t0, VA_B
  ld t1, 0(t0)               # B：L1 上的 PTE，V=0 + ppn_high!=0
  li t0, 2
  la t1, phase
  sd t0, 0(t1)
s_after_b:
  la t0, magic               # C：对照，valid leaf，必须成功
  ld t1, 0(t0)
  la t2, cval
  sd t1, 0(t2)
  li t0, 3
  la t1, phase
  sd t0, 0(t1)
s_after_c:
  ecall                      # cause 0x09 -> 报告

# ---------------------------------------------------------------------------
# M 模式 trap handler：按 phase 记录 cause/mtval，再决定从哪继续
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
  call puthex                # B cause
  la a0, msg_b_s
  call puts
  la t0, rec
  ld a0, 24(t0)
  call puthex                # B stval
  la a0, msg_c
  call puts
  la t0, rec
  ld a0, 32(t0)
  call puthex                # C cause（应为 0）
  la a0, msg_c_v
  call puts
  la t0, cval
  ld a0, 0(t0)
  call puthex                # C 读回值（应为 magic）
  la a0, msg_e
  call puts
  la t0, rec
  ld a0, 48(t0)
  call puthex                # ecall cause（应为 0x09）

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
  beqz t1, 1f
  addi s2, s2, 1
1:
  la t0, cval
  ld t1, 0(t0)
  li t2, 0x3524c0de
  beq t1, t2, 1f
  addi s2, s2, 1
1:
  la t0, rec
  ld t1, 48(t0)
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
msg_c_v: .asciz "C value="
msg_e:   .asciz "E cause="
msg_pass:.asciz "\nPASS pr3524\n"
msg_bug: .asciz "\nBUG pr3524 fails="

.section .data
.balign 64
magic:  .dword 0x3524c0de
.balign 64
phase:  .dword 0
.balign 64
cval:   .dword 0
.balign 64
rec:    .zero 80

# ---------------------------------------------------------------------------
# 页表（.pt 段固定在 0x80010000）
#   root 0x80010000: [1] -> L1_B(0x80011)；[2] -> L1c(0x80012)；
#                    [3] = 1<<46（V=0，PPN[43:36]=1）-> 用例 A
#   L1_B 0x80011000: [0] = 1<<46（V=0，PPN[43:36]=1）-> 用例 B
#   L1c  0x80012000: [0] -> L0c(0x80013)
#   L0c  0x80013000: VA 0x80000000-0x801fffff 全 identity 0xCF（代码/数据/页表）
# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
root:                               # 0x80010000
  .set k, 0
  .rept 512
    .if (k == 1)
      .quad ((0x80011 << 10) | 0x1)         # VPN2=1 -> L1_B（合法非叶）
    .elseif (k == 2)
      .quad ((0x80012 << 10) | 0x1)         # VPN2=2 -> L1c（identity 区）
    .elseif (k == 3)
      .quad (1 << 46)                       # A：V=0 且 ppn_high=1
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
.balign 4096
L1_B:                               # 0x80011000
  .set k, 0
  .rept 512
    .if (k == 0)
      .quad (1 << 46)                       # B：level-1 上 V=0 且 ppn_high=1
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
.balign 4096
L1c:                                # 0x80012000
  .set k, 0
  .rept 512
    .if (k == 0)
      .quad ((0x80013 << 10) | 0x1)         # VPN1=0 -> L0c
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
.balign 4096
L0c:                                # 0x80013000：VA 0x800... identity
  .set k, 0
  .rept 512
    .quad (((0x80000 + k) << 10) | 0xCF)
    .set k, k + 1
  .endr
