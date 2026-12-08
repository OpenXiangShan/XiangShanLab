# #3428 PTW, RVH: isPf/isGpf 中 unaligned(level) 的返回值被丢弃，
#        未对齐的超级页叶 PTE（PPN 低位非 0）不报 pf/gpf，被当作合法映射
#
# 修复提交 57ff69b1260bf9c3829842dee11fc9de2f44d5c5（2024-08-27 10:28，
# "PTW, RVH: fix the bug about unaligned check in isPf and isAf (#3428)"）
#
# 缺陷（MMUBundle.scala PteBundle）：
#   def unaligned(level) = isLeaf() && !(level===0 || (level===1 && ppn(8,0)===0)
#                                        || (level===2 && ppn(17,0)===0) || ...)
#   def isPf(level) = { val pf = WireInit(false.B); when(isNext()){...}
#                       .elsewhen(!v || (!r && w)){ pf := true }
#                       .otherwise{ unaligned(level) }   // ← 返回值被丢弃，pf 仍为 false
#                       pf }
#   isGpf 同样问题。
#   修复：.otherwise{ pf := unaligned(level) } / { gpf := unaligned(level) }。
#
# 规范：超级页叶 PTE 中本应为 0 的 PPN 低位非 0 时必须报页错误（stage-1 为
# page fault，stage-2 为 guest page fault），而不是忽略这些位、按对齐地址访问。
#
# 程序（mmu.inc 的 M→HS→VS 两阶段环境，全部 trap 回 M）：
#   stage-1 Sv39：VA 0x80000000-0x801FFFFF identity 4K 叶（0xCF），供 VS 代码、
#     结果页和 stage-1 页表自身使用；另外三个 level-1 超级页：
#       VA 0x80400000 -> PPN 0x80401（PPN[8:0]=1，未对齐）  ← 触发 A（stage-1 isPf）
#       VA 0x80600000 -> PPN 0x80600（对齐）                 ← 对照 A
#       VA 0x80800000 -> PPN 0x80800（对齐）-> GPA 0x80800000
#       VA 0x80C00000 -> PPN 0x80C00（对齐）                 ← 对照 B
#   G-stage Sv39x4：
#       GPA 0x80400000 -> 0x80400（对齐；只被 A 的”改前”路径用到）
#       GPA 0x80600000 -> 0x80600（对齐）
#       GPA 0x80800000 -> PPN 0x80801（PPN[8:0]=1，未对齐）  ← 触发 B（HPTW isGpf）
#       GPA 0x80C00000 -> 0x80C00（对齐）
#   四个 slot 都在 VS 模式执行 `ld; sd(结果); ecall`：
#     slot0 = A 触发、slot1 = A 对照、slot2 = B 触发、slot3 = B 对照。
#
# 期望：
#   A（改后）: mcause=0x0d（load page fault）,  mtval=0x80400000, 无结果写入
#   A（改前）: mcause=0x0a（VS ecall）,          结果 = MAG_A（读自 PA 0x80400000）
#   B（改后）: mcause=0x15（load guest-page fault）, mtval=0x80800000,
#             mtval2=0x20200000（GPA>>2）, 无结果写入
#   B（改前）: mcause=0x0a, 结果 = MAG_B（读自 PA 0x80800000）
#   两个对照 slot 在两版上都应是 mcause=0x0a 且结果等于各自的 MAGIC。

#include "common.inc"
#include "mmu.inc"

.equ VA_A,    0x80400000
.equ VA_AC,   0x80600000
.equ VA_B,    0x80800000
.equ VA_BC,   0x80C00000
.equ VALBASE, 0x8001F000

.equ MAG_A,   0x1111222233334444
.equ MAG_AC,  0x5555666677778888
.equ MAG_B,   0xAAAABBBBCCCCDDDD
.equ MAG_BC,  0x9999888877776666

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0

  # M 模式直接写 MAGIC 到“改前错误翻译会落到的 PA”（store 不训练 L2 预取器）
  li t0, VA_A
  li t1, MAG_A
  sd t1, 0(t0)
  li t0, VA_AC
  li t1, MAG_AC
  sd t1, 0(t0)
  li t0, VA_B
  li t1, MAG_B
  sd t1, 0(t0)
  li t0, VA_BC
  li t1, MAG_BC
  sd t1, 0(t0)

  # slot = 0，results[4] 和 VS 结果页清零
  la t0, slot
  sd zero, 0(t0)
  la t0, results
  li t1, 16
1:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t1, t1, -1
  bnez t1, 1b
  li t0, VALBASE
  li t1, 4
2:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t1, t1, -1
  bnez t1, 2b

  # hgatp root PPN = 0x80014，vsatp root PPN = 0x80010
  li a0, 0x80014
  li a1, 0x80010
  call mmu_setup

  la t0, vs_entry_tab
  ld a0, 0(t0)
  call mmu_enter_vs
  j halt

# ---------------------------------------------------------------------------
# M 模式 trap handler：记录当前 slot 的 (mcause, mepc, mtval, mtval2)，
# slot++，从 vs_entry_tab 取下一个 VS 入口；四个 slot 跑完去 report。
# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  csrr s7, 0x34b                # mtval2
  la t0, slot
  ld t1, 0(t0)
  slli t2, t1, 5
  la t3, results
  add t3, t3, t2
  sd s4, 0(t3)
  sd s5, 8(t3)
  sd s6, 16(t3)
  sd s7, 24(t3)
  addi t1, t1, 1
  sd t1, 0(t0)
  li t2, 4
  beq t1, t2, report
  la t3, vs_entry_tab
  slli t2, t1, 3
  add t3, t3, t2
  ld a0, 0(t3)
  call mmu_enter_vs
  j halt

# ---------------------------------------------------------------------------
# 报告（M 模式）
# ---------------------------------------------------------------------------
report:
  la s0, results
  li s1, 0
3:
  la a0, msg_slot
  call puts
  mv a0, s1
  call putdec
  la a0, msg_cause
  call puts
  ld a0, 0(s0)
  call puthex
  la a0, msg_mepc
  call puts
  ld a0, 8(s0)
  call puthex
  la a0, msg_mtval
  call puts
  ld a0, 16(s0)
  call puthex
  la a0, msg_mtval2
  call puts
  ld a0, 24(s0)
  call puthex
  la a0, msg_val
  call puts
  slli t0, s1, 3
  li t1, VALBASE
  add t0, t1, t0
  ld a0, 0(t0)
  call puthex
  addi s0, s0, 32
  addi s1, s1, 1
  li t0, 4
  blt s1, t0, 3b

  # 判定：slot0 cause=0x0d 且 mtval=VA_A；slot2 cause=0x15 且 mtval=VA_B；
  #       slot1/slot3 cause=0x0a 且结果等于各自 MAGIC。
  la t0, results
  ld t1, 0(t0)
  li t2, 13
  bne t1, t2, bug
  ld t1, 16(t0)
  li t2, VA_A
  bne t1, t2, bug
  ld t1, 64(t0)
  li t2, 21
  bne t1, t2, bug
  ld t1, 80(t0)
  li t2, VA_B
  bne t1, t2, bug
  ld t1, 32(t0)
  li t2, 10
  bne t1, t2, bug
  ld t1, 96(t0)
  li t2, 10
  bne t1, t2, bug
  li t0, VALBASE
  ld t1, 8(t0)
  li t2, MAG_AC
  bne t1, t2, bug
  ld t1, 24(t0)
  li t2, MAG_BC
  bne t1, t2, bug
  la a0, msg_pass
  call puts
  j halt

bug:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_slot:   .asciz "\nslot "
msg_cause:  .asciz " cause="
msg_mepc:   .asciz " mepc="
msg_mtval:  .asciz " mtval="
msg_mtval2: .asciz " mtval2="
msg_val:    .asciz " val="
msg_pass:   .asciz "\nPASS pr3428\n"
msg_bug:    .asciz "\nBUG pr3428\n"

.section .data
.balign 8
slot:    .dword 0
.balign 8
results: .zero 128
vs_entry_tab:
  .quad vs_slot0
  .quad vs_slot1
  .quad vs_slot2
  .quad vs_slot3

# ---------------------------------------------------------------------------
# 页表（.pt 从 0x80010000 起）
#   stage-1 Sv39：vs_root(0x80010000) -> vs_l1(0x80011000) -> vs_l0(0x80012000)
#   G-stage Sv39x4：g_root(0x80014000, 16 KiB) -> g_l1(0x80018000) -> g_l0(0x80019000)
# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
vs_root:                            # 0x80010000
  .zero 16
  .quad ((0x80011 << 10) | 0x1)     # [2]：VA 0x80000000-0xBFFFFFFF
  .zero (4096 - 24)
