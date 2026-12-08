# PR #3674: when the TLB raises a high-address exception from its pre-check
#           path, it must also overwrite resp.miss and resp.gpaddr.
#
# Bug version 18560912 (parent of the fix), TLB.scala perm_check:
#
#   when (RegNext(prepf || pregpf || preaf)) {
#     resp(idx).bits.excp(nDups).pf/gpf/af := ...   // exception bits set
#     resp(idx).bits.excp(nDups).vaNeedExt := false.B
#     // (nothing writes resp(idx).bits.miss / .gpaddr)
#   } .otherwise { ... }
#
# resp.miss keeps the value computed by the TLB read (a miss, because the
# truncated VPN matches no entry) and resp.gpaddr keeps the garbage value
# derived from the stale gvpn register.  The LSU gates the fault with
# `!tlb_miss` and therefore suppresses it; the request is sent to the PTW
# with the *truncated* address, and the trap (if any) carries a bogus htval.
#
# The fix (a94d0aba) adds
#
#   resp(idx).bits.miss := false.B
#   resp(idx).bits.gpaddr(nDups) := RegNext(req(idx).bits.fullva)
#
# so the pre-check fault is delivered directly with htval = fullva >> 2.
#
# Test: HS mode, vsatp = Bare, hgatp = Sv39x4 (16 KiB root at 0x80010000).
# The G-stage maps only GPA 4 KiB page 0 -> PA 0x80020000, where the test
# wrote the byte 0x42.  Execute
#
#     hlv.b t1, (t0)        with t0 = 0x8000_0000_0000_0000
#
#   - TLB s2xlate = onlyStage2, Sv39x4 -> pregpf = (fullva[63:41] != 0) = 1.
#   - fixed RTL: pre-check gpf delivered directly (resp.miss forced 0),
#                load guest page fault (scause 21), stval = fullva,
#                htval = fullva >> 2 = 0x2000_0000_0000_0000   -> PASS
#   - buggy RTL: the exception bits are set but resp.miss stays 1, so the
#                LSU suppresses the fault and asks the PTW to translate the
#                *truncated* address (GPA 0).  That walk succeeds via the
#                mapping below; the replayed load (checkfullva = 0 on the
#                replay port) hits the fresh TLB entry and returns 0x42
#                with no exception at all.                        -> BUG
#
# Verdict: scause == 21 && htval == 0x2000000000000000 -> PASS pr3674
#include "common.inc"
.option norvc
.option arch, +h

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
  csrw mie, zero

  # PMP entry 0 TOR [0, 2^56), R/W/X: HS data/fetch pass
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # delegate load guest page fault (21) so the fault is taken in HS
  li t0, (1<<21)
  csrw medeleg, t0

  # mstatus.MPP = S, then mret -> HS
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
  # hstatus.SPVP = 1: the HLV translate runs with S privileges, so the S2
  # leaf below may keep U=0
  li t0, (1<<8)
  csrs hstatus, t0

  # VS-stage translation off (vsatp stays Bare at reset): the HLV guest
  # virtual address is used directly as the guest physical address, so the
  # TLB request is onlyStage2.
  csrr s2, vsatp
  PRV msg_vsatp, s2

  # hgatp = Sv39x4, root at the 16 KiB aligned .pt section (all zero)
  la t0, g_root
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  csrr s3, hgatp
  PRV msg_hgatp, s3
  csrr s4, hstatus
  PRV msg_hstatus, s4

  # data behind the truncated GPA 0: the buggy RTL only succeeds on this
  # load when it walks the truncated (GPA 0) address handed to the PTW.
  li t0, 0x80020000
  li t1, 0x42
  sb t1, 0(t0)

  # load base: 0x8000_0000_0000_0000 (fullva[63:41] != 0)
  li t0, 1
  slli t0, t0, 63
  mv s6, t0                   # keep it: puts clobbers t0
  PRV msg_addr, s6

  # guest load: must raise a load guest page fault with htval = fullva >> 2
  hlv.b t1, (s6)

  # unexpected: the load returned without an exception
  la a0, msg_noexcept
  call puts
  PRV msg_data, t1
  la a0, msg_bug
  call puts
  j halt

# ---- HS trap handler (cause from HS, direct mode) ----------------------
.balign 4
hs_trap:
  csrr s7, scause
  csrr s8, sepc
  csrr s9, stval
  csrr s10, 0x643             # htval
  la a0, msg_htrap
  call puts
  PRV msg_scause, s7
  PRV msg_sepc, s8
  PRV msg_stval, s9
  PRV msg_htval, s10

  li t0, 21                   # load guest page fault
  bne s7, t0, v_setup

  # fixed RTL: gpaddr = fullva -> htval = fullva >> 2
  li t0, 0x2000000000000000
  bne s10, t0, v_bug

  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt

v_setup:
  la a0, msg_setup
  call puts
  j halt

m_trap:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt

.section .rodata
msg_hs:       .asciz "IN_HS\n"
msg_vsatp:    .asciz "vsatp   "
msg_hgatp:    .asciz "hgatp   "
msg_hstatus:  .asciz "hstatus "
msg_addr:     .asciz "hlv_addr "
msg_noexcept: .asciz "NO_EXCEPTION\n"
msg_data:     .asciz "loaded_data "
msg_htrap:    .asciz "H_TRAP\n"
msg_scause:   .asciz "scause  "
msg_sepc:     .asciz "sepc    "
msg_stval:    .asciz "stval   "
msg_htval:    .asciz "htval   "
msg_pass:     .asciz "PASS pr3674 high-address guest page fault delivered with htval = fullva>>2\n"
msg_bug:      .asciz "BUG pr3674 high-address exception lost its gpaddr (pre-check did not overwrite resp)\n"
msg_setup:    .asciz "SETUP pr3674 unexpected scause\n"
msg_mtrap:    .asciz "M_TRAP "

# ---- G-stage tables (Sv39x4): 16 KiB root + two 4 KiB levels ----------
# only GPA page 0 -> PA 0x80020000 is mapped; the rest is invalid (the
# fixed RTL never consults them, the buggy one walks GPA 0).
# PTE flag bits: V=0x01 R=0x02 W=0x04 X=0x08 U=0x10 G=0x20 A=0x40 D=0x80
.section .pt,"aw",@progbits
.balign 16384
g_root:                               # 0x80010000, Sv39x4 root (2048 entries)
  .dword 0x20005001                   # [0] -> g_l1 @0x80014000
  .space 16376
.balign 4096
g_l1:                                 # 0x80014000
  .dword 0x20005401                   # [0] -> g_l0 @0x80015000
  .space 4088
.balign 4096
g_l0:                                 # 0x80015000
  .dword 0x200080CF                   # [0] 4KB leaf -> PA 0x80020000, R/W/X, A/D
  .space 4088
