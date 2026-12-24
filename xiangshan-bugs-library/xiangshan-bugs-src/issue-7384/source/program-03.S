# A leaf page-table entry whose cache line carries a data error is still used by the page-table walk.
# The error is made with XiangShan's own L1 D-cache error injection (control unit at 0x38022000).
# a0 at the end: 0 = the translated load trapped, or (-DCONTROL) returned the right value;
#                1 = it returned the data of the page that the damaged entry names, without a trap,
#                    and the plain load of the same entry took cause 19;
#                2 = anything else (the simulator prints ABORT).
# -DCONTROL: the same program, nothing injected.
.equ CTRL,   0x38022000                 # L1D error injection: control, then delay, then 8 bank masks
.equ PAGE_A, 0x80400000                 # the page that the entry maps
.equ PAGE_B, 0x80401000                 # the page that it names after bit 10 (lowest PPN bit) is toggled
.equ VA,     (129 << 30) | (83 << 21) | (165 << 12)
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
    li    s1, PAGE_A
    li    s2, PAGE_B
    li    s3, 0xaaaaaaaaaaaaaaaa
    li    s4, 0xbbbbbbbbbbbbbbbb
    sd    s3, 0(s1)
    sd    s4, 0(s2)
    la    t0, root                      # Sv39: root[129] -> mid, mid[83] -> leaf, leaf[165] -> PAGE_A
    la    t1, mid
    srli  t2, t1, 2
    ori   t2, t2, 1
    sd    t2, 129*8(t0)
    la    s5, leaf
    srli  t2, s5, 2
    ori   t2, t2, 1
    sd    t2, 83*8(t1)
    addi  s5, s5, 165*8                 # s5: address of the leaf entry
    li    s6, (PAGE_A >> 2) | 0xc7      # D A R W V
    sd    s6, 0(s5)
    srli  t0, t0, 12
    li    t1, 8 << 60
    or    t0, t0, t1
    csrw  satp, t0
    fence

    # Push the line of the entry out of the L1 D-cache with one toggled bit (bank 5, bit 10).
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
    sfence.vma

    # The translated load, as S mode.
    li    a4, 0
    li    a1, 0
    li    t2, VA
    li    t0, 0x1800
    csrc  mstatus, t0
    li    t0, 0x20800                   # MPRV, MPP = S
    csrs  mstatus, t0
    ld    a1, 0(t2)
    li    t0, 0x20000
    csrc  mstatus, t0
    mv    a2, a4                        # its cause, 0 = no trap

    # A plain load of the entry itself.
    li    a4, 0
    li    a3, 0
    ld    a3, 0(s5)
    mv    a5, a4                        # its cause, 0 = no trap

    li    a0, 0
    bnez  a2, end                       # the walk trapped
    beq   a1, s3, end                   # right value
    li    a0, 1
    bne   a1, s4, 8f                    # not the page of the damaged entry
    li    t1, 19
    bne   a5, t1, 8f                    # the plain load did not take the hardware error
    j     end
8:
    li    a0, 2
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
handler:                                # a4 = cause; continue after the instruction, in M mode without MPRV
    csrw  mscratch, t0
    li    t0, 0x20000
    csrc  mstatus, t0
    li    t0, 0x1800
    csrs  mstatus, t0
    csrr  a4, mcause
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
root:  .zero 4096
mid:   .zero 4096
leaf:  .zero 4096
other: .zero 4096 * 21
