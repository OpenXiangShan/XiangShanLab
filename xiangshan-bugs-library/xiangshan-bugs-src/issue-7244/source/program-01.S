#define UART 0x40600004
  .section .text.init
  .globl _start
_start:
  la t0, handler
  csrw mtvec, t0
  li t0, (1 << 9) | (1 << 13)    # mstatus.VS = FS = Initial
  csrs mstatus, t0
  vsetivli zero, 4, e16, m1, ta, ma
  li s0, 3
  li s1, 0
  vwmaccu.vv v14, v9, v15         # reserved: v15 read at EEW=16 and EEW=32
  mv a1, s1
  jal ra, puthex
  li s1, 0
  vwmacc.vx v14, s0, v15          # reserved
  mv a1, s1
  jal ra, puthex
  li s1, 0
  vfwmacc.vv v14, v6, v15         # reserved
  mv a1, s1
  jal ra, puthex
  li s1, 0
  vwmaccu.vv v14, v9, v8          # legal control
  mv a1, s1
  jal ra, puthex
  li a0, 0
  .word 0x0005006b                # good trap
handler:
  csrr s1, mcause
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret
puthex:
  li t3, 60
2: srl t4, a1, t3
  andi t4, t4, 15
  li t5, 10
  blt t4, t5, 3f
  addi t4, t4, 'a'-10
  j 4f
3: addi t4, t4, '0'
4: li t6, UART
  sb t4, 0(t6)
  addi t3, t3, -4
  bgez t3, 2b
  li t4, '\n'
  sb t4, 0(t6)
  ret
