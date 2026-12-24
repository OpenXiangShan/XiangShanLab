# Minimal bare-metal reproducer for issue 7261:
#   Smstateen: VS-mode writes to masked sstateen0.C modify backing register and
#   become visible in HS-mode.
#
# Setup:
#   mstateen0: SE0 = 1 (bit 63), C = 1 (bit 0)
#   hstateen0: SE0 = 1 (bit 63), C = 0 (bit 0)
#   medeleg[10] = 1 (delegate VS-mode ECALL to HS-mode)
#   stvec = hs_read (Direct), sepc = vs_probe
#   hstatus.SPV = 1, sstatus.SPP = 1, mstatus.TSR = 0
#
# Sequence:
#   HS: csrwi 0x10c, 0    # initialize sstateen0.C = 0
#       sret              # enter VS-mode at vs_probe
#   VS: csrsi 0x10c, 1    # write to read-only-zero sstateen0.C (must be ignored)
#       ecall             # trap to HS-mode at hs_read
#   HS: csrr t0, 0x10c    # read sstateen0
#
# Expected (RISC-V Privileged Spec / Spike): t0[0] == 0 -> RESULT ... PASS
# Actual on XiangShan 3c75c53c90:            t0[0] == 1 -> RESULT ... BUG_REPRODUCED

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
  # Clear mstatus.MDT (bit 42), MPV (bit 39), TSR (bit 22), MPRV/XS/FS (0xE0000), MPP
  li   t0, (1 << 42) | (1 << 39) | (1 << 22) | 0xE0000 | (3 << 11)
  csrc mstatus, t0
  # Set mstatus.MPP = S (01) so mret enters HS-mode
  li   t0, (1 << 11)
  csrs mstatus, t0

  # Install M-mode unexpected-trap handler, enable Smrnmi NMIE, open PMP
  la   t0, m_trap
  csrw mtvec, t0
  csrwi 0x744, 8
  li   t0, -1
  csrw pmpaddr7, t0
  li   t0, (0x1f << 56)
  csrw pmpcfg0, t0

  # mstateen0: SE0 = 1, C = 1
  li   t0, 0x8000000000000001
  csrw 0x30c, t0
  # hstateen0: SE0 = 1, C = 0
  li   t0, 0x8000000000000000
  csrw 0x60c, t0

  # Record mstateen0 read-back from M-mode (mstateen0 is M-level CSR,
  # not readable from HS/VS)
  la   s3, sig_buf
  csrr t0, 0x30c
  sd   t0, 48(s3)            # sig_buf[6] = M-mode read of mstateen0

  # Delegate VS-mode ECALL (cause 10) to HS-mode
  li   t0, (1 << 10)
  csrw medeleg, t0

  # HS trap vector in Direct mode
  la   t0, hs_read
  csrw stvec, t0

  # Enter HS-mode at hs_begin
  la   t0, hs_begin
  csrw mepc, t0
  mret

.align 2
hs_begin:
  csrci sstatus, 2           # ensure sstatus.SIE = 0
  csrwi 0x10c, 0             # HS: initialize sstateen0.C = 0
  csrr s1, 0x10c             # HS pre-read
  la   s3, sig_buf
  sd   s1, 0(s3)             # sig_buf[0] = HS pre-read

  la   t0, vs_probe
  csrw sepc, t0
  li   t0, (1 << 7)          # hstatus.SPV = 1
  csrs hstatus, t0
  li   t0, (1 << 8)          # sstatus.SPP = 1
  csrs sstatus, t0
  sret

.align 2
vs_probe:
  csrsi 0x10c, 1             # VS: write to read-only-zero sstateen0.C (must be ignored)
  csrr t1, 0x10c             # VS read (masked by hstateen0: must be 0)
  la   t2, sig_buf
  sd   t1, 8(t2)             # sig_buf[1] = VS read
  ecall                      # trap to HS at hs_read (mstateen0/hstateen0 untouched)
  la   t0, hs_unexpected
  jr   t0

