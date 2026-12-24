# For slots 3, 2, 1, 0: only this slot holds an S-mode load trigger (match = EQ) on `var`.
# One ld and one amoadd.d on `var` run in S-mode; each must raise a breakpoint exception.
# Good trap (a0 = 0): all eight breakpoints were taken.
#   -DINIT: first write a load trigger to every slot and clear it again.
.option norvc
.section .text.init
.globl _start
_start:
  la   t0, handler
  csrw mtvec, t0
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0
  la   s0, var
  li   s4, (6 << 60) | (1 << 4) | (1 << 0)   # mcontrol6: s, load, match = EQ, action = 0
  li   s5, 0                                 # result
#ifdef INIT
  li   s1, 3
0:csrw tselect, s1
  csrw tdata1, s4
  csrw tdata1, zero
  addi s1, s1, -1
  bgez s1, 0b
#endif
  li   s1, 3                                 # slot
slot:
  csrw tselect, s1
  csrw tdata2, s0
  csrw tdata1, s4
  li   s2, 0                                 # breakpoint on ld
  li   s3, 0                                 # breakpoint on amoadd.d
  li   t0, 3 << 11
  csrc mstatus, t0
  li   t0, 1 << 11
  csrs mstatus, t0
  la   t0, smode
  csrw mepc, t0
  mret
smode:
ld_pc:
  ld       a1, 0(s0)
amo_pc:
  amoadd.d a1, zero, (s0)
  ecall
done:
  csrw tdata1, zero
  la   a1, msg
  addi t0, s1, '0'
  sb   t0, 5(a1)
  addi t0, s2, '0'
  sb   t0, 11(a1)
  addi t0, s3, '0'
  sb   t0, 18(a1)
  li   t1, 0x40600000                        # UART lite
1:lbu  t0, 0(a1)
  beqz t0, 3f
2:lw   t2, 8(t1)
  andi t2, t2, 8
  bnez t2, 2b
  sb   t0, 4(t1)
  addi a1, a1, 1
  j    1b
3:and  t0, s2, s3
  xori t0, t0, 1
  or   s5, s5, t0
  addi s1, s1, -1
  bgez s1, slot
  mv   a0, s5
  .word 0x0005006b
.align 4
handler:
  csrr t0, mcause
  li   t1, 9
  beq  t0, t1, done
  li   t1, 3
  bne  t0, t1, fail
  csrr t0, mepc
  la   t1, ld_pc
  bne  t0, t1, 1f
  li   s2, 1
  j    2f
1:li   s3, 1
2:addi t0, t0, 4
  csrw mepc, t0
  mret
fail:
  li   a0, 2
  .word 0x0005006b
.align 6
var: .dword 0
msg: .asciz "slot 0: ld 0, amo 0\n"
