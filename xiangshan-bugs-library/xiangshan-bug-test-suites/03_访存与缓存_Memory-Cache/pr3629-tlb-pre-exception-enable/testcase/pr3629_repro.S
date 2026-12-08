# PR #3629: TLB pre-fault check uses stale s1-stage translation enables
#
# Bug (TLB.scala, 44f2941b): the s0-stage pre-fault classification
#   when (req(i).valid && req(i).bits.checkfullva) {
#     when (vmEnable(i) || s2xlateEnable(i)) { ...pf/gpf... } .otherwise { preaf := af }
# uses vmEnable/s2xlateEnable built from the *previous* request (s1 state:
# isHyperInst/virt_out), while it classifies the current s0 request.
# Fix: build prevmEnable/pres2xlateEnable from virt_in / req_in.hyperinst (s0).
#
# Trigger: on one DTLB load port, an HLV (hyperinst=1, vsatp=hgatp=0 -> no
# translation) in s1, and a normal S-mode load (satp=Sv39 -> translation on)
# in s0 in the next cycle.  Bug uses the HLV's "no translate" -> takes the
# .otherwise branch -> preaf := af, where af = fullva[63:48] != 0.  The
# normal load's high canonical VA sets af -> spurious load access fault.
# The fixed RTL sees prevmEnable=1 -> prepf := pf39 = 0 -> load succeeds.
#
# Program: S-mode with satp=Sv39; VA 0xFFFFFFC000018000 maps (2M superpage)
# to PA 0x80000000 region, PA 0x80018000 holds MAGIC.  A long stream of
# HLV.D (PA 0x80018000) / LD (VA_HIGH) pairs makes HLV and LD land on the
# same load-unit TLB port in adjacent cycles.  The S trap handler counts
# spurious scause=5 on VA_HIGH and skips the faulting LD.
#include "common.inc"
.option norvc
.option arch, +h

.equ PA_DATA, 0x80018000
.equ VA_HIGH, 0xFFFFFFC000018000
.equ MAGIC,   0x5A5AA5A5DEADBEEF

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

  li   t0, PA_DATA
  li   t1, MAGIC
  sd   t1, 0(t0)

  # satp = Sv39 | root_pt>>12
  la   t0, root_pt
  srli t0, t0, 12
  li   t1, (8 << 60)
  or   t0, t0, t1
  csrw satp, t0
  sfence.vma zero, zero

  # delegate load access fault (5) and load page fault (13) to S
  li   t0, (1 << 5) | (1 << 13)
  csrw medeleg, t0
  la   t0, trap_s
  csrw stvec, t0

  li   t0, (1 << 11)          # mstatus.MPP = S
  csrw mstatus, t0
  la   t0, s_entry
  csrw mepc, t0
  mret

s_entry:
  li   sp, 0x80100000
  la   a0, msg_start
  call puts

  li   a3, PA_DATA
  li   a5, VA_HIGH

  # warm up the DTLB entry for VA_HIGH (goes through PTW, must succeed)
  ld   a4, 0(a5)
  li   t1, MAGIC
  bne  a4, t1, warm_fail
  ld   a4, 0(a5)
  bne  a4, t1, warm_fail

  li   s4, 0                  # spurious-fault counter
  li   s3, 0                  # outer loop counter
  li   s5, 12
outer:
  .rept 64
    hlv.d a2, (a3)
    ld    a4, 0(a5)
  .endr
  addi s3, s3, 1
  bltu s3, s5, outer

  la   a0, msg_faults
  call puts
  mv   a0, s4
  call puthex
  li   t0, 0
  beq  s4, t0, ok
  la   a0, msg_bug
  call puts
  j    halt
ok:
  la   a0, msg_pass
  call puts
  j    halt

warm_fail:
  la   a0, msg_warmfail
  call puts
  mv   a0, a4
  call puthex
  j    halt

# ---------------------------------------------------------------------------
.balign 64
trap_s:
  csrr t0, scause
  csrr t1, sepc
  csrr t2, stval
  li   t3, 5                  # load access fault
  bne  t0, t3, utrap
  li   t3, VA_HIGH
  bne  t2, t3, utrap
  addi s4, s4, 1
  addi t1, t1, 4              # skip the faulting ld
  csrw sepc, t1
  sret

utrap:
  la   a0, msg_utrap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  j    halt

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
msg_start:   .asciz "PR3629 START\n"
msg_faults:  .asciz "TRAVERSE faults "
msg_bug:     .asciz "BUG pr3629 spurious load access fault\n"
msg_pass:    .asciz "PASS pr3629\n"
msg_warmfail:.asciz "FAIL warmup value "
msg_utrap:   .asciz "FAIL unexpected S trap\n"
msg_mtrap:   .asciz "FAIL M trap\n"

# ---------------------------------------------------------------------------
# Page tables: root at 0x80010000, L1 at 0x80011000
#   root[1]   = 1G leaf  VA 0x40000000 -> PA 0x40000000 (UART)
#   root[2]   = 1G leaf  VA 0x80000000 -> PA 0x80000000 (code/stack/data)
#   root[256] = pointer to L1
#   L1[0]     = 2M leaf  VA 0xFFFFFFC000000000 -> PA 0x80000000
# ---------------------------------------------------------------------------
.section .pt,"aw",@progbits
.balign 4096
root_pt:
  .quad 0
  .quad 0x100000CF            # [1] 1G: PA 0x40000000, V R W X A D
  .quad 0x200000CF            # [2] 1G: PA 0x80000000
  .zero 8 * (256 - 3)
  .quad 0x20004401            # [256] -> L1 @ 0x80011000
  .zero 8 * (512 - 257)
.balign 4096
l1_pt:
  .quad 0x200000CF            # [0] 2M: PA 0x80000000
  .zero 8 * 511
