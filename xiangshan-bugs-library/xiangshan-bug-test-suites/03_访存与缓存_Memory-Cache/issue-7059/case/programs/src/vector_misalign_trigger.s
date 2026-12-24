.option norvc
.section .text.entry
.globl _start

# Minimal standalone reproducer: vector-segment mcontrol6 false hit.
# vlseg2e32.v with vl=1, EEW=32, nf=2 at EA=buf+13 accesses 4 bytes at
# EA and 4 bytes at EA+4. tdata2=buf+8=EA-5 is outside both accesses
# and must not match. Affected v2 EMUs print FALSE_HIT_COUNT=1 and
# TRAP_MTVAL equal to tdata2.

_start:
  li    s11, 0x310b
  slli  s11, s11, 16             # raw EMU UART
  la    t0, trap_handler
  csrw  mtvec, t0
  csrw  mie, zero
  li    t0, 0x200
  csrs  mstatus, t0              # VS=Initial (0x200 does not fit csrsi zimm)
  csrs  mstatus, 8               # MIE mask, not bit index

  la    t0, hit_count
  sd    zero, 0(t0)
  la    t0, trap_cause
  sd    zero, 0(t0)
  la    t0, trap_epc
  sd    zero, 0(t0)
  la    t0, trap_tval
  sd    zero, 0(t0)
  la    s0, buf
  sd    zero, 0(s0)
  sd    zero, 8(s0)
  sd    zero, 16(s0)
  sd    zero, 24(s0)

  csrw  tselect, zero
  csrw  tdata1, zero
  addi  t0, s0, 8                # tdata2 = EA-5 = buf+8
  csrw  tdata2, t0
  li    t0, 6                    # construct the mcontrol6 load configuration
  slli  t0, t0, 60
  addi  t0, t0, 0x41             # mcontrol6, M, LOAD, EQ, action=breakpoint
  csrw  tdata1, t0

  addi  s0, s0, 13               # architectural EA = buf+13
  vsetivli t0, 1, e32, m1, ta, ma
  .rept 64
  nop
  .endr
probe_vector:
  vlseg2e32.v v2, (s0)
  .rept 32
  nop
  .endr

  la    a0, msg_count
  jal   puts
  la    t0, hit_count
  ld    a0, 0(t0)
  jal   puthex
  la    a0, msg_cause
  jal   puts
  la    t0, trap_cause
  ld    a0, 0(t0)
  jal   puthex
  la    a0, msg_epc
  jal   puts
  la    t0, trap_epc
  ld    a0, 0(t0)
  jal   puthex
  la    a0, msg_tval
  jal   puts
  la    t0, trap_tval
  ld    a0, 0(t0)
  jal   puthex
  la    a0, msg_tdata2
  jal   puts
  csrr  a0, tdata2
  jal   puthex

  li    a0, 0
  .word 0x0005006b               /* expect: platform.halt rs1=x10 */

.align 4
trap_handler:
  csrr  t0, mcause
  csrr  t1, mepc
  csrr  t2, mtval
  la    t3, trap_cause
  sd    t0, 0(t3)
  la    t3, trap_epc
  sd    t1, 0(t3)
  la    t3, trap_tval
  sd    t2, 0(t3)
  li    t3, 3
  bne   t0, t3, trap_skip
  la    t3, hit_count
  ld    t4, 0(t3)
  addi  t4, t4, 1
  sd    t4, 0(t3)
  csrw  tselect, zero
  csrw  tdata1, zero             # prevent retrigger; resume after the probe
trap_skip:
  addi  t1, t1, 4
  csrw  mepc, t1
  mret

puts:
  mv    t0, a0
1:
  lbu   a1, 0(t0)
  beqz  a1, 2f
  sb    a1, 0(s11)
  addi  t0, t0, 1
  j     1b
2:
  ret

puthex:
  mv    t0, a0
  li    t1, 16
1:
  srli  t2, t0, 60
  andi  t2, t2, 0xf
  li    t3, 10
  blt   t2, t3, 2f
  addi  t2, t2, 0x37
  j     3f
2:
  addi  t2, t2, 0x30
3:
  sb    t2, 0(s11)
  slli  t0, t0, 4
  addi  t1, t1, -1
  bnez  t1, 1b
  li    a1, 10
  sb    a1, 0(s11)
  ret

.section .rodata
msg_count:  .asciz "VECTOR_FALSE_HIT_COUNT="
msg_cause:  .asciz "TRAP_MCAUSE="
msg_epc:    .asciz "TRAP_MEPC="
msg_tval:   .asciz "TRAP_MTVAL="
msg_tdata2: .asciz "TDATA2_READ="

.section .data
.align 4
buf:
  .dword 0, 0, 0, 0
.align 3
hit_count:  .dword 0
trap_cause: .dword 0
trap_epc:   .dword 0
trap_tval:  .dword 0
