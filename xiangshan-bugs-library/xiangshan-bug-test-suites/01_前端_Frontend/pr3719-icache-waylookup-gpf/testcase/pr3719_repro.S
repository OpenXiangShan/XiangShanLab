# PR #3719: ICache WayLookup drops a pending gpf payload, so the second
#           guest-page fault of a fetch stream reaches the trap handler with
#           htval = 0 instead of the real GPA.
#
# WayLookup (pre-fix, commit 753370f8) keeps ONE pending gpf payload
# (gpaddr + isForVSnonLeafPTE) beside the queue and only clears it on
# io.flush:
#
#   when(io.write.fire) {
#     entries(writePtr.value) := io.write.bits.entry
#     when(!gpf_entry.valid && write has gpf) { save gpf; gpfPtr := writePtr }
#   }
#   read.bits.gpf := Mux(readPtr === gpfPtr && gpf_entry.valid, gpf_entry.bits, 0)
#
# The commit message (fix b7a4433d) describes the failure:
#   1. a 34B fetch block whose first 32B are RVC instructions and whose last
#      2B cross a page boundary with a gpf (doubleline request, second port
#      faults, but no instruction of the block uses the second line);
#   2. the IFU sends at most 16 instructions, so the faulting 2B is dropped
#      and no flush is generated;
#   3. the next fetch block again has a gpf; WayLookup considers its gpaddr
#      redundant (gpf_entry.valid still set) and discards it;
#   4. the instruction with the gpf reaches the backend without a correct
#      gpaddr (GPAMem gets 0), so htval/mtval2 = 0.
#
# Trigger requirements (verified by experiment):
#   - The wayLookup must be NON-EMPTY when the second faulting block is
#     written, otherwise the write bypasses the queue and the read carries
#     the correct gpaddr anyway.  A freshly redirected fetch stream has an
#     empty queue (each request is bypassed), so a single page-end window is
#     NOT enough.  The program therefore runs a long c.nop sled (1776
#     instructions) inside the mapped identity page first, which puts the
#     FTQ/IPrefetch pipeline in steady state with pending wayLookup entries
#     when the window at 0x80000FE0 is fetched.
#
# Scenario (M -> HS -> VS, vsatp=Bare, hgatp=Sv39x4):
#   G-stage maps only the 4KB page 0x80000000 (identity, U=1) and leaves
#   page 0x80001000 invalid.  HS sret's to VS at 0x80000200; VS runs the
#   c.nop sled up to 0x80000FDF, then 16 RVC nops fill [0x80000FE0,
#   0x80001000).  The fetch at 0x80001000 must raise an instruction
#   guest-page fault (scause 20); its htval must be the GPA 0x80001000 >> 2
#   = 0x20000400.
#
#   buggy  753370f8: second faulting block's gpaddr is dropped
#                    -> htval = 0            -> BUG pr3719
#   fixed  b7a4433d: pending payload is stalled, then delivered
#                    -> htval = 0x20000400   -> PASS pr3719
#
# The verdict is printed in the HS trap handler (no HS->M ecall: on these
# RTLs the ecall after a VS trap stalls before the M handler can print).
#include "common.inc"
.option rvc
.option norelax
.option arch, +h

.equ CSR_MEDELEG, 0x302
.equ CSR_HEDELEG, 0x602
.equ CSR_HSTATUS, 0x600
.equ CSR_HGATP,   0x680
.equ CSR_VSATP,   0x280
.equ CSR_HTVAL,   0x643

# Sled start (VS entry) and the page-boundary window inside page 0x80000000
.equ VS_START,  0x80000200
.equ VS_WINDOW, 0x80000FE0
.equ GOOD_HTVAL, 0x20000400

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

  # delegate instruction guest-page fault (20) to HS; nothing to VS
  li t0, (1<<20)
  csrw CSR_MEDELEG, t0
  csrw CSR_HEDELEG, zero

  la a0, msg_m
  call puts

  # ---- G-stage: Sv39x4 root at g_root; root[2] -> g_l1, g_l1[0] -> g_l0,
  #      g_l0[0] maps 0x80000000, g_l0[1] is invalid (page 0x80001000).
  la t0, g_root
  srli t0, t0, 12
  li t1, (8 << 60)            # Sv39x4
  or t0, t0, t1
  csrw CSR_HGATP, t0

  fence
  .word 0x12000073            # sfence.vma zero, zero
  .word 0x62000073            # hfence.gvma zero, zero
  fence.i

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
  csrw CSR_VSATP, zero        # VS-stage off: VS VA == GPA

  li t0, (1<<7)               # hstatus.SPV = 1
  csrs CSR_HSTATUS, t0
  li t0, (1<<8)               # sstatus.SPP = 1
  csrs sstatus, t0
  li t0, (1<<1)               # sstatus.SIE = 0
  csrc sstatus, t0
  li t0, VS_START
  csrw sepc, t0
  sret

# ---- long RVC nop sled: keeps the FTQ/IPrefetch pipeline in steady state
#      so the wayLookup has pending entries when the window is fetched.
.org 0x200
.rept 1776
  c.nop
.endr

# ---- 16 RVC nops occupying [0x80000FE0, 0x80001000); the next fetch block
#      starts at 0x80001000, which the G-stage does not map. ----------------
.org 0xFE0
.globl vs_window
vs_window:
.rept 16
  c.nop
.endr

# ---- HS trap handler (fetched in HS mode: satp/hgatp do not apply) --------
.org 0x1000
hs_trap:
  csrr s4, scause
  csrr s5, sepc
  csrr s6, stval
  csrr s7, CSR_HTVAL
  la a0, msg_trap
  call puts
  mv a0, s4
  call puthex
  mv a0, s5
  call puthex
  mv a0, s6
  call puthex
  mv a0, s7
  call puthex

  li t0, 20                   # instruction guest-page fault
  bne s4, t0, verdict_err
  li t0, GOOD_HTVAL
  beq s7, t0, verdict_pass
  beqz s7, verdict_bug
  j verdict_bug               # any other htval is also a wrong gpaddr
verdict_pass:
  la a0, msg_pass
  call puts
  j halt
verdict_bug:
  la a0, msg_bug
  call puts
  j halt
verdict_err:
  la a0, msg_err
  call puts
  j halt

# ---- M trap handler (unexpected trap: print and halt) --------------------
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
msg_m:     .asciz "IN_M\n"
msg_hs:    .asciz "IN_HS\n"
msg_trap:  .asciz "H_TRAP "
msg_mtrap: .asciz "M_TRAP "
msg_pass:  .asciz "PASS pr3719 instruction guest-page fault carries the correct gpaddr (htval = 0x20000400)\n"
msg_bug:   .asciz "BUG pr3719 instruction guest-page fault loses the pending gpaddr (htval = 0)\n"
msg_err:   .asciz "ERROR pr3719 unexpected trap cause\n"

.section .pt,"aw",@progbits
.balign 16384
g_root:                       # Sv39x4 root, 2048 entries (16KB)
  .space 2*8
  .dword (0x80014 << 10) | 0x1   # [2] -> L1 table at 0x80014000
  .space (2048-3)*8
.balign 4096
g_l1:                         # level 1, 512 entries (2MB granularity)
  .dword (0x80015 << 10) | 0x1   # [0] -> L0 table at 0x80015000
  .space (512-1)*8
.balign 4096
g_l0:                         # level 0, 512 entries (4KB granularity)
  .dword (0x80000 << 10) | 0xDF  # [0] 0x80000000 -> 0x80000000, V R W X U A D (G-stage 需 U=1)
  .dword 0                       # [1] invalid: page 0x80001000 faults
  .space (512-2)*8
