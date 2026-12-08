# PR #3624: the last-stage G translation of a VS superpage must check the GPA
# high bits against the *leaf* PTE, not against the stale mem_addr register.
#
# Setup: VS Sv39 + G Sv39x4, allStage.  The VS stage-1 leaf for the target VA
# is a 2MB page whose PPN = 2^40, so the guest physical address is 2^52: the
# high bits GPA[55:41] are nonzero and the GVPN check must raise a guest page
# fault before the last HPTW request is consumed.
#
#   G stage (Sv39x4, root @0x80010000):
#     root[2]  -> G L1 @0x80014000
#     G L1[1]  -> G L0 @0x80015000
#     G L0[0]   4KB leaf -> PA 0x80200000        (VS root page, identity)
#     G L0[1]   4KB leaf -> PA 0x80201000        (VS L1 page,   identity)
#     G L1[2]   2MB leaf -> PA 0x80400000        (VS code page)
#
#   VS stage (Sv39, root @GPA 0x80200000, written at run time by HS):
#     root[1]  = 0x20080401 -> VS L1 @GPA 0x80201000  (VS code, VPN[2]=1)
#     root[2]  = 0x20080401 -> VS L1 @GPA 0x80201000  (load target, VPN[2]=2)
#     L1[0x40] = 0x201000CF   2MB leaf -> GPA 0x80400000  (VS code, VA 0x88000000)
#     L1[0]    = 0x00040000000000CF  2MB leaf, PPN = 2^40  (poison)
#
# The VS stub copied to PA 0x80400000 loads from VA 0x80000000 -- VPN[2]=2,
# VPN[1]=0 -> the poisoned leaf.  The VS code lives at VA 0x48000000 (VPN[2]=1),
# so the load's root PTE is *not* in the page cache primed by the VS fetch:
# the load starts its walk at level 2, and VPN[1]=0 (sector tag bits [16:3]=0)
# keeps the level-1 superpage tag intact when the fake G-stage entry (tag 0)
# is merged into the TLB entry at refill; otherwise the merged entry can never
# match this VPN and the faulting load livelocks instead of trapping.
#
#   fixed RTL: the last-s2xlate GVPN check keeps the pte-based gpaddr (2^52)
#              stable through the response cycle, so GPA[55:41] != 0 is still
#              visible when io.resp fires -> fake h_resp with gpf=1 -> the DTLB
#              refills a gpf entry -> load guest-page-fault (scause 0x15) -> HS
#              handler -> PASS.  A second walk with l2Hit=1 (need_gpa, GPA
#              refill for the trap report) repeats the same check.
#   buggy RTL: the gpaddr MuxCase arm is keyed on !s_last_hptw_req.  The check
#              does fire for one cycle (gpaddr = 2^52, gvpn_gpf = 1), but in
#              the following response cycle s_last_hptw_req is already set, the
#              arm flips, gpaddr falls back to mem_addr and gvpn_gpf collapses
#              to 0.  The response still fires (mem_addr_update && !last_s2xlate
#              are both set) and carries the previous hptw_resp -- the identity
#              G translation of the VS L1 page -- so the load reads PA 0x80201000,
#              the address of the poisoned PTE itself.
#include "common.inc"
.option norvc

