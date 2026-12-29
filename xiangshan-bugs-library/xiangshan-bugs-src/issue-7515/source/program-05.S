.section .text.init
.globl _start
_start:
    la      t0, trap_handler         # 0x80000200
    csrw    mtvec, t0
    csrsi   mstatus, 8               # mstatus.MIE = 1 (enable M-mode action=0 triggers)

    csrwi   tselect, 0
    li      t0, 0x80008ff0           # 16-byte boundary inside [0x80008fec..0x80008ff3]
    csrw    tdata2, t0
    li      t0, 0x600000000180005b   # mcontrol6: match=0(EQ), size=0, action=0(BP), vs/vu/m/s/u=1, load=1, store=1
    csrw    tdata1, t0

    li      s0, 0x80008fec           # same-page cross-16B address (also fails for 0x80008ffc / tdata2=0x80009000)
    li      s1, 0x1122334455667788
    li      a0, 0
    ld      s1, 0(s0)                # (or `sd s1, 0(s0)` for NewStoreUnit)

    # Trailing instructions so DiffTest commits cleanly
    .rept 20
    addi    a1, a1, 1
    .endr
    .word   0x0000006b               # main_end (0x80000124): expected exit when no trigger fires

.org 0x200
trap_handler:
    csrr    a0, mcause               # observed: 3 (Breakpoint)
    csrr    a2, mtval                # observed: 0x80008ff0 (unalignTail vaddr)
    .word   0x0000006b               # trap_end (0x80000208): reached ONLY when trigger fires
