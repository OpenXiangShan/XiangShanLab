# Minimal bare-metal reproducer for issue 7134:
#   [Bug][NewCSR] vsstatus.SDT latches writes while DTE=0, exposing illegal
#   (vsstatus.SDT=1 && vsstatus.SIE=1).
#
# Setup:
#   csrw vsstatus, (SDT|SIE) = (1<<24)|(1<<1) while menvcfg.DTE==0 or
#   henvcfg.DTE==0; Ssdbltrp requires vsstatus.SDT to be read-only zero in that
#   state, so after both DTE bits are enabled the masked read must be 0x2.
#
# Subtests (from issue #7134):
#   R0: menvcfg.DTE=1, henvcfg.DTE=0 -> write vsstatus SDT|SIE -> henvcfg.DTE=1
#       -> csrr vsstatus & (SDT|SIE).
#   R1: live VS-mode (V=1, hstatus.SPV=1; sret) -> csrr sstatus & (SDT|SIE)
#       after recreating the R0 state.
#   R2: menvcfg.DTE=0, henvcfg.DTE=0 -> write vsstatus SDT|SIE -> DTE=1 both
#       -> csrr vsstatus & (SDT|SIE).
#
# Expected (RISC-V Ssdbltrp / Spike): R0=R1=R2=0x0000000000000002 -> PASS
# Actual on XiangShan 3c75c53c90:     R0=R1=R2=0x0000000001000002 -> BUG_REPRODUCED

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
  # Clear mstatus.MDT (bit 42), MPV (bit 39), TSR (bit 22), MPRV/XS/FS
  # (0xE0000), and MPP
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

  # Use bare translation for all address spaces
  csrw satp, zero
  csrw hgatp, zero
  csrw vsatp, zero

  la   s3, sig_buf
  li   s1, 0x01000002        # SDT (bit 24) | SIE (bit 1)
  li   s2, (1 << 59)         # DTE (bit 59) in menvcfg / henvcfg

  # ---- R0: menvcfg.DTE=1, henvcfg.DTE=0 ----
  csrw vsstatus, zero
  csrw menvcfg, s2
  csrw henvcfg, zero
  csrw vsstatus, s1          # DTE=0: vsstatus.SDT must stay read-only zero
  csrw henvcfg, s2           # enable henvcfg.DTE=1
  csrr t0, vsstatus
  and  t0, t0, s1
  sd   t0, 0(s3)             # sig_buf[0] = R0

  # ---- R2: menvcfg.DTE=0, henvcfg.DTE=0 ----
  csrw menvcfg, zero
  csrw henvcfg, zero
  csrw vsstatus, zero
  csrw vsstatus, s1          # both DTE=0: vsstatus.SDT must stay read-only zero
  csrw menvcfg, s2
  csrw henvcfg, s2
  csrr t0, vsstatus
  and  t0, t0, s1
  sd   t0, 16(s3)            # sig_buf[2] = R2

  # ---- Prepare R1: recreate the R0 state ----
  csrw menvcfg, zero
  csrw henvcfg, zero
  csrw vsstatus, zero
  csrw menvcfg, s2
  csrw henvcfg, zero
  csrw vsstatus, s1
  csrw henvcfg, s2

  # Delegate VS-mode ECALL (cause 10) to HS-mode; keep hedeleg/hideleg clear
  li   t0, (1 << 10)
  csrw medeleg, t0
  csrw hedeleg, zero
  csrw hideleg, zero

  # hstatus.VSXL = 2, hstatus.SPV = 0 before entering HS via mret
  li   t0, (2 << 32)
  csrw hstatus, t0

  la   t0, hs_begin
  csrw mepc, t0
  mret

.align 2
hs_begin:
  csrci sstatus, 2           # ensure sstatus.SIE = 0
  la   t0, hs_trap
  csrw stvec, t0

  la   t0, vs_probe
  csrw sepc, t0
  li   t0, (2 << 32) | (1 << 7)  # hstatus.VSXL=2, hstatus.SPV=1
  csrw hstatus, t0
  li   t0, (1 << 8)          # sstatus.SPP=1
  csrs sstatus, t0
  sret

.align 2
vs_probe:
  csrr t0, sstatus           # VS-mode read of vsstatus (alias sstatus)
  and  t0, t0, s1
  la   t1, sig_buf
  sd   t0, 8(t1)             # sig_buf[1] = R1
  ecall                      # trap to HS-mode (cause 10)
