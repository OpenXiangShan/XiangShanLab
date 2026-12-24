#define CONTROL_NOPROBE 1
  .section .text.init
  .option norvc
  .globl _start
_start:
  csrr t0, mhartid
  bnez t0, hart1_entry
  jal t0, 1f
trap0:
  li a0, 1
  .insn r 0x6b, 0, 0, x0, a0, x0
2: j 2b
1:
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrwi 0x5c1, 0
  li t0, 0x80
  csrs 0x30a, t0
  li t0, (3 << 9)
  csrs mstatus, t0
  li t0, 0x80201000
  sd zero, 0(t0)
  li t0, 0x80201100
  sd zero, 0(t0)
  li t0, 0x80201200
  sd zero, 0(t0)
  li t0, 0x80201300
  sd zero, 0(t0)
  li t0, 0x80201400
  sd zero, 0(t0)
  li t0, 0x80201500
  sd zero, 0(t0)
  li t0, 0x80100000
  li t1, 0x80105000
zpt:
  sd zero, 0(t0)
  addi t0, t0, 8
  bltu t0, t1, zpt
  li t0, 0x80100000
  li t1, (0x80101 << 10) | 0x1
  sd t1, 16(t0)
  li t0, 0x80101000
  li t1, 0x80000
  li t2, 64
id_l1:
  slli t3, t1, 10
  ori t3, t3, 0xCF
  sd t3, 0(t0)
  addi t0, t0, 8
  addi t1, t1, 512
  addi t2, t2, -1
  bnez t2, id_l1
  li t0, 0x80101000 + 64*8
  li t1, (0x80102 << 10) | 0x1
  sd t1, 0(t0)
  li t1, (0x80103 << 10) | 0x1
  sd t1, 8(t0)
  fence rw, rw
  li t0, 0x80201000
  li t1, 1
  sd t1, 0(t0)
  fence rw, rw
  li t0, (8 << 60) | 0x80100
  csrw satp, t0
  sfence.vma
  csrr t0, mstatus
  li t1, ~((3 << 11) | (1 << 17))
  and t0, t0, t1
  li t1, (1 << 11) | (1 << 17) | (3 << 9)
  or t0, t0, t1
  csrw mstatus, t0
  csrr t0, 0x5c3
  andi t0, t0, 0x3ff
  li t1, 0x420
  or t0, t0, t1
  csrw 0x5c3, t0
  fence rw, rw
  li t0, 0x85000800
  sd zero, 0(t0)
  li t0, 0x85004800
  sd zero, 0(t0)
  li t0, 0x85008800
  sd zero, 0(t0)
  li t0, 0x8500c800
  sd zero, 0(t0)
  li t0, 0x85010800
  sd zero, 0(t0)
  li t0, 0x85000840
  sd zero, 0(t0)
  li t0, 0x85014800
  li t1, 0x1111222233334444
  sd t1, 0(t0)
  fence rw, rw
  li t0, 0x85400800
  sd zero, 0(t0)
  li t0, 0x85404800
  sd zero, 0(t0)
  li t0, 0x85408800
  sd zero, 0(t0)
  li t0, 0x8540c800
  sd zero, 0(t0)
  li t0, 0x85004840
  sd zero, 0(t0)
  li t0, 0x85008840
  sd zero, 0(t0)
  li t0, 0x8500c840
  sd zero, 0(t0)
  li t0, 0x85010840
  sd zero, 0(t0)
  fence rw, rw
  li s1, 0x80201100
  li s2, 0x80201200
  li t0, 1
  sd t0, 0(s1)
  fence rw, rw
h0_wait_shared_0:
  ld t1, 0(s2)
  bne t1, t0, h0_wait_shared_0
  fence rw, rw
  li s6, 0x85000800
  li s7, 0x85004800
  li s8, 0x85008800
  li s9, 0x8500c800
  sub t2, t1, t1
  add s6, s6, t2
  ld t1, 0(s6)
  add s7, s7, t1
  ld t1, 0(s7)
  add s8, s8, t1
  ld t1, 0(s8)
  add s9, s9, t1
  ld t1, 0(s9)
  add s7, s7, t1
  ld t1, 0(s7)
  add s6, s6, t1
  ld t1, 0(s6)
  add t0, t0, t1
  li s1, 0x80201300
  li s2, 0x80201400
  li s3, 0x80201500
  sd t0, 0(s1)
  fence rw, rw
