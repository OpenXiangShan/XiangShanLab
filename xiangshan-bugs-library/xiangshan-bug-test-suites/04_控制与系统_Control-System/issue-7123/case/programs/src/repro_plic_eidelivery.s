# Minimal bare-metal reproducer for issue 7123:
#   [Bug] PLIC can assert mip.MEIP when machine-level eidelivery = 0
#
# Setup:
#   The machine-level IMSIC eidelivery register (indirect CSR miselect=0x70,
#   mireg) is explicitly written to 0 and read back.  PLIC source 1 (the
#   simulator external-interrupt-generator bit 0) is configured with
#   priority 1, enabled for context 0 (MEIP), threshold 0.  The interrupt
#   generator is then written to raise that source.
#
# Expected (AIA section 3.8.1):
#   With eidelivery=0, interrupt delivery is disabled; even though the PLIC
#   reports source 1 pending, mip.MEIP (bit 11) must remain 0.
# Actual on XiangShan 3624cdcaa:
#   mip.MEIP is set by the PLIC path because MachineLevel computes
#   regOut.MEIP := platformIRP.MEIP || aiaToCSR.meip.

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
  # Keep interrupts disabled in M-mode and clear MIE/MSTATUS state.
  csrw mstatus, zero
  csrw mie, zero
  csrw mideleg, zero
  csrw medeleg, zero

  # Install M-mode unexpected-trap handler.
  la   t0, m_trap
  csrw mtvec, t0

  # Open PMP entry 7 (NAPOT all addresses, R/W/X) and use bare translation.
  li   t0, -1
  csrw pmpaddr7, t0
  li   t0, (0x1f << 56)
  csrw pmpcfg0, t0
  csrw satp, zero
  csrw hgatp, zero
  csrw vsatp, zero

  # Make sure simulator interrupt generator bit 0 is initially clear
  # (zero write clears immediately in AXI4IntrGenerator).
  li   t0, 0x40070000
  sw   zero, 0(t0)

  # Select machine IMSIC eidelivery (miselect = 0x70), write 0, read back.
  li   t0, 0x70
  csrw 0x350, t0
  csrw 0x351, zero
  csrr s3, 0x351              # s3 = eidelivery readback

  # Configure PLIC source 1 for context 0 (machine external interrupt).
  li   t0, 0x3c000004         # source 1 priority
  li   t1, 1
  sw   t1, 0(t0)
  li   t0, 0x3c002000         # context 0 enable, bit 1 = source 1
  li   t1, 2
  sw   t1, 0(t0)
  li   t0, 0x3c200000         # context 0 threshold = 0
  sw   zero, 0(t0)
  fence iorw, iorw

  # Trigger external interrupt bit 0; generator delays the set by ~1000
  # cycles, then the SoC synchronizes it into PLIC source 1.
  li   t0, 0x40070000
  li   t1, 1
  sw   t1, 0(t0)
  fence iorw, iorw

  # Poll PLIC pending register until source 1 (bit 1) is set.
  li   s1, 0x3c001000
  li   s0, 0
  li   s6, 300
poll_pending:
  lw   s2, 0(s1)              # s2 = full PLIC pending word
  andi t0, s2, 2
  bnez t0, pending_seen
  addi s0, s0, 1
  blt  s0, s6, poll_pending

  # Timeout: no PLIC pending observed.
  li   s4, 0
  csrr s5, mie
  li   s7, 2
  j    print_result

pending_seen:
  # Give the PLIC/MemBlock/CSR registers time to update mip.
  li   t0, 128
wait_update:
  addi t0, t0, -1
  bnez t0, wait_update
  csrr s4, mip               # s4 = mip
  csrr s5, mie               # s5 = mie (must be 0)

  # Classify:
  #   s7=0 PASS          : eidelivery==0, PLIC pending bit1==1, mip.MEIP==0
  #   s7=1 BUG_REPRODUCED: eidelivery==0, PLIC pending bit1==1, mip.MEIP==1
  #   s7=2 OTHER         : anything else
  li   t0, 0
  bnez s3, classify_other
  andi t1, s2, 2
  beqz t1, classify_other
  li   t2, 0x800
  and  t1, s4, t2
  bnez t1, classify_bug
  li   s7, 0
  j    print_result
classify_bug:
  li   s7, 1
  j    print_result
classify_other:
  li   s7, 2

print_result:
  la   a0, msg_result
  jal  ra, puts
  la   a0, msg_eidelivery
  jal  ra, puts
  mv   a0, s3
  jal  ra, puthex64
  la   a0, msg_pending
  jal  ra, puts
  mv   a0, s2
  jal  ra, puthex64
  la   a0, msg_mip
  jal  ra, puts
  mv   a0, s4
  jal  ra, puthex64
  la   a0, msg_mie
  jal  ra, puts
  mv   a0, s5
  jal  ra, puthex64

  li   t0, 0
  beq  s7, t0, print_pass
  li   t0, 1
  beq  s7, t0, print_bug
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
1:
  j    1b

.align 2
m_trap:
  csrr s8, mcause
  csrr s9, mepc
  la   a0, msg_result
  jal  ra, puts
  la   a0, msg_mtrap
  jal  ra, puts
  mv   a0, s8
  jal  ra, puthex64
  la   a0, msg_mepc
  jal  ra, puts
  mv   a0, s9
  jal  ra, puthex64
  la   a0, msg_unexpected
  jal  ra, puts
  li   a0, 10
  jal  ra, putc
  li   a0, 0
  .word 0x0005006b
2:
  j    2b

putc:
  li   t0, 0x40600004
  sb   a0, 0(t0)
  ret

puts:
  mv   t6, ra
  mv   t5, a0
3:
  lbu  a0, 0(t5)
  beqz a0, 4f
  jal  ra, putc
  addi t5, t5, 1
  j    3b
4:
  mv   ra, t6
  ret

puthex64:
  mv   t3, ra
  mv   t4, a0
  li   t5, 60
5:
  srl  t6, t4, t5
  andi t6, t6, 0xf
  li   t2, 10
  blt  t6, t2, 6f
  addi a0, t6, 55
  j    7f
6:
  addi a0, t6, 48
7:
  jal  ra, putc
  addi t5, t5, -4
  bgez t5, 5b
  mv   ra, t3
  ret

.section .sig, "aw"
.align 3
sig_buf:
  .space 64

.section .rodata, "a"
msg_result:
  .asciz "RESULT: "
msg_eidelivery:
  .asciz " eidelivery="
msg_pending:
  .asciz " pending="
msg_mip:
  .asciz " mip="
msg_mie:
  .asciz " mie="
msg_pass:
  .asciz " PASS"
msg_bug:
  .asciz " BUG_REPRODUCED"
msg_other:
  .asciz " OTHER"
msg_mtrap:
  .asciz " MTRAP mcause="
msg_mepc:
  .asciz " mepc="
msg_unexpected:
  .asciz " UNEXPECTED"
