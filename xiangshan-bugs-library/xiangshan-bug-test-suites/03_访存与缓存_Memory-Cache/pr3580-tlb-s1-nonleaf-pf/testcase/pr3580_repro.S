# pr3580 repro: when the VS-stage PTE held by the PTW response is a NON-LEAF
# (valid, R=W=X=0) and the G-stage translation of the next-level PTE fetch
# faults, the L1TLB must report a guest-page fault only.
#
#  Walk performed by the fetch of VS_FAULT_VA = 0x40000000 (VPN[2]=1):
#    VS root @GPA 0x90000000 : PTE[1] = non-leaf -> L1 table @GPA 0xA0000000
#    L1 PTE fetch @GPA 0xA0000000:
#      phase A: G-stage leaves GPA 0xA0000000 unmapped -> gpf
#      phase B: G-stage maps it -> walk completes, code at PA 0x80100000
#
#  Pre-fix TLB.scala used `s1_valid = enable && !onlyS2 && !isFakePte`, so the
#  non-leaf s1 perm (no R/W/X) produced pf.instr = 1; gpf.* is ANDed with
#  !hasPf, so the genuine guest-page fault was *suppressed*.  Exception
#  priority puts instrPageFault(12) above instrGuestPageFault(20), so the
#  trap came out as cause 12 with htval=0.
#  Fix: isNonLeaf suppresses pf, and genGVPN computes the GPA of the faulting
#  implicit PTE access.  Expected fixed trap: cause 20, htval=GPA>>2.
#
#  Phase A checks: cause 20, sepc=stval=0x40000000, htval=0xA0000000>>2.
#  Phase B (control, both versions): cause 10 (ecall from VS-S) at +4, a3=0x575.
#include "common.inc"
.option norvc

.equ VS_FAULT_VA, 0x0000000040000000   # VPN[2]=1 -> non-leaf root PTE
.equ GPA_L1,      0x00000000A0000000   # GPA of the VS L1 table (phase A: unmapped)
.equ GPA_L0,      0x00000000A0100000   # GPA of the VS L0 table (phase B only)

.equ MEDELEG_VAL, (1<<10) | (1<<12) | (1<<20)  # VS ecall, page fault, guest page fault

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
  li t0, MEDELEG_VAL
  csrw medeleg, t0
  csrw mideleg, zero
  la a0, msg_m
  call puts
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)
  csrs mstatus, t0               # MPP = S
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  la t0, hs_trap
  csrw stvec, t0
  csrw satp, zero
  la t0, rootA                   # phase-A G root
  srli t0, t0, 12
  li t1, (8 << 60)               # hgatp.MODE = Sv39x4
  or t0, t0, t1
  csrw hgatp, t0
  li t0, (8 << 60)               # vsatp.MODE = Sv39x4
  li t1, 0x90000                 # VS root @GPA 0x90000000
  or t0, t0, t1
  csrw vsatp, t0
  .word 0x62000073               # hfence.gvma
  .word 0x22000073               # hfence.vvma
  sfence.vma zero, zero
  li s0, 0                       # phase

phase:
  li t0, (1<<7)
  csrs hstatus, t0               # SPV = 1
  li t0, (1<<8)
  csrs sstatus, t0               # SPP = 1
  li t0, (1<<1)
  csrc sstatus, t0               # SIE = 0
  li t0, VS_FAULT_VA
  csrw sepc, t0
  sret

hs_trap:
  csrr t2, scause
  csrr t3, sepc
  csrr t4, stval
  csrr t5, htval
  bnez s0, ph_b
  # ---------------- phase A ----------------
  mv s2, t2
  mv s3, t3
  mv s4, t4
  mv s5, t5
  la a0, msg_pha
  call puts
  mv a0, s2
  call puthex
  mv a0, s3
  call puthex
  mv a0, s4
  call puthex
  mv a0, s5
  call puthex
  # switch to the G root that also maps the VS L1/L0 tables (control phase)
  la t0, rootB
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  .word 0x62000073               # hfence.gvma
  .word 0x22000073               # hfence.vvma
  sfence.vma zero, zero
  li s0, 1
  j phase

