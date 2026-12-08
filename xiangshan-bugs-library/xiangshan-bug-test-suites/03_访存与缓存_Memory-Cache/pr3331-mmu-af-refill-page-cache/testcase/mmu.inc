# MMU / RVH test helpers for the 2024-0618-kmh-v2 emulator.
#
# Conventions
#   - Page tables are defined statically in each test's .data section with
#     the PTEW/PTEW0 macros, 4 KiB or 16 KiB aligned.
#   - mmu_setup(a0 = hgatp.PPN, a1 = vsatp.PPN) programs PMP (open),
#     medeleg/mideleg = 0 (all traps to M), satp = Bare, hgatp = Sv39x4,
#     vsatp = Sv39.
#   - mmu_enter_vs(a0 = VS entry VA) goes M -> HS -> VS (hstatus.SPV=1).
#     Clobbers t0, a0, s0.  The trap handler must stay in M mode.
#
# PTE flag bits (RISC-V Sv39/Sv39x4)
.equ PTE_V, 1
.equ PTE_R, 2
.equ PTE_W, 4
.equ PTE_X, 8
.equ PTE_U, 16
.equ PTE_G, 32
.equ PTE_A, 64
.equ PTE_D, 128

# A leaf/non-leaf PTE for physical page number \ppn.
# \flags = PTF_* bits, \extra = any bits to OR in (e.g. PBMT=3 << 61).
.macro PTEW ppn, flags, extra=0
  .quad ((\ppn << 10) | \flags | \extra)
.endm
.macro PTEW0
  .quad 0
.endm

# Fill \n zero entries.
.macro PTZERO n
  .rept \n
  .quad 0
  .endr
.endm

.text
.globl mmu_setup
mmu_setup:                  # a0 = hgatp PPN, a1 = vsatp PPN
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero
  csrw satp, zero
  # a0/a1 == 0 means Bare; otherwise Sv39x4/Sv39 with that root PPN.
  li t1, 8
  slli t1, t1, 60           # MODE = Sv39x4
  or t0, a0, t1
  bnez a0, 1f
  li t0, 0                  # hgatp = Bare
1:
  csrw 0x680, t0            # hgatp
  li t1, 8
  slli t1, t1, 60           # MODE = Sv39
  or t0, a1, t1
  bnez a1, 2f
  li t0, 0                  # vsatp = Bare
2:
  csrw 0x280, t0            # vsatp
  sfence.vma zero, zero
  .word 0x62000073          # hfence.gvma zero, zero (H is not in -march)
  ret

.globl mmu_enter_vs
mmu_enter_vs:               # a0 = VS entry VA
  mv s0, a0
  li t0, (1 << 11)          # mstatus.MPP = S
  csrw mstatus, t0
  la t0, .Lmmu_hs_entry
  csrw mepc, t0
  mret
.Lmmu_hs_entry:
  li t0, (1 << 8)           # sstatus.SPP = S
  csrw sstatus, t0
  li t0, (1 << 7)           # hstatus.SPV = 1
  csrw hstatus, t0
  csrw sepc, s0
  sret
