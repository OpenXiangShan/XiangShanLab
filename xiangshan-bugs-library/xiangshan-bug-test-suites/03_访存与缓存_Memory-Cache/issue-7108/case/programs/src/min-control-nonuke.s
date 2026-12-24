#define NONUKE 1
// Minimal constructed reproducer derived from issue attachment fwd-err.S:
// single poisoned line Y_4 and Z_4, one dry timing attempt 4, one real attempt 4.
// -DNOINJ: no corrupt injection; -DNONUKE: store writes Y_4+8 (no overlap with load).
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
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrwi 0x5c1, 0
  li sp, 0x80020000
  li s7, 0
  li s9, 0
  li a1, 'S'
  call s_putc
  li a1, 10
  call s_putc

  li a7, 0x80500100               // Y_4
  li s4, 0x5a5a5a5a12345678
  sd s4, 0(a7)
  fence rw, rw
  ld t0, 0(a7)
  fence rw, rw
#ifndef NOINJ
  li t0, CTRL_BASE
  li t1, 1
  sd t1, 0x48(t0)
  li t1, (1 << 11) | (1 << 3) | 1
  sd t1, 0(t0)
  fence rw, rw
  ld t1, 0(t0)
#endif
  li t2, 1
2:
  slli t3, t2, 14
  add t3, t3, a7
  ld t4, 0(t3)
  addi t2, t2, 1
  li t5, 9
  bne t2, t5, 2b
  fence rw, rw
  ld t4, 56(t3)
  fence rw, rw
#ifndef NOINJ
  li t0, CTRL_BASE
  sd zero, 0(t0)
  fence rw, rw
#endif

  li a7, 0x80602100               // Z_4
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

  li a1, 'R'
  call s_putc
  li a1, 10
  call s_putc

  // dry pass attempt 4 on dry lines 0x80701900/40/80
  li s2, 0x80701900
  li s3, 0x80701940
  li s4, 0x80701980
  li s8, 0
  li s6, 0
  call att4

  // real pass attempt 4
  li s2, 0x80500000
  li s3, 0x80500000 + SOFF
  li s4, 0x80602000
  li s8, -1
  li s6, 1
  call att4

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

att4:
  mv s1, ra
  li a0, 4
  beqz s6, 1f
  call p_att
1:
  fence rw, rw
  li t3, 256
  and t3, t3, s8
  add t0, s2, t3
  add t1, s4, t3
  add t4, s3, t3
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
  ld a3, 0(t1)
  andi a4, a3, 0
  add a4, a4, t4
  sd a5, 0(a4)
  ori t2, t0, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
  ori t2, t2, 0
att_ld_4:
  ld a2, 0(t2)
  fence rw, rw
  mv ra, s1
  ret

p_att:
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

s_putc:
  li t0, UART_TX
  sb a1, 0(t0)
  ret

s_puthex:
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
m_trap:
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
  csrr t5, mepc
  addi t5, t5, 4
  csrw mepc, t5
  mret
