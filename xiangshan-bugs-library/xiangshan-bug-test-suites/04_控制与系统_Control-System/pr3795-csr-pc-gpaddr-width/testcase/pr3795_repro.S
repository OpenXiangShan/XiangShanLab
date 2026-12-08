# PR #3795: the frontend carried the instruction-fetch guest-physical
#           address (GPA) in GPAddrBits (50) wide signals
#           (ICacheMainPipeResp.gpaddr / WayLookupGPFEntry.gpaddr /
#           IFU.mmio_resend_gpaddr / CSREvent trapPcGPA), and the HS trap
#           entry did SignExt(trapPcGPA, XLEN).  mtval2 (htval) is an XLEN
#           register that must receive the full, sign-free GPA >> 2.
#           Fix dd980d61 adds PAddrBitsMax = 56, widens the whole frontend
#           fetch-GPF path and drops the SignExt.
#
# Scenario (M -> HS -> VS): a VS-stage 1GB megapage at level 2 whose PPN has
# bit 37 set.  Keeping the VS walk single-level avoids the intermediate
# page-table GPAs (the old design's sector-GVPN path reports those instead of
# the final GPA), so the first fault the walker sees is the out-of-range
# Sv39x4 GPA itself:
#   hgatp = Sv39x4, root at PA 0x8001_0000
#     g_root[2] = 1GB identity G leaf (PPN 0x80000, U A D set)
#   vsatp = Sv39, root at GPA/PA 0x8001_4000
#     vs_root[1] = 1GB VS leaf, PPN 0x20_0000_0000 (bit 37), V R W X A D
#   sret -> VS, sepc = 0x4000_2000
#
#   Stage-1 GPA for VA 0x4000_2000 (vpn[2]=1, offset 0x2000):
#     GPA = (PPN << 12) | VA[29:0] = 2^49 + 0x2000 = 0x0002_0000_0000_2000
#   Sv39x4 allows only a 41-bit GPA -> instruction guest-page fault, and
#   the detected GPA must be written as GPA >> 2:
#     fixed : 0x0002_0000_0000_2000 >> 2 = 0x0000_8000_0000_0800
#     buggy : SignExt(50-bit 0x0002_0000_0000_2000, 64) >> 2
#              = 0xFFFE_0000_0000_2000 >> 2 = 0x3FFF_8000_0000_0800
#   (bit 49 of the GPA is treated as a sign bit by the old SignExt.)
#
# Verdict: htval == 0x0000800000000800 -> PASS (fixed)
#          htval == 0x3FFF800000000800 -> BUG (buggy, sign-extended)
#          otherwise                   -> ERROR (setup/translation problem)
#include "common.inc"
.option norvc

.equ G_ROOT_PA,  0x80010000
.equ VS_ROOT_PA, 0x80014000
.equ VS_L1_PA,   0x80015000
.equ VS_L0_PA,   0x80016000
.equ VA_CODE,    0x40002000
.equ HTVAL_FIX,  0x0000800000000800
.equ HTVAL_BUG,  0x3FFF800000000800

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
  li t0, (1<<20)              # delegate IGpf to HS
  csrw medeleg, t0
  la a0, msg_m
  call puts
  li t0, 0x1800               # clear MPP
  csrc mstatus, t0
  li t0, (1<<11)              # MPP = S (HS)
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
  la t0, g_root
  srli t0, t0, 12
  li t1, (8 << 60)            # Sv39x4
  or t0, t0, t1
  csrw hgatp, t0
  csrr s8, hgatp
  PRV msg_hgatp, s8
  li t0, 0x80014              # VS root GPA 0x80014000
  li t1, (8 << 60)            # Sv39
  or t0, t0, t1
  csrw vsatp, t0
  csrr s8, vsatp
  PRV msg_vsatp, s8
  fence
  .word 0x12000073            # sfence.vma zero, zero
  .word 0x62000073            # hfence.gvma zero, zero
  fence.i

  li t0, (1<<7)               # hstatus.SPV = 1
  csrs hstatus, t0
  li t0, (1<<8)               # sstatus.SPP = 1 (VS mode after sret)
  csrs sstatus, t0
  li t0, (1<<1)               # sstatus.SIE = 0
  csrc sstatus, t0
  li t0, VA_CODE
  csrw sepc, t0
  sret

# ---- HS trap handler: the VS fetch must fault with IGpf (20) -------------
.balign 4
hs_trap:
  csrr s4, scause
  csrr s5, sepc
  csrr s6, stval
  csrr s7, 0x643              # htval = GPA >> 2
  la a0, msg_trap
  call puts
  PRV msg_scause, s4
  PRV msg_sepc, s5
  PRV msg_stval, s6
  PRV msg_htval, s7
  ecall                       # -> M, mcause 9

# ---- M trap handler ------------------------------------------------------
.balign 4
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
  j halt

# ---- verdict -------------------------------------------------------------
.balign 4
verdict:
  li t0, 20                   # SCause must be instruction guest page fault
  bne s4, t0, verdict_err
  li t0, HTVAL_FIX
  beq s7, t0, verdict_pass
  li t0, HTVAL_BUG
  beq s7, t0, verdict_bug
verdict_err:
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
msg_trap:   .asciz "HS_TRAP\n"
msg_scause: .asciz "SCAUSE "
msg_sepc:   .asciz "SEPC "
msg_stval:  .asciz "STVAL "
msg_htval:  .asciz "HTVAL "
msg_mtrap:  .asciz "FAIL_MTRAP "
msg_pass:   .asciz "PASS pr3795 fetch-GPF htval = zero-extended full GPA >> 2 (bit49 not a sign bit)\n"
msg_bug:    .asciz "BUG pr3795 fetch-GPF htval sign-extended from GPAddrBits=50, bit49 treated as sign\n"
msg_err:    .asciz "ERROR pr3795 setup/translation produced an unexpected htval\n"

.section .pt,"aw",@progbits
.balign 16384
g_root:                       # Sv39x4 root, 2048 entries
  .space 2*8
  .dword 0x200000DF           # [2] 1GB identity G leaf, PPN 0x80000, U A D
                              #     (G-stage leaf needs U=1: PteBundle.isGpf
                              #      raises gpf when !perm.u)
  .space (2048-3)*8
.balign 4096
vs_root:                      # VS root, 512 entries (GPA/PA 0x80014000)
  .space 1*8
  .dword 0x8000000000CF       # [1] 1GB VS leaf, PPN 0x2000000000 (bit37), V R W X A D
  .space (512-2)*8
# vs_l1 / vs_l0 are unused in this variant (kept only so the image layout of
# earlier variants is unchanged); the VS walk terminates in the root.
.balign 4096
vs_l1:                        # unused
  .dword 0x200058001
  .space (512-1)*8
.balign 4096
vs_l0:                        # unused
  .space 2*8
  .dword 0x8000000000CF
  .space (512-3)*8
