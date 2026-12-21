# Minimal bare-metal reproducer for TrapTvalMod missing flushItself clear on same-slot redirect:
#   Case 1 (Neg Control 1): Clean Sv39 S-mode `jalr` to non-canonical 0xCAFEBABE00002000 -> EX_IPF
#   Case 2 (Neg Control 2): Speculative `jalr` to 0xDEADBEEF00001000 killed by OLDER branch (R_br < R_jalr),
#                           followed by architectural `jalr` to 0xCAFEBABE00002000 -> EX_IPF
#   Case 3 (Positive Bug):  8 dependent cold-cache `ld`s (interruptSafe = 0) followed immediately by
#                           speculative `jalr` to 0xDEADBEEF00001000 (at R1, interruptSafe = 1);
#                           Sstc `stimecmp` timer interrupt becomes pending during the `ld` chain and is
#                           taken right on R1 (`level = flushItself, robIdx = R1`), leaking 0xDEADBEEF00001000
#                           into the subsequent architectural `jalr` to 0xCAFEBABE00002000!

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
  # 1. Clear mstatus.MDT and MPRV/SUM/MXR; open PMP; enable Smrnmi mnstatus.NMIE if present
  li   t0, (1 << 42) | 0xE0000
  csrc mstatus, t0
  la   t0, m_skip_trap
  csrw mtvec, t0
  csrwi 0x744, 8
  li   t0, -1
  csrw pmpaddr7, t0
  li   t0, (0x1f << 56)
  csrw pmpcfg0, t0

  # 2. Enable Sstc (menvcfg.STCE = bit 63) and mcounteren.TM (bit 1)
  li   t0, (1 << 63)
  csrs 0x30a, t0             # menvcfg.STCE = 1
  csrsi mcounteren, 2        # allow rdtime in S-mode
  li   t0, -1
  csrw 0x14d, t0             # stimecmp = UINT64_MAX (disarmed initially)

  # 3. Build 1-page Sv39 page table @ 0x80010000:
  #    VPN[2]=2 (VA 0x80000000..0xBFFFFFFF) -> 1 GiB S-mode RWXAD leaf (0xCF)
  li   t0, 0x80010000
  li   t1, ((0x80000000 >> 12) << 10) | 0xCF
  sd   t1, 16(t0)

  # 4. Build 3-hop pointer-chase chain across distinct 64 KiB-strided DRAM addresses
  #    (0x80100000 -> 0x80110000 -> 0x80120000) and flush them from cache via Zicbom `cbo.flush`
  li   t0, 0x80100000
  li   t1, 0x80110000
  li   t2, 0x80120000
  sd   t1, 0(t0)
  sd   t2, 0(t1)
  sd   t2, 0(t2)

  li   t3, 0x30
  csrs 0x30a, t3             # menvcfg.CBCFE = 3
  .insn i 0x0f, 2, x0, t0, 0x002   # cbo.flush 0(t0)
  .insn i 0x0f, 2, x0, t1, 0x002   # cbo.flush 0(t1)
  .insn i 0x0f, 2, x0, t2, 0x002   # cbo.flush 0(t2)
  fence rw, rw

  # 5. Delegate STIP (bit 5) in mideleg, and EX_IPF (bit 12) in medeleg to S-mode
  li   t0, (1 << 5)
  csrw mideleg, t0
  li   t0, (1 << 12)
  csrw medeleg, t0

  # Enter S-mode with Sv39 enabled
  li   t0, (8 << 60) | 0x80010
  csrw satp, t0
  sfence.vma
  li   t0, (3 << 11)
  csrc mstatus, t0
  li   t0, (1 << 11)
  csrs mstatus, t0
  la   t0, s_main
  csrw mepc, t0
  mret

.align 2
m_skip_trap:
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

.align 2
s_main:
  la   s0, sig_buf
  la   t0, s_trap
  csrw stvec, t0
  li   s1, 0xDEADBEEF00001000
  li   s2, 0xCAFEBABE00002000

  # -------------------------------------------------------------------------
  # Case 1 (Negative Control 1): Clean architectural `jalr` to 0xCAFEBABE00002000
  # -------------------------------------------------------------------------
  la   s3, after_case1
  jalr x0, s2, 0
after_case1:

  # -------------------------------------------------------------------------
  # Case 2 (Negative Control 2): Speculative `jalr s1` killed by OLDER taken branch
  # -------------------------------------------------------------------------
  li   t1, 77
  li   t2, 11
  div  t3, t1, t2
  addi t3, t3, -7            # t3 == 0 after ~36-cycle div
  beqz t3, case2_arch_path   # predicted not-taken on cold BPU; older than speculative jalr below!
  jalr x0, s1, 0             # executes speculatively OoO, then flushed by older beqz (R_br < R_jalr)
