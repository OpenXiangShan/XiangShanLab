# PR #3714: ExceptionGen must copy ALL vector exception info when two
#           writebacks share a robIdx and the smaller-vstart one wins.
#
# Bug version b7a4433d, backend/rob/ExceptionGen.scala, same-robIdx branch:
#     current.exceptionVec := Mux(isVecUpdate, s1_out_bits.exceptionVec, current)
#     current.flushPipe / replayInst / singleStep updated
#     current.trigger := (s1_out_bits.trigger | current.trigger)   // OR!
#     current.vstart  := Mux(isVecUpdate, s1_out_bits.vstart, ...)
#     (hasException, vstartEn, isVecLoad, isVlm, isStrided, isIndexed,
#      isWhole, nf, vsew, veew, vlmul are NOT updated)
#
# Fix 19870d35:
#     every one of those fields is assigned from s1_out_bits when isVecUpdate,
#     and trigger is taken from the smaller-vstart uop instead of OR-ing.
#     isVecUpdate = s1_out_bits.vstart < current.vstart || !current.vstartEn
#
# The enq path (frontend) fills ExceptionGen with vstartEn = false,
# isVecLoad = false, vstart = 0.  A vector load decoded while the CSR vstart
# is non-zero gets flushPipe on uop0 and on its last uop
# (DecodeUnitComp.scala:197/1946), so an enq-path ExceptionGen report with
# hasException = false / flushPipe = true exists for the vle's own robIdx.
# The vle still executes; its LSU writeback then reports the access fault
# with the same robIdx and the real vstart.  The equal-robIdx merge runs with
# isVecUpdate = true (because !current.vstartEn) - exactly the case the fix
# repairs:
#
#   - fixed RTL: vstartEn / isVecLoad / vstart (= 4) from the faulting
#     writeback reach the ROB, so the vstart CSR is written and VecExcpMod
#     merges old/new vd from the correct element               -> PASS
#   - buggy RTL: exceptionVec/vstart are updated but vstartEn/isVecLoad stay
#     false, so the vstart CSR write and the VecExcpMod merge never happen;
#     the handler sees a stale vstart and a vd missing the old data -> BUG
#
# Test:
#   M: PMP entry0 TOR [0, 0x80200000) R/W/X
#      entry1 TOR [0x80200000, 0x80201000) no permissions
#      entry2 TOR [0x80201000, 2^48) R/W/X
#      mstatus.FS/VS = Initial.
#      Word 0x801FFFF4/8/C = 0x55555555.
#      MPP = S, medeleg = 0, mret.
#   S: v8..v15 (e32, m8, tu) = 0xAAAAAAAA
#      a0 = 0x801FFFF0
#      csrw vstart, 1     # 0->1 write: NewCSR vstartChange flushes the pipe,
#                         # so the following vle is re-decoded with vstart=1
#    vle_insn:
#      vle32.v v8, (a0)   # starts at element 1; element 4 (= 0x80200000) faults
#      ecall              # only reached if no trap was taken
#
#   Handler checks the trap attribution and the merged vd:
#      mcause == 5 (load access fault), mepc == vle_insn,
#      mtval == 0x80200000, vstart CSR == 4
#      vd[0]    == 0xAAAAAAAA   (below the initial vstart: undisturbed)
#      vd[1..3] == 0x55555555   (completed elements of this instruction)
#      vd[4..31]== 0xAAAAAAAA   (tail: old data restored by VecExcpMod)
#
# Verdict: all of the above -> PASS pr3714;  an ecall, vstart != 4 (stale
#          vstartEn) or an unmerged vd -> BUG pr3714
#include "common.inc"
.option norvc

.equ LOAD_BASE, 0x801FFFF0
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

  # new data in the last three words of the allowed page
  li t0, LOAD_BASE + 4
  li t1, NEWVAL
  sw t1, 0(t0)
  li t0, LOAD_BASE + 8
  sw t1, 0(t0)
  li t0, LOAD_BASE + 12
  sw t1, 0(t0)

  # MPP = S, enter S-mode
  li t0, 0x1800
  csrc mstatus, t0
  li t0, (1 << 11)
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

# ---- S-mode (PMP entry1 denies [0x80200000,0x80201000)) ------------------
.balign 4
s_entry:
  # v8..v15 = OLDVAL
  li s11, 32
  li t0, OLDVAL
  vsetvli s10, s11, e32, m8, tu, mu
  vmv.v.x v8, t0

  li a0, LOAD_BASE
  # vstart 0 -> 1: NewCSR vstartChange flushes the frontend, so the vle
  # below is decoded with vstart = 1 (and gets flushPipe on uop0/last uop)
  li t0, 1
  csrw vstart, t0
vle_insn:
  vle32.v v8, (a0)            # starts at element 1, faults at element 4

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
  csrr s8, vstart             # CSR 0x008, read before any vector insn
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
  la t1, vs_buf
  add t0, t1, t0
  lwu s7, 0(t0)
  mv a0, s7
  call puthex

  li t2, OLDVAL               # default: old data
  li t0, 1
  blt s5, t0, 2f              # i == 0: below initial vstart -> old
  li t0, 4
  bge s5, t0, 2f              # i >= 4: tail -> old
  li t2, NEWVAL               # 1 <= i <= 3: loaded new data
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
  li t0, 4                    # vstart of the first faulting element
  bne s8, t0, v_bug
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
  csrr s8, vstart             # vstart != 0 proves the load started at 1
  PRV msg_vstart, s8
  la a0, msg_lost
  call puts
  j halt

.section .rodata
msg_noexc:  .asciz "NO_EXCEPTION\n"
msg_lost:   .asciz "BUG pr3714 the vle32.v access fault was not taken: execution fell through to the following ecall\n"
msg_trap:   .asciz "M_TRAP\n"
msg_mcause: .asciz "mcause  "
msg_mepc:   .asciz "mepc    "
msg_mtval:  .asciz "mtval   "
msg_vstart: .asciz "vstart  "
msg_badcnt: .asciz "mismatches "
msg_pass:   .asciz "PASS pr3714 vector exception info matches the smaller-vstart uop\n"
msg_bug:    .asciz "BUG pr3714 stale vector exception info merged for equal robIdx\n"
msg_setup:  .asciz "SETUP pr3714 unexpected mcause\n"

.section .bss
.balign 64
vs_buf: .space 256
