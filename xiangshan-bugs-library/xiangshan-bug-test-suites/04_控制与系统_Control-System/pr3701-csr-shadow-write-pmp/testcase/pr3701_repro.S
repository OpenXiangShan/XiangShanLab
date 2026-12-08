# PR #3701: illegal CSR writes were still applied to the "shadow" storage
# registers of PMP / mireg / sireg / perf counters, because those modules'
# write enables used the raw `wen` instead of `wenLegal`.
#
# Buggy NewCSR.scala:
#   pmpEntryMod.io.in.wen := wen
#   mod.w.wen := wen && (addr === (0x3A0 + i/8*2))   // pmpcfg
#   mod.w.wen := wen && (addr === (0x3B0 + i))       // pmpaddr
# Fix:
#   pmpEntryMod.io.in.wen := wenLegal
#   mod.w.wen := wenLegal && ...
#
# Program (single core, M then S mode):
#   1. M-mode: clear pmpcfg0/pmpaddr0, set mtvec, drop to S mode
#      (mstatus.MPP=01, mepc=s_entry, mret).
#   2. S-mode: csrw pmpcfg0, 0x07   -> EX_II (M-only CSR)
#   3. trap handler (M): go to s_entry2
#   4. S-mode: csrw pmpaddr0, 0x123456 -> EX_II
#   5. trap handler: read pmpcfg0 / pmpaddr0 in M mode.
#      Buggy: 0x07 / 0x123456 (shadow write applied).  Fixed: 0 / 0.
# Verdict: any non-zero read -> BUG; both zero with two cause=2 traps -> PASS.
#include "common.inc"

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, m_trap
  csrw mtvec, t0

  la a0, msg_in
  call puts

  # Entry 0: NAPOT, R|W|X, covers the whole address space so that the
  # S-mode code/data accesses below are permitted (XiangShan denies S/U
  # accesses when no PMP entry matches).
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f               # A=NAPOT(11), X=1, W=1, R=1
  csrw pmpcfg0, t0

  # Clear the entry 8 cfg/addr that the S-mode attempts will target.
  csrw pmpcfg2, zero
  csrw pmpaddr8, zero

  # enter S mode: MPP=01, MPIE=1
  li t0, 0
  csrw mstatus, t0
  li t0, (1<<11)            # MPP = S
  csrs mstatus, t0
  li t0, (1<<7)             # MPIE
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

s_entry:
  li t0, 0x07               # R|W|X, A=OFF (PMP entry inactive)
  csrw pmpcfg2, t0          # illegal in S mode -> EX_II
  j s_done

s_entry2:
  li t0, 0x123456
  csrw pmpaddr8, t0         # illegal in S mode -> EX_II
s_done:
  # should never get here
  la a0, msg_no_trap
  call puts
  j halt

m_trap:
  csrr t0, mcause
  csrr t1, mepc
  la t2, trap_count
  ld t3, 0(t2)
  addi t3, t3, 1
  sd t3, 0(t2)
  li t4, 2
  bne t0, t4, v_bad_cause
  li t4, 1
  bne t3, t4, 1f
  # first trap: continue with the pmpaddr0 attempt
  la t0, s_entry2
  csrw mepc, t0
  mret
1:
  # second trap: inspect the PMP CSRs from M mode
  csrr s1, pmpcfg2
  csrr s2, pmpaddr8
  la a0, msg_vals
  call puts
  mv a0, s1
  call puthex
  mv a0, s2
  call puthex
  or t0, s1, s2
  bnez t0, v_bug
  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt
v_bad_cause:
  la a0, msg_bad_cause
  call puts
  csrr a0, mcause
  call puthex
  j halt

.section .rodata
msg_in:        .asciz "IN_CSR_SHADOW_PMP\n"
msg_vals:      .asciz "PMPCFG2,PMPADDR8 "
msg_pass:      .asciz "PASS pr3701 illegal S-mode pmp writes did not change PMP CSRs\n"
msg_bug:       .asciz "BUG pr3701 illegal S-mode pmp write changed PMP CSRs (shadow write)\n"
msg_no_trap:   .asciz "FAIL illegal pmp write did not trap\n"
msg_bad_cause: .asciz "FAIL unexpected cause="

.section .data
.balign 8
trap_count: .dword 0
trap_cause: .dword 0
