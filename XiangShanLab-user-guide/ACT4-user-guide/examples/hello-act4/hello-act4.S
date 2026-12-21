# SPDX-License-Identifier: Apache-2.0
# Minimal RV64 program for checking the ACT4 Sail environment.

.section .text.init
.globl _start
.type _start, @function
_start:
  la sp, stack_top
  call main
.Lhalt:
  j .Lhalt

.type main, @function
main:
  la t0, hello_message
.Lwrite:
  lbu t1, 0(t0)
  beqz t1, .Lpass
  la t2, tohost
  sw t1, 0(t2)
  li t1, 0x01010000
  sw t1, 4(t2)
  addi t0, t0, 1
  j .Lwrite
.Lpass:
  la t2, tohost
  li t1, 1
  sw t1, 0(t2)
  sw zero, 4(t2)
  j .Lhalt

.section .rodata
.align 3
hello_message:
  .asciz "Hello ACT4!\n"

.section .bss
.align 12
stack_space:
  .skip 4096
stack_top:

.section .tohost, "aw", @progbits
.align 3
.globl tohost
tohost:
  .dword 0
.globl fromhost
fromhost:
  .dword 0
