# PR #3695: the ROB must stop enqueueing while VecExcpMod is busy merging
#           the old/new vector-register data of a faulting vector load.
#
# Bug version 640977d3, CtrlBlock.scala:
#   private val vecExcpModBusy = io.fromVecExcpMod.busy
#   PipelineConnect(decode.io.out(i), decodePipeRename(i),
#                   rename.io.in(i).ready && !vecExcpModBusy, ...)
# so only the decode->rename stage is stalled; uops that already left rename
# (dispatch stage) can still be enqueued into the ROB while VecExcpMod is
# merging.  The ROB enq pointer then moves while the RAB/RAT special walk
# that feeds the merge is still running, and the merge can complete with
# wrong register mappings / the handler can read the merged vd too early.
#
# Fix b9a37d2f:
#   CTRL: remove the ready gating
#   ROB : io.enq.canAccept  &&= !io.fromVecExcpMod.busy
#         enqPtrGenModule.io.allowEnqueue &&= !io.fromVecExcpMod.busy
#         (rob.io.fromVecExcpMod.busy := io.fromVecExcpMod.busy)
#
# Test: a faulting unit-stride vector load with a long merge window.
#
#   M: PMP entries
#        entry0 TOR [0, 0x80200000)  R/W/X
#        entry1 TOR [0x80200000, 0x80201000) no permissions
#        entry2 TOR [0x80201000, 2^48) R/W/X
#      mstatus.FS/VS = Initial; MPP = S; mret.
#   S: Pre-fill v8..v15 (e32, m8 = 32 elements) with 0xAAAAAAAA.
#      Word 0x801FFFFC (last word of the allowed page) = 0x55555555.
#      Execute
#        vsetvli s10, s11, e32, m8, ta, ma
#        vle32.v  v8, (0x801FFFFC)
#      Element 0 loads 0x55555555; elements 1..31 land in the denied 4 KiB page
#      and raise a load access fault (mcause 5, vstart = 1) at commit.
#      (The load must run in S-mode: a non-locked PMP deny entry only
#       restricts S/U accesses, M-mode bypasses it.)
#
#   Before the faulting load commits, VecExcpMod merges old/new vd data for
#   the whole LMUL=8 group (mergeVd + mvOldVd can last several cycles).
#   The handler checks the merged vd and the trap attribution:
#        element 0        == 0x55555555   (new data)
#        elements 1..31   == 0xAAAAAAAA   (pre-instruction data)
#
#   - fixed RTL: the ROB accepts no new entries while the merge runs, so the
#     load access fault is taken at the vle32.v itself (mcause 5,
#     mepc = vle_insn, mtval = 0x80200000, vstart = 1) and vd holds the
#     correct old/new merge                                     -> PASS
#   - buggy RTL: uops already past rename keep entering the ROB during the
#     merge.  The vle32.v does record vstart = 1, but its access fault is
#     never taken: execution falls through into the following S-mode ecall
#     and the M handler sees mcause 9 (ecall) - the fault is lost   -> BUG
#
# Verdict: mcause == 5 && mepc == vle_insn && mtval == 0x80200000 &&
#          vd[i] == (i < vstart ? 0x55555555 : 0xAAAAAAAA)   -> PASS pr3695
#          an ecall trap observed instead                    -> BUG pr3695
#include "common.inc"
.option norvc

.equ DENY_LO,   0x80200000
.equ DATA_LAST, 0x801FFFFC
.equ NEWVAL,    0x55555555
.equ OLDVAL,    0xAAAAAAAA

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

  # PMP: allow-all except one 4 KiB page at 0x80200000
  li t0, 0x20080000           # 0x80200000 >> 2
  csrw pmpaddr0, t0
  li t0, 0x20080400           # 0x80201000 >> 2
  csrw pmpaddr1, t0
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr2, t0
  li t0, 0x000F080F           # entry0=0x0F entry1=0x08(TOR,no perm) entry2=0x0F
  csrw pmpcfg0, t0

  # FS=Initial, VS=Initial
  li t0, 0x2200
  csrs mstatus, t0

  # new data in the last word of the allowed page
  li t0, DATA_LAST
  li t1, NEWVAL
  sw t1, 0(t0)

  # MPP = S, enter S-mode
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1 << 11)
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

# ---- S-mode (PMP entry1 denies[0x80200000,0x80201000)) ------------------
.balign 4
s_entry:
  # v8..v15 = OLDVAL
  li s11, 32
  li t0, OLDVAL
  vsetvli s10, s11, e32, m8, tu, mu
  vmv.v.x v8, t0

  # faulting load: element 0 in the allowed page, elements 1..31 in denied page
  li s11, 32
  li a0, DATA_LAST
  vsetvli s10, s11, e32, m8, ta, ma
vle_insn:
  vle32.v v8, (a0)

  # no exception: tell the M handler via ecall (mcause 9)
  ecall
  j halt

# ---- M-mode trap handler ----------------------------------------------
.balign 4
m_trap:
  csrr s2, mcause
  li t0, 9                    # S-mode ecall = no exception happened
  beq s2, t0, h_ecall
  csrr s3, mepc
  csrr s4, mtval
  csrr s8, vstart             # CSR 0x008
  la a0, msg_trap
  call puts
  PRV msg_mcause, s2
  PRV msg_mepc, s3
  PRV msg_mtval, s4
  PRV msg_vstart, s8

  # store the whole v8..v15 group to memory, then check every element
  li s11, 32
  la t1, vs_buf
  vsetvli s10, s11, e32, m8, tu, mu
  vse32.v v8, (t1)

  li s5, 0                    # index
  li s6, 0                    # mismatch count
loop:
  slli t0, s5, 2
  li s11, 32
  la t1, vs_buf
  add t0, t1, t0
  lwu s7, 0(t0)
  mv a0, s7
  call puthex

  li t2, OLDVAL
  bge s5, s8, 2f              # i >= vstart -> pre-instruction data
  li t2, NEWVAL               # i <  vstart -> newly loaded data
2:
  beq s7, t2, 3f
  addi s6, s6, 1
3:
  addi s5, s5, 1
  li t0, 32
  blt s5, t0, loop

  la a0, msg_badcnt
  call puts
  mv a0, s6
  call putdec

  li t0, 5                    # load access fault
  bne s2, t0, v_setup
  li t0, 0x80200000           # first element in the denied page
  bne s4, t0, v_bug
  la t0, vle_insn             # fault must be attributed to the vle32.v
  bne s3, t0, v_bug
  beqz s6, v_pass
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
h_ecall:
  la a0, msg_noexc
  call puts
  csrr s8, vstart             # vstart != 0 proves the load partially faulted
  PRV msg_vstart, s8
  la a0, msg_lost
  call puts
  j halt

.section .rodata
msg_noexc:  .asciz "NO_EXCEPTION\n"
msg_lost:   .asciz "BUG pr3695 the vle32.v access fault was not taken (vstart above): execution fell through to the following ecall\n"
msg_trap:   .asciz "M_TRAP\n"
msg_mcause: .asciz "mcause  "
msg_mepc:   .asciz "mepc    "
msg_mtval:  .asciz "mtval   "
msg_vstart: .asciz "vstart  "
msg_badcnt: .asciz "mismatches "
msg_pass:   .asciz "PASS pr3695 handler observed the fully merged vd after the vector load fault\n"
msg_bug:    .asciz "BUG pr3695 vd read during/after a corrupted merge: old vector elements not preserved\n"
msg_setup:  .asciz "SETUP pr3695 unexpected mcause\n"

.section .bss
.balign 64
vs_buf: .space 256
