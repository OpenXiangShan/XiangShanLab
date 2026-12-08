# PR #3948: do not eliminate the old-vd dependency when vstart != 0.
#
# Before the fix, DecodeUnit set isDependOldVd only for a fixed set of
# instruction classes.  Dispatch2Iq / EntryBundles then drop the vd source
# (srcType=no) whenever the tail is fully overwritten:
#
#   ignoreOldVd := ready(vl) && vl != 0 && !isDependOldVd && (ignoreTail || ignoreWhole)
#
# With vstart != 0 the elements below vstart must keep the OLD vd, so the
# old-vd source may not be dropped.  The fix adds `|| vstartIsNotZero`
# (plus isFof) to isDependOldVd.  Vector *arithmetic* with vstart != 0 is
# rejected by VecExceptionGen (vstartIllegal), so the observable case is a
# unit-stride vector LOAD, which is not vecArith.
#
# The dropped source is the *dependency*, so the defect needs an in-flight
# producer of the old vd at the time the vstart consumer issues:
#
#   v1 = 0x5a5a5a5a                    (committed old value)
#   vle32.v v1, (slowbuf)              producer: first touch of a cold line
#   csrw vstart, 2                     flushes the pipe while producer is in flight
#   vle32.v v1, (fastbuf)              consumer: elems 0,1 must merge with the
#                                      producer's v1 (= 0x77777777); fix waits,
#                                      bug races and merges a stale value.
#   elems 2,3 always come from fastbuf (= 0x22222222).
#
# Verdict:
#   v1[0]==v1[1]==0x77777777, v1[2]==v1[3]==0x22222222, vstart==0 -> PASS.
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0
  csrw mie, zero

  li t0, 0x600                # mstatus.VS = 3 (Dirty)
  csrs mstatus, t0

  # pre-touch fastbuf so the consumer load hits
  la t0, fastbuf
  lw t1, 0(t0)
  lw t1, 4(t0)
  lw t1, 8(t0)
  lw t1, 12(t0)

  vsetvli t0, x0, e32, m1, ta, ma    # vl = vlmax = 4
  li t1, 0x5a5a5a5a
  vmv.v.x v1, t1              # committed old vd

  la t0, slowbuf              # cold line: first data access is the producer
  vle32.v v1, (t0)            # producer, decoded with vstart = 0

  li t0, 2
  csrw vstart, t0             # 0 -> 2: flushPipe while producer is in flight
  la t0, fastbuf
  vle32.v v1, (t0)            # consumer, decoded with vstart = 2

  ecall                       # serialise; vstart is reset at commit

  la t0, outbuf
  vse32.v v1, (t0)            # store 4 elements
  fence
  lw s1, 0(t0)
  lw s2, 4(t0)
  lw s3, 8(t0)
  lw s4, 12(t0)
  csrr s5, vstart

  la a0, msg_v1
  call puts
  mv a0, s1
  call puthex
  mv a0, s2
  call puthex
  mv a0, s3
  call puthex
  mv a0, s4
  call puthex

  la a0, msg_vstart
  call puts
  mv a0, s5
  call puthex

  li t0, 0x77777777
  bne s1, t0, v_bug
  bne s2, t0, v_bug
  li t0, 0x22222222
  bne s3, t0, v_bug
  bne s4, t0, v_bug
  bnez s5, v_bug

  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt

# M-mode trap: only ecall (cause 11) is expected.
m_trap:
  csrr t0, mcause
  li t1, 11
  bne t0, t1, v_mtrap
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

v_mtrap:
  la a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  j halt

.section .data
.align 3
fastbuf: .word 0x22222222,0x22222222,0x22222222,0x22222222
outbuf:  .word 0,0,0,0
.balign 4096
slowbuf: .word 0x77777777,0x77777777,0x77777777,0x77777777

.section .rodata
msg_v1:    .asciz "V1_ELEMS "
msg_vstart:.asciz "VSTART_AFTER "
msg_pass:  .asciz "PASS pr3948 vstart!=0 kept old vd for elements 0..vstart-1\n"
msg_bug:   .asciz "BUG pr3948 old vd eliminated although vstart!=0\n"
msg_mtrap: .asciz "FAIL_MTRAP "
