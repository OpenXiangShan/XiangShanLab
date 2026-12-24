#define NONUKE 1
// Cacheable load whose refill data is forwarded with a TL corrupt while an older store to the same bytes resolves its address
// (kunminghu-v2, KunminghuV2Config, 1 core). Bare metal, M mode, loaded at 0x80000000.
// Preparation, for each of 96 lines Y_i = 0x80500000 + 64*i:
//   make Y_i dirty in L1; arm a one-shot data pseudo error on bank 7 through CtrlUnit (0x38022000);
//   evict Y_i with 8 loads to Y_i + k*16 KiB (ReleaseData carries corrupt, so the L2 copy of Y_i is marked);
//   lines Z_i = 0x80602000 + 64*i are brought into L2 and evicted from L1.
// One dry run of all attempts on three L1-resident lines warms the instruction cache.
// Attempt i (96 timing variants; KL = extra ori before the load address, KS = extra ori before the store address):
//   8 dependent divu (the result is the store data; keeps the ROB head busy),
//   ld Z_i (L2 hit; the store address depends on its value),
//   sd to Y_i, then ld Y_i (L1 miss; the refill Grant of Y_i carries corrupt).
//   Each load of Y_i is expected to trap once with cause 19 (hardware error); the handler counts the trap and skips the load.
// -DNOINJ: no CtrlUnit write (no corrupt anywhere). -DNONUKE: the store writes Y_i + 8 (no byte overlap with the load).
// UART: phase markers "S", "D", "R"; "A ii cccccc" before attempt ii (cccccc = low 24 bits of mcycle);
//   "t" for each cause-19 trap; "X cc pppppppp" for any other trap; "E nnn xxx" at the end (nnn traps, xxx other traps), then exit 0.
// sweep N=96: 0/0 1/0 2/0 3/0 4/0 5/0 6/0 7/0 8/0 9/0 10/0 11/0 12/0 13/0 14/0 15/0 16/0 17/0 18/0 19/0 20/0 21/0 22/0 23/0 24/0 25/0 26/0 27/0 28/0 29/0 30/0 31/0 32/0 33/0 34/0 35/0 36/0 37/0 38/0 39/0 40/0 41/0 42/0 43/0 44/0 45/0 46/0 47/0 0/1 0/2 0/3 0/4 0/5 0/6 0/7 0/8 0/9 0/10 0/11 0/12 0/13 0/14 0/15 0/16 0/17 0/18 0/19 0/20 0/21 0/22 0/23 0/24 0/6 1/6 2/6 3/6 4/6 5/6 6/6 7/6 8/6 9/6 10/6 11/6 12/6 13/6 14/6 15/6 16/6 17/6 18/6 19/6 20/6 21/6 22/6 23/6
#define UART_TX   0x40600004
#define CTRL_BASE 0x38022000
#ifdef NONUKE
#define SOFF 8
#else
#define SOFF 0
#endif

.macro EXIT code
  li a0, \code
  .insn r 0x6b, 0, 0, x0, a0, x0
1:
  j 1b
.endm

  .section .text.init
  .option norvc
  .globl _start
_start:
  la t0, m_trap
  csrw mtvec, t0
  li t0, -1                          // pmp0: NAPOT everything, RWX
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrwi 0x5c1, 0                     // spfctl: L1 prefetchers off
  li sp, 0x80020000
  li s7, 0                           // trap count
  li s9, 0                           // unexpected traps
  li a1, 'S'
  call s_putc
  li a1, 10
  call s_putc

  li s5, 0x80500000
  li s11, 96
  li a6, 0
poison:
  slli t3, a6, 6
  add a7, s5, t3                   // Y_i
  li s4, 0x5a5a5a5a12345678
  sd s4, 0(a7)                     // Y_i dirty in L1
  fence rw, rw
  ld t0, 0(a7)
  fence rw, rw
#ifndef NOINJ
  li t0, CTRL_BASE
  li t1, 1
  sd t1, 0x48(t0)                  // mask_7: toggle bit 0 of bank 7
  li t1, (1 << 11) | (1 << 3) | 1  // bank 7 enable | comp=data | ese (one-shot)
  sd t1, 0(t0)
  fence rw, rw
  ld t1, 0(t0)