ph_b:
  # ---------------- phase B ----------------
  mv s6, t2
  mv s7, t3
  mv s8, a3
  la a0, msg_phb
  call puts
  mv a0, s6
  call puthex
  mv a0, s7
  call puthex
  mv a0, s8
  call puthex

  # verdict
  li t0, 20                      # instr guest-page fault
  bne s2, t0, bad
  li t0, VS_FAULT_VA
  bne s3, t0, bad                # sepc = VA
  bne s4, t0, bad                # stval = VA
  li t0, 0x28000000              # htval = GPA_L1 >> 2
  bne s5, t0, bad
  li t0, 10                      # ecall from VS-S
  bne s6, t0, bad
  li t0, VS_FAULT_VA+4
  bne s7, t0, bad                # phase B ran the mapped code
  li t0, 0x575
  bne s8, t0, bad
  la a0, msg_pass
  call puts
  j halt

bad:
  la a0, msg_bug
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
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:    .asciz "IN_M\n"
msg_hs:   .asciz "IN_HS\n"
msg_pha:  .asciz "PHA "
msg_phb:  .asciz "PHB "
msg_mtrap:.asciz "MTRAP "
msg_pass: .asciz "PASS pr3580 (s1 non-leaf -> guest page fault only)\n"
msg_bug:  .asciz "BUG pr3580 (non-leaf s1 raised vs page fault / wrong htval)\n"

.section .pt,"aw",@progbits
.balign 16384
rootA:                          # 0x80010000, Sv39x4 G root
  .space 2*8
  .dword 0x20004401             # [2] -> gA_l1 @0x80011000
  .space (512-3)*8
.balign 4096
gA_l1:                          # 0x80011000
  .space 0x80*8
  .dword 0x20004801             # [0x80] -> gA_l0r @0x80012000 (GPA 0x90000000)
  .space (0x100-0x81)*8
  .dword 0x0000000000000000     # [0x100] GPA 0xA0000000 UNMAPPED -> gpf
  .space (512-0x101)*8
.balign 4096
gA_l0r:                         # 0x80012000
  .dword 0x200060DF             # [0] -> PA 0x80018000 (VS root page)
  .space (512-1)*8

.balign 16384
rootB:                          # 0x80014000, Sv39x4 G root (control)
  .space 2*8
  .dword 0x20005401             # [2] -> gB_l1 @0x80015000
  .space (512-3)*8
.balign 4096
gB_l1:                          # 0x80015000
  .space 0x80*8
  .dword 0x20005801             # [0x80] -> gB_l0r @0x80016000
  .space (0x100-0x81)*8
  .dword 0x20005C01             # [0x100] -> gB_l0l @0x80017000
  .space (512-0x101)*8
.balign 4096
gB_l0r:                         # 0x80016000
  .dword 0x200060DF             # [0] -> PA 0x80018000 (VS root page)
  .space (512-1)*8
.balign 4096
gB_l0l:                         # 0x80017000
  .dword 0x200064DF             # [0] -> PA 0x80019000 (VS L1, GPA 0xA0000000)
  .dword 0x200400DF             # [1] -> PA 0x80100000 (code page, GPA 0xA0001000)
  .space (0x100-2)*8
  .dword 0x200068DF             # [0x100] -> PA 0x8001A000 (VS L0, GPA 0xA0100000)
  .space (512-0x101)*8

.balign 4096
vs_root:                        # 0x80018000, at GPA 0x90000000 (16K aligned in GPA)
  .space 1*8
  .dword 0x28000001             # [1] non-leaf -> L1 @GPA 0xA0000000
  .dword 0x28000001             # [2] same (harmless; guards x4 index convention)
  .space (512-3)*8
.balign 4096
vs_l1:                          # 0x80019000, at GPA 0xA0000000
  .dword 0x28040001             # [0] non-leaf -> L0 @GPA 0xA0100000
  .space (512-1)*8
.balign 4096
vs_l0:                          # 0x8001A000, at GPA 0xA0100000
  .dword 0x280004CF             # [0] 4KB leaf -> GPA 0xA0001000 (G-stage -> PA 0x80100000)
  .space (512-1)*8

.org 0xF0000
.balign 4096
  li a3, 0x575                  # PA 0x80100000 (VA 0x40000000 in phase B)
  ecall
  j .
