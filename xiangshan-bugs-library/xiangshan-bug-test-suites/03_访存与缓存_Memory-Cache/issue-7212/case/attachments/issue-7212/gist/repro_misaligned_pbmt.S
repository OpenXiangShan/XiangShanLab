# Bare-metal reproducer & controls for cross-page PMA -> Svpbmt NC misaligned load/store xtval
# Page layout under Sv39 (menvcfg.PBMTE = 1):
#   VA 0x0000_0000..0x0000_0fff : PBMT = PMA (0), PA 0x8002_0000, RWAD
#   VA 0x0000_1000..0x0000_1fff : PBMT = PMA (0), PA 0x8002_1000, RWAD
#   VA 0x0000_2000..0x0000_2fff : PBMT = NC  (1), PA 0x8002_2000, RWAD
#   VA 0x0000_3000..0x0000_3fff : PBMT = PMA (0), PA 0x8002_3000, RWAD
#   VA 0x0000_4000..0x0000_4fff : UNMAPPED (V = 0)
#
# Probes executed in S-mode (trapping to M-mode, recording {mcause, mtval} into sig_buf):
#   Case 1 (Bug - LD PMA -> NC): ld  t3, 0(0x1ffd)  -> expect mcause=4,  mtval=0x1ffd (XSTop orig: mtval=0x2000)
#   Case 2 (Bug - SD PMA -> NC): sd  t3, 0(0x1ffd)  -> expect mcause=6,  mtval=0x1ffd (XSTop orig: mtval=0x2000)
#   Case 3 (Bug - LH PMA -> NC): lh  t3, 0(0x1fff)  -> expect mcause=4,  mtval=0x1fff (XSTop orig: mtval=0x2000)
#   Case 4 (Bug - SH PMA -> NC): sh  t3, 0(0x1fff)  -> expect mcause=6,  mtval=0x1fff (XSTop orig: mtval=0x2000)
#   Case 5 (Ctrl 1 - NC -> PMA): ld  t3, 0(0x2ffd)  -> expect mcause=4,  mtval=0x2ffd
#   Case 6 (Ctrl 2 - PMA -> PF): ld  t3, 0(0x3ffd)  -> expect mcause=13, mtval=0x4000 (portion VA on page fault)
#   Case 7 (Ctrl 3 - PMA -> PF): sd  t3, 0(0x3ffd)  -> expect mcause=15, mtval=0x4000 (portion VA on page fault)
#   Case 8 (Ctrl 4 - PMA->PMA & aligned NC): cross-page sd+ld at 0x0ffd and aligned NC ld at 0x2000 (0 traps, data intact)

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
  li   t0, (1 << 42) | 0xE0000
  csrc mstatus, t0
  la   t0, m_skip_trap
  csrw mtvec, t0
  csrwi 0x744, 8
  li   t0, -1
  csrw pmpaddr7, t0
  li   t0, (0x1f << 56)
  csrw pmpcfg0, t0

  # Enable Svpbmt (menvcfg.PBMTE = bit 62)
  li   t0, (1ULL << 62)
  csrs 0x30a, t0

  # Build Sv39 page table:
  #   root @ 0x80010000: root[0] -> l1 @ 0x80011000 -> l0 @ 0x80012000; root[2] -> 1 GiB leaf 0x80000000
  li   t0, 0x80010000
  li   t1, ((0x80011000 >> 12) << 10) | 0x01
  sd   t1, 0(t0)
  li   t1, ((0x80000000 >> 12) << 10) | 0xCF
  sd   t1, 16(t0)

  li   t0, 0x80011000
  li   t1, ((0x80012000 >> 12) << 10) | 0x01
  sd   t1, 0(t0)

  li   t0, 0x80012000
  li   t2, (1ULL << 61)                       # PBMT = NC (1 << 61)
  li   t1, ((0x80020000 >> 12) << 10) | 0xC7
  sd   t1, 0(t0)                              # l0[0] VA 0x0000: PMA
  li   t1, ((0x80021000 >> 12) << 10) | 0xC7
  sd   t1, 8(t0)                              # l0[1] VA 0x1000: PMA
  li   t1, ((0x80022000 >> 12) << 10) | 0xC7
  or   t1, t1, t2
  sd   t1, 16(t0)                             # l0[2] VA 0x2000: NC
  li   t1, ((0x80023000 >> 12) << 10) | 0xC7
  sd   t1, 24(t0)                             # l0[3] VA 0x3000: PMA
  sd   zero, 32(t0)                           # l0[4] VA 0x4000: UNMAPPED

  # Initialize PA 0x80022000 (NC page) with 0x5566778899aabbcc
  li   t0, 0x80022000
  li   t1, 0x5566778899aabbcc
  sd   t1, 0(t0)

  la   t0, m_record_trap
  csrw mtvec, t0
  csrw medeleg, zero
  li   t0, (8ULL << 60) | 0x80010
  csrw satp, t0
  sfence.vma

  la   s0, sig_buf
  li   t0, (3 << 11)
  csrc mstatus, t0
  li   t0, (1 << 11)
  csrs mstatus, t0
  la   t0, s_probes
  csrw mepc, t0
  mret

.align 2
m_skip_trap:
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

.align 2
s_probes:
  # Case 1: PMA (0x1000) -> NC (0x2000) cross-page LD at 0x1ffd
  li   a0, 0x1ffd
  ld   t3, 0(a0)

  # Case 2: PMA (0x1000) -> NC (0x2000) cross-page SD at 0x1ffd
  li   a0, 0x1ffd
  li   t3, 0x1122334455667788
  sd   t3, 0(a0)

  # Case 3: PMA (0x1000) -> NC (0x2000) cross-page LH at 0x1fff
  li   a0, 0x1fff
  lh   t3, 0(a0)

  # Case 4: PMA (0x1000) -> NC (0x2000) cross-page SH at 0x1fff
  li   a0, 0x1fff
  sh   t3, 0(a0)

  # Case 5 (Control 1): NC (0x2000) -> PMA (0x3000) cross-page LD at 0x2ffd
  li   a0, 0x2ffd
  ld   t3, 0(a0)

  # Case 6 (Control 2): PMA (0x3000) -> Unmapped PF (0x4000) cross-page LD at 0x3ffd
  li   a0, 0x3ffd
  ld   t3, 0(a0)

  # Case 7 (Control 3): PMA (0x3000) -> Unmapped PF (0x4000) cross-page SD at 0x3ffd
  li   a0, 0x3ffd
  sd   t3, 0(a0)

  # Case 8 (Control 4): PMA -> PMA cross-page SD+LD at 0x0ffd & aligned NC LD at 0x2000 (0 traps)
  li   a0, 0x0ffd
  li   t3, 0xdeadbeefcafebabe
  sd   t3, 0(a0)
  ld   s1, 0(a0)
  li   a0, 0x2000
  ld   s2, 0(a0)

  ecall

.align 2
m_record_trap:
  csrr t4, mcause
  li   t5, 9
  beq  t4, t5, finish_all
  sd   t4, 0(s0)
  csrr t5, mtval
  sd   t5, 8(s0)
  addi s0, s0, 16
  csrr t5, mepc
  addi t5, t5, 4
  csrw mepc, t5
  mret

finish_all:
  sd   s1, 0(s0)
  sd   s2, 8(s0)
  li   t0, 1
  la   t1, tohost
  sd   t0, 0(t1)
1: j   1b

.section .sig, "aw"
.align 3
sig_buf:
  .space 160
