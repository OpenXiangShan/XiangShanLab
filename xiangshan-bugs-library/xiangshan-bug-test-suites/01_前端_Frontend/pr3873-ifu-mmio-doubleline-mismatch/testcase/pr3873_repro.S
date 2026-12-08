# #3873 IFU: a double-line fetch whose two cache lines have different mmio
#          states (PMA/PBMT) was fetched according to the first line only.
#
# The ICache fetches two 64 B lines for a fetch packet that starts in the
# upper half of a cache line (FtqICacheInfo.crossCacheline); each line gets
# its own iTLB translation and therefore its own `pmp_mmio` / `itlb_pbmt`.
# Before the fix the IFU decided mmio-ness from port 0 alone:
#
#   // buggy (088f3ea4, IFU.scala)
#   // FIXME: what if port 0 is not mmio, but port 1 is?
#   val f2_mmio = !ExceptionType.hasException(f2_exception(0)) &&
#     (fromICache(0).bits.pmp_mmio || Pbmt.isUncache(fromICache(0).bits.itlb_pbmt))
#
# #3873 (211986abe) adds an explicit consistency check over both lines and
# raises an access fault when they disagree:
#
#   val f2_mmio_mismatch_exception = VecInit(Seq.fill(2)(Mux(
#     !fromICache(1).valid ||
#       fromICache(0).bits.pmp_mmio === fromICache(1).bits.pmp_mmio &&
#       fromICache(0).bits.itlb_pbmt === fromICache(1).bits.itlb_pbmt,
#     ExceptionType.none, ExceptionType.af)))
#   val f2_exception = ExceptionType.merge(f2_exception_in, f2_mmio_mismatch_exception)
#
# So with one line cacheable (Svpbmt PMA) and the other non-cacheable
# (Svpbmt IO), the fixed RTL raises an instruction access fault, while the
# buggy RTL silently fetches both lines through the cacheable path and
# executes them ("instructions in mmio space being cached by ICache" per the
# commit message).
#
# Test shape:
#   - machine mode builds an Sv39 table (satp, menvcfg.PBMTE=1) with two
#     identity 4 KiB leaves for the code pages:
#       VA 0x80000000 -> PA 0x80000000, PBMT = 0   (cacheable)
#       VA 0x80001000 -> PA 0x80001000, PBMT = 2   (IO, non-cacheable)
#   - S-mode code jumps to 0x80000FF8: the byte at page offset 0xFF8 is the
#     start of a fetch packet; startAddr(5)=1 selects the double-line path,
#     so port 0 translates 0x80000FF8 (page 0, PBMT 0) and port 1 translates
#     0x80001038 (page 1, PBMT IO).
#   - the instruction at 0x80000FF8 is an `ecall`.  Buggy RTL executes it
#     (S-mode ecall -> M, mcause=9, mepc=0x80000FF8); fixed RTL replaces it
#     with an access fault (mcause=1, mepc=0x80000FF8).
#
# buggy RTL (088f3ea4): mcause = 9 -> BUG pr3873
# fixed RTL (211986abe): mcause = 1 -> PASS pr3873
#include "common.inc"

# Linker relaxation would shrink the code above `target` and move it off
# page offset 0xFF8, so it is disabled for this test.
.option norelax

.equ ROOT,      0x80010000
.equ L1T,       0x80011000
.equ L0T,       0x80012000
.equ TARGET,    0x80000FF8

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0

  # PMP: allow everything in M/S/U
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero

  # menvcfg.PBMTE = 1 so S-mode honours the PTE PBMT bits
  li t0, 1
  slli t0, t0, 62
  csrs menvcfg, t0
  csrr s8, menvcfg

  # zero the three page-table pages
  li t0, ROOT
  li t1, 0x3000
  add t1, t1, t0
