# An atomic instruction (AMO) that takes a hardware error exception still writes its result.
# The error is made with XiangShan's own L1 D-cache error injection (control unit at 0x38022000).
# The word at data+8 holds 100. Bit 10 of another word of the same line (data+40) is toggled on the way to the L2 cache.
# amoadd.d adds 1 to the word and takes cause 19. The line then leaves the caches, and a plain load reads the word.
# a0 at the end: 0 = the word is still 100, or the last load trapped, or (-DCONTROL) the AMO did not trap and the word is 101
#                1 = the AMO took cause 19, and the plain load returns 101 without a trap
#                2 = anything else (the simulator prints ABORT)
# -DCONTROL: the same program, nothing injected.   -DLOAD: a plain load in place of the AMO   -DUSER: the AMO is executed in U mode
# -DTHREE: three AMOs in a row (each one traps), and the word is then compared with 103
# -DCAS: an amocas.d in place of the amoadd.d   -DSC: an lr.d and an sc.d in place of it; the cause is the one of the sc.d
.equ CTRL,   0x38022000                 # L1D error injection: control, then delay, then 8 bank masks
.section .text.init,"ax",@progbits
.globl _start
.option norvc
.option norelax
_start:
    csrsi 0x744, 8                      # mnstatus.NMIE
    li    t0, 1 << 42                   # mstatus.MDT is 1 after reset
    csrc  mstatus, t0
    la    t0, handler
    csrw  mtvec, t0
    li    t0, -1
    csrw  pmpaddr0, t0
    li    t0, 0x1f
    csrw  pmpcfg0, t0                   # all memory open
    la    s5, data
    li    t0, 100
    sd    t0, 8(s5)
    fence

    # Push the line out of the L1 D-cache with one toggled bit (bank 5, bit 10).
    li    s7, CTRL
    li    t0, 1 << 10
    sd    t0, 0x10 + 5*8(s7)
#ifdef CONTROL
    li    s8, 0
#else
    li    s8, (1 << (4 + 5)) | 8 | 1    # bank 5, data array, once, enable
#endif
    andi  s9, s5, -64
    li    s10, 4096
    li    s11, 20
1:  fence
    sd    s8, 0(s7)
    fence iorw, iorw
    ld    t0, 0(s7)
    add   s9, s9, s10                   # a line of the same set
    ld    t0, 8(s9)
    fence
    li    t1, 200
2:  addi  t1, t1, -1
    bnez  t1, 2b
    addi  s11, s11, -1
    bnez  s11, 1b
    la    t0, other
    ld    t0, 5*8(t0)                   # takes an injection that is still waiting

    # The AMO on this line.
    li    a4, 0
    addi  s6, s5, 8
    li    t2, 1
#ifdef USER
    li    t0, 0x1800
    csrc  mstatus, t0
    la    t0, 5f
    csrw  mepc, t0
    mret
5:
#endif
#ifdef LOAD
    ld    a1, 0(s6)
#elif defined(CAS)
    li    a1, 100
    li    t2, 101
    .insn r 0x2f, 3, 0x14, a1, s6, t2   # amocas.d a1, t2, (s6): 100 becomes 101
#elif defined(SC)
    li    a1, 7                         # stays 7 if the sc.d traps
    li    t2, 101
    li    t5, 0
    la    t0, 6f
    csrw  mtvec, t0
    lr.d  t1, (s6)                      # takes the error too, and continues at 6
.balign 4
6:  bnez  t5, 7f
    li    t5, 1
    sc.d  a1, t2, (s6)
7:  la    t0, handler
    csrw  mtvec, t0
    li    t0, 7
    bne   a1, t0, 8f
    csrr  a4, mcause
8:
#else
    amoadd.d a1, t2, (s6)
#ifdef THREE
    amoadd.d a1, t2, (s6)
    amoadd.d a1, t2, (s6)
#endif
#endif
#ifdef USER
    ecall
#endif
    mv    a2, a4                        # its cause, 0 = no trap

    # The line leaves all caches: loads of other lines of the same set, 1 MiB apart.
    li    a4, 0
    andi  s9, s5, -64
    li    s10, 0x100000
    li    s11, 64
1:  add   s9, s9, s10
    ld    t0, 8(s9)
    addi  s11, s11, -1
    bnez  s11, 1b
    fence
    li    a4, 0
    li    a3, 0
    ld    a3, 0(s6)
    mv    a5, a4                        # its cause, 0 = no trap

    li    t0, 100
#ifdef THREE
    li    t1, 103
#else
    li    t1, 101
#endif
#ifdef CONTROL
    li    a0, 2
    bnez  a2, end
    bne   a3, t1, end
    li    a0, 0
    j     end
#endif
    li    a0, 2
    li    t2, 19
    bne   a2, t2, end                   # the AMO did not take the hardware error
    li    a0, 0
    bnez  a5, end                       # the plain load trapped
    beq   a3, t0, end                   # the word did not change
    li    a0, 2
    bne   a3, t1, end
    li    a0, 1
end:
#ifdef TOHOST
    slli  t0, a0, 1
    ori   t0, t0, 1
    la    t1, tohost
    sd    t0, 0(t1)
#else
    .word 0x0005006b                    # end of simulation, a0 = 0: good trap
#endif
3:  j     3b

.balign 4
handler:                                # a4 = the first cause since it was cleared; continue after the instruction, in M mode
    csrw  mscratch, t0
    bnez  a4, 1f
    csrr  a4, mcause
1:  li    t0, 0x1800
    csrs  mstatus, t0
    csrr  t0, mepc
    addi  t0, t0, 4
    csrw  mepc, t0
    csrr  t0, mscratch
    mret

.section .tohost,"aw",@progbits
.balign 64
.globl tohost
tohost: .dword 0
.balign 64
.globl fromhost
fromhost: .dword 0
.bss
.balign 4096
data:  .zero 4096 * 41
other: .zero 4096
