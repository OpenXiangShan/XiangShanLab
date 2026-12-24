.section .text.guest, "ax", @progbits
.align 2
.globl platform_guest_enter
.type platform_guest_enter, @function

/* The caller's M-mode callee-saved state and mstatus live below this frame. */
platform_guest_enter:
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

  csrw mepc, a1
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
  slli t2, t2, 3
  or t1, t1, t2
  li t2, 1
  slli t2, t2, 7
  or t1, t1, t2
  not t1, t1
  and t0, t0, t1

  li t1, 1
  slli t1, t1, 39
  or t0, t0, t1
  beqz a0, 1f
  li t1, 1
  slli t1, t1, 11
  or t0, t0, t1
1:
  csrw mstatus, t0
  csrw mie, zero
  mv a0, a2
  mv a1, a3
  mv a7, zero
  mret
.size platform_guest_enter, .-platform_guest_enter

.align 2
.globl platform_guest_resume
.type platform_guest_resume, @function
platform_guest_resume:
  ld t0, 104(sp)
  csrw mstatus, t0
  ld ra, 0(sp)
  ld s0, 8(sp)
  ld s1, 16(sp)
  ld s2, 24(sp)
  ld s3, 32(sp)
  ld s4, 40(sp)
  ld s5, 48(sp)
  ld s6, 56(sp)
  ld s7, 64(sp)
  ld s8, 72(sp)
  ld s9, 80(sp)
  ld s10, 88(sp)
  ld s11, 96(sp)
  addi sp, sp, 112
  ret
.size platform_guest_resume, .-platform_guest_resume