#endif
  li t2, 1
2:
  slli t3, t2, 14                  // Y_i + k*16 KiB, k=1..8: same L1 set
  add t3, t3, a7
  ld t4, 0(t3)
  addi t2, t2, 1
  li t5, 9
  bne t2, t5, 2b
  fence rw, rw
  ld t4, 56(t3)                    // consumes a still-latched injection
  fence rw, rw
#ifndef NOINJ
  li t0, CTRL_BASE
  sd zero, 0(t0)                   // disarm
  fence rw, rw
#endif
  addi a6, a6, 1
  bne a6, s11, poison
  li s5, 0x80602000
  li a6, 0
zset:
  slli t3, a6, 6
  add a7, s5, t3                   // Z_i
  ld t0, 0(a7)
  fence rw, rw
  li t2, 1
2:
  slli t3, t2, 14
  add t3, t3, a7
  ld t4, 0(t3)
  addi t2, t2, 1
  li t5, 9
  bne t2, t5, 2b
  fence rw, rw
  addi a6, a6, 1
  bne a6, s11, zset
  li a1, 'D'
  call s_putc
  li a1, 10
  call s_putc
  li s2, 0x80701900
  li s3, 0x80701940
  li s4, 0x80701980
  li s8, 0
  li s6, 0
  call attempts
  li a1, 'R'
  call s_putc
  li a1, 10
  call s_putc
  li s2, 0x80500000
  li s3, 0x80500000 + SOFF
  li s4, 0x80602000
  li s8, -1
  li s6, 1
  call attempts
  li a1, 'E'
  call s_putc
  li a1, ' '
  call s_putc
  mv a0, s7
  li a2, 3
  call s_puthex
  li a1, ' '
  call s_putc
  mv a0, s9
  li a2, 3
  call s_puthex
  li a1, 10
  call s_putc
  EXIT 0

attempts:
  mv s1, ra
att_0:
  li a0, 0
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 0
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
att_ld_0:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_1:
  li a0, 1
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 64
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
att_ld_1:
  ld a2, 0(t2)                     // L  (KL=1)
  fence rw, rw
att_2:
  li a0, 2
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 128
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_2:
  ld a2, 0(t2)                     // L  (KL=2)
  fence rw, rw
att_3:
  li a0, 3
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 192
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_3:
  ld a2, 0(t2)                     // L  (KL=3)
  fence rw, rw
att_4:
  li a0, 4
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 256
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_4:
  ld a2, 0(t2)                     // L  (KL=4)
  fence rw, rw
att_5:
  li a0, 5
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 320
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_5:
  ld a2, 0(t2)                     // L  (KL=5)
  fence rw, rw
att_6:
  li a0, 6
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 384
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_6:
  ld a2, 0(t2)                     // L  (KL=6)
  fence rw, rw
att_7:
  li a0, 7
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 448
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_7:
  ld a2, 0(t2)                     // L  (KL=7)
  fence rw, rw
att_8:
  li a0, 8
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 512
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_8:
  ld a2, 0(t2)                     // L  (KL=8)
  fence rw, rw
att_9:
  li a0, 9
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 576
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_9:
  ld a2, 0(t2)                     // L  (KL=9)
  fence rw, rw
att_10:
  li a0, 10
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 640
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_10:
  ld a2, 0(t2)                     // L  (KL=10)
  fence rw, rw
att_11:
  li a0, 11
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 704
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_11:
  ld a2, 0(t2)                     // L  (KL=11)
  fence rw, rw
att_12:
  li a0, 12
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 768
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_12:
  ld a2, 0(t2)                     // L  (KL=12)
  fence rw, rw
att_13:
  li a0, 13
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 832
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_13:
  ld a2, 0(t2)                     // L  (KL=13)
  fence rw, rw
att_14:
  li a0, 14
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 896
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_14:
  ld a2, 0(t2)                     // L  (KL=14)
  fence rw, rw
att_15:
  li a0, 15
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 960
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_15:
  ld a2, 0(t2)                     // L  (KL=15)
  fence rw, rw
att_16:
  li a0, 16
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1024
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_16:
  ld a2, 0(t2)                     // L  (KL=16)
  fence rw, rw
