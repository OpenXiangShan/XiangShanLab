# crosspage_pair.S: two back-to-back misaligned stores, each crossing a 4 KiB page into a physically NON-adjacent
# page. Expected: C's upper bytes land in C's translated upper page P3; the page physically after C's lower page (V) is
# untouched. Build: -DSPIKE for the Spike/tohost version, default for XiangShan DiffTest (good trap = a0 0 + 0x0005006b).
#   VA 0x40000000 -> P0 0x80020000   VA 0x40001000 -> P1 0x80024000     (store B crosses P0 -> P1)
#   VA 0x40002000 -> P2 0x80022000   VA 0x40003000 -> P3 0x80026000     (store C crosses P2 -> P3)
#   V = 0x80023000: physically after P2 (where a misdirected upper half of C would go)
.option norelax
.section .text.init
.globl _start
_start:
  la   t0, trap
  csrw mtvec, t0
  csrw medeleg, zero
  csrw mideleg, zero
  csrw mie, zero
  li   t0, -1
  srli t0, t0, 10
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0
  li   t0, 0x8000100000080010     # Sv39, ASID 1, root 0x80010000
  csrw satp, t0
  sfence.vma x0, x0
  li   t0, 0x1800
  csrc mstatus, t0
  li   t0, 0x800
  csrs mstatus, t0                # MPP = S
  la   t0, s_entry
  csrw mepc, t0
  mret
s_entry:
  li   s0, 0x1122334455667788
  li   s1, 0x99aabbccddeeff00
  li   a4, 0x40001000
  li   a5, 0x40003000
  ld   t0, -8(a4)                 # warm the four TLB entries and lines (a cold walk delays C past B's dequeue)
  ld   t0, 0(a4)
  ld   t0, -8(a5)
  ld   t0, 0(a5)
  add  x0, x0, t0
  sd   s0, -4(a4)                 # B: 0x40000ffc..0x40001003, P0 end -> P1 start
  sd   s1, -4(a5)                 # C: 0x40002ffc..0x40003003, P2 end -> P3 start
  fence rw, rw
  li   t0, 0x80026000
  lw   t1, 0(t0)                  # P3[0..3] = upper half of C = 0x99aabbcc
  li   t0, 0x80023000
  lw   t2, 0(t0)                  # V[0..3] unchanged = 0x5a5a5a5a
  li   t0, 0x80024000
  lw   t3, 0(t0)                  # P1[0..3] = upper half of B = 0x11223344
  li   t4, 0xffffffff99aabbcc
  bne  t1, t4, fail
  li   t4, 0x5a5a5a5a
  bne  t2, t4, fail
  li   t4, 0x11223344
  bne  t3, t4, fail
  li   a7, 93
  ecall
fail:
  li   a7, 1
  ecall
.align 4
trap:
  li   t6, 93
  bne  a7, t6, 1f
#ifdef SPIKE
  li   t5, 1
  j    tohost_w
1:li   t5, 3
tohost_w:
  la   t6, tohost
  sd   t5, 0(t6)
2:j    2b
#else
  li   a0, 0
  .word 0x0005006b
1:li   a0, 1
  .word 0x0005006b
#endif
.org 0xf000
.globl tohost
tohost: .dword 0
.globl fromhost
fromhost: .dword 0
.org 0x10000                      # root: 0x80000000 gigapage identity (VRWXAD G), 0x40000000 -> L1
  .dword 0
  .dword (0x80011000 >> 12) << 10 | 1
  .dword (0x80000000 >> 12) << 10 | 0xef
.org 0x11000                      # L1: 0x40000000 2 MiB -> L0
  .dword (0x80012000 >> 12) << 10 | 1
.org 0x12000                      # L0: four 4 KiB pages, VRW AD
  .dword (0x80020000 >> 12) << 10 | 0xc7
  .dword (0x80024000 >> 12) << 10 | 0xc7
  .dword (0x80022000 >> 12) << 10 | 0xc7
  .dword (0x80026000 >> 12) << 10 | 0xc7
.org 0x20000
  .fill 0x8000, 1, 0x5a           # P0..P3 and their neighbours, all 0x5a
