# PR #3679: the PTW's GPA high-bit check must use the full PPN of the *leaf*
#           PTE (ptePPNLen = 44 bits), and the TLB's gvpn wire must be wide
#           enough to carry PPN[43:38] (GPA[55:50]) when it reports htval.
#
# Bug cf7d6b7a:  gpaddr/gvpn only carry vpnLen (38) bits in the TLB, and the
#                PTW's gvpn check is built from Cat(pte.getPPN()(43, vpnnLen),
#                vpn) evaluated on the response cycle.
# Fix faf7d50b:  PTW keeps a 44-bit `full_gvpn` register (checked at
#                full_gvpn(43, 41-12) for Sv39x4 / full_gvpn(43, 50-12) for
#                Sv48x4), and TLB.scala widens the `gvpn` wire from vpnLen
#                to ptePPNLen.  Without the wider wire, a guest page fault
#                whose GPA needs PPN[43:38] loses GPA[55:50] when the faulting
#                GPA is reported in htval (htval = gpaddr >> 2).
#
# Scenario (M -> HS -> VS, VS Sv39 with a 2MB leaf, G-stage switched in place):
#   phase 1 (control): hgatp = Sv39x4, VS L1[0] is a 2MB leaf with PPN = 2^29
#                      => GPA = 2^41 (just past the 41-bit Sv39x4 limit).
#                      htval must be 2^41 >> 2 = 0x0000008000000000.
#                      PPN bit 29 fits in the 38-bit gvpn wire, so the buggy
#                      TLB reports this correctly too.
#   phase 2 (target):  hgatp switched to Sv48x4, VS L1[0] replaced with a 2MB
#                      leaf with PPN = 2^40 => GPA = 2^52, i.e. GPA[52] set.
#                      Sv48x4 limit is 50 bits => guest-page fault; the
#                      correct htval is 2^52 >> 2 = 0x0004000000000000.
#                      The buggy 38-bit gvpn wire drops PPN[43:38] (bit 40),
#                      so it reports htval = 0.
#
#   G stage A (Sv39x4, root @0x80010000), used in phase 1:
#     rootA[2] -> gA_l1 @0x80014000
#     gA_l1[1] -> gA_l0 @0x80015000
#     gA_l1[2]   2MB leaf -> PA 0x80400000        (VS code page)
#     gA_l0[0]   4KB leaf -> PA 0x80200000        (VS root page, identity)
#     gA_l0[1]   4KB leaf -> PA 0x80201000        (VS L1 page,   identity)
#   G stage B (Sv48x4, root @0x80018000), used in phase 2:
#     rootB[0] -> gB_l2 @0x8001C000
#     gB_l2[2]   1GB leaf -> PA 0x80000000  (identity cover for GPA
#                0x8000_0000..0xBFFF_FFFF, i.e. VS root/L1/code pages)
#
#   VS stage (Sv39, root @GPA 0x80200000, built at run time by HS):
#     root[0] = root[1] = root[2] = 0x20080401 -> VS L1 @GPA 0x80201000
#     L1[0x40] = 0x201000CF   2MB leaf -> GPA 0x80400000 (code, VA 0x48000000)
#     L1[0]    = control/target poisoned 2MB leaf (VA 0x0), rewritten
#                by the HS trap handler between the two phases.
#
# The VS stub copied to GPA 0x80400000 loads from VA 0x0, which walks
# the poisoned leaf; each phase must raise a load guest-page fault (scause 0x15)
# and the handler records htval.  The verdict is taken in M mode: the HS
# handler ends with `ecall` (mcause 9), the M handler prints the evidence and
# PASS/BUG.
#
# buggy RTL (cf7d6b7a): phase 1 htval ok, phase 2 htval = 0   -> BUG pr3679
# fixed RTL (faf7d50b): phase 1 htval = 2^39, phase 2 htval = 2^50 -> PASS
#include "common.inc"
.option norvc
.option arch, +h