.align 2
hs_read:
  la   s3, sig_buf
  csrr t0, scause
  sd   t0, 16(s3)            # sig_buf[2] = scause
  csrr t0, sepc
  sd   t0, 24(s3)            # sig_buf[3] = sepc
  csrr t0, 0x10c             # HS read sstateen0 after trap
  sd   t0, 32(s3)            # sig_buf[4] = HS post-read
  csrr t0, 0x60c
  sd   t0, 40(s3)            # sig_buf[5] = hstateen0 (HS read)
  csrr t0, sstatus
  sd   t0, 56(s3)            # sig_buf[7] = sstatus
  csrr t0, hstatus
  sd   t0, 64(s3)            # sig_buf[8] = hstatus

  # Trap cause must be ECALL from VS-mode (10)
  ld   t0, 16(s3)
  li   t1, 10
  bne  t0, t1, hs_unexpected

  # Control sanity: HS pre-read bit0 == 0 and VS read bit0 == 0
  ld   t0, 0(s3)
  andi t0, t0, 1
  bnez t0, hs_unexpected
  ld   t0, 8(s3)
  andi t0, t0, 1
  bnez t0, hs_unexpected

  # Decide result from HS post-read bit0
  ld   t0, 32(s3)
  andi t0, t0, 1
  li   s2, 0                 # 0 = PASS (spec behavior: bit0 == 0)
  beqz t0, 1f
  li   s2, 1                 # 1 = BUG_REPRODUCED (bit0 == 1)
1:
  la   a0, msg_result
  jal  ra, puts
  la   a0, msg_pre
  jal  ra, puts
  ld   a0, 0(s3)
  jal  ra, puthex64
  la   a0, msg_vs
  jal  ra, puts
  ld   a0, 8(s3)
  jal  ra, puthex64
  la   a0, msg_post
  jal  ra, puts
  ld   a0, 32(s3)
  jal  ra, puthex64
  la   a0, msg_hstateen
  jal  ra, puts
  ld   a0, 40(s3)
  jal  ra, puthex64
  la   a0, msg_mstateen
  jal  ra, puts
  ld   a0, 48(s3)
  jal  ra, puthex64
  la   a0, msg_scause
  jal  ra, puts
  ld   a0, 16(s3)
  jal  ra, puthex64
  la   a0, msg_sepc
  jal  ra, puts
  ld   a0, 24(s3)
  jal  ra, puthex64
  beqz s2, 2f
  la   a0, msg_bug
  j    3f
2:
  la   a0, msg_pass
3:
  jal  ra, puts
  li   a0, 10
  jal  ra, putc

  # AM trap exit (good trap)
  li   a0, 0
  .word 0x0005006b
4:
  j    4b

.align 2
hs_unexpected:
  la   a0, msg_result
  jal  ra, puts
  la   a0, msg_unexpected
  jal  ra, puts
  li   a0, 10
  jal  ra, putc
  li   a0, 0
  .word 0x0005006b
5:
  j    5b

.align 2
m_trap:
  la   s3, sig_buf
  csrr t0, mcause
  sd   t0, 72(s3)
  csrr t0, mepc
  sd   t0, 80(s3)
  la   a0, msg_mtrap
  jal  ra, puts
  ld   a0, 72(s3)
  jal  ra, puthex64
  la   a0, msg_mepc
  jal  ra, puts
  ld   a0, 80(s3)
  jal  ra, puthex64
  la   a0, msg_unexpected
  jal  ra, puts
  li   a0, 10
  jal  ra, putc
  li   a0, 0
  .word 0x0005006b
6:
  j    6b

putc:
  li   t0, 0x40600004
  sb   a0, 0(t0)
  ret

puts:
  mv   t6, ra
  mv   t5, a0
7:
  lbu  a0, 0(t5)
  beqz a0, 8f
  jal  ra, putc
  addi t5, t5, 1
  j    7b
8:
  mv   ra, t6
  ret

puthex64:
  mv   t3, ra
  mv   t4, a0
  li   t5, 60
9:
  srl  t6, t4, t5
  andi t6, t6, 0xf
  li   t2, 10
  blt  t6, t2, 10f
  addi a0, t6, 55
  j    11f
10:
  addi a0, t6, 48
11:
  jal  ra, putc
  addi t5, t5, -4
  bgez t5, 9b
  mv   ra, t3
  ret

.section .sig, "aw"
.align 3
sig_buf:
  .space 88

.section .rodata, "a"
msg_result:
  .asciz "RESULT: "
msg_pre:
  .asciz " pre="
msg_vs:
  .asciz " vs="
msg_post:
  .asciz " post="
msg_hstateen:
  .asciz " hstateen="
msg_mstateen:
  .asciz " mstateen="
msg_scause:
  .asciz " scause="
msg_sepc:
  .asciz " sepc="
msg_pass:
  .asciz " PASS"
msg_bug:
  .asciz " BUG_REPRODUCED"
msg_mtrap:
  .asciz "RESULT: MTRAP mcause="
msg_mepc:
  .asciz " mepc="
msg_unexpected:
  .asciz " UNEXPECTED"
