# PR #3759: 非对齐 HLV/HLVX/HSV 被拆分后，split 请求的 fuOpType 只保留
#           | unsigned | size |，丢掉 HLV/HLVX/HSV 位（bit4/3），拆出的
#           两个子访存被当成普通 HS 标量 load，不再走 vsatp+hgatp 两阶段
#           翻译，而是走 satp（或 bare），访问到错误的物理页。
#
#   LoadMisalignBuffer.scala（改后）
#     io.splitLoadReq.bits.uop.fuOpType :=
#       Cat(reqIsHlv, reqIsHlvx, 0.U(1.W), splitLoadReqs(curPtr).uop.fuOpType(1,0))
#   StoreMisalignBuffer.scala 同理恢复 HSV 位。
#
# 场景（M -> HS，V=0）：
#   hgatp = Sv39x4, root PA 0x8001_0000:
#     root[2] -> g_l1 @0x8001_4000
#     g_l1[0]    = 2MB leaf -> PA 0x8120_0000  (GPA 0x8000_0000..0x801F_FFFF)
#     g_l1[0x80] = 2MB leaf -> PA 0x8140_0000  (GPA 0x9000_0000..0x901F_FFFF)
#   vsatp = Sv39, root GPA 0x8000_1000 (PA 0x8120_1000):
#     root[1] -> l1 GPA 0x8000_2000
#     l1[0x80] -> l0 GPA 0x8000_3000
#     l0[0] = 4KB leaf GPA 0x8000_0000 ; l0[1] = 4KB leaf GPA 0x9000_0000
#   satp (HS 自己的第一级) = Sv39, root PA 0x8001_5000:
#     root[1] -> s_l1 @0x8001_6000 ; s_l1[0x80] = 2MB leaf -> PA 0x8020_0000
#     root[2] = 1GB leaf -> PA 0x8000_0000 (HS 代码/栈恒等映射)
#
#   被访问地址 A = 0x5000_0FFC，hlv.d 读 8 字节跨 4KB 页：
#     正确（两阶段）：低 4B VA 0x5000_0FFC -> GPA 0x8000_0FFC -> PA 0x8120_0FFC = 0xCAFEBABE
#                     高 4B VA 0x5000_1000 -> GPA 0x9000_0000 -> PA 0x8140_0000 = 0x12345678
#                     -> 正确值 0x12345678_CAFEBABE
#     缺陷（split uop 丢 H 位，走 satp）：
#                     低 4B VA 0x5000_0FFC -> PA 0x8020_0FFC = 0x0BAD0BAD
#                     高 4B VA 0x5000_1000 -> PA 0x8020_1000 = 0x0BADF00D
#                     -> 错误值 0x0BADF00D_0BAD0BAD
#
# buggy (c3d1dc24): HLV.D 得到 0x0BADF00D0BAD0BAD -> BUG pr3759
# fixed (4c5e04f2): HLV.D 得到 0x12345678CAFEBABE -> PASS pr3759
#include "common.inc"

.equ G_ROOT_PA,   0x80010000
.equ G_L1_PA,     0x80014000
.equ S_ROOT_PA,   0x80015000
.equ S_L1_PA,     0x80016000
.equ VS_ROOT_PA,  0x81201000          # PA of GPA 0x80001000
.equ VS_L1_PA,    0x81202000          # PA of GPA 0x80002000
.equ VS_L0_PA,    0x81203000          # PA of GPA 0x80003000
.equ D_LO_PA,     0x81200FFC
.equ D_HI_PA,     0x81400000          # GPA 0x9000_0000 的 G-stage 映射
.equ W_LO_PA,     0x80200FFC
.equ W_HI_PA,     0x80201000
.equ A_VADDR,     0x50000FFC
.equ CORRECT,     0x12345678CAFEBABE
.equ WRONG,       0x0BADF00D0BAD0BAD

.equ HLVD_T1_T0,  0x6c02c373          # hlv.d t1, (t0)

.macro PRV lbl, reg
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

  la a0, msg_m
  call puts

# ---- 清零运行时页表 ------------------------------------------------------
  li t0, S_ROOT_PA
  li t2, 512
1:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 1b
  li t0, VS_ROOT_PA
  li t2, 512
2:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 2b
  li t0, VS_L1_PA
  li t2, 512
3:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 3b
  li t0, VS_L0_PA
  li t2, 512
4:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 4b

