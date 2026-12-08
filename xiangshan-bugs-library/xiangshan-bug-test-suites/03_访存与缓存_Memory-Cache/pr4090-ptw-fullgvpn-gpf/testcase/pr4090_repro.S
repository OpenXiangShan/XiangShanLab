# PR #4090: PTW 的 full_gvpn 在 mem.resp.fire 当拍采样，而 mem.resp.data
#           要下一拍才有效，导致 allStage 走页时 GPF 检查用了“上一级”的
#           PTE.PPN，漏报/误报 guest page fault。
#
# 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/4090
# 缺陷 RTL：0a84afd5（父提交）；修复 RTL：486397003
#
# 修复点（src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala，PTW 类）：
#   改前：
#     val full_gvpn = Reg(UInt(ptePPNLen.W))
#     ...
#     when(mem.resp.fire && w_mem_resp === false.B) {
#       ...
#       full_gvpn := pte.getPPN()      // 这一拍 mem.resp.bits 还是上一次的数据
#     }
#   改后：
#     val update_full_gvpn_mem_resp = RegInit(false.B)
#     val full_gvpn_reg  = Reg(UInt(ptePPNLen.W))
#     val full_gvpn_wire = pte.getPPN()
#     val full_gvpn = Mux(update_full_gvpn_mem_resp, full_gvpn_wire, full_gvpn_reg)
#     when(mem.resp.fire && w_mem_resp === false.B) {
#       ...; update_full_gvpn_mem_resp := true.B      // 下一拍照常采样新数据
#     }
#     when(update_full_gvpn_mem_resp) {
#       update_full_gvpn_mem_resp := false.B
#       full_gvpn_reg := pte.getPPN()
#     }
#   gvpn_gpf = ... full_gvpn(43, GPAddrBitsSv39x4-offLen=29) =/= 0 ... 用的是
#   full_gvpn；于是改前在 offset 拍（mem_addr_update 周期）用的是旧 PTE 的
#   PPN（上一级表指针，低位为 0），改后用当拍数据（真正的叶子 PTE.PPN）。
#
# 本程序的触发构造（M -> HS -> VS 两阶段翻译，hgatp = Sv39x4）：
#   vsatp = Sv39，根表 GPA 0x8000_1000：
#     root[1] = 指针 -> L1 表 GPA 0x8000_2000
#     L1[0]   = 2MB 叶子, PPN 0x80000   (VA 0x4000_0000.. -> GPA 0x8000_0000..)
#     L1[1]   = 2MB 叶子, PPN 0x2008_0000 即 GPA 0x200_8000_0000..
#               (PPN bit 29 = GPA bit 41 置位, 超出 Sv39x4 的 41 位 GPA 上限)
#   G-stage（hgatp Sv39x4，根表 16KB 对齐）：
#     root[2] = 指针 -> g_l1
#     g_l1[0] = 2MB 叶子 -> PA 0x8120_0000 (GPA 0x8000_0000..0x801F_FFFF)
#   所有 VS 页表页/代码页的 GPA 0x8000_xxxx 都落在这个 2MB 叶子内：
#     GPA 0x8000_1008 -> PA 0x8120_1008  (VS root[1])
#     GPA 0x8000_2008 -> PA 0x8120_2008  (VS L1[1])
#     GPA 0x8000_3000 -> PA 0x8120_3000  (VS 代码, VA 0x4000_3000)
#
#   VS stub 执行 `ld a1, 0(VA_BAD)`，VA_BAD = 0x4020_0100：
#     * 走页到 level 1 命中 L1[1]（2MB 叶子），PPN = 0x2008_0000；
#     * GPA = Cat(PPN[43:9], VA.vpn0=0) << 12 | 0x100 = 0x200_8000_0100；
#     * 改后（486397003）：offset 拍的 full_gvpn = 0x2008_0000，
#       bit29=1 -> gvpn_gpf=1 -> h_resp=fake_h_resp(gpf) -> VS 取数触发
#       load guest-page fault（HS scause = 21），不访问内存；
#     * 改前（0a84afd5）：full_gvpn 还是上一拍采样到的 VS root 指针 PPN
#       (0x80002, bit29=0) -> gvpn_gpf=0 -> 继续用 HPTW 走 G-stage：
#       HPTW 没有高位检查，按 gvpn[28:18]=2、gvpn[17:9]=0 索引到
#       g_root[2]/g_l1[0]，得到 PA 0x8120_0000，再加页内偏移 0x100 ->
#       成功读到 PA 0x8120_0100 的 D_BAD；VS 继续执行到 ecall
#       （HS scause = 10）。
#
#   D_BAD = 0x600D_DEEF 写在 PA 0x8120_0100。
#
# 判定：
#   改后（486397003）：HS scause = 21 且未执行取数 -> PASS pr4090
#   改前（0a84afd5）：HS scause = 10 且 a1 = D_BAD  -> BUG pr4090
#   其它（含对照不成立）-> ERROR pr4090
#include "common.inc"
.option norvc
.option arch, +h

