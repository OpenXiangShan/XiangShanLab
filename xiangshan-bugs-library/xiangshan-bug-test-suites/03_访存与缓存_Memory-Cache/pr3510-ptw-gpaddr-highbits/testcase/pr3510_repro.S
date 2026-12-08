# #3510 repro: PTW evaluates gvpn_gpf from the STALE vpn register at req.fire
#
# G-stage (Sv39x4, root @0x80010000):
#   root[1]    1GB leaf -> PA 0x40000000   (UART)
#   root[2]    -> l1_tbl @0x80014000
#     l1[0]    2MB leaf -> PA 0x80000000   (code 0x80000000-0x801FFFFF)
#     l1[1]    2MB leaf -> PA 0x80200000
#     l1[0x80] -> l0_tbl @0x80015000       (GPA 0x90000000-0x901FFFFF)
#       l0[0]  4KB leaf -> X = 0x80300000  (initially)
#
# VS entry VA = GPA 0x90000000.  The two copies of the stub page:
#   X (=l0[0] target before the fix-up): li t2,A ; ld s1,0(t2) ; .word 0x00000000
#   Y (=l0[0] target after  the fix-up): li t2,A ; ld s1,0(t2) ; .word 0x00100073
# A = 0x20090000000 = 0x90000000 + 2^41  (GPA bit 41 set -> gpf)
#
# The A load takes a guest page fault.  HS handler: sepc += 4, l0[0] := Y,
# hfence.gvma, sret.  The VS refetch of page 0x90000000 is then the next PTW
# request:
#   buggy RTL: gvpn_gpf is computed from the registered vpn, which still holds
#              A (0x20090000) at req.fire -> fast path -> response = stale
#              hptw_resp = X  -> VS executes 0x00000000 (illegal insn)
#   fixed RTL: gvpn_gpf uses the current request vpn (0x90000) -> 0 -> real
#              G-stage walk -> l0[0] = Y -> VS executes 0x00100073 (ebreak)
#include "common.inc"
.option norvc

.equ P_GPA,   0x0000000090000000
.equ TAIL_VA, 0x0000000090000010
.equ A_GPA,   0x0000020090000000
.equ X_PA,    0x0000000080300000
.equ Y_PA,    0x0000000080400000
.equ L0_PA,   0x0000000080015000
.equ PTE_Y,   0x00000000201000FF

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
  li s7, 0
  la t0, m_trap
  csrw mtvec, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0
  li t0, 0x00A0B00C          # il,ebrk,ecall-s,ld,st,pgm + gpf/ld/st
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

# ---- copy the VS stub template to PA X and PA Y -------------------------
  la t0, stub_start
  la t1, stub_end
  sub t1, t1, t0
  la s9, stub_tail
  sub s9, s9, t0             # offset of the tail word inside the stub
  li t2, X_PA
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
  li t2, Y_PA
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
  li t2, X_PA
  add t2, t2, s9
  li t4, 0x00000000
  sw t4, 0(t2)               # X copy: illegal instruction
  li t2, Y_PA
  add t2, t2, s9
  li t4, 0x00100073
  sw t4, 0(t2)               # Y copy: ebreak
  fence

  li t2, X_PA
  add t2, t2, s9
  lw s8, 0(t2)
  PRV msg_tx, s8
  li t2, Y_PA
  add t2, t2, s9
  lw s8, 0(t2)
  PRV msg_ty, s8

# ---- hgatp --------------------------------------------------------------
  la t0, root_tbl
  srli t0, t0, 12
  li t1, (8 << 60)
  or t0, t0, t1
  csrw hgatp, t0
  csrr s8, hgatp
  PRV msg_hgatp, s8
  csrr s8, vsatp
  PRV msg_vsatp, s8

  li t0, (1<<7)              # hstatus.SPV = 1
  csrs hstatus, t0
  li t0, (1<<8)              # sstatus.SPP = 1
  csrs sstatus, t0
  li t0, (1<<1)              # sstatus.SIE = 0
  csrc sstatus, t0
  li t0, P_GPA
  csrw sepc, t0
  sret

# ---- VS stub template (position independent; copied to X and Y) ---------
.balign 4
stub_start:
  li t2, A_GPA
  ld s1, 0(t2)
stub_tail:
  .word 0
stub_end:
.balign 4

# ---- HS trap handler ----------------------------------------------------
hs_trap:
  csrr t0, scause
  li t1, 0x15
  beq t0, t1, h_gpf
  li t1, 2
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
  bnez s7, h_again
  li s7, 1
  la a0, msg_htrap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  csrr t0, sepc
  addi t0, t0, 4
  csrw sepc, t0
  li t0, L0_PA
  li t1, PTE_Y
  sd t1, 0(t0)
  .word 0x62000073           # hfence.gvma zero, zero
  li t0, (1<<7)
  csrs hstatus, t0
  li t0, (1<<8)
  csrs sstatus, t0
  li t0, (1<<1)
  csrc sstatus, t0
  sret

h_ill:                       # 2nd trap: illegal instruction fetched from X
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

h_again:
  la a0, msg_again
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  j halt

# ---- M trap handler: ebreak from VS is not delegated in this RTL --------
m_trap:
  csrr t0, mcause
  li t1, 3
  bne t0, t1, m_other
  csrr t1, mepc
  li t2, TAIL_VA
  beq t1, t2, m_pass       # ebreak fetched from Y -> fixed RTL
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
m_pass:
  la a0, msg_ebrk
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  la a0, msg_pass
  call puts
  j halt

.section .rodata
msg_m:     .asciz "IN_M\n"
msg_hs:    .asciz "IN_HS\n"
msg_tx:    .asciz "X_TAIL "
msg_ty:    .asciz "Y_TAIL "
msg_hgatp: .asciz "HGATP "
msg_vsatp: .asciz "VSATP "
msg_htrap: .asciz "H_TRAP "
msg_ill:   .asciz "H_ILL "
msg_again: .asciz "H_AGAIN "
msg_bad:   .asciz "H_BAD "
msg_mtrap: .asciz "M_TRAP "
msg_ebrk:  .asciz "M_EBREAK "
msg_pass:  .asciz "PASS pr3510\n"
msg_bug:   .asciz "BUG pr3510\n"

.section .pt,"aw",@progbits
.balign 16384
root_tbl:
  .space 1*8
  .dword 0x100000FF                 # root[1] 1GB -> PA 0x40000000 (UART)
  .dword 0x20005001                 # root[2] -> l1_tbl @0x80014000
  .space (2048-3)*8
.balign 4096
l1_tbl:
  .dword 0x200000FF                 # l1[0] 2MB -> PA 0x80000000 (code)
  .dword 0x200800FF                 # l1[1] 2MB -> PA 0x80200000
  .space (0x80-2)*8
  .dword 0x20005401                 # l1[0x80] -> l0_tbl @0x80015000
  .space (512-0x81)*8
.balign 4096
l0_tbl:
  .dword 0x200C00FF                 # l0[0] 4KB -> X 0x80300000
  .space (512-1)*8
