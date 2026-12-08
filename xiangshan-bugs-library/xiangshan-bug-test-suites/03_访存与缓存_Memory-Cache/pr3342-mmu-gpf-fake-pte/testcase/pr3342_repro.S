#include "common.inc"
#include "mmu.inc"

# case1: 普通 4K stage-1 identity 叶，两版都应成功（对照）
# case2: stage-1 根级（本代码 level 0）1GB 叶，PPN 指向 GPA 0x40000000，
#        该 GPA 在 G-stage 里未映射 -> 应报 guest-page fault (mcause=21)。
#        改前在该情形返回 fake_pte(A=0)，被当成 stage-1 page fault (mcause=13)。
.equ VA_OK, 0x80006000
.equ VA_F,  0x40006000

.section .text.init,"ax",@progbits
.globl _start
_start:
  la t0, trap_m
  csrw mtvec, t0
  li a0, (0x80018000 >> 12)
  li a1, (0x80010000 >> 12)
  call mmu_setup
  la a0, vs_case1
  call mmu_enter_vs
  la a0, msg_badret
  call puts
  j halt

.balign 64
vs_case1:
  li t0, VA_OK
  ld t1, 0(t0)
  mv s3, t1
ecall1_site:
  ecall

.balign 64
vs_case2:
  li s3, 0
  li t0, VA_F
  ld t1, 0(t0)          # 期望在翻译阶段就 trap，不返回
  mv s3, t1
ecall2_site:
  ecall

.balign 64
trap_m:
  csrr s2, mcause
  csrr s4, mtval
  csrr s5, mepc
  li t0, 10
  bne s2, t0, 1f
  la t1, ecall1_site
  bne s5, t1, 1f
  la a0, msg_c1
  call puts
  la a0, vs_case2
  call mmu_enter_vs
  la a0, msg_badret
  call puts
  j halt
1:
  li t0, 21
  beq s2, t0, 2f
  la a0, msg_fail
  j 3f
2:
  la a0, msg_pass
3:
  call puts
  li t0, 21
  beq s2, t0, 4f
  li t0, 13
  bne s2, t0, 5f
  la a0, msg_as_s1pf
  call puts
  j 5f
4:
  la a0, msg_as_gpf
  call puts
5:
  la a0, msg_cause
  call puts
  mv a0, s2
  call puthex
  la a0, msg_epc
  call puts
  mv a0, s5
  call puthex
  la a0, msg_tval
  call puts
  mv a0, s4
  call puthex
  la a0, msg_nl
  call puts
  j halt

.section .rodata
msg_badret:  .asciz "FAIL returned from VS\n"
msg_c1:      .asciz "PASS case1 normal-4k-stage1-load\n"
msg_pass:    .asciz "PASS pr3342 "
msg_fail:    .asciz "FAIL pr3342 "
msg_as_gpf:  .asciz "G-stage unmapped leaf correctly reported as guest-page fault"
msg_as_s1pf: .asciz "G-stage unmapped leaf misreported as stage-1 page fault (fake_pte A=0)"
msg_cause:   .asciz ", mcause="
msg_epc:     .asciz " mepc="
msg_tval:    .asciz " mtval="
msg_nl:      .asciz "\n"

.section .pt,"aw",@progbits
.balign 4096
vs_root:                     # 0x80010000
  .zero 8
  .quad ((0x40000 << 10) | 0xCF)    # [1] 1GB 叶, PPN 0x40000 -> GPA 0x40000000
  .quad ((0x80011 << 10) | 0x1)     # [2] -> vs_l1
  .zero (4096 - 24)

.balign 4096
vs_l1:                       # 0x80011000
  .quad ((0x80013 << 10) | 0x1)     # [0] -> vs_l0_code
  .zero (4096 - 8)

.balign 4096
pad1:                        # 0x80012000（占位）
  .zero 4096

.balign 4096
vs_l0_code:                  # 0x80013000：512 个 identity 4K 叶
  .set k, 0
  .rept 512
    .quad (((0x80000 + k) << 10) | 0xCF)
    .set k, k + 1
  .endr

.balign 4096
pad2:                        # 0x80014000（占位，保证 g_root 落在 0x80018000）
  .zero 4096

.balign 16384
g_root:                      # 0x80018000 Sv39x4：只映射 0x80000000 起的 1G
  .zero 16
  .quad ((0x80000 << 10) | 0xCF)    # [2] 1G identity
  .zero (16384 - 24)                # [1]（GPA 0x40000000）保持无效 -> gpf