.equ VS_ROOT_PA, 0x80200000
.equ VS_L1_PA,   0x80201000
.equ CODE_GPA,   0x80400000
.equ CODE_VA,    0x48000000
.equ TGT_VA,     0x00000000
.equ OFF_CODE,   512                  # VS L1 index 0x40
.equ HTVAL1_EXP, 0x0000008000000000   # (2^41) >> 2
.equ HTVAL2_EXP, 0x0004000000000000   # (2^52) >> 2

.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

# print the H-mode trap CSRs and the htval
.macro TRAPDUMP
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  csrr a0, 0x643            # htval
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  li s3, 0
  li s4, 0
  li s5, 0
  li s6, 0
  li s7, 0                  # 0 = phase 1, 1 = phase 2
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  li t0, 0x00A0B004         # il + ld/st pf + ld/st gpf (ebreak NOT delegated)
  csrw medeleg, t0
  la a0, msg_m
  call puts
  li t0, 0x1800             # MPP = 0
  csrc mstatus, t0
  li t0, (1<<11)            # MPP = S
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

# ---- copy the VS stub template to PA 0x80400000 --------------------------
  la t0, stub_start
  la t1, stub_end
  sub t1, t1, t0
  li t2, 0x804
  slli t2, t2, 20
  mv t3, t0
  mv t4, t1
1:
  beqz t4, 2f
  lbu t5, 0(t3)
  sb t5, 0(t2)
  addi t3, t3, 1
  addi t2, t2, 1
  addi t4, t4, -1
  j 1b
2:

# ---- build the VS page tables in RAM ------------------------------------
  li t0, VS_ROOT_PA
  li t1, 0x20080401         # VS root[0]/[1]/[2] -> VS L1 @GPA 0x80201000
  sd t1, 0(t0)
  sd t1, 8(t0)
  sd t1, 16(t0)
  li t0, VS_L1_PA
  li t1, 0x201000CF         # L1[0x40]: 2MB leaf -> GPA 0x80400000 (code)
  sd t1, OFF_CODE(t0)
  li t1, 0x00000080000000CF # L1[0]: 2MB leaf, PPN = 2^29 -> GPA 2^41
  sd t1, 0(t0)
  fence
  .word 0x12000073          # sfence.vma zero, zero
  .word 0x62000073          # hfence.gvma zero, zero
  fence.i

  li t0, VS_L1_PA
  ld s8, 0(t0)
  PRV msg_l10, s8
  li t0, VS_L1_PA
  ld s8, OFF_CODE(t0)
  PRV msg_code, s8

# ---- phase 1: hgatp = Sv39x4 rootA, vsatp = Sv39 VS root ----------------
  la t0, rootA_tbl
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  csrr s8, hgatp
  PRV msg_hgatp, s8
  li t0, VS_ROOT_PA
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw vsatp, t0
  csrr s8, vsatp
  PRV msg_vsatp, s8

  li t0, (1<<7)             # hstatus.SPV = 1 -> sret enters VS
  csrs hstatus, t0
  li t0, (1<<8)             # sstatus.SPP = 1
  csrs sstatus, t0
  li t0, (1<<1)             # sstatus.SIE = 0
  csrc sstatus, t0
  li t0, 0x480
  slli t0, t0, 20           # sepc = 0x48000000 (VS code VA)
  csrw sepc, t0
  sret

# ---- VS stub template (position independent; copied to PA 0x80400000) ---
.balign 4
stub_start:
  li t2, 0                  # VA 0: vpn[26:0] = 0, so the gpf response
  ld s1, 0(t2)              # carries no query-vpn bits into htval
  ebreak
stub_end:
.balign 4

# ---- HS trap handler ----------------------------------------------------
hs_trap:
  csrr t0, scause
  li t1, 0x15
  beq t0, t1, h_gpf
  la a0, msg_hbad
  call puts
  TRAPDUMP
  ecall                     # -> M verdict (will report BUG)
  j halt

