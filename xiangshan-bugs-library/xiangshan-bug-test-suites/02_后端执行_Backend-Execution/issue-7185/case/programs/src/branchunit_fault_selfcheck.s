# Minimal bare-metal reproducer for BranchUnit backend fault / redirect suppression
# (adapted from issue gist repro_branchunit.S: self-check accumulates a 5-bit
#  failure mask in s2 and terminates via a0=s2 + XiangShan TRAP instruction
#  .word 0x0005006b instead of tohost).
# across Sv39x4 and Sv48x4 (VS-mode vsatp=Bare, hgatp=Sv39x4/Sv48x4):
#   Case 1 (Positive Bug, Sv39x4 cold BPU):  beq x0, x0, -2048 at GPA 0x0400 -> target 0xFFFFFFFFFFFFFC00
#   Case 2 (Positive Bug, Sv39x4 warm BPU):  beq x0, x0, -2048 at GPA 0x0400 -> target 0xFFFFFFFFFFFFFC00 (BPU hit)
#   Case 3 (Positive Bug, Sv48x4 taken blt): blt t0, x0, -16   at GPA 0x0004 -> target 0xFFFFFFFFFFFFFFF4
#   Case 4 (Neg Control 1, Sv39x4 JumpUnit): jal x0, -2048     at GPA 0x0400 -> target 0xFFFFFFFFFFFFFC00
#   Case 5 (Neg Control 2, Sv39x4 not-taken): bne x0, x0, -2048; ecall at GPA 0x0400 -> EX_VSCALL at 0x0404

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
  # 1. Clear mstatus.MDT (bit 42) and MPRV/SUM/MXR; open all-memory RWX PMP
  li   t0, (1 << 42) | 0xE0000
  csrc mstatus, t0
  la   t0, m_skip_trap
  csrw mtvec, t0
  # Enable Smrnmi mnstatus.NMIE (CSR 0x744 bit 3) if implemented; skipped via m_skip_trap on Spike
  csrwi 0x744, 8
  li   t0, -1
  csrw pmpaddr7, t0
  li   t0, (0x1f << 56)
  csrw pmpcfg0, t0

  # 2. Build G-stage page tables in DRAM:
  #    - Sv39x4 root (16 KiB aligned) @ 0x80010000:
  #        root[0] -> L1 @ 0x80014000 -> L0 @ 0x80015000: L0[0] maps GPA 0x0000..0x0FFF -> HPA 0x80020000 (RWX+U+AD)
  #        root[2] -> 1 GiB leaf mapping GPA 0x80000000..0xBFFFFFFF -> HPA 0x80000000 (RWX+U+AD)
  #    - Sv48x4 root (16 KiB aligned) @ 0x80018000:
  #        root48[0] -> L2 @ 0x8001C000: L2[0] -> L1 @ 0x80014000, L2[2] -> 1 GiB leaf 0x80000000
  li   t0, 0x80010000
  li   t1, ((0x80014000 >> 12) << 10) | 0x01
  sd   t1, 0(t0)
  li   t1, ((0x80000000 >> 12) << 10) | 0xDF
  sd   t1, 16(t0)

  li   t0, 0x80014000
  li   t1, ((0x80015000 >> 12) << 10) | 0x01
  sd   t1, 0(t0)

  li   t0, 0x80015000
  li   t1, ((0x80020000 >> 12) << 10) | 0xDF
  sd   t1, 0(t0)

  li   t0, 0x80018000
  li   t1, ((0x8001C000 >> 12) << 10) | 0x01
  sd   t1, 0(t0)

  li   t0, 0x8001C000
  li   t1, ((0x80014000 >> 12) << 10) | 0x01
  sd   t1, 0(t0)
  li   t1, ((0x80000000 >> 12) << 10) | 0xDF
  sd   t1, 16(t0)

  # 3. Delegate EX_IGPF (bit 20) and EX_VSCALL (bit 10) from M-mode to HS-mode
  li   t0, (1 << 20) | (1 << 10)
  csrw medeleg, t0
  csrw 0x602, zero           # hedeleg = 0
  csrw satp, zero
  csrw 0x280, zero           # vsatp = 0

  # Enter HS-mode at hs_main
  li   t0, (3 << 11)
  csrc mstatus, t0
  li   t0, (1 << 11)
  csrs mstatus, t0
  la   t0, hs_main
  csrw mepc, t0
  mret

