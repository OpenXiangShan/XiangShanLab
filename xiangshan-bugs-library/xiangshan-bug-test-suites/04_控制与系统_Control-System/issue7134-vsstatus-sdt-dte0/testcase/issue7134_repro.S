/* issue 7134: vsstatus.SDT latches writes while DTE=0.
 *
 * Derived from the issue's "To Reproduce" snippet; the reporter wrote results
 * to a custom testbench, this program checks in-program and prints via UART.
 *
 * R0: menvcfg.DTE=1, henvcfg.DTE=0 -> csrw vsstatus (SDT|SIE) -> henvcfg.DTE=1
 *     Spike/fixed: 0x00000002     buggy RTL: 0x01000002
 * R1: live VS-mode (V=1) csrr sstatus after R0
 *     Spike/fixed: 0x00000002     buggy RTL: 0x01000002
 * R2: menvcfg.DTE=0, henvcfg.DTE=0 -> csrw vsstatus (SDT|SIE) -> both DTE=1
 *     Spike/fixed: 0x00000002     buggy RTL: 0x01000002
 */
#define UART    0x40600004
#define DTE_BIT 59

  .section .text.init, "ax"
  .option norvc
  .option norelax
  .globl _start
_start:
  la t0, m_trap
  csrw mtvec, t0
  csrsi 0x744, 8              /* mnstatus.NMIE: survive early traps */
  li t0, 1
  slli t0, t0, 42
  csrc mstatus, t0
  li t0, -1
  csrw pmpaddr0, t0           /* PMP: allow S/VS access to everything */
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw satp, zero             /* bare translation */
  csrw medeleg, zero          /* keep VS ecall in M-mode */
  csrw mideleg, zero
  csrw hideleg, zero
  li t0, 0x6200               /* mstatus.FS=3, VS=3 */
  csrs mstatus, t0

  li s1, 0x01000002           /* SDT (bit 24) | SIE (bit 1) */
  li t0, 1
  slli s2, t0, DTE_BIT        /* DTE (bit 59) */
  li s4, 0                    /* bug flag */
  li t0, 0x6220               /* vsstatus.FS=3, VS=3, SPIE=1 */
  csrs 0x200, t0

  /* ---- R0: menvcfg.DTE=1, henvcfg.DTE=0 ---- */
  csrc 0x200, s1
  csrw menvcfg, s2
  csrw henvcfg, zero
  csrs 0x200, s1              /* DTE=0: SDT must stay 0 */
  csrw henvcfg, s2
  csrr t0, 0x200
  and t0, t0, s1
  mv s3, t0
  la a0, msg_r0
  call puts
  mv a0, s3
  call puthex
  la a0, msg_nl
  call puts
  bne s3, s1, 1f
  li s4, 1
1:

  /* ---- R2: menvcfg.DTE=0, henvcfg.DTE=0 ---- */
  csrc 0x200, s1
  csrw menvcfg, zero
  csrw henvcfg, zero
  csrs 0x200, s1              /* DTE=0: SDT must stay 0 */
  csrw menvcfg, s2
  csrw henvcfg, s2
  csrr t0, 0x200
  and t0, t0, s1
  mv s3, t0
  la a0, msg_r2
  call puts
  mv a0, s3
  call puthex
  la a0, msg_nl
  call puts
  bne s3, s1, 2f
  li s4, 1
2:

  /* ---- R1: enter VS-mode and read sstatus (=vsstatus) ---- */
  la t0, hs_entry
  csrw mepc, t0
  li t0, 0x800
  csrs mstatus, t0            /* MPP=1: mret returns to HS-mode */
  li t0, 0x100
  csrs sstatus, t0            /* SPP=1 for the later sret */
  mret

hs_entry:
  la t0, vs_entry
  csrw sepc, t0
  li t0, 0x100
  csrs sstatus, t0            /* SPP=1 */
  li t0, 0x20
  csrs sstatus, t0            /* SPIE=1 -> VS SIE=1 after sret */
  li t0, 0x80
  csrs hstatus, t0            /* SPV=1: sret enters VS-mode */
  sret

vs_entry:
  csrr t0, sstatus            /* V=1: reads vsstatus */
  and t0, t0, s1
  mv s3, t0
  ecall                       /* trap back to M-mode */

m_trap:
  csrr s5, mcause
  csrr s6, mepc
  li t1, 9                    /* ecall from S-mode */
  beq s5, t1, cause_ok
  li t1, 10                   /* ecall from VS-mode */
  bne s5, t1, trap_fail
cause_ok:
  la a0, msg_r1
  call puts
  mv a0, s3
  call puthex
  la a0, msg_nl
  call puts
  bne s3, s1, 3f
  li s4, 1
3:
  j verdict

trap_fail:
  la a0, msg_fail
  call puts
  mv a0, s5
  call puthex
  la a0, msg_mepc
  call puts
  mv a0, s6
  call puthex
  la a0, msg_nl
  call puts
  j verdict

verdict:
  beqz s4, 4f
  la a0, msg_bug
  call puts
  j 5f
4:
  la a0, msg_pass
  call puts
5:
  li a0, 0
  .word 0x0000006b           /* halt */
6:
  j 6b

/* UART helpers (link.ld only emits .text.init) */
puts:
  li t0, UART
7:
  lbu t1, 0(a0)
  beqz t1, 8f
  sb t1, 0(t0)
  addi a0, a0, 1
  j 7b
8:
  ret

puthex:                       /* a0 = value -> 8 lowercase hex digits */
  li t0, UART
  li t1, 28
9:
  srl t2, a0, t1
  andi t2, t2, 0xf
  li t3, 10
  blt t2, t3, 10f
  addi t2, t2, 87             /* 'a' - 10 */
  j 11f
10:
  addi t2, t2, 48             /* '0' */
11:
  sb t2, 0(t0)
  addi t1, t1, -4
  bgez t1, 9b
  ret

msg_r0:   .asciz "R0="
msg_r1:   .asciz "R1="
msg_r2:   .asciz "R2="
msg_nl:   .asciz "\n"
msg_bug:  .asciz "BUG 7134\n"
msg_pass: .asciz "PASS 7134\n"
msg_fail: .asciz "FAIL 7134 trap="
msg_mepc: .asciz " mepc="
