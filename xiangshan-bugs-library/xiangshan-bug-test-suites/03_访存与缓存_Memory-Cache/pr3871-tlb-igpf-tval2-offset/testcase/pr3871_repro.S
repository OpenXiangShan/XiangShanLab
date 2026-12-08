# #3871 TLB: iTLB fullva is always zero, so the gpaddr of an instruction
#          guest-page fault lost the page offset (and with it mtval2/htval).
#
# After #3822 the gpaddr generator picks the address whose low 12 bits become
# the GPA offset:
#
#   // buggy (469db570)
#   val crossPageVaddr = Mux(req_out(i).fullva(12) =/= vaddr(12), vaddr, req_out(i).fullva)
#   val gpaddr_offset  = Mux(isLeaf(d), get_off(crossPageVaddr), ...)
#   val gpaddr         = Cat(gvpn(d), gpaddr_offset)
#
# That logic was written for the *data* TLB, where `fullva` is the original
# un-aligned address of a load/store that was split at a page boundary.  The
# frontend never programs `fullva` (IFU.scala:776 pins it to 0 for the mmio
# iTLB path, and IPrefetch leaves it DontCare), so for an instruction fetch
# `fullva` reads as zero.  When the faulting fetch address has VA[12] = 0 the
# mux therefore selects `fullva` = 0 and the GPA offset becomes 0:
#
#   buggy: gpaddr = gvpn || 0                      (offset dropped)
#   fixed: gpaddr = gvpn || vaddr[11:0]            (e3e0af7d forces
#                                                   `isitlb || ...` -> vaddr)
#
# Test shape (vsatp=Sv39, hgatp=Sv39x4, helpers from mmu.inc), a single
# phase delivered to M-mode (medeleg = 0):
#   - vs_root[1] -> 2 MiB leaf VA 0x40000000 -> GPA 0x50000000 (V R X A);
#   - g_root[1] (GPA 0x40000000..0x7fffffff) is invalid, so the fetch of
#     VA 0x40000008 completes stage-1 and faults in stage-2 -> EX_IGPF (20);
#   - VA[12] of 0x40000008 is 0 and the page offset is 0x008, so the two
#     RTLs compute different gpaddrs:
#       mtval2 = gpaddr >> 2 = bug 0x0000000014000000 / fix 0x0000000014000002
#   - mepc = mtval = 0x40000008 and mcause = 20 in both versions.
#
# buggy RTL (469db570): mtval2 = 0x14000000 -> BUG pr3871
# fixed RTL (e3e0af7d): mtval2 = 0x14000002 -> PASS pr3871
#include "common.inc"
#include "mmu.inc"

.equ VA_T,  0x40000008          # fetch address: VA -> GPA 0x50000008

.section .text.init,"ax",@progbits
.globl _start
_start:
  li sp, 0x80100000
  la t0, trap_m
  csrw mtvec, t0

  # hgatp root = 0x80014000 (Sv39x4, 16 KiB aligned)
  # vsatp root = 0x80010000 (Sv39)
  li a0, 0x80014
  li a1, 0x80010
  call mmu_setup
  la a0, msg_begin
  call puts

  la a0, vs_entry1
  call mmu_enter_vs
  j halt

# VS code, fetched through the identity stage-2 1 GiB leaf.  The jump target
# is the IGPF fetch address.
.balign 64
vs_entry1:
  li t0, VA_T
  jr t0

# ---------------------------------------------------------------------------
# M-mode trap handler (medeleg = 0 from mmu_setup, so the IGPF lands here)
# ---------------------------------------------------------------------------
.balign 64
trap_m:
  csrr s4, mcause
  li t0, 20                   # instruction guest-page fault
  bne s4, t0, unexpected
  csrr s5, mepc
  csrr s6, mtval
  csrr s7, 0x34b              # mtval2
  li t0, VA_T
  bne s5, t0, unexpected      # mepc must be the faulting VA
  bne s6, t0, unexpected      # mtval must be the faulting VA

  la a0, msg_c
  call puts
  mv a0, s4
  call puthex
  la a0, msg_e
  call puts
  mv a0, s5
  call puthex
  la a0, msg_t
  call puts
  mv a0, s6
  call puthex
  la a0, msg_t2
  call puts
  mv a0, s7
  call puthex

  li t0, 0x14000002           # fixed: (GPA 0x50000008) >> 2
  beq s7, t0, pass
  li t0, 0x14000000           # buggy: offset dropped, (GPA 0x50000000) >> 2
  beq s7, t0, bug
  j unexpected

pass:
  la a0, msg_pass
  call puts
  j halt
bug:
  la a0, msg_bug
  call puts
  j halt
unexpected:
  la a0, msg_unexp
  call puts
  mv a0, s4
  call puthex
  csrr a0, mepc
  call puthex
  csrr a0, mtval
  call puthex
  csrr a0, 0x34b
  call puthex
  j halt

.section .rodata
msg_begin:  .asciz "BEGIN pr3871\n"
msg_c:      .asciz "mcause="
msg_e:      .asciz "mepc="
msg_t:      .asciz "mtval="
msg_t2:     .asciz "mtval2="
msg_unexp:  .asciz "UNEXPECTED\n"
msg_pass:   .asciz "PASS pr3871 iTLB gpaddr keeps the page offset for IGPF (mtval2=0x14000002)\n"
msg_bug:    .asciz "BUG pr3871 iTLB gpaddr used fullva=0, IGPF mtval2 lost the 0x8 page offset (0x14000000)\n"

.section .pt,"aw",@progbits
.balign 4096
vs_root:                        # 0x80010000  Sv39 stage-1 root (vsatp)
  PTZERO 1
  PTEW 0x80011, PTE_V           # [1] -> L1 table (IGPF VAs)
  PTEW 0x80012, PTE_V           # [2] -> L1 table (VS code)
  PTZERO (512 - 3)

.balign 4096
vs_l1_trig:                     # 0x80011000
  PTEW 0x50000, (PTE_V|PTE_R|PTE_X|PTE_A)  # [0] 2 MiB: VA 0x40000000 -> GPA 0x50000000
  PTZERO 511

.balign 4096
vs_l1_code:                     # 0x80012000
  PTEW 0x80013, PTE_V           # [0] -> L0 table
  PTZERO 511

.balign 4096
vs_l0_code:                     # 0x80013000  identity 0x80000000..0x801ff000
  .set k, 0
  .rept 512
    PTEW (0x80000 + k), (PTE_V|PTE_R|PTE_W|PTE_X|PTE_A|PTE_D)
    .set k, k + 1
  .endr

.balign 16384
g_root:                         # 0x80014000  Sv39x4 root (hgatp), 16 KiB
  PTZERO 1                      # [0] invalid
  PTZERO 1                      # [1] invalid: GPA 0x40000000..0x7fffffff unmapped
  PTEW 0x80000, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_U|PTE_A|PTE_D)  # [2] 1 GiB identity @0x80000000 (G leaf needs U)
  PTZERO (2048 - 3)
