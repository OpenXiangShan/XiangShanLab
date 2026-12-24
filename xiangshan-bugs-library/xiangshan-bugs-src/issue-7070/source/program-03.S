# ftq_nc_jal.S (2026-11-25): an instruction fetched from a PBMT=NC page changes from a 2-byte c.j to a 4-byte jal with
# the same target (store + fence.i). The BTB still predicts the old c.j (taken direct jump at the first 2-byte slot);
# the uncached fetch path ends the block after the jal and falls through, the backend resolves the jal at the second
# slot. Both versions jump to the same place, so the program's result does not depend on the version.
# Build: -DSPIKE for the Spike/tohost version, default for XiangShan DiffTest (good trap = a0 0 + 0x0005006b).
#   VA 0x40000000 -> PA 0x80020000, PBMT=NC, RWX (the code slot); 0x80000000 gigapage identity (G).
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
  li   t0, 1
  slli t0, t0, 62
  csrs menvcfg, t0                # PBMTE
  li   t0, 0x8000000000080010     # Sv39, ASID 0, root 0x80010000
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
  li   s4, 0x40000000             # slot (NC)
  li   s5, 16
1:jalr ra, 0(s4)                  # c.j version: train the BTB
  addi s5, s5, -1
  bnez s5, 1b
  li   t0, 0x0080006f             # jal x0, +8 (same target as the c.j)
  sw   t0, 0(s4)
  fence.i
  li   s5, 4
2:jalr ra, 0(s4)                  # jal version
  addi s5, s5, -1
  bnez s5, 2b
  li   a7, 93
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
.org 0x10000                      # root: VA 0x40000000 -> L1, 0x80000000 gigapage identity (VRWXAD G)
  .dword 0
  .dword (0x80011000 >> 12) << 10 | 1
  .dword (0x80000000 >> 12) << 10 | 0xef
.org 0x11000                      # L1: 0x40000000 2 MiB -> L0
  .dword (0x80012000 >> 12) << 10 | 1
.org 0x12000                      # L0: VA 0x40000000 -> PA 0x80020000, PBMT=NC (bit 61), V R W X A D
  .dword (1 << 61) | (0x80020000 >> 12) << 10 | 0xcf
.org 0x20000                      # the slot
.option push
.option rvc
  c.j  3f                         # slot+0: becomes "jal x0, +8"
  c.nop
  c.nop
  c.nop
3:
.option pop
  jalr x0, 0(ra)                  # slot+8
