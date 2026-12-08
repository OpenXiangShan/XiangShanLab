# PR #3660: HPTW must check the A bit of a G-stage leaf that maps a VS-stage
# page-table page.
#
# Bug version 46e9ee74 (parent of 7543e8e3), MMUBundle.scala isGpf:
#   ... }.elsewhen (!perm.u) { gpf := true.B
#       }.elsewhen (n =/= 0.U && ppn(3, 0) =/= 8.U) { gpf := true.B
#       }.otherwise{ gpf := unaligned(level) }
# Fix version 7543e8e3 (inserts the A check before the unaligned fallback):
#   ... }.elsewhen (unaligned(level)) { gpf := true.B
#       }.elsewhen (!perm.a) { gpf := true.B }
#
# Rationale in the code: "G-stage which for supporting VS-stage is LOAD type,
# only need to check A bit".  The HPTW performs a LOAD of every VS page-table
# entry; if the G-stage leaf that maps the VS page-table page has A=0, the
# HPTW must report a guest page fault.  The buggy isGpf still requires U=1
# but never looks at A.
#
# PTE permission bit order (bits 7..0): D A G U X W R V.
#
# Construction (VS Sv39 over G Sv39x4, allStage):
#   - VS root page (GPA 0x80200000) is mapped by the G leaf l0_tbl[0] with
#     U=1, A=0, D=1, G=0, R/W/X=1, V=1 (0x2008009F: 0x80|0x10|0x0E|0x01).
#     The buggy isGpf passes it (U=1, unaligned(level 0)=0) and the walk
#     ignores the missing A bit; the fixed isGpf raises gpf on !perm.a.
#     This leaf is used by the HPTW's FIRST request of the walk that
#     translates the VS code address (reading VS root[1] at GPA
#     0x80200008), i.e. pte_valid=0 -> the L1TLB sees a fake PTE and can
#     raise the exception directly (no livelock on the second request).
#   - VS L1_code page (GPA 0x80201000) has a normal 4KB G leaf with A=1
#     (0x200804FF); VS L1_code[0x40] is a 2MB leaf -> GPA 0x80400000;
#     G 2MB leaf l1_tbl[2] = 0x201000FF maps GPA 0x80400000 -> PA 0x80400000.
#   - HS copies a 4-byte VS stub (`ecall`) to PA 0x80400000 and sret's into VS
#     at VA 0x48000000.
#
# Verdict: fixed RTL  -> first VS fetch raises instruction guest page fault
#          (scause 0x14)                                   -> PASS
#          buggy RTL  -> A=0 ignored, fetch succeeds, stub `ecall` from VS
#          (scause 0x0a)                                   -> BUG
#include "common.inc"
.option norvc

.equ VS_ROOT_PA, 0x80200000
.equ VS_L1C_PA,  0x80201000
.equ CODE_GPA,   0x80400000
.equ CODE_VA,    0x48000000
.equ OFF_CODE,   512                 # VS L1_code index for VA 0x48000000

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
  li t0, 0x00A0B4AC          # ld/st af, ld/st/instr pf, ld/st gpf, ecall-VS
  li t1, (1<<20)             # + instruction guest page fault (cause 0x14)
  or t0, t0, t1
  csrw medeleg, t0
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
  csrw satp, zero

# ---- copy the VS stub (`ecall`) to PA 0x80400000 ------------------------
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

# ---- VS page tables -----------------------------------------------------
  li t0, VS_ROOT_PA
  li t1, 0x20080401          # root[1] -> L1_code @GPA 0x80201000
  sd t1, 8(t0)
  li t0, VS_L1C_PA
  li t1, 0x201000CF          # L1_code[0x40]: 2MB leaf -> GPA 0x80400000
  sd t1, OFF_CODE(t0)
  fence

# ---- show the A=0 G leaf guarding the VS root page -------------------
  la t0, l0_tbl
  ld s8, 0(t0)               # l0_tbl[0]
  PRV msg_gl0, s8
  li t0, VS_ROOT_PA
  ld s8, 8(t0)
  PRV msg_root1, s8
  li t0, VS_L1C_PA
  ld s8, OFF_CODE(t0)
  PRV msg_l1c, s8

# ---- hgatp / vsatp ------------------------------------------------------
  la t0, root_tbl
  srli t0, t0, 12
  li t1, (8 << 60)           # Sv39x4
  or t0, t0, t1
  csrw hgatp, t0
  li t0, VS_ROOT_PA
  srli t0, t0, 12
  li t1, (8 << 60)           # Sv39
  or t0, t0, t1
  csrw vsatp, t0

  li t0, (1<<7)              # hstatus.SPV = 1
  csrs hstatus, t0
  li t0, (1<<8)              # sstatus.SPP = 1
  csrs sstatus, t0
  li t0, (1<<1)
  csrc sstatus, t0
  li t0, 0x480
  slli t0, t0, 20            # sepc = 0x48000000
  csrw sepc, t0
  sret

# ---- VS stub template (copied to PA 0x80400000) -------------------------
.balign 4
stub_start:
  ecall                      # only reached when the A=0 check is missing
1:
  j 1b
stub_end:
.balign 4

# ---- HS trap handler ----------------------------------------------------
hs_trap:
  csrr s3, scause
  csrr s4, sepc
  csrr s5, stval
  csrr s6, 0x643             # htval
  la a0, msg_htrap
  call puts
  PRV msg_scause, s3
  PRV msg_sepc, s4
  PRV msg_stval, s5
  PRV msg_htval, s6
  li t0, 0x14                # instruction guest page fault
  beq s3, t0, v_pass
  li t0, 0x0a                # ecall from VS: VS code was fetched
  beq s3, t0, v_bug
  j v_setup

v_bug:
  la a0, msg_bug
  call puts
  j halt
v_pass:
  la a0, msg_pass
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
msg_m:      .asciz "IN_M\n"
msg_hs:     .asciz "IN_HS\n"
msg_gl0:    .asciz "G_L0_0 "
msg_root1:  .asciz "VS_ROOT1 "
msg_l1c:    .asciz "VS_L1C "
msg_htrap:  .asciz "H_TRAP\n"
msg_scause: .asciz "scause "
msg_sepc:   .asciz "sepc   "
msg_stval:  .asciz "stval  "
msg_htval:  .asciz "htval  "
msg_bug:    .asciz "BUG pr3660 A=0 G-stage leaf for a VS page-table page did not fault: VS code was fetched\n"
msg_pass:   .asciz "PASS pr3660 A=0 G-stage leaf raised guest page fault 0x14\n"
msg_setup:  .asciz "SETUP pr3660 unexpected cause\n"
msg_mtrap:  .asciz "M_TRAP "

.section .bss
.balign 64

.section .pt,"aw",@progbits
.balign 16384
root_tbl:                             # G stage, Sv39x4
  .space 2*8
  .dword 0x20005001                   # [2] -> l1_tbl @0x80014000
  .space (2048-3)*8
.balign 4096
l1_tbl:
  .dword 0x200000CF                   # [0] 2MB G leaf -> PA 0x80000000
  .dword 0x20005401                   # [1] -> l0_tbl @0x80015000
  .dword 0x201000FF                   # [2] 2MB G leaf -> PA 0x80400000
  .space (512-3)*8
.balign 4096
l0_tbl:
  .dword 0x2008009F                   # [0] 4KB -> PA 0x80200000 VS root (U=1,A=0!)
  .dword 0x200804FF                   # [1] 4KB -> PA 0x80201000 VS L1_code (A=1)
  .space (512-2)*8