.equ VS_ROOT_PA,  0x81201000       # GPA 0x80001000
.equ VS_L1_PA,    0x81202000       # GPA 0x80002000
.equ VS_CODE_PA,  0x81203000       # GPA 0x80003000
.equ D_BAD_PA,    0x81200100       # GPA 0x80000100
.equ VA_CODE,     0x40003000
.equ VA_BAD,      0x40200100
.equ D_BAD,       0x600DDEEF

.equ PTE_ROOT_L1, 0x0000000020000801   # PPN 0x80002, V
.equ PTE_L1_0,    0x00000000200000CF   # PPN 0x80000, 2MB leaf V R W X A D
.equ PTE_L1_1,    0x0000000080200000CF # PPN 0x20080000, 2MB leaf (GPA bit 41)
.equ PTE_G_L1_0,  0x00000000204800DF   # PPN 0x81200, 2MB leaf V R W X U A D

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
  li s3, 2                    # 0 = buggy, 1 = fixed, 2 = error
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  # delegate to HS: VS ecall (10), inst/load/store page fault (12,13,15),
  #                 inst/load guest page fault (20,21)
  li t0, (1<<10)|(1<<12)|(1<<13)|(1<<15)|(1<<20)|(1<<21)
  csrw medeleg, t0
  la a0, msg_m
  call puts
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)              # MPP = S
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  la t0, hs_trap
  csrw stvec, t0
  csrw satp, zero

# ---- zero the VS root and L1 tables (512 entries each) -------------------
  li t0, VS_ROOT_PA
  li t2, 1024
1:
  sd zero, 0(t0)
  addi t0, t0, 8
  addi t2, t2, -1
  bnez t2, 1b

# ---- VS page table -------------------------------------------------------
  li t0, VS_ROOT_PA
  li t1, PTE_ROOT_L1
  sd t1, 8(t0)                # root[1] -> L1 table
  li t0, VS_L1_PA
  li t1, PTE_L1_0
  sd t1, 0(t0)                # L1[0]: VA 0x4000_0000.. -> GPA 0x8000_0000..
  li t1, PTE_L1_1
  sd t1, 8(t0)                # L1[1]: VA 0x4020_0000.. -> GPA 0x2_0080_0000..

# ---- G-stage tables (root/l1 live in .pt, zero-initialised) --------------
  la t0, g_root
  la t1, g_l1
  srli t1, t1, 12
  slli t1, t1, 10
  ori t1, t1, 1               # pointer PTE -> g_l1
  sd t1, 16(t0)               # g_root[2] (GPA 0x8000_0000..0xBFFF_FFFF)
  la t0, g_l1
  li t1, PTE_G_L1_0
  sd t1, 0(t0)                # g_l1[0]: GPA 0x8000_0000..0x801F_FFFF

# ---- copy the VS stub to PA 0x81203000 -----------------------------------
  la t0, stub_start
  la t1, stub_end
  sub t1, t1, t0
  li t2, VS_CODE_PA
  mv t3, t0
  mv t4, t1
