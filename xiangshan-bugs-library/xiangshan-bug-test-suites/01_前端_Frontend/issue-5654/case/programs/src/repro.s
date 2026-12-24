# Minimal self-checking reproducer for XiangShan kmhv3 issue #5654.
#
# Bug mechanism: in kunminghu-v3 FTQ, ifuWbPtr is never updated, so the
# backendExceptionPtr latched for a backend redirect carrying backendIPF/IAF
# is always 0 and never matches the redirect's new FTQ entry. A backend jump to
# a non-canonical Sv39 fetch address therefore loses the instruction page fault;
# the fetch aliases to the low 39-bit virtual address and executes that page.
#
# Expected (RISC-V Sv39): S-mode jr to 0x0000010040001000 is non-canonical and
# must trap to M-mode with mcause=12, mepc=mtval=0x0000010040001000.
# Buggy XiangShan: execution alias VA 0x40001000, executes its ecall witness and
# traps with mcause=9, mepc=0x40001000, mtval=0.

.option norvc
.option norelax

.section .text.init,"ax",@progbits
.globl _start
_start:
  # Disable interrupts/delegation and install the M-mode trap handler.
  csrw mie, zero
  csrw mideleg, zero
  csrw medeleg, zero
  la   t0, trap_entry
  csrw mtvec, t0

  # Allow S-mode access to all physical memory: PMP0 TOR covers [0, all ones).
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0

  # Clear mstatus, then set MPP=S (01) for mret.
  csrw mstatus, zero
  li   t0, (1 << 11)
  csrs mstatus, t0

  # Activate Sv39 with root page table at PA 0x80004000.
  li   t0, 0x8000000000080004
  csrw satp, t0
  sfence.vma
  fence.i

  # Enter S-mode at mapped VA 0x40000200 (PA 0x80000000 page, offset 0x200).
  li   t0, 0x40000200
  csrw mepc, t0
  mret

# s_payload must be at offset 0x200 of the first page (PA 0x80000200).
.org 0x200, 0
s_payload:
  # Non-canonical Sv39 target: bits 63:39 are not all equal to bit 38.
  # Its low-39-bit alias is 0x0000000040001000, the witness ecall page.
  li   t0, 0x0000010040001000
  jr   t0
s_payload_fallthrough:
  ecall

.align 2
trap_entry:
  csrr t0, mcause
  csrr t1, mepc
  csrr t2, mtval

  li   t3, 12
  bne  t0, t3, fail
  li   t3, 0x0000010040001000
  bne  t1, t3, fail
  bne  t2, t3, fail

  la   a0, msg_pass
  jal  ra, puts
  j    exit_good

fail:
  la   a0, msg_fail
  jal  ra, puts
  la   a0, msg_mcause
  jal  ra, puts
  mv   a0, t0
  jal  ra, puthex64
  la   a0, msg_mepc
  jal  ra, puts
  mv   a0, t1
  jal  ra, puthex64
  la   a0, msg_mtval
  jal  ra, puts
  mv   a0, t2
  jal  ra, puthex64
  la   a0, msg_nl
  jal  ra, puts

exit_good:
  .word 0x0000006b        # XiangShan custom TRAP instruction: GOODTRAP
1:
  j    1b

# UART lite: transmit register at 0x40600004.
putc:
  li   t6, 0x40600004
  sb   a0, 0(t6)
  ret

puts:
  mv   t5, ra
  mv   t4, a0
2:
  lbu  a0, 0(t4)
  beqz a0, 3f
  jal  ra, putc
  addi t4, t4, 1
  j    2b
3:
  mv   ra, t5
  ret

puthex64:
  # Prints a0 as 16 uppercase hex digits; clobbers a1, t3-t6, a0.
  mv   t5, ra
  mv   t4, a0
  li   t3, 60
4:
  srl  t6, t4, t3
  andi t6, t6, 0xf
  li   a1, 10
  blt  t6, a1, 5f
  addi a0, t6, 55        # 'A' - 10
  j    6f
5:
  addi a0, t6, 48        # '0'
6:
  jal  ra, putc
  addi t3, t3, -4
  bgez t3, 4b
  mv   ra, t5
  ret

.section .rodata,"a",@progbits
msg_pass:   .asciz "RESULT: PASS\n"
msg_fail:   .asciz "RESULT: BUG_REPRODUCED "
msg_mcause: .asciz "mcause="
msg_mepc:   .asciz " mepc="
msg_mtval:  .asciz " mtval="
msg_nl:     .asciz "\n"

# Witness page: PA 0x80001000, mapped at low alias VA 0x40001000.
.section .alias,"ax",@progbits
.alias_page:
  ecall

# Sv39 page tables at PA 0x80004000/0x80005000/0x80006000.
.section .pt,"aw",@progbits
.align 12
root_pt:
  .zero 8 * 1
  .dword (0x80005 << 10) | 0x1      # root[1] -> L1 table, V=1
  .zero 8 * 510
l1_pt:
  .dword (0x80006 << 10) | 0x1      # l1[0] -> L0 table, V=1
  .zero 8 * 511
l0_pt:
  .dword (0x80000 << 10) | 0xcb     # l0[0] -> PA 0x80000000, V|R|X|A|D
  .dword (0x80001 << 10) | 0xcb     # l0[1] -> PA 0x80001000, V|R|X|A|D
  .zero 8 * 510
