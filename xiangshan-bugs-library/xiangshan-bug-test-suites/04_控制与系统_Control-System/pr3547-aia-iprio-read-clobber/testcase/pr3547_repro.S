# #3547 repro: an AIA mireg/sireg *read* must not write the selected iprio
# register.  In NewCSR.scala the miregiprios/siregiprios write-enable
#   mod.w.wen := (addr === mireg) && (miselect === mod.addr)
# was missing the leading `wen &&`, so any access to mireg (even a pure read,
# CSRR with rs1=x0) wrote the selected iprio with `wdata`.
#
# For a read, wdata = regOut (set form with src1 = 0), and regOut for mireg is
# the CSR module's own unused register, which holds the data of the *last
# mireg write*.  Sequence below therefore shows the read-time clobber:
#   miselect=0x30, mireg=0x5A000000   -> iprio0.PrioMSI=0x5A
#   miselect=0x32, mireg=0x00001100   -> iprio2=0x1100 (mireg's spare reg)
#   miselect=0x30, read twice
#   arch-correct (fixed): both reads return 0x5A000000
#   bug: 1st read still returns 0x5A000000 but stores 0x1100 into iprio0,
#        so the 2nd read returns 0x1100.
# The same defect is checked on siselect/sireg (siprio0/siprio2), which is a
# separate, identically-broken loop in the same commit.
#
# The other two parts of the PR (select legality in CSRAIA/CSRPermitModule)
# are not architecturally distinguishable on this RTL: odd selects 0x70..0xFF
# are rejected by the IMSIC black box itself at aia submodule 475284c
# (default case -> illegal), so both versions trap with mcause=2.
#include "common.inc"
.option norvc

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
  li s11, 0                 # unexpected-trap counter
  li s10, 0                 # last mcause

  la a0, msg_m
  call puts

  # ---------------- A: mireg / miprio ----------------
  li t0, 0x30
  csrw 0x350, t0            # miselect = 0x30 (iprio0)
  li t0, 0x5A000000
  csrw 0x351, t0            # iprio0.PrioMSI = 0x5A
  csrr s2, 0x351            # rd0

  li t0, 0x32
  csrw 0x350, t0            # miselect = 0x32 (iprio2)
  li t0, 0x00001100
  csrw 0x351, t0            # iprio2 = 0x1100
  li t0, 0x30
  csrw 0x350, t0            # back to iprio0
  csrr s3, 0x351            # rd1
  csrr s4, 0x351            # rd2

  la a0, msg_rd0
  call puts
  mv a0, s2
  call puthex
  la a0, msg_rd1
  call puts
  mv a0, s3
  call puthex
  la a0, msg_rd2
  call puts
  mv a0, s4
  call puthex

  # ---------------- B: sireg / siprio ----------------
  li t0, 0x30
  csrw 0x150, t0            # siselect = 0x30 (siprio0)
  li t0, 0x33000000
  csrw 0x151, t0            # siprio0.PrioMSI = 0x33
  csrr s6, 0x151            # rd0

  li t0, 0x32
  csrw 0x150, t0            # siselect = 0x32 (siprio2)
  li t0, 0x00002200
  csrw 0x151, t0            # siprio2 = 0x2200
  li t0, 0x30
  csrw 0x150, t0            # back to siprio0
  csrr s7, 0x151            # rd1
  csrr s8, 0x151            # rd2

  la a0, msg_sd0
  call puts
  mv a0, s6
  call puthex
  la a0, msg_sd1
  call puts
  mv a0, s7
  call puthex
  la a0, msg_sd2
  call puts
  mv a0, s8
  call puthex

  la a0, msg_trp
  call puts
  mv a0, s11
  call putdec

  # ---------------- verdict ----------------
  li t0, 0x5A000000
  bne s2, t0, at_fail
  bne s3, t0, at_fail
  bne s4, t0, at_fail
  li t0, 0x33000000
  bne s6, t0, at_fail
  bne s7, t0, at_fail
  bne s8, t0, at_fail
  bnez s11, at_fail
  la a0, msg_pass
  call puts
  j halt
at_fail:
  la a0, msg_fail
  call puts
  j halt

m_trap:
  csrr s10, mcause
  csrr t6, mepc
  addi t6, t6, 4
  csrw mepc, t6
  addi s11, s11, 1
  mret

.section .rodata
msg_m:    .asciz "IN_M\n"
msg_rd0:  .asciz "A_M_RD0 "
msg_rd1:  .asciz "A_M_RD1 "
msg_rd2:  .asciz "A_M_RD2 "
msg_sd0:  .asciz "A_S_RD0 "
msg_sd1:  .asciz "A_S_RD1 "
msg_sd2:  .asciz "A_S_RD2 "
msg_trp:  .asciz "UNEXPECTED_TRAPS "
msg_pass: .asciz "PASS pr3547\n"
msg_fail: .asciz "FAIL pr3547\n"
