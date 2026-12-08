# PR #3657: PTW priority of gpf / gaf / gvpn_gpf (two-stage address translation).
#
# Bug (7543e8e3, PageTableWalker.scala:177):
#   val gvpn_gpf = Mux(hgatp.mode === Sv39x4, gpaddr[55:41] =/= 0,
#                   Mux(hgatp.mode === Sv48x4, gpaddr[55:50] =/= 0, false))
#   val guestFault = hptw_pageFault || hptw_accessFault || gvpn_gpf
#   io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp /*gpf := true*/, hptw_resp)
# Fix (979d98ae):
#   val gvpn_gpf = !(hptw_pageFault || hptw_accessFault) && Mux(...)
# Commit message: "If hptw resp gpf or gaf, the gvpn_gpf should not be valid."
#
# Why the bug is visible at all: the PTW evaluates `gvpn_gpf` every cycle from
# `gpaddr`, which is the splice of the *last PTE it fetched* (`pte`, a
# persistent register refreshed only by a PTW memory response):
#   gpaddr = Cat(pte.PPN[43:vpnnLen], vpn[vpnnLen-1:0]) << 12   (level 2 here)
# When the HPTW answers with a real gpf/gaf, the PTW latches the fault
# (hptw_pageFault / hptw_accessFault) and clears need_last_s2xlate, so on the
# *next* cycle gpaddr becomes that splice.  If the spliced GPA is out of the
# Sv39x4 guest range, gvpn_gpf is high in that same cycle, and the buggy RTL
# lets it replace the HPTW's real gpf/gaf response (fake_h_resp gpf=1 ->
# scause 0x15) even though the HPTW said "access fault" (-> scause 5).
#
# Construction (VS Sv39 over G Sv39x4, allStage):
#   P1  VA 0x80000000 : VS root[2] is a 1GB leaf with PPN = 2^40, so the PTE
#        read itself makes the splice 2^52 (out of range).  The PTW answers
#        with fake_h_resp -> guest page fault 0x15 on *both* RTLs.  Because
#        resp_pte is a persistent register, the walk leaves the huge 1GB leaf
#        PTE behind as `pte`.
#   T1  VA 0xC0400000 : vpn[2] = 3, so the walk starts at level 2 and its first
#        HPTW request is the G translation of the VS root page (GPA 0x80200018).
#        In the P1 trap handler the G entry of that page is rewritten to a
#        4KB leaf with PPN = 2^40 (isAf -> access fault) and only that GPA is
#        flushed with `hfence.gvma rs1`, so the running VS code translation
#        survives (no ITLB walk, hence no PTW memory response, hence `pte`
#        still holds P1's huge 1GB leaf).
#        The HPTW then reports a real gaf while pte_valid = 0 (no VS PTE has
#        been read for T1 yet).  On the following cycle level is still 2 and
#        the splice of the stale huge PTE is 2^52:
#          buggy RTL: gvpn_gpf = 1 -> fake gpf -> scause 0x15 (BUG)
#          fixed RTL: gvpn_gpf masked by the latched gaf -> scause 5 (PASS)
#
# The two loads are separated by `fence` (decode: FuType.fence, blockBack)
# so T1 cannot issue before P1's trap has returned.
#include "common.inc"
.option norvc

.equ VS_ROOT_PA, 0x80200000           # VS Sv39 root table page
.equ VS_L1_PA,   0x80201000           # VS L1 table page (code mapping)
.equ CODE_GPA,   0x80400000           # guest PA of the VS stub
.equ CODE_VA,    0x48000000           # VS virtual address of the stub
.equ VA_P1,      0x80000000
.equ VA_T1,      0xC0400000
.equ OFF_CODE,   512                  # VS L1 index 0x40
.equ OFF_ROOT3,  24                   # VS root[3]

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
  li s7, 0                            # trap counter
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  li t0, 0x00A0B0AC                   # delegate: brk, ld/st af, ld/st/instr pf, ld/st gpf
  csrw medeleg, t0
  la a0, msg_m
  call puts
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1<<11)                      # MPP = S
  csrs mstatus, t0
  la t0, hs_entry
  csrw mepc, t0
  mret

