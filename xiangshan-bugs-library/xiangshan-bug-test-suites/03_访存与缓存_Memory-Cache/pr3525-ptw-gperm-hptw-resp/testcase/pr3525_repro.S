# #3525 repro: the PTW's "G-stage permission fail" (g_perm_fail, the
#              implicit-load check on the G-stage PTE that backs a VS
#              page-table page) was kept in a separate register and only
#              folded into guestFault / normal_resp; it was NOT written
#              back into the hptw_resp that the PTW returns to the L1TLB.
#              The fix folds it into hptw_pageFault and sets
#              hptw_resp.gpf := h_resp.gpf || g_perm_fail.
#
# All-stage translation: vsatp = Sv39, hgatp = Sv39x4, MXR = 0.
# VS fetch at VA 0x40000000 (VS-S mode), VS root page at GPA 0x90000000
# backed by a G-stage leaf with R = 0, W = 0, X = 1 (execute-only).
# Fetching the VS root page (a page-table page) is an implicit LOAD, so the
# walk must abort with a guest page fault reported for the original access
# type (instruction fetch -> cause 20).
#
#   G-stage (Sv39x4, root @0x80010000):
#     root[1]      1GB leaf -> PA 0x40000000                 (UART)
#     root[2]    -> g_l1 @0x80011000
#       g_l1[0]    2MB leaf -> PA 0x80000000                 (code/stack/pt)
#       g_l1[0x80]-> g_l0 @0x80012000                        (GPA 0x90000000-0x901FFFFF)
#         g_l0[0]  4KB leaf -> PA 0x80013000  X only, R = 0  <-- bad G-stage PTE
#
#   VS root page (GPA 0x90000000 -> PA 0x80013000), vsatp.ppn = 0x90000:
#     vs_root[0] = addi a3, x0, 0x525   (marker: only reachable through
#                                         the bogus translation)
#     vs_root[1] = ebreak               (only the buggy version fetches this)
#   Both words are never read as VS PTEs on either RTL: the walk aborts while
#   fetching the root page itself, before any VS PTE is used.
#
# The g_perm_fail check lives in the PTW's "walk" hptw channel
# (w_hptw_resp), not in the LLPTW channel, so the bad G-stage leaf is put on
# the VS *root* page (fetched by the PTW itself, pte_valid = 0 -> the PTW
# returns a fake s1 PTE whose permissions are all set).
#   buggy RTL : guestFault=1 aborts the walk, but hptw_resp.gpf stays 0 and
#               the fake s1 PTE has no s1 pf; the L1ITLB sees g_perm.x = 1,
#               g_perm.pf = 0 -> no fault at all -> the fetch goes through
#               the bogus PPN (s2 leaf PPN = 0x80013, offset 0), executes
#               addi a3,0x525 then the ebreak at PA 0x80013004; the ebreak
#               from VS lands in M with mcause=3, mepc=0x40000004, a3=0x525
#   fixed RTL : hptw_resp.gpf = 1 -> the L1ITLB raises an instruction
#               guest-page fault (cause 20) on the VS fetch
#include "common.inc"
.option norvc

.equ VS_ENTRY_VA, 0x0000000040000000
.equ LANDING_PA,  0x0000000080013000

.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80200000
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  li t0, 0x00B0B004          # bits 2, 12, 13, 15, 20, 21, 23 -> HS
  csrw medeleg, t0
  csrw mideleg, zero
  la a0, msg_m
  call puts
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  la t0, hs_trap
  csrw stvec, t0
  csrw satp, zero               # HS: identity (PA direct)

  la t0, root_tbl
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  li t0, (8 << 60)
  li t1, 0x90000                # vsatp.ppn = 0x90000 (VS root @GPA 0x90000000)
  or t0, t0, t1
  csrw vsatp, t0
  .word 0x62000073              # hfence.gvma zero, zero
  sfence.vma zero, zero

  csrr s8, hgatp
  PRV msg_hgatp, s8
  csrr s8, vsatp
  PRV msg_vsatp, s8
  li t0, LANDING_PA
  ld s8, 0(t0)                  # the word the buggy fetch would execute
  PRV msg_landing, s8

# ---- enter VS at VA 0x40000000 -----------------------------------------
  li t0, (1<<7)                 # hstatus.SPV = 1
  csrs hstatus, t0
  li t0, (1<<8)                 # sstatus.SPP = 1 (VS-S)
  csrs sstatus, t0
  li t0, (1<<1)                 # sstatus.SIE = 0
  csrc sstatus, t0
  li t0, VS_ENTRY_VA
  csrw sepc, t0
  sret

# ---- HS trap handler ----------------------------------------------------
hs_trap:
  csrr t0, scause
  li t1, 20                     # instruction guest-page fault
  beq t0, t1, h_gpf
  la a0, msg_hother
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  la a0, msg_bug
  call puts
  j halt

h_gpf:
  la a0, msg_gpf
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  csrr a0, htval
  call puthex
  la a0, msg_pass
  call puts
  j halt

# ---- M trap handler -----------------------------------------------------
# ebreak from VS is not delegated to HS on this RTL; it lands here with
# mcause = 3 and mepc = the VS VA.  That only happens if the VS fetch at
# 0x40000000 got a fault-free translation and executed the ebreak placed at
# PA 0x80013000 (vs_root[0..1]) -- i.e. the bug fired.  a3 then reads 0x525.
m_trap:
  csrr t0, mcause
  li t1, 3
  bne t0, t1, m_other
  csrr t1, mepc
  li t2, VS_ENTRY_VA
  sub t3, t1, t2
  li t4, 4
  bgtu t3, t4, m_other
  j m_vsran
m_other:
  la a0, msg_mother
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  la a0, msg_bug
  call puts
  j halt
m_vsran:
  la a0, msg_vsran
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  mv a0, a3
  call puthex
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:       .asciz "IN_M\n"
msg_hs:      .asciz "IN_HS\n"
msg_hgatp:   .asciz "HGATP "
msg_vsatp:   .asciz "VSATP "
msg_landing: .asciz "LAND "
msg_gpf:     .asciz "H_GPF "
msg_hother:  .asciz "H_OTHER "
msg_vsran:   .asciz "VS_RAN "
msg_mother:  .asciz "M_OTHER "
msg_pass:    .asciz "PASS pr3525\n"
msg_bug:     .asciz "BUG pr3525\n"

.section .pt,"aw",@progbits
.balign 4096
root_tbl:                       # 0x80010000
  .space 1*8
  .dword 0x100000DF             # root[1] 1GB -> PA 0x40000000 (UART)
  .dword 0x20004401             # root[2] -> g_l1 @0x80011000
  .space (512-3)*8
.balign 4096
g_l1:                           # 0x80011000
  .dword 0x200000DF             # g_l1[0] 2MB -> PA 0x80000000 RWXU
  .space (0x80-1)*8
  .dword 0x20004801             # g_l1[0x80] -> g_l0 @0x80012000
  .space (512-0x81)*8
.balign 4096
g_l0:                           # 0x80012000
  .dword 0x20004CD9             # g_l0[0] 4KB -> PA 0x80013000 X only (R=0,W=0,X=1,U=1,A=1,D=1)
  .space (512-1)*8
.balign 4096
vs_root:                        # 0x80013000, GPA 0x90000000
  .word  0x52500693             # +0: addi a3, x0, 0x525  <- executed only by
                                #     the buggy version (fetch lands here)
  .word  0x00100073             # +4: ebreak
  .space (512-2)*4
