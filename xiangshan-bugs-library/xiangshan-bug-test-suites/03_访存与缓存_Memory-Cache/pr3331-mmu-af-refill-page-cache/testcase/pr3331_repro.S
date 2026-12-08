# PR #3331 / RTL 62014f7c 复现程序：VS 模式下 stage-1 叶 PTE 的 ppn_high != 0
# 被 L2TLB 合并响应误判成 access fault（af）。
#
# 背景（见 L2TLB.scala 的 contiguous_pte_to_merge_ptwResp）：
#   改前  ptw_resp.af := (...) && (af || pte_in.isAf())
#   改后  ptw_resp.af := (...) && (af || Mux(s2xlate === allStage, false.B, pte_in.isAf()))
# 两段翻译（allStage）时 stage-1 PTE 的 PPN 高位于 GPA（41 位），不是物理地址位，
# 不能按 isAf()（ppn_high =/= 0）判成 access fault；但 LLPTW 读到这样的 PTE 后
# 会跳过 last-stage G-stage walk（#3298 的既有条件），合并响应时把 isAf 当成 af，
# 最终 load 报 mcause=5。
#
# 本程序（VS 模式，Sv39 + Sv39x4）：
#   case1（对照）：VA 0x80006000 -> vs_l0_code[6] 普通 4K 叶（ppn_high=0, identity）
#   case2（触发）：VA 0x80208800 -> vs_l1[1] -> vs_l0_test[8]
#                  PTE = (1<<34) | (0x80014<<10) | 0xCF
#                  PPN=0x80014（GPA 0x80014000），PTE[34]=1 使 ppn_high != 0。
#                  该 GPA 经 g_root[2] 的 1G identity 叶翻译成 PA 0x80014000，
#                  加页内偏移 0x800 => PA 0x80014800；那里（vs_l0_test[0x100]，
#                  未被页表使用的槽位）预置 MAGIC。
#   g_root[2] 同时覆盖代码/页表所在的 0x8000_xxxx。
#
# 期望：
#   改前 62014f7c：case2 的 load 报 access fault（mcause=5, mtval=VA）；
#   改后 4ed5afbd：case2 的 load 正常完成，读回 MAGIC（0xA5A5DEADBEEF1234）。
# 两版都应以 HIT GOOD TRAP 正常退出。
#
# 注意：trap_m 必须 4 字节（这里 64 字节）对齐——mtvec 低两位是 MODE。

#include "common.inc"
#include "mmu.inc"

.equ VA_OK,   0x80006000
.equ VA_T,    0x80208800
.equ MAGIC,   0xA5A5DEADBEEF1234

.section .text.init,"ax",@progbits
.globl _start
_start:
  la t0, trap_m
  csrw mtvec, t0

  li a0, (0x80018000 >> 12)   # hgatp PPN：Sv39x4 根表（16 KiB 对齐）
  li a1, (0x80010000 >> 12)   # vsatp PPN：Sv39 根表
  call mmu_setup

  la a0, vs_case1
  call mmu_enter_vs
  la a0, msg_badret           # mmu_enter_vs 不应该返回
  call puts
  j halt

# ---------------------------------------------------------------------------
.balign 64
vs_case1:
  li t0, VA_OK
  ld t1, 0(t0)                # 对照：普通 4K 叶（ppn_high=0）
ecall1_site:
  ecall                       # 回 M 模式打印 case1 结果

.balign 64
vs_case2:
  li t0, VA_T
  ld t1, 0(t0)                # 触发：stage-1 叶 PTE 的 ppn_high != 0
  mv s3, t1
ecall2_site:
  ecall

# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s2, mcause             # puts/puthex 会踩 t0，先存到 s 寄存器
  csrr s4, mtval
  li t0, 10
  bne s2, t0, not_ecall
  csrr t0, mepc               # mcause=10 同时是 VS ecall 和 U ecall，用 mepc 区分
  la t1, ecall1_site
  beq t0, t1, case1_done
  la t1, ecall2_site
  beq t0, t1, case2_done
  j not_ecall

case1_done:
  la a0, msg_c1
  call puts
  la a0, vs_case2             # 重入 VS，做触发 case
  call mmu_enter_vs
  la a0, msg_badret
  call puts
  j halt

case2_done:
  la a0, msg_pass
  call puts
  mv a0, s3
  call puthex
  la a0, msg_nl
  call puts
  j halt

not_ecall:
  la a0, msg_fail
  call puts
  mv a0, s2
  call puthex
  la a0, msg_tval
  call puts
  mv a0, s4
  call puthex
  la a0, msg_nl
  call puts
  j halt

.section .rodata
msg_badret: .asciz "FAIL returned from VS\n"
msg_c1:     .asciz "PASS case1 normal-4k-stage1-load\n"
msg_pass:   .asciz "PASS pr3331 high-ppn stage1 leaf translated (no phantom af), val="
msg_fail:   .asciz "FAIL pr3331 phantom af on legal high-ppn stage1 PTE, mcause="
msg_tval:   .asciz " mtval="
msg_nl:     .asciz "\n"

# ---------------------------------------------------------------------------
# 页表（.pt 段由 link.ld 固定到 0x80010000）
#   0x80010000 vs_root (Sv39)
#   0x80011000 vs_l1    [0]->vs_l0_code  [1]->vs_l0_test
#   0x80012000 scratch  （本程序未使用，占位保持地址布局）
#   0x80013000 vs_l0_code  512 个 identity 4K 叶（代码/数据）
#   0x80014000 vs_l0_test  [8] 是高 ppn 触发 PTE，[0x100] 放 MAGIC
#   0x80018000 g_root (Sv39x4, 16 KiB)
.section .pt,"aw",@progbits
.balign 4096
vs_root:
  .zero 16
  .quad ((0x80011 << 10) | 0x1)      # [2] -> vs_l1
  .zero (4096 - 24)

.balign 4096
vs_l1:
  .quad ((0x80013 << 10) | 0x1)      # [0] -> vs_l0_code
  .quad ((0x80014 << 10) | 0x1)      # [1] -> vs_l0_test
  .zero (4096 - 16)

.balign 4096
scratch:                             # 0x80012000（占位）
  .zero 4096

.balign 4096
vs_l0_code:                          # 0x80013000，代码/数据 identity
  .set k, 0
  .rept 512
    .quad (((0x80000 + k) << 10) | 0xCF)
    .set k, k + 1
  .endr

.balign 4096
vs_l0_test:                          # 0x80014000
  .zero (8 * 8)
  # [8] PPN=0x80014（GPA 0x80014000），PTE[34]=1 => ppn_high != 0
  .quad ((1 << 34) | (0x80014 << 10) | 0xCF)
  .zero ((0x100 - 9) * 8)
  .quad MAGIC                        # [0x100] 未用槽位，PA 0x80014800
  .zero (4096 - (0x101 * 8))

.balign 16384
g_root:                              # 0x80018000, Sv39x4
  .zero 16
  .quad (((0x80000) << 10) | 0xCF)    # [2] 1G identity 0x80000000
  .zero (16384 - 24)
