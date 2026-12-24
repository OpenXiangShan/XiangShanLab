/*
 * kunminghu-v2, KunminghuV2Config, 1 core. Bare metal, M mode, no paging, loaded at 0x80000000.
 * Each iteration:
 *   a divide chain makes t0 = 0 late; the oldest store writes s0+t0 (late address);
 *   NVS strided vector stores (vsse8.v, 16 elements: one ROB entry, 16 StoreQueue entries) with early addresses;
 *   load j from s1 (early address, executes before the oldest store has its address);
 *   159 never-taken branches;
 *   store S to s1 (same address as j), 160 instructions after j.
 * -DCONTROL: NVS = 2 instead of 3.
 * End: XiangShan trap with a0 = 0.
 */
#define DATA  0x80400000
#define ITERS 300
#define NF    159
#define NDIV  4
#ifdef CONTROL
#define NVS   2
#else
#define NVS   3
#endif
  .option norvc
  .section .text.init
  .globl _start
_start:
  csrsi 0x744, 8                 # mnstatus.NMIE = 1
  li t0, (1 << 9) | (1 << 13)    # mstatus.VS = Initial, mstatus.FS = Initial
  csrs mstatus, t0
  li s0, DATA
  li s1, DATA + 0x8000           # j / S address
  li s2, 0x123456789
  li s3, 7
  li s6, ITERS
  li s4, 0x55
  li x31, 1
  vsetivli zero, 16, e8, m1, ta, ma
  vmv.v.x v1, s4
  li s7, 3                       # stride for vsse8.v
loop:
  div t0, s2, s3
  .rept NDIV - 1
  div t0, t0, s3
  .endr
  mul t0, t0, zero
  add a0, s0, t0
  sd s4, 0(a0)                   # oldest store, late address
  .set k, 0
  .rept NVS
  addi a1, s0, 256 + k * 64
  vsse8.v v1, (a1), s7
  .set k, k + 1
  .endr
  ld t3, 0(s1)                   # j
  .rept NF
  beq x31, zero, 9f              # never taken
  .endr
  sd s6, 0(s1)                   # S, same address as j
  addi s6, s6, -1
  bnez s6, loop
  li a0, 0
  .word 0x0005006b               # XiangShan trap, a0 = 0
9:
  li a0, 1
  .word 0x0005006b
