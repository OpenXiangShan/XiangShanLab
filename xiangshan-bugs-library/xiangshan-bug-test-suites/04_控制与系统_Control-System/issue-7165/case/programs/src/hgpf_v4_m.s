/*
 * hgpf.S - mtval2 for an instruction guest-page fault on the first fetch after a guest satp (vsatp) write.
 * M-mode sets up:
 *   G-stage (hgatp Sv39x4, root GR): GPA 0x80000000-0xBFFFFFFF identity (1 GiB leaf, U=1). Everything else unmapped.
 *   VS-stage (vsatp Sv39, root VR):  VA 0x80000000 -> GPA 0x80000000 (1 GiB leaf).
 * The guest (VS-mode) then writes satp (= vsatp) with a new root at GPA 0x80_0000_0000, which has no G-stage
 * mapping, so the next instruction fetch takes an instruction guest-page fault on the implicit VS root-PTE access.
 * Expected (priv spec, H): mcause = 20, mtval2 = GPA >> 2 = 0x80_0000_0010 >> 2 = 0x20_0000_0004, mtinst = 0x3000.
 * -DVAR= 0: guest csrw satp, then plain instructions
 *        1: control - M-mode writes the bad vsatp before mret, the guest's first fetch faults
 *        2: guest csrw satp ; sfence.vma
 *        4: as 3, but the old VS table maps 0x80031000 to GPA 0x80_0000_1000 (no G-stage mapping)
 *        5: control for 4: jump to the end of page 0x80030000 without writing satp
 *        3: guest csrw satp as the last word of a page whose successor is not in the old VS table / ITLB
 * -DDELEG: delegate cause 20 to HS and report htval from the HS handler (cause | 0x300 otherwise)
 * tohost = (mtval2 << 1) | 1 if mcause == 20, else ((0x200 | mcause) << 1) | 1
 */
#ifndef VAR
#define VAR 0
#endif
#define TOHOST 0x80001000
#define GR  0x80010000      /* 16 KiB aligned Sv39x4 root */
#define VR  0x80020000
#define BADROOT 0x8000000000
#define VL1 0x80021000
#define VL0 0x80022000
  .section .text.init, "ax"
  .option norvc
  .option norelax
  .globl _start
_start:
  la t0, m_trap
  csrw mtvec, t0
  csrsi 0x744, 8                  /* mnstatus.NMIE */
  li t0, 1
  slli t0, t0, 42
  csrc mstatus, t0                /* mstatus.MDT */
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  li t0, (8 << 60) | (VR >> 12)
  csrw 0x280, t0                  /* vsatp = Sv39, root VR */
  li t0, (8 << 60) | (GR >> 12)
  csrw 0x680, t0                  /* hgatp = Sv39x4, VMID 0 */
  .word 0x62000073                /* hfence.gvma zero, zero */
  .word 0x22000073                /* hfence.vvma zero, zero */
#ifdef DELEG
  la t0, hs_trap
  csrw stvec, t0
  li t0, (1 << 20)
  csrs medeleg, t0                /* instruction guest-page fault -> HS */
#endif
#if VAR == 1
  li t0, (8 << 60) | (BADROOT >> 12)
  csrw 0x280, t0
  .word 0x22000073
#endif
  li t0, (3 << 11)
  csrc mstatus, t0
  li t0, (1 << 11)
  csrs mstatus, t0                /* MPP = S */
  li t0, 1
  slli t0, t0, 39
  csrs mstatus, t0                /* MPV = 1 */
  la t0, vs_main
  csrw mepc, t0
  mret

  .balign 64
vs_main:
#if VAR == 3 || VAR == 4
  li t0, (8 << 60) | (BADROOT >> 12)
  j edge
#elif VAR == 5
  j edge5
#elif VAR != 1
  li t0, (8 << 60) | (BADROOT >> 12)
  csrw satp, t0                   /* VS-mode: writes vsatp */
#if VAR == 2
  sfence.vma
#endif
#endif
  addi s1, s1, 1
  addi s1, s1, 1
  addi s1, s1, 1
  addi s1, s1, 1
  ecall                           /* not reached if the fault is taken */
  j vs_main

  .balign 64
m_trap:
  csrr t5, mcause
  li t6, 20
  bne t5, t6, other
  csrr t0, 0x34B                  /* mtval2 */
  slli t0, t0, 1
  ori t0, t0, 1
  j report
other:
  andi t0, t5, 0xff
  ori t0, t0, 0x200
  slli t0, t0, 1
  ori t0, t0, 1
report:
  li t1, TOHOST
  sd t0, 0(t1)
1:j 1b

  .balign 64
hs_trap:                          /* HS-mode, satp Bare: report htval the same way */
  csrr t5, scause
  li t6, 20
  bne t5, t6, hs_other
  csrr t0, 0x643                  /* htval */
  slli t0, t0, 1
  ori t0, t0, 1
  j hs_report
hs_other:
  andi t0, t5, 0xff
  ori t0, t0, 0x300
  slli t0, t0, 1
  ori t0, t0, 1
hs_report:
  li t1, TOHOST
  sd t0, 0(t1)
1:j 1b

  .org TOHOST - 0x80000000
tohost: .dword 0
fromhost: .dword 0

  .org GR - 0x80000000
  .dword 0, 0
  .dword ((0x80000000 >> 12) << 10) | 0xDF    /* V R W X U A D */
  .fill 2045, 8, 0

  .org VR - 0x80000000
  .dword 0, 0
  .dword ((VL1 >> 12) << 10) | 0x01
  .fill 509, 8, 0
  .org VL1 - 0x80000000
  .dword ((VL0 >> 12) << 10) | 0x01
  .fill 511, 8, 0
  .org VL0 - 0x80000000
  .set i, 0
  .rept 512
  .if i == 0x31
#if VAR == 3
  .dword 0                                    /* page 0x80031000 not mapped in the old VS table */
#else
  .dword (((0x8000001000) >> 12) << 10) | 0xCF  /* VA 0x80031000 -> GPA 0x80_0000_1000 (no G-stage mapping) */
#endif
  .else
  .dword (((0x80000000 + i * 0x1000) >> 12) << 10) | 0xCF
  .endif
  .set i, i + 1
  .endr

#if VAR != 5
  .org 0x30ffc
edge:
  csrw satp, t0                   /* last word of page 0x80030000; the next fetch is 0x80031000 */
#endif
#if VAR == 5
  .org 0x30ff8
edge5:
  nop                             /* control for VAR 4: same fault, no satp write before it */
  nop
#endif
  .org 0x31000
q1:
  addi s1, s1, 1
  addi s1, s1, 1
  ecall
