/* issue 7132: ICacheMainPipe data-array ECC check is skipped when s1 stalls.
 *
 * Single stimulus.  line1 (0x80010040) is warmed and then its DataArray is
 * poisoned through ICacheCtrlUnit; line0 (0x80010000) is left cold.  Jumping
 * to cross_entry at 0x80010038 forms a 16B fetch block [0x80010038,
 * 0x80010048) that spans line0 and line1:
 *
 *   - line0 misses, so s1 is held while the MSHR refills it;
 *   - the s1 stall makes s2_bankSramValid all-zero, checkDataEcc masks every
 *     bank and the poisoned line1 is delivered to the IFU;
 *   - execution falls through into line1, whose poisoned data is 0, and the
 *     core reports whatever it reports instead of the hardware error
 *     (mcause=19) that the poisoned fetch block should have raised.
 *
 * There is no trap handler and no magic halt word: the program only builds
 * the stimulus.
 */
#define ECCCTRL   0x38022080
#define ECCIADDR  0x38022088
#define BEU_CAUSE 0x38010000

  .section .text.init, "ax"
  .option norvc
  .option norelax
  .globl _start
_start:
  li sp, 0x80100000
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0

  /* line1 warm; line0 stays cold */
  call line1_warm

  /* poison line1's DataArray: address, then enable|inject|iTarget=DataArray */
  li t0, 0x80010040
  li t1, ECCIADDR
  sd t0, 0(t1)
  li t0, 0xB
  li t1, ECCCTRL
  sd t0, 0(t1)
1:
  ld t2, 0(t1)
  srli t3, t2, 4
  andi t3, t3, 7
  li t4, 2
  bne t3, t4, 1b          /* only leave after iStatus == Injected */

  /* clear BEU state, enable I_ECC reporting (observation only) */
  li t1, BEU_CAUSE
  sd zero, 0(t1)
  sd zero, 8(t1)
  li t2, 0xf
  sd t2, 16(t1)
  sd zero, 32(t1)
  fence

  li a0, 0
  la t5, cross_entry
  jr t5

  .org 0x10000
  .rept 14                /* pad line0 up to 0x80010038 */
  nop
  .endr
cross_entry:              /* 0x80010038, crosses line0/line1 */
  addi a0, a0, 1
  nop                     /* 0x8001003c; fall into line1 at 0x80010040 */
line1_warm:               /* 0x80010040, the poisoned line */
  nop
  ret
  .rept 14
  nop
  .endr
  .org 0x10100