att_17:
  li a0, 17
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1088
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_17:
  ld a2, 0(t2)                     // L  (KL=17)
  fence rw, rw
att_18:
  li a0, 18
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1152
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_18:
  ld a2, 0(t2)                     // L  (KL=18)
  fence rw, rw
att_19:
  li a0, 19
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1216
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_19:
  ld a2, 0(t2)                     // L  (KL=19)
  fence rw, rw
att_20:
  li a0, 20
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1280
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_20:
  ld a2, 0(t2)                     // L  (KL=20)
  fence rw, rw
att_21:
  li a0, 21
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1344
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_21:
  ld a2, 0(t2)                     // L  (KL=21)
  fence rw, rw
att_22:
  li a0, 22
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1408
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_22:
  ld a2, 0(t2)                     // L  (KL=22)
  fence rw, rw
att_23:
  li a0, 23
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1472
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_23:
  ld a2, 0(t2)                     // L  (KL=23)
  fence rw, rw
att_24:
  li a0, 24
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1536
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_24:
  ld a2, 0(t2)                     // L  (KL=24)
  fence rw, rw
att_25:
  li a0, 25
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1600
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_25:
  ld a2, 0(t2)                     // L  (KL=25)
  fence rw, rw
att_26:
  li a0, 26
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1664
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_26:
  ld a2, 0(t2)                     // L  (KL=26)
  fence rw, rw
att_27:
  li a0, 27
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1728
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_27:
  ld a2, 0(t2)                     // L  (KL=27)
  fence rw, rw
att_28:
  li a0, 28
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1792
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_28:
  ld a2, 0(t2)                     // L  (KL=28)
  fence rw, rw
att_29:
  li a0, 29
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1856
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_29:
  ld a2, 0(t2)                     // L  (KL=29)
  fence rw, rw
att_30:
  li a0, 30
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1920
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_30:
  ld a2, 0(t2)                     // L  (KL=30)
  fence rw, rw
att_31:
  li a0, 31
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 1984
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_31:
  ld a2, 0(t2)                     // L  (KL=31)
  fence rw, rw
att_32:
  li a0, 32
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2048
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_32:
  ld a2, 0(t2)                     // L  (KL=32)
  fence rw, rw
att_33:
  li a0, 33
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2112
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_33:
  ld a2, 0(t2)                     // L  (KL=33)
  fence rw, rw
att_34:
  li a0, 34
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2176
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_34:
  ld a2, 0(t2)                     // L  (KL=34)
  fence rw, rw
att_35:
  li a0, 35
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2240
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_35:
  ld a2, 0(t2)                     // L  (KL=35)
  fence rw, rw
att_36:
  li a0, 36
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2304
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_36:
  ld a2, 0(t2)                     // L  (KL=36)
  fence rw, rw
att_37:
  li a0, 37
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2368
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_37:
  ld a2, 0(t2)                     // L  (KL=37)
  fence rw, rw
att_38:
  li a0, 38
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2432
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_38:
  ld a2, 0(t2)                     // L  (KL=38)
  fence rw, rw
att_39:
  li a0, 39
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2496
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_39:
  ld a2, 0(t2)                     // L  (KL=39)
  fence rw, rw
att_40:
  li a0, 40
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2560
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_40:
  ld a2, 0(t2)                     // L  (KL=40)
  fence rw, rw
att_41:
  li a0, 41
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2624
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_41:
  ld a2, 0(t2)                     // L  (KL=41)
  fence rw, rw
att_42:
  li a0, 42
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2688
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_42:
  ld a2, 0(t2)                     // L  (KL=42)
  fence rw, rw
att_43:
  li a0, 43
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2752
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_43:
  ld a2, 0(t2)                     // L  (KL=43)
  fence rw, rw
att_44:
  li a0, 44
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2816
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_44:
  ld a2, 0(t2)                     // L  (KL=44)
  fence rw, rw
att_45:
  li a0, 45
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2880
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_45:
  ld a2, 0(t2)                     // L  (KL=45)
  fence rw, rw
att_46:
  li a0, 46
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 2944
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_46:
  ld a2, 0(t2)                     // L  (KL=46)
  fence rw, rw