hs_entry:
  la a0, msg_hs
  call puts
  la t0, hs_trap
  csrw stvec, t0
  csrw satp, zero                     # HS runs bare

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

# ---- VS page tables (root page PA 0x80200000) ---------------------------
  li t0, VS_ROOT_PA
  li t1, 0x20080401                   # root[1] -> VS L1 @GPA 0x80201000 (code)
  sd t1, 8(t0)
  li t1, 1
  slli t1, t1, 50                     # PPN = 2^40
  ori t1, t1, 0xCF                    # 1GB VS leaf, PPN = 2^40 -> splice 2^52
  sd t1, 16(t0)                       # root[2]: P1 poison leaf
  li t1, 0x200C0001                   # root[3] -> L1' @GPA 0x80300000
  sd t1, OFF_ROOT3(t0)
  li t0, VS_L1_PA
  li t1, 0x201000CF                   # L1[0x40]: 2MB leaf -> GPA 0x80400000
  sd t1, OFF_CODE(t0)
  fence

  li t0, VS_ROOT_PA
  ld s8, 16(t0)
  PRV msg_root2, s8
  li t0, VS_ROOT_PA
  ld s8, OFF_ROOT3(t0)
  PRV msg_root3, s8
  la t0, l0_tbl
  ld s8, 0(t0)
  PRV msg_gl0, s8

# ---- hgatp / vsatp ------------------------------------------------------
  la t0, root_tbl
  srli t0, t0, 12
  li t1, (8 << 60)                    # mode = Sv39x4
  or t0, t0, t1
  csrw hgatp, t0
  li t0, VS_ROOT_PA
  srli t0, t0, 12
  li t1, (8 << 60)                    # mode = Sv39
  or t0, t0, t1
  csrw vsatp, t0

  li t0, (1<<7)                       # hstatus.SPV = 1 -> sret enters VS
  csrs hstatus, t0
  li t0, (1<<8)                       # sstatus.SPP = 1
  csrs sstatus, t0
  li t0, (1<<1)
  csrc sstatus, t0
  li t0, 0x480
  slli t0, t0, 20                     # sepc = 0x48000000
  csrw sepc, t0
  sret

# ---- VS stub template (copied to PA 0x80400000) -------------------------
.balign 4
stub_start:
  li   t2, 0x800
  slli t2, t2, 20                     # t2 = 0x80000000
  ld   s1, 0(t2)                      # P1: 1GB leaf PPN=2^40 -> 0x15, resp_pte := huge
  fence iorw, iorw
  li   t2, 0xC04
  slli t2, t2, 20                     # t2 = 0xC0400000
  ld   s1, 0(t2)                      # T1: root read -> G isAf -> real gaf
  ebreak                              # not reached: T1 traps to the handler
stub_end:
.balign 4

# ---- HS trap handler ----------------------------------------------------
hs_trap:
  csrr s3, scause
  csrr s4, sepc
  csrr s5, stval
  csrr s6, 0x643                      # htval
  la t0, causes
  slli t1, s7, 3
  add t0, t0, t1
  sd s3, 0(t0)
  addi s7, s7, 1
  la a0, msg_htrap
  call puts
  PRV msg_scause, s3
  PRV msg_sepc, s4
  PRV msg_stval, s5
  PRV msg_htval, s6

# after P1's trap: make the VS root page G-isAf, flush only that GPA so the
# VS code translation (and thus resp_pte) is not disturbed by an ITLB walk
  li t0, 1
  bne s7, t0, 1f
  la t0, l0_tbl
  li t1, 0x00040000000000FF           # 4KB G leaf, PPN = 2^40 -> isAf
  sd t1, 0(t0)                        # GPA 0x80200000 (the VS root page)
  fence
  li t0, VS_ROOT_PA
  .word 0x62028073                    # hfence.gvma t0 (scoped to that GPA)
  fence