1:
  sd zero, 0(t0)
  addi t0, t0, 8
  bltu t0, t1, 1b

  # vpns of VA 0x80000000 (pfn 0x80000): vpn0=0, vpn1=0, vpn2=2
  li t0, 0x80000000
  srli t0, t0, 12
  andi s1, t0, 0x1ff
  srli s2, t0, 9
  andi s2, s2, 0x1ff
  srli s3, t0, 18
  andi s3, s3, 0x1ff

  # root[vpn2] = pointer to L1
  li t1, ROOT
  slli t2, s3, 3
  add t1, t1, t2
  li t2, L1T
  srli t2, t2, 12
  slli t2, t2, 10
  ori t2, t2, 1
  sd t2, 0(t1)

  # L1[vpn1] = pointer to L0
  li t1, L1T
  slli t2, s2, 3
  add t1, t1, t2
  li t2, L0T
  srli t2, t2, 12
  slli t2, t2, 10
  ori t2, t2, 1
  sd t2, 0(t1)

  # L0[vpn0] = identity 4 KiB leaf, PBMT=0 (PMA/cacheable)
  li t1, L0T
  slli t2, s1, 3
  add t1, t1, t2
  li t2, 0x80000000
  srli t2, t2, 12
  slli t2, t2, 10
  li t3, 0xcf                  # V|R|W|X|A|D (U=0: S-mode fetch)
  or t2, t2, t3
  sd t2, 0(t1)
  ld s9, 0(t1)

  # L0[vpn0+1] = identity 4 KiB leaf, PBMT=2 (IO, non-cacheable)
  addi t1, t1, 8
  li t2, 0x80001000
  srli t2, t2, 12
  slli t2, t2, 10
  li t3, 0xcf                  # V|R|W|X|A|D (U=0: S-mode fetch)
  or t2, t2, t3
  li t3, 2
  slli t3, t3, 61
  or t2, t2, t3
  sd t2, 0(t1)
  ld s10, 0(t1)

  # satp = Sv39 | ROOT PPN
  li t0, ROOT
  srli t0, t0, 12
  li t1, 8
  slli t1, t1, 60
  or t0, t0, t1
  csrw satp, t0
  csrr s11, satp
  .word 0x12000073             # sfence.vma zero, zero

  la a0, msg_begin
  call puts
  la a0, msg_menvcfg
  call puts
  mv a0, s8
  call puthex
  la a0, msg_satp
  call puts
  mv a0, s11
  call puthex
  la a0, msg_pte0
  call puts
  mv a0, s9
  call puthex
  la a0, msg_pte1
  call puts
  mv a0, s10
  call puthex

  # M -> S
  li t0, 0x1800
  csrc mstatus, t0
  li t0, 1
  slli t0, t0, 11              # MPP = S
  csrs mstatus, t0
  la t0, s_entry
  csrw mepc, t0
  mret

# S-mode entry: jump to 0x80000FF8, the first byte of a double-line packet.
.balign 4
s_entry:
  li t0, TARGET
  jr t0

# ---------------------------------------------------------------------------
# M-mode trap handler
# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s6, mtval
  la a0, msg_trap
  call puts
  mv a0, s4
  call puthex
  la a0, msg_mepc
  call puts
  mv a0, s5
  call puthex
  la a0, msg_mtval
  call puts
  mv a0, s6
  call puthex

  li t0, TARGET
  bne s5, t0, fail
  li t1, 1                     # instruction access fault -> fixed RTL
  beq s4, t1, pass
  li t1, 9                     # ecall from S-mode -> buggy RTL executed it
  beq s4, t1, bug
  j fail

pass:
  la a0, msg_pass
  call puts
  j halt
bug:
  la a0, msg_bug
  call puts
  j halt
fail:
  la a0, msg_fail
  call puts
  j halt

# The faulting packet must start at page offset 0xFF8: pad .text.init so the
# ecall lands exactly there and the section ends on the page boundary.
.org 0xFF8, 0
.globl target
target:
  ecall
.org 0x1000, 0

.section .rodata
msg_begin:   .asciz "BEGIN pr3873\n"
msg_menvcfg: .asciz "menvcfg="
msg_satp:    .asciz "satp="
msg_pte0:    .asciz "pte_page0="
msg_pte1:    .asciz "pte_page1="
msg_trap:    .asciz "TRAP mcause="
msg_mepc:    .asciz "mepc="
msg_mtval:   .asciz "mtval="
msg_fail:    .asciz "FAIL pr3873 unexpected mcause/mepc\n"
msg_pass:    .asciz "PASS pr3873 double-line fetch across a PBMT boundary raises instruction access fault (mcause=1)\n"
msg_bug:     .asciz "BUG pr3873 double-line fetch with mismatched PBMT states was fetched through the cacheable path and executed (mcause=9)\n"