h_gpf:
  bnez s7, h_phase2
  # ---------- phase 1: control (Sv39x4, GPA 2^41) ----------
  la a0, msg_gpf1
  call puts
  TRAPDUMP
  csrr s3, 0x643            # htval phase 1
  csrr s5, scause
  # prepare phase 2: poisoned leaf with PPN = 2^40 (GPA 2^52), hgatp Sv48x4
  li t0, VS_L1_PA
  li t1, 0x00040000000000CF
  sd t1, 0(t0)
  fence
  la t0, rootB_tbl
  srli t0, t0, 12
  li t1, (9 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  .word 0x12000073          # sfence.vma zero, zero
  .word 0x62000073          # hfence.gvma zero, zero
  fence.i
  csrr s8, hgatp
  PRV msg_hgatp2, s8
  li s7, 1
  li t0, (1<<7)
  csrs hstatus, t0
  li t0, (1<<8)
  csrs sstatus, t0
  li t0, (1<<1)
  csrc sstatus, t0
  li t0, 0x480
  slli t0, t0, 20
  csrw sepc, t0
  sret

h_phase2:
  # ---------- phase 2: target (Sv48x4, GPA 2^52) ----------
  la a0, msg_gpf2
  call puts
  TRAPDUMP
  csrr s4, 0x643            # htval phase 2
  csrr s6, scause
  ecall                     # mcause 9 -> M verdict

# ---- M trap handler -----------------------------------------------------
m_trap:
  csrr t0, mcause
  li t1, 9
  beq t0, t1, verdict
  li t1, 3
  beq t0, t1, m_ebreak
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt
m_ebreak:
  la a0, msg_mebrk
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  la a0, msg_nofault
  call puts
  j halt

# ---- verdict ------------------------------------------------------------
verdict:
  PRV msg_h1, s3
  PRV msg_c1, s5
  PRV msg_h2, s4
  PRV msg_c2, s6
  li t0, 0x15
  bne s5, t0, verdict_bug
  bne s6, t0, verdict_bug
  li t0, HTVAL1_EXP
  bne s3, t0, verdict_bug
  li t0, HTVAL2_EXP
  bne s4, t0, verdict_bug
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
msg_l10:    .asciz "L1_0 "
msg_code:   .asciz "CODE_PTE "
msg_hgatp:  .asciz "HGATP1 "
msg_hgatp2: .asciz "HGATP2 "
msg_vsatp:  .asciz "VSATP "
msg_gpf1:   .asciz "GPF1 "
msg_gpf2:   .asciz "GPF2 "
msg_hbad:   .asciz "H_BAD "
msg_mtrap:  .asciz "M_TRAP "
msg_mebrk:  .asciz "M_EBREAK "
msg_nofault:.asciz "no guest page fault (VS reached ebreak)\n"
msg_h1:     .asciz "HTVAL1 "
msg_c1:     .asciz "CAUSE1 "
msg_h2:     .asciz "HTVAL2 "
msg_c2:     .asciz "CAUSE2 "
msg_pass:   .asciz "PASS pr3679 Sv48x4 GPF reports htval = GPA>>2 with PPN[43:38] (GPA 2^52), Sv39x4 control ok\n"
msg_bug:    .asciz "BUG pr3679 Sv48x4 GPF loses GPA[55:50] when reporting htval (38-bit gvpn wire)\n"

.section .pt,"aw",@progbits
.balign 16384
rootA_tbl:                  # Sv39x4 root, 2048 entries
  .space 2*8
  .dword 0x20005001         # rootA[2] -> gA_l1 @0x80014000 (GPA VPN[2] = 2)
  .space (2048-3)*8
.balign 4096
gA_l1:
  .space 1*8
  .dword 0x20005401         # [1] -> gA_l0 @0x80015000
  .dword 0x201000FF         # [2] 2MB leaf -> PA 0x80400000 (VS code)
  .space (512-3)*8
.balign 4096
gA_l0:
  .dword 0x200800FF         # [0] 4KB -> PA 0x80200000 (VS root page)
  .dword 0x200804FF         # [1] 4KB -> PA 0x80201000 (VS L1 page)
  .space (512-2)*8
.balign 16384
rootB_tbl:                  # Sv48x4 root, 2048 entries
  .dword 0x20007001         # rootB[0] -> gB_l2 @0x8001C000
  .space (2048-1)*8
.balign 4096
gB_l2:
  .space 2*8
  .dword 0x200000FF         # [2] 1GB leaf -> PA 0x80000000 (identity)
  .space (512-3)*8