# ---- HS satp 页表 --------------------------------------------------------
  li t0, S_ROOT_PA
  li t1, 0x20005801             # [1] -> s_l1 @PA 0x80016000
  sd t1, 8(t0)
  li t1, 0x200000CF             # [2] 1GB leaf -> PA 0x80000000 (V|R|W|X|A|D)
  sd t1, 16(t0)
  li t0, S_L1_PA
  li t1, 0x200800C7             # [0x80] 2MB leaf -> PA 0x80200000
  sd t1, (0x80*8)(t0)

# ---- VS 页表（两阶段） ---------------------------------------------------
  li t0, VS_ROOT_PA
  li t1, 0x20000801             # [1] -> l1 GPA 0x80002000 (PPN 0x80002)
  sd t1, 8(t0)
  li t0, VS_L1_PA
  li t1, 0x20000C01             # [0x80] -> l0 GPA 0x80003000
  sd t1, (0x80*8)(t0)
  li t0, VS_L0_PA
  li t1, 0x200000D7             # [0] 4KB -> GPA 0x80000000 (U=1, HLV 以 U 权限访存)
  sd t1, 0(t0)
  li t1, 0x240000D7             # [1] 4KB -> GPA 0x90000000 (U=1)
  sd t1, 8(t0)

# ---- 数据 ----------------------------------------------------------------
  li t0, D_LO_PA
  li t1, 0xCAFEBABE
  sw t1, 0(t0)
  li t0, D_HI_PA
  li t1, 0x12345678
  sw t1, 0(t0)
  li t0, W_LO_PA
  li t1, 0x0BAD0BAD
  sw t1, 0(t0)
  li t0, W_HI_PA
  li t1, 0x0BADF00D
  sw t1, 0(t0)

# ---- 配 hgatp / vsatp，进 HS ---------------------------------------------
  la t0, g_root
  srli t0, t0, 12
  li t1, (8 << 60)              # Sv39x4
  or t0, t0, t1
  csrw hgatp, t0
  li t0, 0x80001                # VS root GPA 0x80001000
  li t1, (8 << 60)              # Sv39
  or t0, t0, t1
  csrw vsatp, t0

  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)                # MPP = S
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  li t0, S_ROOT_PA
  srli t0, t0, 12
  li t1, (8 << 60)              # Sv39
  or t0, t0, t1
  csrw satp, t0                 # HS 自己的第一级翻译
  .word 0x12000073              # sfence.vma zero, zero
  .word 0x62000073              # hfence.gvma zero, zero

  li t0, A_VADDR
  .word HLVD_T1_T0              # 非对齐 HLV.D（跨页），结果在 t1
  mv s7, t1
  ecall                         # HS ecall(cause 9) -> M

# ---- M trap handler ------------------------------------------------------
.balign 4
m_trap:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  li t0, 9
  beq s4, t0, verdict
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

verdict:
  PRV msg_res, s7
  li t0, CORRECT
  beq s7, t0, verdict_pass
  li t0, WRONG
  beq s7, t0, verdict_bug
  la a0, msg_other
  call puts
  j halt
verdict_pass:
  la a0, msg_pass
  call puts
  j halt
verdict_bug:
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:     .asciz "IN_M\n"
msg_hs:    .asciz "IN_HS\n"
msg_mtrap: .asciz "M_TRAP cause/mepc/mtval:\n"
msg_res:   .asciz "HLV_D "
msg_err:   .asciz "ERROR pr3759 unexpected trap in HS\n"
msg_other: .asciz "ERROR pr3759 HLV.D returned an unexpected value\n"
msg_pass:  .asciz "PASS pr3759 misaligned HLV.D used vsatp+hgatp two-stage translation\n"
msg_bug:   .asciz "BUG pr3759 misaligned HLV.D used the HS satp translation (split uop lost H bits)\n"

.section .pt,"aw",@progbits
.balign 16384
g_root:                       # Sv39x4 root, 2048 entries
  .space 2*8
  .dword 0x20005001           # [2] 1GB pointer -> g_l1 @0x80014000
  .space (2048-3)*8
.balign 4096
g_l1:                         # 512 x 2MB leaves
  .dword 0x204800DF           # [0]    GPA 0x80000000 -> PA 0x81200000 (U=1)
  .space (0x80-1)*8
  .dword 0x205000DF           # [0x80] GPA 0x90000000 -> PA 0x81400000 (U=1)
  .space (512-0x81)*8
