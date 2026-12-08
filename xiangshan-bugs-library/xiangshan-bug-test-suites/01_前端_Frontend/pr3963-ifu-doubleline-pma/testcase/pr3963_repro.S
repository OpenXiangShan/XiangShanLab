# PR #3963: the IFU marks the "doubleline mmio/pbmt mismatch" access fault on
#           BOTH cache lines.  Only the second line should carry it.
#
# bug RTL dc4fac13 (frontend/IFU.scala:394-409):
#   val f2_mmio_mismatch_exception = VecInit(Seq.fill(2)(Mux(
#     !fromICache.bits.doubleline || (
#       fromICache.bits.pmp_mmio(0) === fromICache.bits.pmp_mmio(1) &&
#         fromICache.bits.itlb_pbmt(0) === fromICache.bits.itlb_pbmt(1)),
#     ExceptionType.none, ExceptionType.af)))
#   f2_exception_vec then applies f2_exception(0) to every instruction whose
#   starting-line bit equals startAddr's, f2_exception(1) to the other half
#   (IFU.scala:440-448).  So when a fetch block crosses a cache-line boundary
#   whose two halves disagree, ALL instructions of the first (fetchable) line
#   get an access fault, not just the ones on the second line.
#
# fix 35850f17 (IFU.scala:394-412):
#   val f2_mmio_mismatch_exception = VecInit(Seq(
#     ExceptionType.none,           // first line: never
#     Mux(... mismatch ..., ExceptionType.af)))
#
# Why this is reachable without programmable PMA:
#   The check also compares itlb_pbmt(0) with itlb_pbmt(1), and PBMT is a
#   per-PTE attribute (Svpbmt, listed in ISAExtensions at this commit).
#   menvcfg.PBMTE (bit 62) and henvcfg.PBMTE (bit 62) are RW (MachineLevel
#   .scala:636, HypervisorLevel.scala:74/335); L2TLB takes the effective
#   pbmte for an S-stage walk from hPBMTE/mPBMTE (L2TLB.scala:560) and
#   PteBundle.pbmt is PTE[62:61] (MMUBundle.scala:667-668, Pbmt.nc = "b01").
#
# Test:
#   M: PMP entry 0 = TOR [0, 2^46) RWX; medeleg=0.
#   M: build an identity Sv39 map at PA 0x8020_0000..0x8020_2FFF:
#        VA 0x8000_F000 leaf: pbmt = PMA (0)
#        VA 0x8001_0000 leaf: pbmt = NC  (1)   <- non-cacheable page
#      satp = (8<<60) | ppn(0x80200); menvcfg.PBMTE = henvcfg.PBMTE = 1.
#   M: write "addi s11,s11,1" four times at 0x8000_FFF8..0x8001_0004, fence.i.
#   M: s11 = 0; mret to S at 0x8000_FFF8.
#      startAddr bit 5 = 1  =>  FTQ crossCacheline = true (FrontendBundle.scala
#      :45 crossCacheline = startAddr(blockOffBits-1)), so ICache translates
#      both 0x8000_FFF8 (page 0x8000_F000) and startAddr+64 = 0x8001_0038
#      (page 0x8001_0000) and the block can contain 0x8001_0000.
#      buggy: pbmt mismatch -> af on line 0 too -> trap at 0x8000_FFF8, s11=0
#      fixed: line 0 executes (s11=2), trap at 0x8001_0000
#
# buggy RTL: mcause=1, sepc=0x8000FFF8, s11=0 -> BUG pr3963
# fixed RTL: mcause=1, sepc>=0x80010000, s11=2 -> PASS pr3963
#include "common.inc"
.option norvc

.equ STUB,    0x8000FFF8
.equ PAGE1,   0x80010000
.equ PT_ROOT, 0x80200000
.equ PT_L1,   0x80201000
.equ PT_L0,   0x80202000
.equ SATP_VAL, 0x8000000000080200     # Sv39, root ppn = 0x80200

