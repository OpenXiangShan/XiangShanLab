# PR #3772: 整寄存器向量加载（vlNreX）抛异常时，VecExcpDataMergeModule 用
#           NfMappedElemIdx(nf) 计算 sNoExcp_idxRangeVec；整寄存器加载的
#           目的寄存器组覆盖 nf+1 个 vreg，nf 应该是 0（只按“出错元素所在
#           的那一个 vreg”映射），改前直接传了指令的 nf：
#             sNoExcp_idxRangeVec = NfMappedElemIdx(nf, deewOH)
#           改后：
#             NfMappedElemIdx(Mux(!isWhole, nf, 0.U), deewOH)
#           于是 vl2re8.v 在第二个寄存器首元素出错（vstart=16）时，
#           出错 vreg 的下标算不出来（inRangeVec 全 0，useNewVdUntil=0），
#           needMergeUntil 只覆盖 vreg0，vreg1 不参与 old/new 合并，异常
#           写回后第二个目的寄存器内容错误。
#
# 场景（S 模式，Sv39，4KB 粒度；页表同 pr3733）：
#   VA 0x8020_0000 映射、VA 0x8020_1000 无效（l0[1]=0）。
#   S 模式：
#     vsetvli e8,m2 -> vl=32；vmv.v.x v2, 0xA5 -> v2、v3 全部字节 0xA5；
#     vl2re8.v v2,(0x8020_0FF0)
#       v2 读 0x8020_0FF0..0FFF（有效页，预先填 16 字节 0x11）
#       v3 读 0x8020_1000..100F（无效页）-> 第二个寄存器首元素出错，
#       异常为 S 模式 load page fault（cause 13），vstart=16。
#   fof 之外的向量套异常不抑制：trap 到 M。
#   M handler 先清 vstart，再用 vse8.v 把 v2/v3 32 字节存到 out_buf：
#     正确（fixed, 71c0165）：v2 = 0x11 x16（已装好的新数据），
#                              v3 = 0xA5 x16（未装元素保持旧值）
#     缺陷（buggy, 4598028）：vreg1 未做 old/new 合并 -> v3 内容错误
#
# 判定：out_buf[0..15] 全 0x11 且 [16..31] 全 0xA5 -> PASS pr3772。
#include "common.inc"

.equ SATP_ROOT_PA, 0x80020000
.equ L1_PA,        0x80021000
.equ L0_PA,        0x80022000
.equ BASE,         0x80200FF0
.equ PTE_L0_BASE,  0x200800C7

.macro PRVX lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero
  li t0, 0x2200                  # mstatus.FS/VS = Initial
  csrs mstatus, t0

# ---- 清零三张页表 --------------------------------------------------------
  li t0, SATP_ROOT_PA
  li t2, 512
1:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 1b
  li t0, L1_PA
  li t2, 512
2:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 2b
  li t0, L0_PA
  li t2, 512
3:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 3b

# ---- root / l1 -----------------------------------------------------------
  li t0, SATP_ROOT_PA
  li t1, 0x20008401             # [2] -> l1 @0x80021000
  sd t1, 16(t0)
  li t0, L1_PA
  li t1, 0x200000CF             # [0] 2MB leaf -> PA 0x80000000 (V|R|W|X|A|D, U=0)
  sd t1, 0(t0)
  li t1, 0x20008801             # [1] -> l0 @0x80022000
  sd t1, 8(t0)

# ---- l0：512 个 4KB 恒等 leaf，下标 1 保持无效 ----------------------------
  li t0, L0_PA
  li t1, PTE_L0_BASE
  li t2, 0
4:
  li t3, 1
  beq t2, t3, 5f                # l0[1]=0 -> VA 0x80201000 无效
  sd t1, 0(t0)
5:
  addi t0, t0, 8
  li t3, 1024
  add t1, t1, t3
  addi t2, t2, 1
  li t3, 512
  bne t2, t3, 4b

# ---- 有效页数据：0x80200FF0..0x80200FFF = 16 字节 0x11 --------------------
  li t0, BASE
  li t1, 0x1111111111111111
  sd t1, 0(t0)
  sd t1, 8(t0)

  .word 0x12000073              # sfence.vma zero, zero
  li t0, SATP_ROOT_PA
  srli t0, t0, 12
  li t1, (8 << 60)              # Sv39
  or t0, t0, t1
  csrw satp, t0

  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)                # MPP = S
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

# ---- S 模式：vl2re8.v 第二个寄存器首元素出错 ------------------------------
.balign 4
s_entry:
  vsetvli t0, x0, e8, m2, ta, ma
  li t1, 0xA5
  vmv.v.x v2, t1                # v2、v3 = 0xA5 x32
  li a0, BASE
  vl2re8.v v2, (a0)             # v2 装好，v3 落在无效页 -> page fault
  ecall                         # 没抛异常才会到这里

# ---- M trap handler ------------------------------------------------------
.balign 4
m_trap:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  csrr s7, vstart
  csrw vstart, zero             # 后续 vse8.v 必须从元素 0 开始
  li t0, 13
  beq s4, t0, report
  la a0, msg_mtrap
  call puts
  mv a0, s4
  call puthex
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex
  la a0, msg_err
  call puts
  j halt

report:
  la a0, msg_tr
  call puts
  mv a0, s4
  call puthex
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex
  PRVX msg_vst, s7

  la t0, out_buf
  vse8.v v2, (t0)               # 32 字节：v2/v3 全量

  la s3, out_buf
  ld s8, 0(s3)                  # 期望 0x1111111111111111
  ld s9, 8(s3)                  # 期望 0x1111111111111111
  ld s10, 16(s3)                # 期望 0xA5A5A5A5A5A5A5A5
  ld s11, 24(s3)                # 期望 0xA5A5A5A5A5A5A5A5
  PRVX msg_d0, s8
  PRVX msg_d1, s9
  PRVX msg_d2, s10
  PRVX msg_d3, s11

  li t0, 0x1111111111111111
  bne s8, t0, verdict_bug
  bne s9, t0, verdict_bug
  li t0, 0xA5A5A5A5A5A5A5A5
  bne s10, t0, verdict_bug
  bne s11, t0, verdict_bug
  la a0, msg_pass
  call puts
  j halt
verdict_bug:
  la a0, msg_bug
  call puts
  j halt

.section .bss
.balign 16
out_buf:
  .space 64

.section .rodata
msg_mtrap: .asciz "M_TRAP cause/mepc/mtval:\n"
msg_tr:    .asciz "TRAP cause/mepc/mtval:\n"
msg_vst:   .asciz "VSTART  "
msg_d0:    .asciz "D0      "
msg_d1:    .asciz "D1      "
msg_d2:    .asciz "D2      "
msg_d3:    .asciz "D3      "
msg_err:   .asciz "ERROR pr3772 unexpected trap\n"
msg_pass:  .asciz "PASS pr3772 whole-register load merged the faulting vreg with its old value\n"
msg_bug:   .asciz "BUG pr3772 whole-register load merged the wrong vreg range\n"
