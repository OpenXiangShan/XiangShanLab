.macro EXIT code
  li a0, \code
  .insn r 0x6b, 0, 0, x0, a0, x0
.endm
  .section .text.init
  .option norvc
  .globl _start
_start:
  lla t0, m_trap
  csrw mtvec, t0
  lla t0, s_trap
  csrw stvec, t0
  li t0, (0x80300000 >> 2) | 0x1ff
  csrw pmpaddr0, t0
  li t0, -1
  csrw pmpaddr1, t0
  li t0, 0x1f19
  csrw pmpcfg0, t0
  li t0, 1 << 7
  csrw medeleg, t0
  csrw mideleg, zero
  li t0, (1 << 13) | (1 << 9)
  csrs mstatus, t0
  li sp, 0x80040000
  li t6, 0x80040000 + 64
  li t5, 0x7777
  li s11, 1
  jal ra, s_trap
  li s11, 0
  fence rw, rw
  li t0, 3 << 13
  csrc mstatus, t0
  li t0, 3 << 11
  csrc mstatus, t0
  li t0, 1 << 11
  csrs mstatus, t0
  lla t0, s_entry
  csrw mepc, t0
  mret
  .align 6
s_entry:
  li a2, 32
  vsetvli t0, a2, e32, m8, ta, ma
  vid.v v8
  li t2, 0x5A000000
  vadd.vx v8, v8, t2
  li a0, (0x80300000 - 16 * 64)
  li t1, 64
  fence rw, rw
v_insn:
  vsse32.v v8, (a0), t1
exit_no_fault:
  EXIT 7
  .align 6
s_trap:
  .rept 0
  nop
  .endr
s_first:
  fsd f0, 0(sp)
s_after:
  bnez s11, s_ret
s_ecall:
  ecall
s_ret:
  ret
  .align 6
m_trap:
  csrr s6, mcause
  csrr s7, mepc
  lla t0, s_ecall
  bne s7, t0, 1f
  li t1, 9
  beq s6, t1, exit_first_no_trap
1:
  lla t0, s_first
  li t1, 2
  bne s6, t1, exit_bad_cause
  bne s7, t0, exit_bad_cause
finish:
  fence rw, rw
  csrr t0, scause
  li t1, 7
  bne t0, t1, exit_bad_strap
  csrr t0, stval
  srli t0, t0, 12
  li t1, 0x80300000 >> 12
  bne t0, t1, exit_bad_strap
  csrr t0, sepc
  lla t1, v_insn
  bne t0, t1, exit_bad_strap
  li a0, (0x80300000 - 16 * 64)
  li t2, 0x5A000000
  li t3, 16
2:
  lwu t4, 0(a0)
  bne t4, t2, exit_elem_missing
  addi a0, a0, 64
  addi t2, t2, 1
  addi t3, t3, -1
  bnez t3, 2b
exit_ok:
  EXIT 0
exit_bad_cause:
  EXIT 1
exit_bad_strap:
  EXIT 2
exit_elem_missing:
  EXIT 3
exit_trig_store_visible:
  EXIT 4
exit_trig_rejected:
  EXIT 5
exit_first_no_trap:
  EXIT 6
