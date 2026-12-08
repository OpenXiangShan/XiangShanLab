# PR #3699: all exceptions raised by LoadMisalignBuffer must overwrite the
#           load-exception buffer; split loads must carry the original fullva.
#
# Bug version be3320d9 (parent of the fix):
#
#   LoadMisalignBuffer (s_split):
#     new128Load.fullva / lowAddrLoad.fullva / highAddrLoad.fullva are never
#     assigned, so every split request carries fullva = 0.
#     overwriteExpBuf := req_valid && cross16BytesBoundary &&
#                        globalException && curPtr === 1
#     -> for a misaligned request that does NOT cross a 16-byte boundary the
#        trap address comes from the load-exception buffer, which was filled
#        when the *original* request was issued - at a time when its TLB
#        lookup missed and no translation result (gpaddr, isForVSnonLeafPTE)
#        existed yet.  Only the misalign buffer's split request later performs
#        the real translation, so only it knows the guest physical address.
#   LoadUnit:
#     s0_tlb_fullva := s0_dcache_vaddr on the misalign-buffer port
#     -> the split request's fullva is the 16-byte-aligned split address.
#
# Fix 9abad712:
#     split loads get  fullva := req.fullva     (original full VA)
#     overwriteExpBuf := req_valid && globalException
#     overwriteVaddr := cross16B && curPtr==1 ? split vaddr : split fullva
#     LoadUnit mab port: s0_tlb_fullva := io.misalign_ldin.bits.fullva
#
# Test: a misaligned load in VS mode whose GPA page is unmapped (first touch).
#
#   M  : PMP allow-all, medeleg guest-page-fault (21) to HS, MPP=S -> mret.
#   HS : hstatus.SPVP=1, hgatp=Sv39x4 (16 KiB root at g_root):
#          GPA 0x8000_0000-0x801F_FFFF -> PA (code/data, 2 MiB leaf, U=1)
#          GPA 0x8020_0000-0x803F_FFFF -> invalid
#          GPA 0x4000_0000-0x407F_FFFF -> PA (UART, 2 MiB leaf, U=1)
#        (XiangShan's G-stage isGpf unconditionally requires the U bit on a
#         G-stage leaf, for HPTW page-table reads as well as the final
#         translation, so every G leaf must be built with U=1.)
#        vsatp = Bare; sfence.vma; then sret into VS-mode S (SPV=1, SPP=1).
#   VS : execute
#          ld  t1, 0(s6)        with s6 = 0x8020_0004
#        (8-byte load at offset 4: misaligned, does NOT cross a 16-byte block)
#
#   The original request raises loadAddrMisaligned but its TLB lookup misses;
#   the load is handed to the misalign buffer.  The split 128-bit load at
#   0x8020_0000 is the first request to translate that GPA page: the G-stage
#   walk hits the invalid L1[1] entry and raises a load guest page fault.
#
#   - fixed RTL: the misalign buffer overwrites the exception buffer from the
#     split response -> htval = GPA >> 2 = 0x0000_0000_2008_0000
#   - buggy RTL: the overwrite is skipped (non-crossing request); htval is
#     taken from the exception buffer captured at miss time, when the TLB
#     response carried no gpaddr (garbage / zero)              -> wrong htval
#
# Verdict: scause == 21 && htval == 0x20080000 -> PASS pr3699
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
  csrw medeleg, zero

  # PMP entry 0: TOR [0, 2^46), R/W/X (allow-all for HS/VS)
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # delegate guest page fault (21) to HS
  li t0, (1 << 21)
  csrw medeleg, t0

  # mstatus.MPP = S
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1 << 11)
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la t0, hs_trap
  csrw stvec, t0

  # hstatus.SPVP = 1: the guest runs with S privileges
  li t0, (1 << 8)
  csrs hstatus, t0

  # hgatp = Sv39x4, root at the 16 KiB aligned .pt section
  la t0, g_root
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw hgatp, t0

  # vsatp = Bare (reset value); make sure the target GPA page is first-touch
  sfence.vma zero, zero

  csrr s2, vsatp
  PRV msg_vsatp, s2
  csrr s3, hgatp
  PRV msg_hgatp, s3
  csrr s4, hstatus
  PRV msg_hstatus, s4

  # enter VS mode (hstatus.SPV = 1, sstatus.SPP = 1 -> VS-mode S)
  li t0, (1 << 7)
  csrs hstatus, t0
  li t0, (1 << 8)
  csrs sstatus, t0
  la t0, guest_entry
  csrw sepc, t0
  sret

# ---- VS-mode guest ------------------------------------------------------
guest_entry:
  la a0, msg_vs
  call puts
  li s6, 0x80200004           # GPA page 0x80200000 is unmapped in the G-stage
  PRV msg_addr, s6

  # misaligned 8-byte load, stays inside one 16-byte block
  ld t1, 0(s6)

  # no exception: something is off with the setup
  la a0, msg_noexcept
  call puts
  PRV msg_data, t1
  j halt

# ---- HS trap handler (guest page fault delegated from M) ---------------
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

  li t0, 0x20080000           # GPA 0x80200000 >> 2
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
  csrr s1, mcause
  PRV msg_scause, s1
  csrr s2, mepc
  PRV msg_sepc, s2
  csrr s3, mtval
  PRV msg_stval, s3
  j halt

.section .rodata
msg_vsatp:   .asciz "vsatp   "
msg_hgatp:   .asciz "hgatp   "
msg_hstatus: .asciz "hstatus "
msg_vs:      .asciz "IN_VS\n"
msg_addr:    .asciz "addr    "
msg_noexcept:.asciz "NO_EXCEPTION\n"
msg_data:    .asciz "data    "
msg_htrap:   .asciz "H_TRAP\n"
msg_scause:  .asciz "scause  "
msg_sepc:    .asciz "sepc    "
msg_stval:   .asciz "stval   "
msg_htval:   .asciz "htval   "
msg_pass:    .asciz "PASS pr3699 misalign-buffer guest page fault reports htval from the split translation\n"
msg_bug:     .asciz "BUG pr3699 non-crossing misalign-buffer fault reuses the stale exception-buffer gpaddr\n"
msg_setup:   .asciz "SETUP pr3699 unexpected trap cause\n"
msg_mtrap:   .asciz "M_TRAP\n"

# ---- G-stage tables (Sv39x4) ------------------------------------------
# root: 2048 entries, 16 KiB; 2 MiB leaves at level 1.
# PTE flag bits: V=0x01 R=0x02 W=0x04 X=0x08 U=0x10 G=0x20 A=0x40 D=0x80
.section .pt,"aw",@progbits
.balign 16384
g_root:                       # 0x80010000
  .dword 0                    # [0] unused
  .dword 0x20005401           # [1] -> g_l1u @0x80015000 (GPA 0x40000000)
  .dword 0x20005001           # [2] -> g_l1  @0x80014000 (GPA 0x80000000)
  .space 16384 - 24
.balign 4096
g_l1:                         # 0x80014000
  .dword 0x200000DF           # [0] 0x80000000-0x801FFFFF -> PA same, U/R/W/X, A/D
  .dword 0                    # [1] 0x80200000-0x803FFFFF unmapped
  .space 4096 - 16
.balign 4096
g_l1u:                        # 0x80015000
  .dword 0
  .dword 0
  .dword 0
  .dword 0x101800DF           # [3] 0x40600000-0x407FFFFF -> PA same (UART, U=1)
  .space 4096 - 32
