/*
 * kunminghu-v2, KunminghuV2Config, 1 core. Bare metal, M mode, no paging, loaded at 0x80000000.
 * L1D: 64 KiB, 4 ways, 256 sets (set = addr[13:6]). L2: 1 MiB, 4 banks, 8 ways (set = addr[16:8]).
 * For each of 64 L1D sets s: A = DATA + 64*s, B = A + 16 KiB, C = B + 128 KiB, Dk = B + (k+1)*128 KiB (k = 1..8).
 * All of them map to the same L1D set; B, C and Dk share one L2 set, A is in another L2 set.
 *   1. Store `ret` at A, B, C; store 0 at A+8; fence.i.
 *   2. Call A, B and C (instruction fetch) so that the L1D copies of A, B, C become Branch.
 *   3. prefetch.r D1..D8 (fills the L2 set of B/C); prefetch.w B and C (two BtoT misses that wait in the MissQueue);
 *      then amoadd.d 1 to A+8 (a BtoT miss whose refill returns first).
 *      Check: the AMO returns 0 and memory holds 1, otherwise s8 += 1.
 * -DCONTROL: prefetch.r instead of prefetch.w for B and C (no other BtoT miss in the set).
 * End: XiangShan trap with a0 = s8 (0 = every AMO executed once).
 */
#define CSR_MNSTATUS 0x744
#define DATA 0x80800000
#define NS   64
#define RET  0x00008067

  .option norvc
  .section .text.init
  .globl _start
_start:
  j start
  .balign 64
m_trap:
  addi s8, s8, 100               # unexpected trap: count it and skip
  csrr t6, mepc
  addi t6, t6, 4
  csrw mepc, t6
  mret

start:
  csrsi CSR_MNSTATUS, 8          # mnstatus.NMIE = 1
  li t0, 1 << 42
  csrc mstatus, t0               # mstatus.MDT = 0
  la t0, m_trap
  csrw mtvec, t0
  li s8, 0
  li s0, DATA
  li s1, NS
  li s2, RET
  li s3, 0x4000                  # 16 KiB
  li s4, 0x20000                 # 128 KiB
  li s5, 0x120000                # 9 * 128 KiB
  /* step 1 */
  mv a0, s0
  mv a1, s1
1:
  sw s2, 0(a0)
  sd zero, 8(a0)
  add a2, a0, s3
  sw s2, 0(a2)
  add a2, a2, s4
  sw s2, 0(a2)
  addi a0, a0, 64
  addi a1, a1, -1
  bnez a1, 1b
  fence.i
  /* step 2 */
  mv a0, s0
  mv a1, s1
2:
  jalr ra, 0(a0)
  add a2, a0, s3
  jalr ra, 0(a2)
  add a2, a2, s4
  jalr ra, 0(a2)
  addi a0, a0, 64
  addi a1, a1, -1
  bnez a1, 2b
  fence rw, rw
  /* step 3 */
  li a1, 0                       # s
3:
  slli a0, a1, 6
  add a0, a0, s0                 # A
  addi a4, a0, 8                 # AMO address
  add a2, a0, s3                 # B
  add a5, a2, s4                 # C
  li t1, 1
  andi t3, a1, 7                 # timing sweep: s mod 8 extra dependent adds
  add a5, a5, s4
  ori x0, a5, 1                  # prefetch.r D1
  add a5, a5, s4
  ori x0, a5, 1                  # D2
  add a5, a5, s4
  ori x0, a5, 1                  # D3
  add a5, a5, s4
  ori x0, a5, 1                  # D4
  add a5, a5, s4
  ori x0, a5, 1                  # D5
  add a5, a5, s4
  ori x0, a5, 1                  # D6
  add a5, a5, s4
  ori x0, a5, 1                  # D7
  add a5, a5, s4
  ori x0, a5, 1                  # D8
  mv a6, a5
4:
  beqz t3, 5f
  add a6, a6, zero
  addi t3, t3, -1
  j 4b
5:
  sub a2, a6, s5                 # B
  add a3, a2, s4                 # C
#ifdef CONTROL
  ori x0, a2, 1                  # prefetch.r B
  ori x0, a3, 1                  # prefetch.r C
#else
  ori x0, a2, 3                  # prefetch.w B
  ori x0, a3, 3                  # prefetch.w C
#endif
  amoadd.d t0, t1, (a4)
  beqz t0, 6f
  addi s8, s8, 1
6:
  ld t4, 0(a4)
  li t5, 1
  beq t4, t5, 7f
  addi s8, s8, 1
7:
  ld t6, 0(a5)                   # D8: wait for the refills of this set
  fence rw, rw
  li t3, 64
8:
  addi t3, t3, -1
  bnez t3, 8b
  addi a1, a1, 1
  bne a1, s1, 3b
  mv a0, s8
  .word 0x0005006b               # XiangShan trap, a0 = s8
9:
  j 9b