1:
  li t0, 2
  bge s7, t0, do_verdict              # T1's trap is the verdict point
  addi s4, s4, 4
  csrw sepc, s4
  sret

do_verdict:
  la t0, causes
  ld s8, 0(t0)                        # C1: P1
  ld s9, 8(t0)                        # C2: T1
  la a0, msg_causes
  call puts
  mv a0, s7
  call puthex
  PRV msg_c1, s8
  PRV msg_c2, s9
  li t0, 0x15
  bne s8, t0, v_setup_bad             # P1 must be the synthetic gpf on both
  li t0, 0x15
  beq s9, t0, v_bug
  li t0, 5
  beq s9, t0, v_pass
  li t0, 0x0d
  beq s9, t0, v_pf
  j v_unexp

v_setup_bad:
  la a0, msg_setup_bad
  call puts
  j halt
v_bug:
  la a0, msg_bug
  call puts
  j halt
v_pass:
  la a0, msg_pass
  call puts
  j halt
v_pf:
  la a0, msg_pf
  call puts
  j halt
v_unexp:
  la a0, msg_unexp
  call puts
  j halt

# ---- M trap handler -----------------------------------------------------
m_trap:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  csrr t0, mcause
  li t1, 3
  bne t0, t1, 1f
  la a0, msg_no_fault
  call puts
1:
  j halt

.section .rodata
msg_m:       .asciz "IN_M\n"
msg_hs:      .asciz "IN_HS\n"
msg_root2:   .asciz "ROOT2_PTE "
msg_root3:   .asciz "ROOT3_PTE "
msg_gl0:     .asciz "GL0_0 "
msg_htrap:   .asciz "H_TRAP\n"
msg_scause:  .asciz "scause "
msg_sepc:    .asciz "sepc   "
msg_stval:   .asciz "stval  "
msg_htval:   .asciz "htval  "
msg_causes:  .asciz "CAUSES ntrap "
msg_c1:      .asciz "C1 "
msg_c2:      .asciz "C2 "
msg_setup_bad: .asciz "SETUP_UNEXPECTED (P1 cause is not 0x15)\n"
msg_bug:     .asciz "BUG pr3657 T1 cause 0x15: fake gvpn_gpf overrode the real HPTW gaf\n"
msg_pass:    .asciz "PASS pr3657 T1 cause 5: real HPTW gaf survived\n"
msg_pf:      .asciz "SETUP pr3657 T1 cause 0xd: G entry not invalidated\n"
msg_unexp:   .asciz "SETUP pr3657 T1 unexpected cause\n"
msg_mtrap:   .asciz "M_TRAP "
msg_no_fault: .asciz "SETUP pr3657 T1 did not fault\n"

.section .bss
.balign 64
causes: .space 64

.section .pt,"aw",@progbits
.balign 16384
root_tbl:                             # G stage, Sv39x4 (2048 entries)
  .space 2*8
  .dword 0x20005001                   # [2] -> l1_tbl @0x80014000
  .space (2048-3)*8
.balign 4096
l1_tbl:
  .dword 0x200000CF                   # [0] 2MB G leaf -> PA 0x80000000
  .dword 0x20005401                   # [1] -> l0_tbl @0x80015000
  .dword 0x201000FF                   # [2] 2MB G leaf -> PA 0x80400000 (VS stub)
  .space (512-3)*8
.balign 4096
l0_tbl:
  .dword 0x200800FF                   # [0] 4KB -> PA 0x80200000 (VS root page)
                                      #     rewritten to isAf by the handler
  .dword 0x200804FF                   # [1] 4KB -> PA 0x80201000 (VS L1 page)
  .space (512-2)*8
