/*
 * ICacheMainPipe skips checkDataEcc whenever s1 stalls for >= 1 cycle.
 *
 * Line 0 = 0x80010000..0x8001003f, Line 1 = 0x80010040..0x8001007f.
 * cross_entry is at 0x80010038 (last 8 bytes of line 0):
 *   0x80010038: addi a0, a0, 1
 *   0x8001003c: jr t6
 * Line 1 has line1_warm at 0x80010040:
 *   0x80010040: nop
 *   0x80010044: ret
 * Calling line1_warm brings line 1 into ICache AND trains BPU on 0x80010044 (ret),
 * so when cross_entry (0x80010038) is fetched, FTQ forms a single cross-line block
 * [0x80010038 .. 0x80010048) spanning line 0 and line 1, with NO speculative fall-through
 * to 0x80010060! Line 1's DataArray is then poisoned via ICacheCtrlUnit.
 *
 * VAR=0: line 0 is also warm in ICache -> s1 does NOT stall ->
 *        mcause=19 (HARDWARE_ERROR), a0=0, BEU accrued=1, BEU value=0x80010040
 * VAR=1: line 0 is cold (never fetched) -> line 0 misses while line 1 hits in s1 ->
 *        s1 stalls waiting for MSHR -> s2_bankSramValid=0 -> checkDataEcc skipped ->
 *        NO trap (mcause=0), a0=1 commits, BEU accrued=0, BEU value=0!
 * VAR=2: control (both lines warm, no ECC injection) -> mcause=0, a0=1, BEU accrued=0
 */
#ifndef VAR
#define VAR 0
#endif

#define TOHOST      0x80001000
#define ECCCTRL     0x38022080
#define ECCIADDR    0x38022088
#define BEU_CAUSE   0x38010000

  .section .text.init, "ax"
  .option norvc
  .option norelax
  .globl _start
_start:
  la t0, m_trap
  csrw mtvec, t0
  csrsi 0x744, 8
  li t0, 1
  slli t0, t0, 42
  csrc mstatus, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0

#if VAR == 0 || VAR == 2
  call line0_warm                 /* warm line 0 (0x80010000) */
#endif
  call line1_warm                 /* warm line 1 (0x80010040) and train ret at 0x80010044 */

#if VAR != 2
  li t0, 0x80010040
  li t1, ECCIADDR
  sd t0, 0(t1)
  li t0, 0xB                      /* enable=1 | inject=1 | iTarget=DataArray(2) */
  li t1, ECCCTRL
  sd t0, 0(t1)
1:
  ld t2, 0(t1)
  srli t3, t2, 4
  andi t3, t3, 7
  li t4, 1
  beq t3, t4, 1b
  li t4, 2
  beq t3, t4, 2f
  li t0, 0xdead
  slli t0, t0, 1
  ori t0, t0, 1
  li t1, TOHOST
  sd t0, 0(t1)
9:j 9b
2:
#endif

  /* clear BEU accrued / value / cause before the test fetch */
  li t1, BEU_CAUSE
  sd zero, 0(t1)
  sd zero, 8(t1)
  li t2, 0xf
  sd t2, 16(t1)
  sd zero, 32(t1)
  fence

  li a0, 0
  li s0, 0
  li s1, 0
  li s2, 0
  la t6, after_f
  la t5, cross_entry
  jr t5

  .balign 64
after_f:
  li t0, 32
3:addi t0, t0, -1
  bnez t0, 3b
  fence
  li t1, BEU_CAUSE
  ld s3, 32(t1)                   /* accrued (bit 0 = I_ECC) */
  ld s4, 8(t1)                    /* value (physical address) */
  li t1, 0x40600000
  sd a0, 16(t1)                   /* PERIPH 40600010: a0 (0 if trapped, 1 if executed) */
  sd s0, 24(t1)                   /* PERIPH 40600018: mcause (19 expected, 0 on bug) */
  sd s1, 32(t1)                   /* PERIPH 40600020: mepc */
  sd s2, 40(t1)                   /* PERIPH 40600028: mtval */
  sd s3, 48(t1)                   /* PERIPH 40600030: BEU accrued (1 expected, 0 on bug) */
  sd s4, 56(t1)                   /* PERIPH 40600038: BEU value */
  fence
  li t1, TOHOST
  li t0, 1
  sd t0, 0(t1)
4:j 4b

  .balign 64
m_trap:
  csrr s0, mcause
  csrr s1, mepc
  csrr s2, mtval
  csrw mepc, t6
  mret

  .org TOHOST - 0x80000000
tohost:   .dword 0
fromhost: .dword 0

  .org 0x10000
line0_warm:
  ret
  .rept 13
  nop
  .endr
cross_entry:                      /* 0x80010038 */
  addi a0, a0, 1
  jr t6
line1_warm:                       /* 0x80010040: line 1 */
  nop
  ret
  .rept 14
  nop
  .endr
  .org 0x10100