.balign 4096
vs_l1:                              # 0x80011000
  .quad ((0x80012 << 10) | 0x1)     # [0] -> vs_l0（VA 0x80000000-0x801FFFFF 的 4K 叶）
  .zero 8                           # [1]
  .quad ((0x80401 << 10) | 0xCF)    # [2] VA 0x80400000：level-1 叶，PPN[8:0]=1 未对齐（触发 A）
  .quad ((0x80600 << 10) | 0xCF)    # [3] VA 0x80600000：对齐的 level-1 叶（对照 A）
  .quad ((0x80800 << 10) | 0xCF)    # [4] VA 0x80800000：对齐叶 -> GPA 0x80800000（B 的 stage-1）
  .zero 8                           # [5]
  .quad ((0x80C00 << 10) | 0xCF)    # [6] VA 0x80C00000：对齐叶（对照 B）
  .zero (4096 - 56)
.balign 4096
vs_l0:                              # 0x80012000：VA 0x80000000-0x801FFFFF 全部 identity 4K 叶
  .set k, 0
  .rept 512
    .quad (((0x80000 + k) << 10) | 0xCF)
    .set k, k + 1
  .endr

# ---------------------------------------------------------------------------
# VS 模式代码页（VA = GPA = PA = 0x80013000）
# 每个 slot：load 触发地址 -> 把读到的值存到结果页 -> ecall 回 M。
# 若 load 触发页错误，控制权直接进 M，结果页保持 0。
# ---------------------------------------------------------------------------
.balign 4096
vs_slot0:                           # 0x80013000
  li t0, VA_A
  ld t1, 0(t0)
  li t2, VALBASE
  sd t1, 0(t2)
  ecall
vs_slot1:
  li t0, VA_AC
  ld t1, 0(t0)
  li t2, VALBASE + 8
  sd t1, 0(t2)
  ecall
vs_slot2:
  li t0, VA_B
  ld t1, 0(t0)
  li t2, VALBASE + 16
  sd t1, 0(t2)
  ecall
vs_slot3:
  li t0, VA_BC
  ld t1, 0(t0)
  li t2, VALBASE + 24
  sd t1, 0(t2)
  ecall
  nop
  nop
  nop
  nop

# ---------------------------------------------------------------------------
# G-stage（Sv39x4）
#   基础设施（stage-1 页表页 + VS 代码页 + 结果页）identity，U=1：
#     GPA 0x80010xxx-0x80013xxx  -> g_l0[0x10..0x13]
#     GPA 0x8001F000             -> g_l0[0x1f]
#   四个测试超级页在 g_l1 上：
#     g_l1[2] GPA 0x80400000 -> 0x80400（对齐，A 的改前路径用）
#     g_l1[3] GPA 0x80600000 -> 0x80600（对齐，对照 A）
#     g_l1[4] GPA 0x80800000 -> 0x80801（PPN[8:0]=1 未对齐，触发 B）
#     g_l1[6] GPA 0x80C00000 -> 0x80C00（对齐，对照 B）
# ---------------------------------------------------------------------------
.balign 16384
g_root:                             # 0x80014000（Sv39x4 根，2048 项 = 16 KiB）
  .zero 16
  .quad ((0x80018 << 10) | 0x1)     # [2]：GPA 0x80000000-0xBFFFFFFF
  .zero (16384 - 24)
.balign 4096
g_l1:                               # 0x80018000
  .quad ((0x80019 << 10) | 0x1)     # [0] -> g_l0（GPA 0x80000000-0x801FFFFF）
  .zero 8                           # [1]
  .quad ((0x80400 << 10) | 0xDF)    # [2] GPA 0x80400000 对齐 2 MiB 叶（A 的改前路径）
  .quad ((0x80600 << 10) | 0xDF)    # [3] GPA 0x80600000 对齐 2 MiB 叶（对照 A）
  .quad ((0x80801 << 10) | 0xDF)    # [4] GPA 0x80800000 未对齐 2 MiB 叶（触发 B）
  .zero 8                           # [5]
  .quad ((0x80C00 << 10) | 0xDF)    # [6] GPA 0x80C00000 对齐 2 MiB 叶（对照 B）
  .zero (4096 - 56)
.balign 4096
g_l0:                               # 0x80019000
  .set k, 0
  .rept 512
    .if ((k >= 0x10) && (k < 0x14)) || (k == 0x1f)
      .quad (((0x80000 + k) << 10) | 0xDF)
    .else
      .quad 0
    .endif
    .set k, k + 1
  .endr