case2_arch_path:
  la   s3, after_case2
  jalr x0, s2, 0
after_case2:

  # -------------------------------------------------------------------------
  # Case 3 (Positive Bug): Same-slot `flushItself` via Sstc timer interrupt on R1 (`jalr s1`)
  #   - With sstatus.SIE = 0, arm `stimecmp = 0` (`<= time`) and `sie.STIE = 1` so STIP is pending.
  #   - Execute `csrsi sstatus, 2` (enables SIE=1), immediately followed by one pair of cold-cache
  #     loads (`R0`, `interruptSafe = 0`, ~40+ cycles) and `spec_jalr: jalr x0, s1, 0` (`R1`, `interruptSafe = 1`).
  #   - On Spike: STIP is taken immediately after `csrsi sstatus, 2` (before `spec_jalr`), handler
  #     redirects to `case3_arch_jalr` (0xCAFEBABE00002000) -> PASS!
  #   - On XSTop: ROB cannot take STIP on `R0` (`ld` pair has `interruptSafe = 0`); `spec_jalr` (`R1`)
  #     executes OoO in JumpUnit while `R0` awaits memory, latching 0xDEADBEEF00001000 at `R1`.
  #     Once `R0` commits, ROB takes STIP on `R1` (`level = flushItself, robIdx = R1`), and
  #     TrapTvalMod fails to clear `valid`, corrupting `sepc` and `stval` of `case3_arch_jalr`!
  # -------------------------------------------------------------------------
  li   t4, 0x80100000
  csrci sstatus, 2           # sstatus.SIE = 0
  li   t0, (1 << 5)
  csrs sie, t0               # sie.STIE = 1
  csrw 0x14d, zero           # stimecmp = 0 => STIP immediately pending!

  li   t1, 2
  csrrs t0, sstatus, t1      # enable sstatus.SIE = 1; noCompress resets CROB pair phase!
  andi t0, t0, 0             # Token 1 (simple, data-dependent on csrrs writeback)
  add  t4, t4, t0            # Token 1 cont.
  ld   t4, 0(t4)             # Token 2 (closes R0.latter => R0.interruptSafe = 0; 1st cold DRAM miss)
  ld   t4, 0(t4)             # Token 3 (opens R1.former; 2nd cold DRAM miss)
  ld   t4, 0(t4)             # Token 4 (closes R1.latter => R1.interruptSafe = 0; 3rd cold DRAM miss)
spec_jalr:
  jalr x0, s1, 0             # Token 5 (opens R2.former => R2.interruptSafe = 1): OoO target 0xDEADBEEF00001000

case3_arch_jalr:
  la   s3, after_case3
  jalr x0, s2, 0             # architectural target 0xCAFEBABE00002000 -> EX_IPF
after_case3:

  # -------------------------------------------------------------------------
  # Self-check all 3 recorded EX_IPF (scause, sepc, stval) tuples against 0xCAFEBABE00002000
  # -------------------------------------------------------------------------
  la   t0, sig_buf
  li   t2, 0xCAFEBABE00002000

  # Case 1 check
  li   a1, 1
  ld   t1, 8(t0)
  bne  t1, t2, fail
  ld   t1, 16(t0)
  bne  t1, t2, fail

  # Case 2 check
  li   a1, 2
  ld   t1, 32(t0)
  bne  t1, t2, fail
  ld   t1, 40(t0)
  bne  t1, t2, fail

  # Case 3 check (Positive Bug: stale 0xDEADBEEF00001000 leaks into BOTH sepc & stval!)
  # Checked in an out-of-line routine after s_irq_handler so that all code addresses
  # through the trap handlers stay unchanged relative to the original reproducer.
  li   a1, 3
  j    check_case3
  nop
  nop
  nop

pass:
  li   a0, 0
  mv   a1, a0
  j    report_result
  nop
  nop

fail:
  j    report_result
  nop
  nop
  nop
  nop
  nop

.align 2
s_trap:
  csrr t5, scause
  bltz t5, s_irq_handler     # MSB=1 => Supervisor Timer Interrupt (STIP)

  # Synchronous EX_IPF (scause == 12): record (scause, sepc, stval) into [s0..s0+16]
  sd   t5, 0(s0)
  csrr t5, sepc
  sd   t5, 8(s0)
  csrr t5, stval
  sd   t5, 16(s0)
  addi s0, s0, 24
  csrw sepc, s3
  sret

