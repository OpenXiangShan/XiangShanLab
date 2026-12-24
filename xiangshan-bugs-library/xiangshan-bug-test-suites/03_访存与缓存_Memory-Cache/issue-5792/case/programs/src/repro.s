# Minimal trigger program for issue #5792 (NewLoadUnit matchInvalid keeps
# replay cause). The program arranges an alias-VA store/load pair so that:
#   - STA for a store at VA 0x40000000 -> PA 0x88000000 executes early while
#     its STD data depends on a slow cold load;
#   - a younger load at VA 0x40400000 -> the same PA (different vaddr, so
#     StoreQueue forwarding is masked) arrives at LoadUnit while the store
#     entry is address-ready;
#   - StoreQueue paddr match with vaddr mismatch raises matchInvalid=1, and the
#     cold cache line supplies a non-zero replay cause (C_DM / bank conflict).
# Under the buggy RTL, lqWrite.rep_info.cause remains non-zero even though
# matchInvalid asserts rollback: the same load takes both the rollback redirect
# path and the replay-enqueue path (the fix branch asserts this combination
# never occurs). The program completes normally with RESULT: PASS because the
# later redirect flush masks the architectural effects, as described in the
# issue; the internal contract violation is observed in the waveform.

.option norvc
.option norelax

.section .text.init,"ax",@progbits
.globl _start
_start:
  csrw mie, zero
  csrw mideleg, zero
  csrw medeleg, zero
  la   t0, trap_entry
  csrw mtvec, t0

  # PMP allow all for S-mode
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0

  # Direct map: satp point at root PT PA 0x80008000, Sv39
  csrw mstatus, zero
  li   t0, (1 << 11)          # MPP=S
  csrs mstatus, t0
  li   t0, 0x8000000000080008
  csrw satp, t0
  sfence.vma
  fence.i

  # Enter S-mode at VA 0x80000200 (identity mapped code)
  li   t0, 0x80000200
  csrw mepc, t0
  mret

.org 0x200, 0
s_payload:
  # Set up address registers in mapped virtual space
  li   a1, 0x40000000         # VA_A -> PA 0x88000000
  li   a2, 0x40400000         # VA_B -> PA 0x88000000

  # Prime TLB and warm a nearby line on both alias pages
  ld   t0, 0x100(a1)
  ld   t1, 0x100(a2)
  # Slow cold load (line PA 0x88000200) feeds store data -> STD delayed
  ld   t2, 0x200(a1)
  # Store to VA_A: STA only needs a1, should execute before STD (t2 pending)
  sd   t2, 0(a1)
  # Delay chain on a2 so younger load waits for store STA addrValid in SQ
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, 1
  addi a2, a2, -32

  # Younger load: VA_B (vaddr mismatch with store VA_A), same paddr, cold line
  ld   s1, 0(a2)
  bnez s1, fail_path
  li   a0, 0x1234
  ecall

fail_path:
  li   a0, 0xdead
  ecall

.align 2
trap_entry:
  csrr t0, mcause
  csrr t1, mepc
  csrr t2, mtval
  li   t3, 9                  # ecall from S-mode
  bne  t0, t3, report_fail
  li   t3, 0x1234
  bne  a0, t3, report_fail
  la   a0, msg_pass
  jal  ra, puts
  j    exit_good
report_fail:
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
  .word 0x0000006b
1:
  j    1b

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
  mv   t5, ra
  mv   t4, a0
  li   t3, 60
4:
  srl  t6, t4, t3
  andi t6, t6, 0xf
  li   a1, 10
  blt  t6, a1, 5f
  addi a0, t6, 55
  j    6f
5:
  addi a0, t6, 48
6:
  jal  ra, putc
  addi t3, t3, -4
  bgez t3, 4b
  mv   ra, t5
  ret

.section .rodata,"a",@progbits
msg_pass:   .asciz "RESULT: PASS\n"
msg_fail:   .asciz "RESULT: FAIL "
msg_mcause: .asciz "mcause="
msg_mepc:   .asciz " mepc="
msg_mtval:  .asciz " mtval="
msg_nl:     .asciz "\n"

# Page tables at PA 0x80008000
.section .pt,"aw",@progbits
.align 12
root_pt:                        # PA 0x80008000
  .zero 8 * 1
  .dword (0x8000a << 10) | 0x1  # root[1] -> L1B (VA 0x40000000 region)
  .dword (0x80009 << 10) | 0x1  # root[2] -> L1A (VA 0x80000000 region)
  .zero 8 * 509
.align 12
l1a_pt:                         # PA 0x80009000
  .dword (0x8000b << 10) | 0x1  # l1a[0] -> L0C
  .zero 8 * 511
.align 12
l1b_pt:                         # PA 0x8000a000
  .dword (0x8000c << 10) | 0x1  # l1b[0] -> L0D (VA 0x40000000)
  .zero 8 * 1
  .dword (0x8000d << 10) | 0x1  # l1b[2] -> L0E (VA 0x40400000)
  .zero 8 * 509
.align 12
l0c_pt:                         # PA 0x8000b000
  .dword (0x80000 << 10) | 0xcf # VA 0x80000000 -> PA 0x80000000
  .dword (0x80001 << 10) | 0xcf
  .dword (0x80002 << 10) | 0xcf
  .dword (0x80003 << 10) | 0xcf
  .zero 8 * 508
.align 12
l0d_pt:                         # PA 0x8000c000
  .dword (0x88000 << 10) | 0xcf # VA 0x40000000 -> PA 0x88000000
  .dword (0x88001 << 10) | 0xcf # VA 0x40001000 -> PA 0x88001000
  .zero 8 * 510
.align 12
l0e_pt:                         # PA 0x8000d000
  .dword (0x88000 << 10) | 0xcf # VA 0x40400000 -> PA 0x88000000
  .zero 8 * 511
