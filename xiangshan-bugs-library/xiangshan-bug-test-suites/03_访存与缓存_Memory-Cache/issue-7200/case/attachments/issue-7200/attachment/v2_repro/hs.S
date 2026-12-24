/* HS entry + one load leaf + the two SFENCE.VMA forms used by CASE-004.
 * .option norvc: the faulting ld is one 4-byte instruction.
 * sfence_vma_asid: sfence.vma x0, a0 (all VA, ASID in a0). rs2 is NOT x0.
 * sfence_vma_allx: sfence.vma x0, x0. Reset / publish / diagnostic only.
 */
.section .text.case004hs, "ax", @progbits
.option norvc
.option norelax

.balign 4
.globl hs_enter
.type hs_enter, @function
hs_enter:
  addi sp, sp, -112
  sd ra, 0(sp)
  sd s0, 8(sp)
  sd s1, 16(sp)
  sd s2, 24(sp)
  sd s3, 32(sp)
  sd s4, 40(sp)
  sd s5, 48(sp)
  sd s6, 56(sp)
  sd s7, 64(sp)
  sd s8, 72(sp)
  sd s9, 80(sp)
  sd s10, 88(sp)
  sd s11, 96(sp)
  csrr t0, mstatus
  sd t0, 104(sp)

  csrw mepc, a0
  csrr t0, mstatus
  li t1, 3
  slli t1, t1, 11
  li t2, 1
  slli t2, t2, 39
  or t1, t1, t2
  li t2, 1
  slli t2, t2, 17
  or t1, t1, t2
  li t2, 1
  slli t2, t2, 7
  or t1, t1, t2
  li t2, 1
  slli t2, t2, 5
  or t1, t1, t2
  li t2, 1
  slli t2, t2, 3
  or t1, t1, t2
  not t1, t1
  and t0, t0, t1
  li t1, 1
  slli t1, t1, 11          /* MPP=S, MPV stays 0 */
  or t0, t0, t1
  csrw mstatus, t0
  csrw mie, zero
  mv a0, a1
  mv a1, a2
  li a7, 0
  mret
.size hs_enter, .-hs_enter

.balign 4
.globl hs_ld_leaf
.type hs_ld_leaf, @function
hs_ld_leaf:
  ld a0, 0(a0)
  li a7, 0x4755455354434b31
  ecall
  j .
.size hs_ld_leaf, .-hs_ld_leaf

.balign 4
.globl sfence_vma_asid
.type sfence_vma_asid, @function
sfence_vma_asid:
  .word 0x12A00073          /* expect: sfence.vma x0, a0 */
  ret
.size sfence_vma_asid, .-sfence_vma_asid

.balign 4
.globl sfence_vma_allx
.type sfence_vma_allx, @function
sfence_vma_allx:
  .word 0x12000073          /* expect: sfence.vma x0, x0 */
  ret
.size sfence_vma_allx, .-sfence_vma_allx