att_47:
  li a0, 47
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3008
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)                     // S  (KS=0)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_47:
  ld a2, 0(t2)                     // L  (KL=47)
  fence rw, rw
att_48:
  li a0, 48
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3072
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=1)
  ori t2, t0, 0
att_ld_48:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_49:
  li a0, 49
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3136
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=2)
  ori t2, t0, 0
att_ld_49:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_50:
  li a0, 50
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3200
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=3)
  ori t2, t0, 0
att_ld_50:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_51:
  li a0, 51
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3264
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=4)
  ori t2, t0, 0
att_ld_51:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_52:
  li a0, 52
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3328
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=5)
  ori t2, t0, 0
att_ld_52:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_53:
  li a0, 53
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3392
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
att_ld_53:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_54:
  li a0, 54
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3456
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=7)
  ori t2, t0, 0
att_ld_54:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_55:
  li a0, 55
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3520
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=8)
  ori t2, t0, 0
att_ld_55:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_56:
  li a0, 56
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3584
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=9)
  ori t2, t0, 0
att_ld_56:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_57:
  li a0, 57
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3648
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=10)
  ori t2, t0, 0
att_ld_57:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_58:
  li a0, 58
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3712
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=11)
  ori t2, t0, 0
att_ld_58:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_59:
  li a0, 59
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3776
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=12)
  ori t2, t0, 0
att_ld_59:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_60:
  li a0, 60
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3840
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=13)
  ori t2, t0, 0
att_ld_60:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_61:
  li a0, 61
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3904
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=14)
  ori t2, t0, 0
att_ld_61:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_62:
  li a0, 62
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 3968
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=15)
  ori t2, t0, 0
att_ld_62:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_63:
  li a0, 63
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4032
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=16)
  ori t2, t0, 0
att_ld_63:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_64:
  li a0, 64
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4096
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=17)
  ori t2, t0, 0
att_ld_64:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_65:
  li a0, 65
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4160
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=18)
  ori t2, t0, 0
att_ld_65:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_66:
  li a0, 66
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4224
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=19)
  ori t2, t0, 0
att_ld_66:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_67:
  li a0, 67
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4288
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=20)
  ori t2, t0, 0
att_ld_67:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_68:
  li a0, 68
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4352
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=21)
  ori t2, t0, 0
att_ld_68:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_69:
  li a0, 69
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4416
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=22)
  ori t2, t0, 0
att_ld_69:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_70:
  li a0, 70
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4480
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=23)
  ori t2, t0, 0
att_ld_70:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_71:
  li a0, 71
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4544
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=24)
  ori t2, t0, 0
att_ld_71:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_72:
  li a0, 72
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4608
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
att_ld_72:
  ld a2, 0(t2)                     // L  (KL=0)
  fence rw, rw
att_73:
  li a0, 73
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4672
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
att_ld_73:
  ld a2, 0(t2)                     // L  (KL=1)
  fence rw, rw
att_74:
  li a0, 74
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4736
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_74:
  ld a2, 0(t2)                     // L  (KL=2)
  fence rw, rw
att_75:
  li a0, 75
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4800
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_75:
  ld a2, 0(t2)                     // L  (KL=3)
  fence rw, rw
att_76:
  li a0, 76
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4864
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_76:
  ld a2, 0(t2)                     // L  (KL=4)
  fence rw, rw
att_77:
  li a0, 77
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4928
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_77:
  ld a2, 0(t2)                     // L  (KL=5)
  fence rw, rw
att_78:
  li a0, 78
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 4992
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_78:
  ld a2, 0(t2)                     // L  (KL=6)
  fence rw, rw
att_79:
  li a0, 79
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5056
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_79:
  ld a2, 0(t2)                     // L  (KL=7)
  fence rw, rw
att_80:
  li a0, 80
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5120
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_80:
  ld a2, 0(t2)                     // L  (KL=8)
  fence rw, rw
att_81:
  li a0, 81
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5184
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_81:
  ld a2, 0(t2)                     // L  (KL=9)
  fence rw, rw
att_82:
  li a0, 82
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5248
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_82:
  ld a2, 0(t2)                     // L  (KL=10)
  fence rw, rw
att_83:
  li a0, 83
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5312
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_83:
  ld a2, 0(t2)                     // L  (KL=11)
  fence rw, rw
