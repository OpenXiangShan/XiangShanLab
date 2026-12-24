# An ordinary 4 KiB PTE inside a 64 KiB NAPOT range, consistent with it; Sv39, S mode.
# VA 0x40000000..0x4000ffff -> PA 0x80030000..0x8003ffff: 16 NAPOT PTEs (N = 1, ppn[3:0] = 8). With ODD=1, PTE 9 is the
# ordinary PTE of the same translation (ppn = 0x80039, same bits 7:0); with ODD=3 PTE 3 is (ppn = 0x80033).
# The program uses page FIRST, then pages 8..15, 0..7, and prints for each page 0..f the physical page that it reached
# ("0123456789abcdef" is right). a0 at the end = number of wrong pages (0: HIT GOOD TRAP).
# ACC: 0 load, 1 store, 2 fetch. FENCE=1: sfence.vma after the first access.
#define VA 0x40000000
  .globl _start
_start:
  la t0, handler
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero
  csrw mie, zero
  li s0, 0x80010000                # root
  li t1, (0x80000000>>2) | 0xcf
  sd t1, 16(s0)
  li t1, (0x80011000>>2) | 1
  sd t1, 8(s0)
  li s1, 0x80011000
  li t1, (0x80012000>>2) | 1
  sd t1, 0(s1)
  li s2, 0x80012000
  li t1, (0x80038000>>2) | 0xcf    # NAPOT leaf V R W X A D
  li t2, 1
  slli t2, t2, 63
  or t1, t1, t2
  li t3, 0
1: slli t4, t3, 3
  add t4, t4, s2
  sd t1, 0(t4)
  addi t3, t3, 1
  li t5, 16
  bne t3, t5, 1b
#if ODD == 3
  li t1, (0x80033000>>2) | 0xcf
  sd t1, 24(s2)
#elif ODD
  li t1, (0x80039000>>2) | 0xcf
  sd t1, 72(s2)
#endif
  # fill the 16 pages
  li t3, 0
  li t4, 0x80030000
2: sd t3, 0(t4)
  li t5, 0
3: slli t6, t5, 3
  add t6, t6, t4
  li a0, 0xee
  sd a0, 8(t6)
  addi t5, t5, 1
  li a0, 16
  bne t5, a0, 3b
  slli a0, t3, 20
  ori a0, a0, 0x513                # addi a0, x0, i
  sw a0, 0x200(t4)
  li a0, 0x8067                    # ret
  sw a0, 0x204(t4)
  li a0, 4096
  add t4, t4, a0
  addi t3, t3, 1
  li a0, 16
  bne t3, a0, 2b
  fence rw, rw
  fence.i
  li t0, 0x80010
  li t1, 8
  slli t1, t1, 60
  or t0, t0, t1
  csrw satp, t0
  sfence.vma
  li t0, 0x1800
  csrc mstatus, t0
  li t0, 0x0800
  csrs mstatus, t0
  la t0, smode
  csrw mepc, t0
  mret

  .align 6
acc:                               # a1 = page index; a0 = result (load, fetch)
  mv s5, ra
  slli t0, a1, 12
  li t1, VA
  add t0, t0, t1
#if ACC == 0
  ld a0, 0(t0)
#elif ACC == 1
  slli t2, a1, 3
  add t0, t0, t2
  li a0, 0x50
  sd a0, 8(t0)
  fence rw, rw
#else
  addi t0, t0, 0x200
  jalr ra, 0(t0)
#endif
  mv ra, s5
  ret
  .align 6
smode:
  li s7, 0x80014000                # results
  li a1, FIRST
  jal acc
  and t3, a0, zero
#if FENCE
  sfence.vma
#endif
  li s8, 0
4: addi a1, s8, 8
  andi a1, a1, 15
  add a1, a1, t3
  jal acc
  slli t4, a1, 3
  add t4, t4, s7
  sd a0, 0(t4)
  and t3, a0, zero
  addi s8, s8, 1
  li t5, 16
  bne s8, t5, 4b
  fence rw, rw
  ecall

  .align 6
handler:
  li s9, 0x40600004                # uartlite tx
  csrr s3, mcause
  li t0, 9
  beq s3, t0, 5f
  li t0, 'T'
  sb t0, 0(s9)
  addi a0, s3, 0x40
  j fin
5: li s7, 0x80014000
  li s8, 0                         # index
  li s6, 0                         # wrong pages
6: 
#if ACC == 1
  li t1, 0                         # look for the physical page that got the store
  li t2, 0x80030000
  slli t3, s8, 3
  add t2, t2, t3
7: ld t4, 8(t2)
  li t5, 0x50
  beq t4, t5, 8f
  li t5, 4096
  add t2, t2, t5
  addi t1, t1, 1
  li t5, 16
  bne t1, t5, 7b
8:
#else
  slli t1, s8, 3
  add t1, t1, s7
  ld t1, 0(t1)
#endif
  beq t1, s8, 9f
  addi s6, s6, 1
9: la t2, hex
  andi t3, t1, 31
  add t2, t2, t3
  lb t2, 0(t2)
  sb t2, 0(s9)
  addi s8, s8, 1
  li t5, 16
  bne s8, t5, 6b
  mv a0, s6
fin:
  li t0, 10
  sb t0, 0(s9)
  fence
  .word 0x0005006b
1: j 1b
hex: .ascii "0123456789abcdef????????????????"