h0_wait_fire_0:
  ld t1, 0(s2)
  bne t1, t0, h0_wait_fire_0
  fence rw, rw
  andi t1, t1, 0
  li tp, 1
  li t4, 0
  li s6, 0x85000800
  li s7, 0x85008800
  li s8, 0x85014800
  li s9, 0x85010800
  li s10, 0x8500c800
  li s11, 0x85000840
  li t0, 0x5a5a5a5a5a5a5a5a
  andi s5, t1, 0
  ori s5, s5, 1
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  andi s5, s5, 0
  add t4, t4, s5
  add s11, s11, s5
  sd t0, 0(s11)
  andi s5, s5, 0
  ori s5, s5, 1
  mul s5, s5, tp
  mul s5, s5, tp
  andi s5, s5, 0
  add t4, t4, s5
  add s10, s10, s5
  sd t0, 0(s10)
  andi s5, s5, 0
  ori s5, s5, 1
  mul s5, s5, tp
  mul s5, s5, tp
#ifdef CONTROL_NOPROBE
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  mul s5, s5, tp
  addi s5, s5, 1
  addi s5, s5, 1
#endif
  andi s5, s5, 0
  add t4, t4, s5
  add s9, s9, s5
  ld t5, 0(s9)
  xor t6, t5, t5
  add s8, s8, t6
  sd t0, 0(s8)
#ifndef CONTROL_NOPROBE
  andi t6, t6, 0
  ori t6, t6, 1
  mul t6, t6, tp
  mul t6, t6, tp
  andi t6, t6, 0
#endif
  add s9, s9, t6
  sd t0, 0(s9)
  add s6, s6, t6
  sd t0, 0(s6)
  add s7, s7, t6
  sd t0, 0(s7)
  fence rw, rw
  li t2, 1
wait_done_0:
  ld t1, 0(s3)
  bne t1, t2, wait_done_0
  fence rw, rw
  ld s4, 0(s8)
  li t1, 0x5a5a5a5a5a5a5a5a
  bne s4, t1, lost_store_trap
  fence rw, rw
  li t3, 1
  ori t2, t2, 1
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  andi t2, t2, 0
  li a0, 0
  add a0, a0, t2
  .insn r 0x6b, 0, 0, x0, a0, x0
done0: j done0

lost_store_trap:
  li t3, 1
  ori t2, t2, 1
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  mul t2, t2, t3
  andi t2, t2, 0
  li a0, 0xBAD
  add a0, a0, t2
  .insn r 0x6b, 0, 0, x0, a0, x0
done_bad: j done_bad

  .org 0x48000
hart1_entry:
  jal t0, 1f
trap1: j trap1
1:
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrwi 0x5c1, 0
  csrr t0, 0x5c3
  andi t0, t0, 0x3ff
  ori t0, t0, 0x20
  csrw 0x5c3, t0
  li s0, 0x80201000
  li t1, 1
h1_wait_pt:
  ld t0, 0(s0)
  bne t0, t1, h1_wait_pt
  fence rw, rw
  li t0, (8 << 60) | 0x80100
  csrw satp, t0
  sfence.vma
  csrr t0, mstatus
  li t1, ~((3 << 11) | (1 << 17))
  and t0, t0, t1
  li t1, (1 << 11) | (1 << 17)
  or t0, t0, t1
  csrw mstatus, t0
  li s5, 0x80201100
  li s6, 0x80201200
  li s1, 0x80201300
  li s3, 0x80201400
  li s2, 0x80201500
  li tp, 1
  li t0, 1
h1_wait_share_0:
  ld t1, 0(s5)
  bne t1, t0, h1_wait_share_0
  fence rw, rw
  li s9, 0x85000800
  li s10, 0x85008800
  li s11, 0x85010800
  li s7, 0x8500c800
  li s8, 0x85014800
  ld t2, 0(s9)
  add s10, s10, t2
  ld t3, 0(s10)
  add s11, s11, t3
  ld t4, 0(s11)
  add s7, s7, t4
  ld t5, 0(s7)
  add s8, s8, t5
  ld t6, 0(s8)
  xor t6, t6, t6
  add t0, t0, t6
  sd t0, 0(s6)
  fence rw, rw
h1_wait_go_0:
  ld t1, 0(s1)
  bne t1, t0, h1_wait_go_0
  fence rw, rw
  addi t0, t1, 0
  sd t0, 0(s3)
  fence rw, rw
  li t1, 0
  li t2, 1
  ori t1, t1, 1
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
  mul t1, t1, t2
#ifndef CONTROL_NOPROBE
  mul t1, t1, t2
  mul t1, t1, t2
#endif
  addi t1, t1, 1
  andi t1, t1, 0
#ifndef CONTROL_NOPROBE
  add s7, s7, t1
  li t5, 0xc3000000
  amoswap.d t6, t5, (s7)
#endif
  fence rw, rw
  li t0, 1
  sd t0, 0(s2)
  fence rw, rw
h1_idle: j h1_idle
