#define IO 1
#define NOINJ 1
// Issue 7027 reproducer: PBMT=NC alias load of a line flagged with a late
// DCache TL corrupt error must not hang.
//
// Constructed minimal program (attachment nc-first-pass-err.zip is unavailable):
//   1. M-mode: install an Sv39 root page table (1 GiB superpages), write it
//      back to L2 by evicting its set.
//   2. Make physical line Y = 0x80500000 dirty in L1D, arm a one-shot L1 data
//      pseudo-ECC error on bank 7 through CtrlUnit (0x38022000), evict Y via
//      8 same-set loads (stride 16 KiB in a 256-set, 4-way, 64 B L1D) so the
//      corrupt ReleaseData flags the L2 copy, then disarm CtrlUnit.
//   3. Reload Y cacheably: the corrupt Grant flags the L1D line and the load
//      traps with hardwareError (cause 19); the trap handler counts it in s7
//      and skips the instruction.
//   4. Enable menvcfg.PBMTE, satp Sv39, mret to S-mode, and load the same
//      physical line through its PBMT=IO alias VA 0x100500000.
// -DNOINJ: skip the CtrlUnit injection (clean control, no cause-19 trap).

#define UART_TX    0x40600004
#define CTRL_BASE  0x38022000
#define PT_BASE    0x80101000
#define Y_ADDR     0x80500000
#define DATA_VAL   0x5a5a5a5a12345678
#ifdef IO
#define ALIAS_ADDR 0x100500000
#else
#define ALIAS_ADDR 0xC0500000
#endif

.macro EXIT code
  li a0, \code
  .insn r 0x6b, 0, 0, x0, a0, x0
1:
  j 1b
.endm

  .section .text.init
  .option norvc
  .globl _start
_start:
  la t0, m_trap
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrwi 0x5c1, 0
  li sp, 0x80021000
  li s7, 0
  li s9, 0

  li a1, 'S'
  call s_putc
  li a1, 10
  call s_putc

  // ---- Sv39 root page table at PT_BASE (one 64 B line, 8 entries) ----
  li t0, PT_BASE
  sd zero, 0(t0)
  sd zero, 8(t0)
  sd zero, 16(t0)
  sd zero, 24(t0)
  sd zero, 32(t0)
  sd zero, 40(t0)
  sd zero, 48(t0)
  sd zero, 56(t0)
  // entry 1: VA 0x40000000 -> PA 0x40000000, PBMT=0, RWX (UART)
  li t1, 0x100000cf
  sd t1, 8(t0)
  // entry 2: VA 0x80000000 -> PA 0x80000000, PBMT=0, RWX (code/stack/PT)
  li t1, 0x200000cf
  sd t1, 16(t0)
  // entry 3: VA 0xC0000000 -> PA 0x80000000, PBMT=NC(01), RWX (alias)
  li t1, 0x20000000200000cf
  sd t1, 24(t0)
  // entry 4: VA 0x100000000 -> PA 0x80000000, PBMT=IO(10), RWX (alias)
  li t1, 0x40000000200000cf
  sd t1, 32(t0)
  ld t4, 0(t0)
  fence rw, rw
  // Evict the page-table line (L1D set 64) to L2 so the PTW sees it.
  li t2, 1
1:
  slli t3, t2, 14
  add t3, t0, t3
  ld t4, 0(t3)
  addi t2, t2, 1
  li t5, 9
  bne t2, t5, 1b
  fence rw, rw

  // ---- Poison physical line Y in L1D/L2 ----
  li a7, Y_ADDR
  li s4, DATA_VAL
  sd s4, 0(a7)
  fence rw, rw
  ld t0, 0(a7)
  fence rw, rw
#ifndef NOINJ
  li t0, CTRL_BASE
  li t1, 1
  sd t1, 0x48(t0)                 // mask_7
  li t1, (1 << 11) | (1 << 3) | 1 // bank7, data component, one-shot
  sd t1, 0(t0)
  fence rw, rw
  ld t1, 0(t0)
#endif
  li t2, 1
2:
  slli t3, t2, 14
  add t3, t3, a7
  ld t4, 0(t3)
  addi t2, t2, 1
  li t5, 9
  bne t2, t5, 2b
  fence rw, rw
  ld t4, 56(t3)
  fence rw, rw
#ifndef NOINJ
  li t0, CTRL_BASE
  sd zero, 0(t0)
  fence rw, rw
#endif
  // Let the corrupt ReleaseData settle in L2.
  li t2, 64
3:
  addi t2, t2, -1
  bnez t2, 3b

  // ---- Cacheable reload of Y: traps cause 19 if corrupt was injected ----
  ld t0, 0(a7)
  fence rw, rw

  li a1, 'r'
  call s_putc
  li a1, ' '
  call s_putc
  mv a0, s7
  li a2, 2
  call s_puthex
  li a1, 10
  call s_putc

  // ---- Enable Svpbmt + Sv39 and enter S-mode ----
  li t0, 1
  slli t0, t0, 62
  csrw menvcfg, t0
  li t0, 8
  slli t0, t0, 60
  li t1, 0x80101
  or t0, t0, t1
  csrw satp, t0
  sfence.vma x0, x0
  la t0, s_entry
  csrw mepc, t0
  li t0, 1 << 11          // mstatus.MPP = S (01), MIE = 0
  csrw mstatus, t0
  mret

s_entry:
  li a1, 'n'
  call s_putc
  li a1, 10
  call s_putc
  li t0, ALIAS_ADDR
  ld s6, 0(t0)
  fence rw, rw
  ecall
  j s_entry

m_after:
  li a1, 'v'
  call s_putc
  li a1, ' '
  call s_putc
  mv a0, s6
  li a2, 16
  call s_puthex
  li a1, ' '
  call s_putc
  mv a0, s7
  li a2, 2
  call s_puthex
  li a1, ' '
  call s_putc
  mv a0, s9
  li a2, 2
  call s_puthex
  li a1, 10
  call s_putc
  EXIT 0

s_putc:
  li t0, UART_TX
  sb a1, 0(t0)
  ret

s_puthex:
  mv t3, a0
  mv t4, ra
  slli t5, a2, 2
1:
  addi t5, t5, -4
  srl a1, t3, t5
  andi a1, a1, 15
  sltiu t0, a1, 10
  bnez t0, 2f
  addi a1, a1, 39
2:
  addi a1, a1, 48
  li t0, UART_TX
  sb a1, 0(t0)
  bnez t5, 1b
  mv ra, t4
  ret

  .balign 64
m_trap:
  csrr t5, mcause
  li t6, 19
  beq t5, t6, handle_hw
  li t6, 9
  beq t5, t6, handle_ecall
  addi s9, s9, 1
  li t0, UART_TX
  li t6, 'X'
  sb t6, 0(t0)
  mv s0, ra
  mv a0, t5
  li a2, 2
  call s_puthex
  li a1, ' '
  call s_putc
  csrr a0, mepc
  li a2, 8
  call s_puthex
  li a1, 10
  call s_putc
  mv ra, s0
  j skip_insn

handle_hw:
  addi s7, s7, 1
skip_insn:
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

handle_ecall:
  la t0, m_after
  csrw mepc, t0
  li t0, 0x1880
  csrw mstatus, t0
  mret