att_84:
  li a0, 84
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5376
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_84:
  ld a2, 0(t2)                     // L  (KL=12)
  fence rw, rw
att_85:
  li a0, 85
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5440
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_85:
  ld a2, 0(t2)                     // L  (KL=13)
  fence rw, rw
att_86:
  li a0, 86
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5504
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_86:
  ld a2, 0(t2)                     // L  (KL=14)
  fence rw, rw
att_87:
  li a0, 87
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5568
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_87:
  ld a2, 0(t2)                     // L  (KL=15)
  fence rw, rw
att_88:
  li a0, 88
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5632
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_88:
  ld a2, 0(t2)                     // L  (KL=16)
  fence rw, rw
att_89:
  li a0, 89
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5696
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_89:
  ld a2, 0(t2)                     // L  (KL=17)
  fence rw, rw
att_90:
  li a0, 90
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5760
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_90:
  ld a2, 0(t2)                     // L  (KL=18)
  fence rw, rw
att_91:
  li a0, 91
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5824
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_91:
  ld a2, 0(t2)                     // L  (KL=19)
  fence rw, rw
att_92:
  li a0, 92
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5888
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_92:
  ld a2, 0(t2)                     // L  (KL=20)
  fence rw, rw
att_93:
  li a0, 93
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 5952
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_93:
  ld a2, 0(t2)                     // L  (KL=21)
  fence rw, rw
att_94:
  li a0, 94
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 6016
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_94:
  ld a2, 0(t2)                     // L  (KL=22)
  fence rw, rw
att_95:
  li a0, 95
  beqz s6, 1f
  call p_att                       // real pass: 'A ii cccccc' (mcycle low 24 bits)
1:
  fence rw, rw
  li t3, 6080
  and t3, t3, s8                   // dry pass: offset 0
  add t0, s2, t3                   // L line
  add t1, s4, t3                   // Z line
  add t4, s3, t3                   // S line
  li t5, -1
  li t6, 3
  divu a5, t5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  divu a5, a5, t6
  ld a3, 0(t1)                     // Z
  andi a4, a3, 0
  add a4, a4, t4
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  ori a4, a4, 0
  sd a5, 0(a4)                     // S  (KS=6)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_95:
  ld a2, 0(t2)                     // L  (KL=23)
  fence rw, rw
  mv ra, s1
  ret

p_att:                               // a0 = attempt index; prints "A ii cccccc\n"
  mv s10, ra
  mv a3, a0
  li a1, 'A'
  call s_putc
  li a1, ' '
  call s_putc
  mv a0, a3
  li a2, 2
  call s_puthex
  li a1, ' '
  call s_putc
  csrr a0, mcycle
  li a2, 6
  call s_puthex
  li a1, 10
  call s_putc
  mv ra, s10
  ret

s_putc:                              // a1 = char
  li t0, UART_TX
  sb a1, 0(t0)
  ret

s_puthex:                            // a0 = value, a2 = digits; clobbers t0, t3-t5, a1
  mv t3, a0
  mv t4, ra
  slli t5, a2, 2
1:
  addi t5, t5, -4
  srl a1, t3, t5
  andi a1, a1, 15
  sltiu t0, a1, 10
  bnez t0, 2f
  addi a1, a1, 39
2:
  addi a1, a1, 48
  li t0, UART_TX
  sb a1, 0(t0)
  bnez t5, 1b
  mv ra, t4
  ret

  .balign 64
m_trap:                              // mcause 19 expected: print 't'; else 'X <cause> <mepc>'
  addi s7, s7, 1
  csrr t5, mcause
  li t6, 19
  beq t5, t6, 1f
  addi s9, s9, 1
  li t0, UART_TX
  li t6, 'X'
  sb t6, 0(t0)
  mv s0, ra
  mv a0, t5
  li a2, 2
  call s_puthex
  csrr a0, mepc
  li a2, 8
  call s_puthex
  mv ra, s0
  j 2f
1:
  li t0, UART_TX
  li t6, 't'
  sb t6, 0(t0)
2:
  li t6, 400
  bgeu s7, t6, 9f
  csrr t5, mepc
  addi t5, t5, 4
  csrw mepc, t5
  mret
9:
  EXIT 2

