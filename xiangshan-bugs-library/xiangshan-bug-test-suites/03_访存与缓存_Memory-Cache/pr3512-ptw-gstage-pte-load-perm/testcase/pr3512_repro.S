# #3512 repro: the G-stage translation that supports VS-stage page-table
#              accesses must be checked as an implicit LOAD (needs R), not
#              with the original access type.
#
# All-stage translation: vsatp = Sv39, hgatp = Sv39x4.
# VS task (VA 0x40000000, 3-level VS walk):
#   VS root page  (GPA 0x80016000 -> PA 0x80016000): [1] -> VS l1 @GPA 0x80017000
#   VS l1   page  (GPA 0x80017000 -> PA 0x80017000): [0] -> VS l0 @GPA 0x90001000
#   VS l0   page  (GPA 0x90001000 -> PA 0x80018000): [0] 4KB leaf -> GPA 0x80600000
#
# G-stage (Sv39x4, root @0x80010000):
#   root[1]      1GB leaf -> PA 0x40000000                 (UART)
#   root[2]    -> g_l1 @0x80014000
#     g_l1[0]    2MB leaf -> PA 0x80000000                 (code/stack/pt)
#     g_l1[3]    2MB leaf -> PA 0x80600000                 (VS stub page)
#     g_l1[0x80]-> g_l0 @0x80015000                        (GPA 0x90000000-0x901FFFFF)
#       g_l0[0]  4KB leaf -> PA 0x80016000  RWXU           (VS root page)
#       g_l0[1]  4KB leaf -> PA 0x80018000  X only, R = 0  (VS l0 page)  <-- bug
#
# The VS l0 page-table page is fetched by the LLPTW (level-0 PTEs).  The
# G-stage translation backing that fetch is an implicit load, so R = 0 must
# raise a guest page fault (cause 20 on the original instruction fetch).
#   buggy RTL : no permission check on the intermediate hptw response ->
#               the walk reads the VS pte through an unreadable G-stage page,
#               the instruction fetch succeeds and executes the ebreak placed
#               at PA 0x80600000 (ebreak from VS lands in M on this RTL)
#   fixed RTL : check_g_perm_fail -> entries(i).hptw_resp.gpf = 1 -> the
#               L1ITLB reports a fetch fault instead of executing the page
#               (cause 20 architecturally; on an emu that has #3512 but not
#               the later #4754 the LLPTW still marks it as a first-s2 fault,
#               so the L1ITLB reports cause 12 -- either way the VS fetch
#               does NOT silently succeed)
#include "common.inc"
.option norvc

.equ VS_ENTRY_VA, 0x0000000040000000
.equ VS_STUB_PA,  0x0000000080600000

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
  li t0, VS_STUB_PA
  li t1, 0x00100073          # ebreak: executed only if the VS fetch goes through
  sd t1, 0(t0)               # an unreadable G-stage page (buggy RTL)
  fence

# ---- hgatp / vsatp ------------------------------------------------------
  la t0, root_tbl
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  la t0, vs_root
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw vsatp, t0
  .word 0x62000073           # hfence.gvma zero, zero
  sfence.vma zero, zero

  csrr s8, hgatp
  PRV msg_hgatp, s8
  csrr s8, vsatp
  PRV msg_vsatp, s8

# ---- enter VS at VA 0x40000000 -----------------------------------------
  li t0, (1<<7)              # hstatus.SPV = 1
  csrs hstatus, t0
  li t0, (1<<8)              # sstatus.SPP = 1
  csrs sstatus, t0
  li t0, (1<<1)              # sstatus.SIE = 0
  csrc sstatus, t0
  li t0, VS_ENTRY_VA
  csrw sepc, t0
  sret

# ---- HS trap handler ----------------------------------------------------
hs_trap:
  csrr t0, scause
  li t1, 20                  # instruction guest-page fault (architectural)
  beq t0, t1, h_gpf
  li t1, 12                  # instruction page fault (this emu reports it this way)
  beq t0, t1, h_pf
  li t1, 2                   # illegal instruction (fetched at PA 0x80600000)
  beq t0, t1, h_ill
  la a0, msg_bad
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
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
  la a0, msg_pass
  call puts
  j halt

h_pf:
  la a0, msg_pf
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  la a0, msg_pass
  call puts
  j halt

h_ill:
  la a0, msg_ill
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

# ---- M trap handler -----------------------------------------------------
# ebreak from VS is not delegated to HS on this RTL; it lands here with
# mcause = 3 and mepc = the VS VA.  That only happens if the VS fetch at
# 0x40000000 was translated successfully (i.e. the bug fired) and executed
# the ebreak placed at PA 0x80600000.
m_trap:
  csrr t0, mcause
  li t1, 3
  bne t0, t1, m_other
  csrr t1, mepc
  li t2, VS_ENTRY_VA
  beq t1, t2, m_vsran
m_other:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt
m_vsran:
  la a0, msg_vsran
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  la a0, msg_bug
  call puts
  j halt

.section .rodata
msg_m:     .asciz "IN_M\n"
msg_hs:    .asciz "IN_HS\n"
msg_hgatp: .asciz "HGATP "
msg_vsatp: .asciz "VSATP "
msg_gpf:   .asciz "H_GPF "
msg_pf:    .asciz "H_PF "
msg_vsran: .asciz "VS_RAN "
msg_ill:   .asciz "H_ILL "
msg_bad:   .asciz "H_BAD "
msg_mtrap: .asciz "M_TRAP "
msg_pass:  .asciz "PASS pr3512\n"
msg_bug:   .asciz "BUG pr3512\n"

.section .pt,"aw",@progbits
.balign 16384
root_tbl:
  .space 1*8
  .dword 0x100000DF                 # root[1] 1GB -> PA 0x40000000 (UART)
  .dword 0x20005001                 # root[2] -> g_l1 @0x80014000
  .space (2048-3)*8
.balign 4096
g_l1:
  .dword 0x200000DF                 # g_l1[0] 2MB -> PA 0x80000000
  .space (3-1)*8
  .dword 0x201800DF                 # g_l1[3] 2MB -> PA 0x80600000 (VS stub)
  .space (0x80-4)*8
  .dword 0x20005401                 # g_l1[0x80] -> g_l0 @0x80015000
  .space (512-0x81)*8
.balign 4096
g_l0:
  .dword 0x200058DF                 # g_l0[0] 4KB -> PA 0x80016000 RWXU (VS root page)
  .dword 0x200060D9                 # g_l0[1] 4KB -> PA 0x80018000 X only (VS l0 page)
  .space (512-2)*8
.balign 4096
vs_root:
  .space 1*8
  .dword 0x20005C01                 # vs_root[1] non-leaf -> GPA 0x80017000
  .space (512-2)*8
.balign 4096
vs_l1:
  .dword 0x24000401                 # vs_l1[0] non-leaf -> GPA 0x90001000
  .space (512-1)*8
.balign 4096
vs_l0:
  .dword 0x201800CB                 # vs_l0[0] 4KB leaf -> GPA 0x80600000, R|X|A|D, U=0
  .space (512-1)*8