.align 2
m_skip_trap:
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret

.align 2
hs_main:
  la   s0, sig_buf
  la   t0, hs_trap
  csrw stvec, t0

  # Configure hgatp (0x680) = Sv39x4 (MODE=8) with root @ 0x80010000 (PPN=0x80010)
  li   t0, (8 << 60) | 0x80010
  csrw 0x680, t0
  .word 0x62000073           # hfence.gvma x0, x0

  # -------------------------------------------------------------------------
  # Case 1 (Sv39x4, cold BPU) & Case 2 (Sv39x4, warm BPU hit):
  #   Copy `beq x0, x0, -2048` into HPA 0x80020400 (GPA 0x0400 -> target 0xFFFFFFFFFFFFFC00)
  # -------------------------------------------------------------------------
  li   t1, 0x80020400
  lw   t2, tpl_beq_m2048
  sw   t2, 0(t1)
  fence.i

  la   s1, after_case1
  li   a0, 0x400
  j    enter_vs
after_case1:

  la   s1, after_case2
  li   a0, 0x400
  j    enter_vs
after_case2:

  # -------------------------------------------------------------------------
  # Case 3 (Sv48x4, taken blt):
  #   Switch hgatp = Sv48x4 (MODE=9) with root @ 0x80018000 (PPN=0x80018)
  #   Place `blt t0, x0, -16` (rs1=x5, rs2=x0, imm=-16 => encoding 0xfe02c8e3) at GPA 0x0004
  # -------------------------------------------------------------------------
  li   t0, (9 << 60) | 0x80018
  csrw 0x680, t0             # hgatp = Sv48x4
  .word 0x62000073           # hfence.gvma x0, x0

  li   t1, 0x80020004
  li   t2, 0xfe02c8e3        # blt t0, x0, -16 (target = 0x0004 - 16 = 0xFFFFFFFFFFFFFFF4)
  sw   t2, 0(t1)
  fence.i

  la   s1, after_case3
  li   a0, 0x004
  j    enter_vs
after_case3:

  # Switch back to Sv39x4 for Negative Controls 1 & 2
  li   t0, (8 << 60) | 0x80010
  csrw 0x680, t0             # hgatp = Sv39x4
  .word 0x62000073           # hfence.gvma x0, x0

  # -------------------------------------------------------------------------
  # Case 4 (Negative Control 1: JumpUnit `jal x0, -2048` at GPA 0x0400)
  # -------------------------------------------------------------------------
  li   t1, 0x80020400
  lw   t2, tpl_jal_m2048
  sw   t2, 0(t1)
  fence.i

  la   s1, after_case4
  li   a0, 0x400
  j    enter_vs
after_case4:

  # -------------------------------------------------------------------------
  # Case 5 (Negative Control 2: Not-taken `bne x0, x0, -2048; ecall` at GPA 0x0400)
  # -------------------------------------------------------------------------
  li   t1, 0x80020400
  lw   t2, tpl_bne_m2048
  sw   t2, 0(t1)
  lw   t2, tpl_ecall
  sw   t2, 4(t1)
  fence.i

  la   s1, after_case5
  li   a0, 0x400
  j    enter_vs
after_case5:

  # -------------------------------------------------------------------------
  # Self-check all 5 recorded (scause, sepc, stval, htval) tuples against ISA spec
  # -------------------------------------------------------------------------
  la   t0, sig_buf
  li   s2, 0                  # bitmask of failed checks: bit 0..4 = case 1..5

  # Check Case 1 (Sv39x4 cold BEQ -2048 @ 0x400)
  li   t2, 0xFFFFFFFFFFFFFC00
  li   t3, 0x3FFFFFFFFFFFFF00
  ld   t1, 8(t0)
  beq  t1, t2, 1f
  ori  s2, s2, 1