.equ VS_ROOT_PA, 0x80200000
.equ VS_L1_PA,   0x80201000
.equ CODE_GPA,   0x80400000
.equ CODE_VA,    0x48000000
.equ TGT_VA,     0x80000000
.equ OFF_CODE,   512                  # VS L1 index 0x40
.equ POISON_LOW, 0x00000000000000CF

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
  li s7, 0
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  li t0, 0x00A0B00C         # il,ebrk,ecall-s,ld,st,pgm,ld/st-gpf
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
  li t1, 0x20080401         # VS root[2] -> VS L1 @GPA 0x80201000
  sd t1, 16(t0)
  sd t1, 8(t0)              # VS root[1] -> same VS L1 (code at VA 0x48000000)
  li t0, VS_L1_PA
  li t1, 0x201000CF         # L1[0x40]: 2MB leaf -> GPA 0x80400000, U=0
  sd t1, OFF_CODE(t0)
  li t1, 1
  slli t1, t1, 50           # PPN = 2^40  =>  PTE = 2^50 | 0xCF
  ori t1, t1, 0xCF
  sd t1, 0(t0)              # L1[0]: poisoned 2MB leaf (VA 0x80000000)
  fence
  .word 0x12000073          # sfence.vma zero, zero
  .word 0x62000073          # hfence.gvma zero, zero
  fence.i

  li t0, VS_L1_PA
  ld s8, 0(t0)
  PRV msg_poison, s8
  li t0, VS_L1_PA
  ld s8, OFF_CODE(t0)
  PRV msg_code, s8

# ---- hgatp / vsatp ------------------------------------------------------
  la t0, root_tbl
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
  li t2, 0x800
  slli t2, t2, 20           # t2 = 0x80000000
  ld s1, 0(t2)              # allStage load of the poisoned 2MB leaf
  ebreak
stub_end:
.balign 4

# ---- HS trap handler ----------------------------------------------------
hs_trap:
  csrr t0, scause
  li t1, 0x15
  beq t0, t1, h_gpf
  li t1, 3
  beq t0, t1, h_ebreak
  la a0, msg_hbad
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  j halt

h_gpf:
  la a0, msg_htrap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  li s7, 1
  csrr t0, sepc
  addi t0, t0, 4            # skip the faulting load
  csrw sepc, t0
  li t0, (1<<7)
  csrs hstatus, t0
  li t0, (1<<8)
  csrs sstatus, t0
  li t0, (1<<1)
  csrc sstatus, t0
  sret

h_ebreak:                   # only if the VS ebreak is delegated to HS
  la a0, msg_hebrk
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  j verdict

# ---- M trap handler -----------------------------------------------------
m_trap:
  csrr t0, mcause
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
  j verdict

# ---- verdict ------------------------------------------------------------
verdict:
  PRV msg_s1, s1
  PRV msg_hsflag, s7
  bnez s7, verdict_pass
  j verdict_bug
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
msg_poison: .asciz "POISON_PTE "
msg_code:   .asciz "CODE_PTE "
msg_hgatp:  .asciz "HGATP "
msg_vsatp:  .asciz "VSATP "
msg_htrap:  .asciz "H_TRAP "
msg_hbad:   .asciz "H_BAD "
msg_hebrk:  .asciz "H_EBREAK "
msg_mtrap:  .asciz "M_TRAP "
msg_mebrk:  .asciz "M_EBREAK "
msg_s1:     .asciz "S1 "
msg_hsflag: .asciz "HSFLAG "
msg_unexp:  .asciz "UNEXP\n"
msg_pass:   .asciz "PASS pr3624\n"
msg_bug:    .asciz "BUG pr3624\n"

.section .pt,"aw",@progbits
.balign 16384
root_tbl:
  .space 1*8
  .dword 0x20005001         # root[1] -> l1_tbl @0x80014000 (VS code, VPN[2]=1)
  .dword 0x20005001         # root[2] -> l1_tbl @0x80014000 (target, VPN[2]=2)
  .space (2048-3)*8
.balign 4096
l1_tbl:
  .space 1*8
  .dword 0x20005401         # l1[1] -> l0_tbl @0x80015000
  .dword 0x201000FF         # l1[2] 2MB -> PA 0x80400000 (VS code page)
  .space (512-3)*8
.balign 4096
l0_tbl:
  .dword 0x200800FF         # l0[0] 4KB -> PA 0x80200000 (VS root page)
  .dword 0x200804FF         # l0[1] 4KB -> PA 0x80201000 (VS L1 page)
  .space (512-2)*8