1:
  j    1b

.align 2
hs_trap:
  la   s3, sig_buf
  csrr t0, scause
  sd   t0, 24(s3)            # sig_buf[3] = scause
  csrr t0, sepc
  sd   t0, 32(s3)            # sig_buf[4] = sepc

  # Trap cause must be ECALL from VS-mode (10)
  ld   t0, 24(s3)
  li   t1, 10
  bne  t0, t1, hs_unexpected

  # Load R0, R1, R2
  ld   t0, 0(s3)
  ld   t1, 8(s3)
  ld   t2, 16(s3)

  # 0 = PASS (all expected 0x2)
  # 1 = BUG_REPRODUCED (all buggy 0x01000002)
  # 2 = OTHER
  li   s2, 2
  li   t3, 0x00000002
  bne  t0, t3, check_bug
  bne  t1, t3, check_bug
  bne  t2, t3, check_bug
  li   s2, 0
  j    print_result
check_bug:
  li   t4, 0x01000002
  bne  t0, t4, print_result
  bne  t1, t4, print_result
  bne  t2, t4, print_result
  li   s2, 1
print_result:
  la   a0, msg_result
  jal  ra, puts
  la   a0, msg_r0
  jal  ra, puts
  ld   a0, 0(s3)
  jal  ra, puthex64
  la   a0, msg_r1
  jal  ra, puts
  ld   a0, 8(s3)
  jal  ra, puthex64
  la   a0, msg_r2
  jal  ra, puts
  ld   a0, 16(s3)
  jal  ra, puthex64
  la   a0, msg_scause
  jal  ra, puts
  ld   a0, 24(s3)
  jal  ra, puthex64
  la   a0, msg_sepc
  jal  ra, puts
  ld   a0, 32(s3)
  jal  ra, puthex64

  li   t0, 0
  beq  s2, t0, print_pass
  li   t0, 1
  beq  s2, t0, print_bug
  la   a0, msg_other
  j    print_tail
print_pass:
  la   a0, msg_pass
  j    print_tail
print_bug:
  la   a0, msg_bug
print_tail:
  jal  ra, puts
  li   a0, 10
  jal  ra, putc

  # AM trap exit (good trap)
  li   a0, 0
  .word 0x0005006b
2:
  j    2b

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
3:
  j    3b

.align 2
m_trap:
  la   s3, sig_buf
  csrr t0, mcause
  sd   t0, 40(s3)
  csrr t0, mepc
  sd   t0, 48(s3)
  la   a0, msg_mtrap
  jal  ra, puts
  ld   a0, 40(s3)
  jal  ra, puthex64
  la   a0, msg_mepc
  jal  ra, puts
  ld   a0, 48(s3)
  jal  ra, puthex64
  la   a0, msg_unexpected
  jal  ra, puts
  li   a0, 10
  jal  ra, putc
  li   a0, 0
  .word 0x0005006b
4:
  j    4b

putc:
  li   t0, 0x40600004
  sb   a0, 0(t0)
  ret

puts:
  mv   t6, ra
  mv   t5, a0
5:
  lbu  a0, 0(t5)
  beqz a0, 6f
  jal  ra, putc
  addi t5, t5, 1
  j    5b
6:
  mv   ra, t6
  ret

puthex64:
  mv   t3, ra
  mv   t4, a0
  li   t5, 60
7:
  srl  t6, t4, t5
  andi t6, t6, 0xf
  li   t2, 10
  blt  t6, t2, 8f
  addi a0, t6, 55
  j    9f
8:
  addi a0, t6, 48
9:
  jal  ra, putc
  addi t5, t5, -4
  bgez t5, 7b
  mv   ra, t3
  ret

.section .sig, "aw"
.align 3
sig_buf:
  .space 64

.section .rodata, "a"
msg_result:
  .asciz "RESULT: "
msg_r0:
  .asciz " r0="
msg_r1:
  .asciz " r1="
msg_r2:
  .asciz " r2="
msg_scause:
  .asciz " scause="
msg_sepc:
  .asciz " sepc="
msg_pass:
  .asciz " PASS"
msg_bug:
  .asciz " BUG_REPRODUCED"
msg_other:
  .asciz " OTHER"
msg_mtrap:
  .asciz "RESULT: MTRAP mcause="
msg_mepc:
  .asciz " mepc="
msg_unexpected:
  .asciz " UNEXPECTED"