1:
  ld   t1, 16(t0)
  beq  t1, t2, 2f
  ori  s2, s2, 1
2:
  ld   t1, 24(t0)
  beq  t1, t3, 3f
  ori  s2, s2, 1
3:

  # Check Case 2 (Sv39x4 warm BEQ -2048 @ 0x400)
  ld   t1, 40(t0)
  beq  t1, t2, 4f
  ori  s2, s2, 2
4:
  ld   t1, 48(t0)
  beq  t1, t2, 5f
  ori  s2, s2, 2
5:
  ld   t1, 56(t0)
  beq  t1, t3, 6f
  ori  s2, s2, 2
6:

  # Check Case 3 (Sv48x4 BLT -16 @ 0x0004)
  li   t2, 0xFFFFFFFFFFFFFFF4
  li   t3, 0x3FFFFFFFFFFFFFFD
  ld   t1, 72(t0)
  beq  t1, t2, 7f
  ori  s2, s2, 4
7:
  ld   t1, 80(t0)
  beq  t1, t2, 8f
  ori  s2, s2, 4
8:
  ld   t1, 88(t0)
  beq  t1, t3, 9f
  ori  s2, s2, 4
9:

  # Check Case 4 (NegCtrl 1: JAL -2048 @ 0x400)
  li   t2, 0xFFFFFFFFFFFFFC00
  li   t3, 0x3FFFFFFFFFFFFF00
  ld   t1, 104(t0)
  beq  t1, t2, 10f
  ori  s2, s2, 8
10:
  ld   t1, 112(t0)
  beq  t1, t2, 11f
  ori  s2, s2, 8
11:
  ld   t1, 120(t0)
  beq  t1, t3, 12f
  ori  s2, s2, 8
12:

  # Check Case 5 (NegCtrl 2: BNE not-taken -> ECALL @ 0x404)
  li   t2, 10
  ld   t1, 128(t0)
  beq  t1, t2, 13f
  ori  s2, s2, 16
13:
  li   t2, 0x404
  ld   t1, 136(t0)
  beq  t1, t2, 14f
  ori  s2, s2, 16
14:

pass_or_fail:
  beqz s2, pass_code
  addi a0, s2, 8            # map nonzero failure mask to difftest BADTRAP range (>= 8)
  .word 0x0005006b          # XiangShan decode TRAP: diff code = a0
  j    15f
pass_code:
  li   a0, 0                # 0 -> difftest GOODTRAP
  .word 0x0005006b          # XiangShan decode TRAP: diff code = a0
15: j  15b

# Helper: enter VS-mode (hstatus.SPV=1, sstatus.SPP=1) at GPA = a0 with t0 = -5
enter_vs:
  li   t0, (1 << 7)          # hstatus.SPV = 1 (CSR 0x600)
  csrs 0x600, t0
  li   t0, (1 << 8)          # sstatus.SPP = 1 (VS-mode)
  csrs sstatus, t0
  csrw sepc, a0
  li   t0, -5                # negative operand for Case 3 `blt t0, x0, -16`
  sret

.align 2
hs_trap:
  # Record (scause, sepc, stval, htval) into signature buffer [s0..s0+24]
  csrr t1, scause
  sd   t1, 0(s0)
  csrr t1, sepc
  sd   t1, 8(s0)
  csrr t1, stval
  sd   t1, 16(s0)
  csrr t1, 0x643             # htval
  sd   t1, 24(s0)
  addi s0, s0, 32

  # Return to HS-mode continuation in s1 (clear hstatus.SPV)
  li   t1, (1 << 7)
  csrc 0x600, t1             # hstatus.SPV = 0
  li   t1, (1 << 8)
  csrs sstatus, t1
  csrw sepc, s1
  sret

.align 2
tpl_beq_m2048:
  beq  x0, x0, tpl_beq_m2048 - 2048
tpl_jal_m2048:
  jal  x0, tpl_jal_m2048 - 2048
tpl_bne_m2048:
  bne  x0, x0, tpl_bne_m2048 - 2048
tpl_ecall:
  ecall

.section .sig, "aw"
.align 3
sig_buf:
  .space 160
