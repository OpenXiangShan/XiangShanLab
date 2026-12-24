# vsmerge.S: VU mode, VS-stage Sv39 with hgatp = Bare. All 512 L0 PTEs map 0x80000000-0x801fffff to themselves
# (V R W X U A D), except page 0x8010d000, whose PTE has V = 0. The program loads from 0x8010b000 and 0x8010c000
# (an ebreak after each), then from 0x8010d000, which must raise a load page fault.
# Good trap (a0 = 0): load page fault at `target`. Bad trap (a0 = 1): any other trap, e.g. the `ecall` after it.
#   -DPTE13=...  other flags for page 0x8010d000 (default 0xde: V = 0)
#   -DSKIP11     leave out the load from 0x8010b000
#   -DNOVIRT     U mode with satp instead of VU mode with vsatp
#ifndef PTE13
#define PTE13 0xde
#endif
.option norelax
.option norvc
.section .text.init
.globl _start
_start:
  la   t0, handler
  csrw mtvec, t0
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0
  li   s0, 0x80200000        # root
  li   s1, 0x80201000        # L1
  li   s2, 0x80202000        # L0
  srli t0, s1, 2
  ori  t0, t0, 1
  sd   t0, 16(s0)            # root[2] -> L1 (VA 0x80000000)
  srli t0, s2, 2
  ori  t0, t0, 1
  sd   t0, 0(s1)             # L1[0] -> L0
  li   t1, 0x80000000
  li   t2, 512
  mv   t3, s2
1:
  srli t0, t1, 2
  ori  t0, t0, 0xdf          # V R W X U A D
  sd   t0, 0(t3)
  li   t4, 4096
  add  t1, t1, t4
  addi t3, t3, 8
  addi t2, t2, -1
  bnez t2, 1b
  li   t0, (0x8010d000 >> 2)
  li   t1, PTE13
  or   t0, t0, t1
  li   t3, 8 * 0x10d
  add  t3, t3, s2
  sd   t0, 0(t3)             # L0[0x10d]: page 0x8010d000
  li   t0, 0x8000000000080200
#ifdef NOVIRT
  csrw satp, t0
  sfence.vma
#else
  csrw 0x280, t0             # vsatp: Sv39, ASID 0, root 0x80200000
  csrw 0x680, zero           # hgatp: Bare
  .word 0x22000073           # hfence.vvma
#endif
  li   t0, 0x1800
  csrc mstatus, t0           # MPP = U
#ifndef NOVIRT
  li   t0, 1
  slli t0, t0, 39
  csrs mstatus, t0           # MPV = 1
#endif
  la   t0, vu
  csrw mepc, t0
  mret
vu:
#ifndef SKIP11
  li   a1, 0x8010b000
  ld   a2, 0(a1)             # valid page
  ebreak
#endif
  li   a1, 0x8010c000
  ld   a2, 0(a1)             # valid page, same 8-page group as 0x8010d000
  ebreak
  li   a1, 0x8010d000
target:
  ld   a2, 0(a1)             # V = 0: load page fault expected
  ecall
handler:
  csrr t0, mcause
  li   t1, 3
  bne  t0, t1, 2f
  csrr t0, mepc              # ebreak: skip it
  addi t0, t0, 4
  csrw mepc, t0
  mret
2:
  li   a0, 1
  li   t1, 13
  bne  t0, t1, 3f
  csrr t1, mepc
  la   t2, target
  bne  t1, t2, 3f
  li   a0, 0                 # load page fault at target
3:
  .word 0x0005006b