2:
  beqz t4, 3f
  lbu t5, 0(t3)
  sb t5, 0(t2)
  addi t3, t3, 1
  addi t2, t2, 1
  addi t4, t4, -1
  j 2b
3:

# ---- the data the buggy version will read --------------------------------
  li t0, D_BAD_PA
  li t1, D_BAD
  sd t1, 0(t0)

  fence
  .word 0x12000073            # sfence.vma zero, zero
  .word 0x62000073            # hfence.gvma zero, zero
  fence.i

  la t0, g_root
  srli t0, t0, 12
  li t1, (8 << 60)            # Sv39x4
  or t0, t0, t1
  csrw hgatp, t0
  csrr s8, hgatp
  PRV msg_hgatp, s8

  li t0, (0x80001)            # VS root GPA 0x8000_1000
  li t1, (8 << 60)            # Sv39
  or t0, t0, t1
  csrw vsatp, t0
  csrr s8, vsatp
  PRV msg_vsatp, s8

  li t0, (1<<7)               # hstatus.SPV = 1
  csrs hstatus, t0
  li t0, (1<<8)               # sstatus.SPP = 1 (VS-S)
  csrs sstatus, t0
  li t0, (1<<1)               # sstatus.SIE = 0
  csrc sstatus, t0
  li t0, VA_CODE
  csrw sepc, t0
  sret

# ---- VS stub template (position independent, copied to PA 0x81203000) ----
.balign 4
stub_start:
  li t0, VA_BAD
  ld a1, 0(t0)                # fixed: guest-page fault; buggy: a1 = D_BAD
  ecall                       # VS ecall -> HS (scause 10)
  j .
stub_end:
.balign 4

# ---- HS trap handler -----------------------------------------------------
hs_trap:
  csrr s4, scause
  mv s5, a1                   # keep the loaded value (puts clobbers a0/a1)
  la a0, msg_trap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  csrr a0, 0x643              # htval
  call puthex
  li t0, 21                   # load guest-page fault -> fixed
  beq s4, t0, hs_gpf
  li t0, 10                   # VS ecall -> buggy let the load through
  beq s4, t0, hs_ecall
  li s3, 2
  j hs_done
hs_gpf:
  li s3, 1
  j hs_done
hs_ecall:
  li t1, D_BAD
  beq s5, t1, 4f
  li s3, 2                    # ecall but wrong data -> setup/translation error
  j hs_done
4:
  li s3, 0
hs_done:
  ecall                       # mcause 9 -> M verdict

# ---- M trap handler ------------------------------------------------------
m_trap:
  csrr t0, mcause
  li t1, 9
  beq t0, t1, verdict
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt

# ---- verdict -------------------------------------------------------------
verdict:
  PRV msg_sc, s4
  PRV msg_flag, s3
  li t0, 1
  beq s3, t0, verdict_pass
  li t0, 0
  beq s3, t0, verdict_bug
  la a0, msg_err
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
msg_m:      .asciz "IN_M\n"
msg_hs:     .asciz "IN_HS\n"
msg_hgatp:  .asciz "HGATP "
msg_vsatp:  .asciz "VSATP "
msg_trap:   .asciz "H_TRAP "
msg_mtrap:  .asciz "M_TRAP "
msg_sc:     .asciz "SCAUSE "
msg_flag:   .asciz "RESULT "
msg_pass:   .asciz "PASS pr4090 allStage GPF check uses the fresh leaf PPN, high GPA bit 41 raises a guest page fault\n"
msg_bug:    .asciz "BUG pr4090 stale full_gvpn misses the guest page fault, the bad load reads low-GPA memory\n"
msg_err:    .asciz "ERROR pr4090 setup or translation failed\n"

.section .pt,"aw",@progbits
.balign 16384
g_root:                       # Sv39x4 root, 2048 entries (entry [2] filled at runtime)
  .space 2048*8
.balign 4096
g_l1:                         # 512 x 2MB leaves (entry [0] filled at runtime)
  .space 512*8
