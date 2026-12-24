# Minimal bare-metal self-check program for issue 5695:
#   XiangShan kmhv2 raises loadAddrMisaligned / storeAddrMisaligned when a
#   misaligned load/store targets a non-idempotent (MMIO / uncacheable) PMA
#   region instead of the RISC-V spec-recommended loadAccessFault /
#   storeAccessFault (Privileged Architecture v20260120 section 3.6.7
#   "Idempotency PMAs" NOTE).
#
# In DefaultConfig, PMA entry range [0x20000000, 0x30010000) has r=w=1 and
# c=0 (non-idempotent), so physical address 0x20000001 is an uncacheable
# MMIO-region address that is misaligned for 4-byte lw/sw.
#
# The program installs a machine-mode trap handler (mtvec direct) that records
# mcause/mtval, advances mepc by 4 and returns, then performs:
#   1) lw from 0x20000001 (misaligned load to non-idempotent region)
#   2) sw to   0x20000001 (misaligned store to non-idempotent region)
# and prints a UART RESULT line with both mcause values and derived flags:
#   LOAD_AM=1  iff mcause(load)  == 4 (loadAddrMisaligned)
#   LOAD_AF=1  iff mcause(load)  == 5 (loadAccessFault)
#   STORE_AM=1 iff mcause(store) == 6 (storeAddrMisaligned)
#   STORE_AF=1 iff mcause(store) == 7 (storeAccessFault)
# STATUS=REPRODUCED when both mcause are AddrMisaligned (4 and 6), matching
# the reported XiangShan behavior; STATUS=NO_BUG when both are AccessFault.
# The program terminates through the platform good-trap instruction
# (li a0, 0; .word 0x0005006b).

.option norvc
.option norelax

.section .text.init
.globl _start
_start:
    la    t0, mtrap
    csrw  mtvec, t0
    csrw  mie, zero
    csrw  satp, zero
    li    sp, 0x80010000          # stack pointer in RAM for helper saves

    li    s10, -1                 # last mcause (-1 = no trap)
    li    s9, 0                   # last mtval
    li    s11, 0                  # trap count
    li    s3, 0x20000001          # misaligned address in non-idempotent PMA range

    # Test 1: misaligned load word from uncacheable/MMIO region.
    li    s10, -1
    lw    t0, 0(s3)
    mv    s0, s10                 # load mcause
    mv    s4, s9                  # load mtval
    mv    a6, s11                 # trap count after load test

    # Test 2: misaligned store word to uncacheable/MMIO region.
    li    t0, 0x5a5a5a5a
    li    s10, -1
    sw    t0, 0(s3)
    mv    s1, s10                 # store mcause
    mv    s5, s9                  # store mtval
    mv    a7, s11                 # total trap count

    # Derived flags.
    li    s6, 0                   # LOAD_AM
    li    s7, 0                   # LOAD_AF
    li    s8, 0                   # STORE_AM
    li    s2, 0                   # STORE_AF
    li    t3, 4
    bne   s0, t3, 1f
    li    s6, 1
1:  li    t3, 5
    bne   s0, t3, 2f
    li    s7, 1
2:  li    t3, 6
    bne   s1, t3, 3f
    li    s8, 1
3:  li    t3, 7
    bne   s1, t3, 4f
    li    s2, 1
4:
    # Encode STATUS: 0 = REPRODUCED, 1 = NO_BUG, 2 = OTHER.
    li    s3, 2
    beqz  s6, 5f
    beqz  s8, 5f
    li    s3, 0
    j     6f
5:  beqz  s7, 6f
    beqz  s2, 6f
    li    s3, 1
6:
    li    a0, 0
    la    a0, msg_prefix
    call  puts
    mv    a0, s0
    call  puthex64
    li    a0, 0x20
    call  putc
    la    a0, msg_store
    call  puts
    mv    a0, s1
    call  puthex64
    li    a0, 0x20
    call  putc
    la    a0, msg_mtval
    call  puts
    mv    a0, s4
    call  puthex64
    li    a0, 0x20
    call  putc
    mv    a0, s5
    call  puthex64
    li    a0, 0x20
    call  putc
    la    a0, msg_traps
    call  puts
    mv    a0, a7
    call  puthex64
    li    a0, 0x20
    call  putc
    la    a0, msg_flags
    call  puts
    mv    a0, s6
    call  puthex64
    li    a0, 0x20
    call  putc
    mv    a0, s7
    call  puthex64
    li    a0, 0x20
    call  putc
    mv    a0, s8
    call  puthex64
    li    a0, 0x20
    call  putc
    mv    a0, s2
    call  puthex64
    li    a0, 0x20
    call  putc
    la    a0, msg_status
    call  puts
    mv    a0, s3
    call  puthex64
    li    a0, 0x0a
    call  putc

    # Platform good trap: a0 == 0, custom trap instruction 0x0005006b.
    li    a0, 0
    .word 0x0005006b
1:  j     1b

# Machine trap handler: record mcause/mtval, skip the 4-byte faulting insn.
.align 2
mtrap:
    csrr  t6, mcause
    mv    s10, t6
    csrr  t5, mtval
    mv    s9, t5
    addi  s11, s11, 1
    csrr  t6, mepc
    addi  t6, t6, 4
    csrw  mepc, t6
    mret

# UART helpers: UART TX at 0x40600004.
putc:
    li    t0, 0x40600004
    sb    a0, 0(t0)
    ret

puts:
    addi  sp, sp, -16
    sd    ra, 0(sp)
    mv    t1, a0
1:  lbu   a0, 0(t1)
    beqz  a0, 2f
    call  putc
    addi  t1, t1, 1
    j     1b
2:  ld    ra, 0(sp)
    addi  sp, sp, 16
    ret

puthex64:
    addi  sp, sp, -16
    sd    ra, 0(sp)
    mv    t1, a0
    li    t2, 60
1:  srl   a0, t1, t2
    andi  a0, a0, 0xf
    li    t3, 10
    blt   a0, t3, 2f
    addi  a0, a0, ('a' - 10)
    j     3f
2:  addi  a0, a0, '0'
3:  call  putc
    addi  t2, t2, -4
    bgez  t2, 1b
    ld    ra, 0(sp)
    addi  sp, sp, 16
    ret

.section .rodata
msg_prefix: .asciz "RESULT: LOADCAUSE="
msg_store:  .asciz "STORECAUSE="
msg_mtval:  .asciz "MTVAL="
msg_traps:  .asciz "TRAPS="
msg_flags:  .asciz "FLAGS="
msg_status: .asciz "STATUS="