s_irq_handler:
  # Disarm stimecmp, record interrupted sepc into irq_sepc_obs, and redirect to case3_arch_jalr
  li   t5, -1
  csrw 0x14d, t5
  li   t5, (1 << 5)
  csrc sie, t5
  csrr t5, sepc
  la   t6, irq_sepc_obs
  sd   t5, 0(t6)
  la   t5, case3_arch_jalr
  csrw sepc, t5
  sret

.align 2
check_case3:
  # s1 = 0xDEADBEEF00001000 (stale speculative target)
  # s2 = 0xCAFEBABE00002000 (architectural faulting target)
  la   t0, sig_buf
  li   t4, 12
  ld   t5, 48(t0)            # scause3
  bne  t5, t4, fail_unexpected
  ld   t5, 56(t0)            # sepc3
  ld   t6, 64(t0)            # stval3
  ld   t3, 72(t0)            # irq_sepc_obs

  # No-bug outcome: the architectural EX_IPF reports 0xCAFEBABE00002000 in both sepc/stval.
  bne  t5, s2, check_case3_bug
  bne  t6, s2, check_case3_bug
  j    pass

check_case3_bug:
  # Genuine same-slot flushItself signature: STIP handler interrupted at spec_jalr,
  # then the architectural EX_IPF reported the stale 0xDEADBEEF00001000 in epc & tval.
  la   t1, spec_jalr
  bne  t3, t1, fail_unexpected
  bne  t5, s1, fail_unexpected
  bne  t6, s1, fail_unexpected
  li   a1, 3
  j    fail

fail_unexpected:
  li   a1, 4
  j    fail

.align 2
report_result:
  mv   s7, a1                # 0 = pass, 1/2/3/4 = failing case

  # Map UART MMIO (VA 0x40000000..0x7FFFFFFF, VPN[2]=1) through the Sv39 page table
  # at 0x80010000 so the S-mode program can emit self-check evidence over UART.
  li   t0, 0x80010000
  li   t1, ((0x40000000 >> 12) << 10) | 0xC7
  sd   t1, 8(t0)
  sfence.vma x0, x0

  la   a0, msg_result
  jal  ra, puts

  la   s5, sig_buf
  ld   s6, 72(s5)            # irq_sepc_obs
  li   s8, 0
  li   s9, 3
print_case_loop:
  la   a0, msg_c
  jal  ra, puts
  addi a0, s8, 49            # '1' + case index
  jal  ra, putc
  la   a0, msg_eq
  jal  ra, puts
  ld   a0, 0(s5)             # scause
  jal  ra, puthex64
  la   a0, msg_comma
  jal  ra, puts
  ld   a0, 8(s5)             # sepc
  jal  ra, puthex64
  la   a0, msg_comma
  jal  ra, puts
  ld   a0, 16(s5)            # stval
  jal  ra, puthex64
  addi s5, s5, 24
  addi s8, s8, 1
  blt  s8, s9, print_case_loop

  la   a0, msg_irq
  jal  ra, puts
  mv   a0, s6
  jal  ra, puthex64
  la   a0, msg_fail
  jal  ra, puts
  addi a0, s7, 48
  jal  ra, putc
  beqz s7, print_pass
  la   a0, msg_bug
  j    print_status
print_pass:
  la   a0, msg_pass
print_status:
  jal  ra, puts
  li   a0, 10
  jal  ra, putc

  # XiangShan AM trap: a0 = 0 -> HIT GOOD TRAP, a0 != 0 -> HIT BAD TRAP.
  mv   a0, s7
  .word 0x0005006b
3: j   3b

putc:
  li   t0, 0x40600004
  sb   a0, 0(t0)
  ret

puts:
  mv   t6, ra
  mv   t5, a0
4: lbu  a0, 0(t5)
  beqz a0, 5f
  jal  ra, putc
  addi t5, t5, 1
  j    4b
5: mv   ra, t6
  ret

puthex64:
  mv   t3, ra
  mv   t4, a0
  li   t5, 60
6: srl  t6, t4, t5
  andi t6, t6, 0xf
  li   t2, 10
  blt  t6, t2, 7f
  addi a0, t6, 55
  j    8f
7: addi a0, t6, 48
8: jal  ra, putc
  addi t5, t5, -4
  bgez t5, 6b
  mv   ra, t3
  ret

.section .sig, "aw"
.align 3
sig_buf:
  .space 72
irq_sepc_obs:
  .dword 0

.section .rodata, "a"
msg_result:
  .asciz "RESULT: "
msg_c:
  .asciz " c"
msg_eq:
  .asciz "="
msg_comma:
  .asciz ","
msg_irq:
  .asciz " irq_sepc="
msg_fail:
  .asciz " fail="
msg_pass:
  .asciz " PASS"
msg_bug:
  .asciz " BUG_REPRODUCED"
