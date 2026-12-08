# Common bare-metal helpers for the testcases100 suite.
# UART: this suite targets the 2024-0618-kmh-v2 emulator, whose AXI4UART
# TX data register is at 0x40600004 (SimMMIO maps the UART at 0x40600000,
# TX at offset 0x4).  Other trees use 0x310b0000 -- override with
# -DUART_BASE=0x310b0000 if needed.
#ifndef UART_BASE
#define UART_BASE 0x40600004
#endif

.equ UART, UART_BASE

# ---------------------------------------------------------------------------
# I/O helpers (leaf routines; clobber t0-t6/a0-a1 only)
# ---------------------------------------------------------------------------
.macro PUTC reg
  li t0, UART
  sb \reg, 0(t0)
.endm

.text
.globl puts
puts:                       # a0 = NUL-terminated string
  li t0, UART
1:
  lbu t1, 0(a0)
  beqz t1, 2f
  sb t1, 0(t0)
  addi a0, a0, 1
  j 1b
2:
  ret

.globl puthex
puthex:                     # a0 = value; prints 0x%016x\n
  mv t5, a0
  li t0, UART
  li t1, 48
  sb t1, 0(t0)
  li t1, 120
  sb t1, 0(t0)
  li t2, 60
1:
  srl t3, t5, t2
  andi t3, t3, 0xf
  li t4, 10
  blt t3, t4, 2f
  addi t3, t3, 39
2:
  addi t3, t3, 48
  sb t3, 0(t0)
  addi t2, t2, -4
  bgez t2, 1b
  li t3, 10
  sb t3, 0(t0)
  ret

.globl putdec
putdec:                     # a0 = value; prints decimal + \n
  addi sp, sp, -32
  li t0, UART
  li t1, 10
  li t2, 0
  beqz a0, 9f
1:
  remu t3, a0, t1
  addi t3, t3, 48
  add t5, sp, t2
  sb t3, 0(t5)
  addi t2, t2, 1
  divu a0, a0, t1
  bnez a0, 1b
2:
  addi t2, t2, -1
  add t5, sp, t2
  lbu t3, 0(t5)
  sb t3, 0(t0)
  bnez t2, 2b
  li t3, 10
  sb t3, 0(t0)
  addi sp, sp, 32
  ret
9:
  li t3, 48
  sb t3, 0(t0)
  li t3, 10
  sb t3, 0(t0)
  addi sp, sp, 32
  ret

# ---------------------------------------------------------------------------
# WAVE markers: print "WB 0x<cycle>" / "WE 0x<cycle>" so the runner can
# bound the VCD dump window precisely around the triggering sequence.
# ---------------------------------------------------------------------------
.globl wave_begin
wave_begin:
  addi sp, sp, -16
  sd ra, 8(sp)
  rdcycle a0
  mv t6, a0
  la a0, str_wb
  call puts
  mv a0, t6
  call puthex
  ld ra, 8(sp)
  addi sp, sp, 16
  ret

.globl wave_end
wave_end:
  addi sp, sp, -16
  sd ra, 8(sp)
  rdcycle a0
  mv t6, a0
  la a0, str_we
  call puts
  mv a0, t6
  call puthex
  ld ra, 8(sp)
  addi sp, sp, 16
  ret

# ---------------------------------------------------------------------------
# Default trap handlers: print the cause and halt (FAIL).
# Tests may use these or install their own.
# ---------------------------------------------------------------------------
.globl m_trap_default
m_trap_default:
  la a0, str_mtrap
  call puts
  csrr a0, mcause
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  j halt

.globl s_trap_default
s_trap_default:
  la a0, str_strap
  call puts
  csrr a0, scause
  call puthex
  csrr a0, sepc
  call puthex
  csrr a0, stval
  call puthex
  j halt

.globl halt
halt:
  li a0, 0
  .word 0x0000006b
  j halt

.section .rodata
str_wb:   .asciz "WB "
str_we:   .asciz "WE "
str_mtrap:.asciz "FAIL_MTRAP "
str_strap:.asciz "FAIL_STRAP "