.macro PRV lbl, reg
  la a0, \lbl
  call puts
  mv a0, \reg
  call puthex
.endm

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80300000
  la t0, m_trap
  csrw mtvec, t0
  csrw mie, zero
  csrw medeleg, zero

  # PMP entry 0: TOR [0, 2^46), R/W/X -- S-mode must be able to fetch
  li t0, 0x3FFFFFFFFFFF
  csrw pmpaddr0, t0
  li t0, 0x0F
  csrw pmpcfg0, t0

  # ---- page tables (identity map, 0x8020_0000 ..) ------------------------
  li t0, PT_ROOT
  li t1, 0x20080401              # root[2]   -> L1  (0x80201 << 10 | V)
  sd t1, 16(t0)
  li t0, PT_L1
  li t1, 0x20080801              # L1[0]     -> L0  (0x80202 << 10 | V)
  sd t1, 0(t0)
  li t0, PT_L0
  li t1, 0x20003CCF              # L0[15] page 0x8000_F000, pbmt=PMA
  sd t1, 120(t0)
  li t1, 0x20000000200040CF      # L0[16] page 0x8001_0000, pbmt=NC(1)
  sd t1, 128(t0)

  # ---- stub: four "addi s11,s11,1" (0x001D8D93) across the boundary ------
  li t0, STUB
  li t1, 0x001D8D93
  sd t1, 0(t0)                   # 0x8000_FFF8  (line 0)
  sd t1, 4(t0)                   # 0x8000_FFFC  (line 0)
  sd t1, 8(t0)                   # 0x8001_0000  (line 1, non-cacheable page)
  sd t1, 12(t0)                  # 0x8001_0004  (line 1)
  fence.i

  # ---- enable Svpbmt -----------------------------------------------------
  li t0, (1 << 62)
  csrs 0x30a, t0                 # menvcfg.PBMTE = 1
  csrs 0x60a, t0                 # henvcfg.PBMTE = 1 (S-stage pbmte source)
  csrr s10, 0x30a
  csrr s9, 0x60a
  PRV msg_menv, s10
  PRV msg_henv, s9

  # ---- turn on Sv39 and enter S-mode at the crossing block ---------------
  li t0, SATP_VAL
  csrw satp, t0
  sfence.vma zero, zero

  li s11, 0
  li t0, 0x1800
  csrc mstatus, t0               # MPP = 0
  li t0, (1 << 11)
  csrs mstatus, t0               # MPP = S
  li t0, STUB
  csrw mepc, t0
  mret

# ---- M-mode trap handler --------------------------------------------------
m_trap:
  csrr s7, mcause
  csrr s8, mepc
  la a0, msg_cause
  call puts
  mv a0, s7
  call puthex
  la a0, msg_sepc
  call puts
  mv a0, s8
  call puthex
  la a0, msg_s11
  call puts
  mv a0, s11
  call puthex

  li t1, 1
  bne s7, t1, v_err              # only the mmio-mismatch af is expected
  li t1, 2
  blt s11, t1, v_bug             # line 0 did not execute -> buggy line0 af
  li t1, PAGE1
  blt s8, t1, v_bug              # trapped before the second line -> buggy
  la a0, msg_pass
  call puts
  j halt

v_bug:
  la a0, msg_bug
  call puts
  j halt
v_err:
  la a0, msg_err
  call puts
  j halt

.section .rodata
msg_menv:  .asciz "MENVCFG "
msg_henv:  .asciz "HENVCFG "
msg_cause: .asciz "MCAUSE "
msg_sepc:  .asciz "SEPC "
msg_s11:   .asciz "S11 "
msg_pass:  .asciz "PASS pr3963 first line of a pbmt-mismatch doubleline fetch executed, fault only on the second line\n"
msg_bug:   .asciz "BUG pr3963 mmio/pbmt mismatch faulted the first (fetchable) cache line\n"
msg_err:   .asciz "ERROR pr3963 unexpected trap\n"
