#include "common.inc"
#include "mmu.inc"

# VA_A: region (VPN2=2,VPN1=1) last 32KB group; its L0 table sits at
#       GPA 0x40010000, which the G-stage leaves unmapped -> guest-page fault.
#       The L2TLB auto-prefetches get_next_line(VA_A) = region (2,2) group 0,
#       which is region B (mapped): that enqueue captures region B's stage1.
# VA_V: a page in region B (VPN2=2,VPN1=2), translated only after the trap.
.equ VA_B2, 0x80410000
.equ VA_A,  0x803F8000
.equ VA_V,  0x80420000

.section .text.init,"ax",@progbits
.globl _start
_start:
  la t0, trap_m
  csrw mtvec, t0
  li a0, (0x80018000 >> 12)
  li a1, (0x80010000 >> 12)
  call mmu_setup
  la a0, vs_ep1
  call mmu_enter_vs
  j halt

.balign 64
vs_ep1:
  li t0, VA_B2
b2_ld:
  ld s0, 0(t0)          # older load in region B: keeps a live DTLB request
  li t0, VA_A
a_ld:
  ld t1, 0(t0)          # gpf via LLPTW; prefetch of region B overwrites llptw_stage1
ecall1:
  ecall

.balign 64
vs_ep2:
  li t0, VA_V
v_ld:
  ld t3, 0(t0)          # victim: must read MAGIC in both versions
  mv s3, t3
ecall2:
  ecall

.balign 64
trap_m:
  csrr s4, mcause
  csrr s5, mepc
  csrr s11, mtval
  la t0, b2_ld
  beq s5, t0, b2_fault
  la t0, a_ld
  beq s5, t0, goto_ep2
  la t0, v_ld
  beq s5, t0, victim_fault
  la t0, ecall2
  beq s5, t0, victim_ok
  la a0, msg_unexp
  call puts
  mv a0, s5
  call puthex
  la a0, msg_cause
  call puts
  mv a0, s4
  call puthex
  la a0, msg_nl
  call puts
  j halt

goto_ep2:
  la a0, vs_ep2
  call mmu_enter_vs
  j halt

b2_fault:
  la a0, msg_b2
  call puts
  mv a0, s4
  call puthex
  la a0, msg_epc
  call puts
  mv a0, s5
  call puthex
  la a0, msg_tval
  call puts
  mv a0, s11
  call puthex
  la a0, msg_nl
  call puts
  j halt

victim_fault:
  la a0, msg_fail
  call puts
  mv a0, s4
  call puthex
  la a0, msg_epc
  call puts
  mv a0, s5
  call puthex
  la a0, msg_tval
  call puts
  mv a0, s11
  call puthex
  la a0, msg_nl
  call puts
  j halt

victim_ok:
  la a0, msg_pass
  call puts
  mv a0, s3
  call puthex
  la a0, msg_nl
  call puts
  j halt

.section .rodata
msg_b2:    .asciz "FAIL pr3343 spurious fault on region-B load, mcause="
msg_fail:  .asciz "FAIL pr3343 victim load in region B faulted, mcause="
msg_pass:  .asciz "PASS pr3343 victim load in region B ok, val="
msg_unexp: .asciz "UNEXPECTED mepc="
msg_cause: .asciz " mcause="
msg_epc:   .asciz " mepc="
msg_tval:  .asciz " mtval="
msg_nl:    .asciz "\n"

.section .pt,"aw",@progbits
.balign 4096
vs_root:                     # 0x80010000
  PTZERO 2
  PTEW 0x80011, PTE_V        # [2] -> vs_l1
  PTZERO (512 - 3)

.balign 4096
vs_l1:                       # 0x80011000
  PTEW 0x80013, PTE_V        # [0] -> code L0 (identity)
  PTEW 0x40010, PTE_V        # [1] -> region A L0 at GPA 0x40010000 (G-unmapped)
  PTEW 0x8001C, PTE_V        # [2] -> region B L0
  PTZERO (512 - 3)

.balign 4096
pad1:                        # 0x80012000
  PTZERO 512

.balign 4096
vs_l0_code:                  # 0x80013000
  .set k, 0
  .rept 512
    PTEW (0x80000 + k), (PTE_V|PTE_R|PTE_W|PTE_X|PTE_A|PTE_D)
    .set k, k + 1
  .endr

.balign 4096
pad2:                        # 0x80014000
  PTZERO 512

.balign 16384
g_root:                      # 0x80018000  Sv39x4: [1] invalid on purpose
  PTZERO 2
  PTEW 0x80000, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_A|PTE_D)   # [2] 1G identity
  PTZERO (2048 - 3)

.balign 4096
vs_l0_B:                     # 0x8001C000
  .rept 512
    PTEW 0x8001D, (PTE_V|PTE_R|PTE_W|PTE_X|PTE_A|PTE_D)
  .endr

.balign 4096
magic_page:                  # 0x8001D000
  .quad 0xA5A5DEADBEEF1234
