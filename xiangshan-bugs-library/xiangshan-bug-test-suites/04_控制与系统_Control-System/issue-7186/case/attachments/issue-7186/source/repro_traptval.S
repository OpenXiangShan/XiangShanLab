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

  # Case 3 check (Positive Bug: XSTop HEAD writes 0xDEADBEEF00001000 to BOTH sepc & stval!)
  li   a1, 3
  ld   t1, 56(t0)
  bne  t1, t2, fail
  ld   t1, 64(t0)
  bne  t1, t2, fail

pass:
  li   t0, 1
  la   t1, tohost
  sd   t0, 0(t1)
1: j   1b

fail:
  slli t0, a1, 1
  ori  t0, t0, 1
  la   t1, tohost
  sd   t0, 0(t1)
2: j   2b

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

.section .sig, "aw"
.align 3
sig_buf:
  .space 72
irq_sepc_obs:
  .dword 0
