# PR #3639: exception vaddr must be canonicalized for exceptions detected
# after address translation (GenExceptionVa).
#
# Bug (bbaa6b7c, MemBlock.scala):
#   io.mem_to_ooo.lsqio.vaddr := RegNext(Mux(atomics..., misalign..., ...))
#   -> the raw value from the LSQ exception buffer is written to *tval.
# Fix (46e9ee74):
#   exceptionVaNeedExt = !atomics && (misalignOverwrite || (!vsegment && lsq.vaNeedExt))
#   io.mem_to_ooo.lsqio.vaddr := RegNext(GenExceptionVa(mode, isVirt,
#       vaNeedExt, satp, vsatp, hgatp, exceptionVaddr))
#   GenExceptionVa sign/zero-extends the truncated VA according to the mode.
#
# Trigger: Sv39 S-mode; VA_A = 0xFFFFFFC000000000 maps to a valid page,
# VA_B = VA_A + 0x1000 has an invalid PTE.  An unaligned LD at VA_A+0xffe
# crosses the 16B boundary and the page boundary; the misalign buffer splits
# it into LH@VA_A+0xffe (page A, ok) and LD@VA_B (page B, page fault).
# The misalign-buffer overwrite path hands the VAddrBits(50)-truncated split
# address to MemBlock.  Bug: *tval = zero-extended 50-bit value
# (0x0003FFC000001000).  Fix: GenExceptionVa('Sv39') sign-extends the low
# 39 bits -> 0xFFFFFFC000001000, the architectural faulting VA.
#
# The program checks stval against the canonical VA_B: bug prints BUG, fix
# prints PASS.
#include "common.inc"
.option norvc

.equ VA_A, 0xFFFFFFC000000000
.equ VA_B, 0xFFFFFFC000001000

.section .text.init,"ax",@progbits
.globl _start
_start:
  li   sp, 0x80100000
  la   t0, trap_m
  csrw mtvec, t0
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0

  # satp = Sv39 | root_pt>>12
  la   t0, root_pt
  srli t0, t0, 12
  li   t1, (8 << 60)
  or   t0, t0, t1
  csrw satp, t0

  # delegate misaligned/access/page faults (load+store) to S-mode
  li   t0, (1 << 4) | (1 << 5) | (1 << 6) | (1 << 7) | (1 << 13) | (1 << 15)
  csrw medeleg, t0
  la   t0, trap_s
  csrw stvec, t0

  li   t0, (1 << 11)            # mstatus.MPP = S
  csrw mstatus, t0
  la   t0, s_entry
  csrw mepc, t0
  mret

s_entry:
  sfence.vma zero, zero
  li   sp, 0x80100000
  la   a0, msg_start
  call puts

  li   s4, 0                    # recorded scause
  li   s5, 0                    # recorded stval
  li   s6, 0                    # trap count
  li   a3, VA_A

  # sanity: aligned 8B load from mapped page A must not trap
  ld   t2, 0(a3)

  # unaligned 8B load at VA_A+0xffe -> second half lands in unmapped page B
  la   a0, msg_attempt
  call puts
  li   t3, 0xffe
  add  a5, a3, t3
  ld   a4, 0(a5)

  la   a0, msg_cause
  call puts
  mv   a0, s4
  call puthex
  la   a0, msg_val
  call puts
  mv   a0, s5
  call puthex
  la   a0, msg_count
  call puts
  mv   a0, s6
  call puthex

  li   t0, 1
  bne  s6, t0, bad
  li   t0, 13                   # load page fault
  bne  s4, t0, bad
  li   t0, VA_B
  bne  s5, t0, bad
  la   a0, msg_pass
  call puts
  j    halt

bad:
  la   a0, msg_bug
  call puts
  j    halt

# ---------------------------------------------------------------------------
# S-mode trap handler: record scause/stval, skip the faulting instruction.
.balign 64
trap_s:
  csrr s4, scause
  csrr s5, stval
  addi s6, s6, 1
  csrr t0, sepc
  addi t0, t0, 4
  csrw sepc, t0
  sret

.balign 64
trap_m:
  la   a0, msg_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j    halt

.section .rodata
msg_start:   .asciz "PR3639 START\n"
msg_attempt: .asciz "unaligned cross-page load\n"
msg_cause:   .asciz "scause "
msg_val:     .asciz "stval  "
msg_count:   .asciz "traps  "
msg_pass:    .asciz "PASS pr3639\n"
msg_bug:     .asciz "BUG pr3639 stval is not the canonical faulting va\n"
msg_mtrap:   .asciz "FAIL M trap\n"

# ---------------------------------------------------------------------------
# Page tables: root at 0x80010000, L1 at 0x80011000, L0 at 0x80012000
#   root[1]   = 1G leaf  VA 0x40000000 -> PA 0x40000000 (UART)
#   root[2]   = 1G leaf  VA 0x80000000 -> PA 0x80000000 (code/stack/data)
#   root[256] = pointer to L1            (VA 0xFFFFFFC000000000)
#   L1[0]     = pointer to L0
#   L0[0]     = leaf      VA_A -> PA 0x80018000 (valid)
#   L0[1]     = 0         VA_B -> page fault
# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
root_pt:
  .quad 0
  .quad 0x100000CF              # [1] 1G: PA 0x40000000, V R W X A D
  .quad 0x200000CF              # [2] 1G: PA 0x80000000
  .zero 8 * (256 - 3)
  .quad 0x20004401              # [256] -> L1 @ 0x80011000
  .zero 8 * (512 - 257)
.balign 4096
l1_pt:
  .quad 0x20004801              # [0] -> L0 @ 0x80012000
  .zero 8 * 511
.balign 4096
l0_pt:
  .quad 0x200060CF              # [0] VA_A -> PA 0x80018000, V R W X A D
  .zero 8 * 511
