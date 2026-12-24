# A vector store traps on its first element (PMP). A later element lies in the next page, which is allowed.
# The trap handler loads the later element's address twice, with a fence between the loads.
# a0 at the end: 0 = both loads give the same value; 1 = new value, then old value (wrong).
# -DCONTROL: without the older stores that keep the store queue busy.
.section .text.init,"ax",@progbits
.globl _start
.option norvc
.option norelax
_start:
    csrsi 0x744, 8                      # mnstatus.NMIE
    li    t0, 0x6600                    # mstatus.VS, FS
    csrs  mstatus, t0
    li    t0, 1 << 42                   # mstatus.MDT is 1 after reset
    csrc  mstatus, t0
    la    t0, handler
    csrw  mtvec, t0
    la    s0, page
    srli  t0, s0, 2
    ori   t0, t0, 0x1ff
    csrw  pmpaddr0, t0                  # entry 0: `page`, 4 KiB, locked, no access
    li    t0, -1
    csrw  pmpaddr1, t0                  # entry 1: everything else, RWX
    li    s2, 4096
    add   s2, s0, s2                    # address of element 2: the first word after `page`
    li    t0, 0x1111111111111111
    sd    t0, 0(s2)
    ld    t1, 0(s2)
    li    t0, 0x1f98
    csrw  pmpcfg0, t0
    vsetivli zero, 4, e64, m2, ta, ma
    li    t0, 0x77777777
    vmv.v.x v8, t0
    addi  a1, s2, -16                   # elements 0 and 1 in `page`, elements 2 and 3 after it
    li    t1, 0x80400000
    li    t2, 4096 + 64
    fence rw, rw
#ifndef CONTROL
    .rept 17
    sd    t1, 0(t1)                     # older stores, each to a cold line
    add   t1, t1, t2
    .endr
#endif
    vse64.v v8, (a1)                    # store access fault at element 0
    li    a0, 2                         # not reached
    j     end
.balign 64
handler:
    ld    a2, 0(s2)
    fence rw, rw
    ld    a3, 0(s2)
    xor   a0, a2, a3
    snez  a0, a0
end:
#ifdef TOHOST
    slli  t0, a0, 1
    ori   t0, t0, 1
    la    t1, tohost
    sd    t0, 0(t1)
#else
    .word 0x0005006b                    # end of simulation, a0 = 0: good trap
#endif
1:  j     1b
.section .tohost,"aw",@progbits
.balign 64
.globl tohost
tohost: .dword 0
.balign 64
.globl fromhost
fromhost: .dword 0
.data
.balign 4096
page: .zero 8192
