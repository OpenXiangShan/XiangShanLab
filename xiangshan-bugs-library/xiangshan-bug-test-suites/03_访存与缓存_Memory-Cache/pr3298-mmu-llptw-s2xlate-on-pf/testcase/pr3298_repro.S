# PR #3298 / RTL 10b49379 探针：LLPTW 在读到 pf 的 PTE 之后仍然继续做
# last-stage（第二阶段 G-stage）翻译。
#
# 布局（两段地址翻译，VS 模式发起 load）：
#   VA 0x80006000 -> vs_l0[6] 正常 4K 叶（identity），用作对照 case1
#   VA 0x80008000 -> vs_l0[8] 无效 PTE（V=0），PPN=0x40000 -> GPA 0x40000000
#   g_root[1] = GPA 0x40000000 的 1G 叶，PTE 的 ppn_high != 0 -> gaf
#   g_root[2] = GPA 0x80000000 的 1G identity 叶（页表和代码/数据都靠它）
#
# case1：LLPTW 走一个正常 PTE，load 成功，ecall 回 M 打印 PASS，再重入 VS；
# case2：触发 case。pre-fix（10b49379）LLPTW 在 state_mem_waiting 读到 pf PTE 后
#        仍进 state_last_hptw_req，用 PTE 的 PPN(0x40000) 当 GPA 做 G-stage
#        walk；fix（cf41a6ee6，9dd6371e）在该拍直接进 state_mem_out。
# 期望：pre-fix access-fault(mcause=5)，fix 后 page-fault(mcause=13)。
#
# 注意：trap_m 必须放在 4 字节（这里用 64 字节）对齐处——mtvec 低两位是 MODE，
# 处理器入口若落在 0x...8e 这种地址上，MODE=2 非法，trap 会跳飞，程序停在
# 任意指令处、看不到任何打印。

#include "common.inc"
#include "mmu.inc"

.equ VA_OK,   0x80006000
.equ VA_BAD,  0x80008000

.section .text.init,"ax",@progbits
.globl _start
_start:
  la t0, trap_m
  csrw mtvec, t0

  li a0, (0x80014000 >> 12)   # hgatp PPN：Sv39x4 根表（16 KiB 对齐）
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
  ld t1, 0(t0)                # 正常 load：同样走 LLPTW（l2 命中、l3 缺失）
ecall1_site:
  ecall                       # 回 M 模式打印 case1 结果

.balign 64
vs_case2:
  li t0, VA_BAD
  ld t1, 0(t0)                # 触发：pf PTE -> 是否继续 last-stage s2xlate
  ecall

# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr t0, mcause
  li t1, 13
  beq t0, t1, case_pf
  li t1, 5
  beq t0, t1, case_af
  li t1, 10
  beq t0, t1, case_nofault
  la a0, msg_other
  call puts
  mv a0, t0
  call puthex
  j halt

case_pf:
  csrr s2, mtval
  la a0, msg_pf
  call puts
  mv a0, s2
  call puthex
  j halt

case_af:
  csrr s2, mtval
  la a0, msg_af
  call puts
  mv a0, s2
  call puthex
  j halt

# mcause=10 同时是 VS ecall 和 U ecall，用 mepc 区分是哪个 case
case_nofault:
  csrr t0, mepc
  la t1, ecall1_site
  beq t0, t1, nofault_case1
  la a0, msg_c2_nofault
  call puts
  j halt

nofault_case1:
  la a0, msg_pass_c1
  call puts
  la a0, vs_case2             # 重入 VS，做触发 case
  call mmu_enter_vs
  la a0, msg_badret
  call puts
  j halt

.section .rodata
msg_badret:    .asciz "FAIL returned from VS\n"
msg_pass_c1:   .asciz "PASS case1 llptw-load-ok\n"
msg_pf:        .asciz "PASS pr3298 page-fault on faulting PTE (no spurious last-stage walk), mtval="
msg_af:        .asciz "FAIL pr3298 access-fault from spurious last-stage G-stage walk, mtval="
msg_c2_nofault:.asciz "FAIL case2 no-fault\n"
msg_other:     .asciz "FAIL mcause="

# ---------------------------------------------------------------------------
# 页表，地址由 link.ld 固定到 .pt 段
#   0x80010000 vs_root (Sv39)
#   0x80011000 vs_l1
#   0x80012000 vs_l0   [8] 是唯一的非法 PTE
#   0x80014000 g_root  (Sv39x4，16 KiB)
.section .pt,"aw",@progbits
.balign 4096
vs_root:
  .zero 16
  .quad ((0x80011 << 10) | 0x1)      # [2] -> vs_l1
  .zero (4096 - 24)

vs_l1:
  .quad ((0x80012 << 10) | 0x1)      # [0] -> vs_l0（4 KiB 表）
  .zero (4096 - 8)

vs_l0:
  .set k, 0
  .rept 512
    .if (k != 8)
      .quad (((0x80000 + k) << 10) | 0xCF)   # identity 4K 叶
    .else
      .quad ((0x40000 << 10) | 0x0)          # [8] 无效 PTE，PPN -> GPA 0x40000000
    .endif
    .set k, k + 1
  .endr

.balign 16384
g_root:
  .zero 8
  .quad ((1 << 46) | (0x40000 << 10) | 0xCF)   # [1] 1G 叶，ppn_high!=0 -> gaf
  .quad (((0x80000) << 10) | 0xCF)             # [2] 1G identity 叶
  .zero (16384 - 24)
