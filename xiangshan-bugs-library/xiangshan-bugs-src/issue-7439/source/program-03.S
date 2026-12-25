# XiangShan simulation SoC: raise external source 1 through the interrupt generator, claim it, complete it with ID+OFF,
# claim again. The source stays high, so the second claim returns it only if the write completed it.
# Prints two characters: the first and the second claim as '0' + ID.
  .option norvc
  .globl _start
_start:
  csrw mie, zero
  li s0, 0x3c000000
  li s1, 0x3c200000
  li s2, 0x40070000
  li s3, 0x40600000
  li t0, 1
  sw t0, 4(s0)
  sw t0, 8(s0)
  li t1, 0x3c002000
  li t0, 2
  sw t0, 0(t1)
  sw zero, 0(s1)
  li t0, 1
  sw t0, 0(s2)
  fence iorw, iorw
  li t2, 3000
1:addi t2, t2, -1
  bnez t2, 1b
  lw a1, 4(s1)
#ifdef OFF
  li t0, OFF
  add t0, t0, a1
  sw t0, 4(s1)
#endif
  fence iorw, iorw
  li t2, 1000
2:addi t2, t2, -1
  bnez t2, 2b
  lw a2, 4(s1)
  addi t0, a1, 48
  sw t0, 4(s3)
  addi t0, a2, 48
  sw t0, 4(s3)
  li t0, 10
  sw t0, 4(s3)
  fence iorw, iorw
  li a0, 0
  .word 0x5006b
3:j 3b
