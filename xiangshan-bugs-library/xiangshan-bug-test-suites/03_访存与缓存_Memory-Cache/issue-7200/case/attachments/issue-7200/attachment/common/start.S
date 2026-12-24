.section .text.entry, "ax", @progbits
.globl _start
.type _start, @function

_start:
  la sp, _stack_top
  addi sp, sp, -16

  la t0, _bss_start
  la t1, _bss_end
1:
  beq t0, t1, 2f
  sd zero, 0(t0)
  addi t0, t0, 8
  j 1b
2:
  call main
  mv t0, a0
  mv a0, t0
  .word 0x0005006b   /* expect: platform.halt rs1=x10 */
3:
  j 3b
.size _start, .-_start
