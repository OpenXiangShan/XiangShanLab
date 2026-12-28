    .option norelax
    .globl _start
_start:
    li   t0, 0x6600            # mstatus.FS = mstatus.VS = dirty
    csrs mstatus, t0
    li   s0, 0x80200000        # buf: bytes 10 11 12 ... 4f
    li   t0, 0
1:  add  t1, s0, t0
    addi t2, t0, 0x10
    sb   t2, 0(t1)
    addi t0, t0, 1
    li   t1, 64
    blt  t0, t1, 1b
    li   s1, 0x80100000
    li   s2, 4                 # rounds
    fence rw, rw

again:
#if VARIANT == 1
    # 1. vle32 that crosses a 16-byte block, right after two other loads
    la   t4, other
    vsetivli x0, 2, e64, m1, ta, ma
    vle64.v v8, (t4)
    addi t4, t4, 16
    vle64.v v9, (t4)
    addi t5, s0, 8
    vsetivli x0, 4, e32, m1, ta, ma
    vle32.v v10, (t5)
    li   a4, 0x1f1e1d1c1b1a1918
    li   a5, 0x2726252423222120
#elif VARIANT == 2
    # 2. aligned vle64 after a store to its second element whose address is late
    cbo.flush (s0)
    fence
    li   a4, 0x1716151413121110
    li   a5, 0x5a5a5a5a00000000
    add  a5, a5, s2
    vsetivli x0, 2, e64, m1, ta, ma
    li   t3, 0x7fffffffffffffff
    li   t2, 7
    .rept 24
    div  t3, t3, t2
    addi t3, t3, 77
    slli t3, t3, 20
    .endr
    sub  t3, t3, t3
    add  t3, t3, s0            # t3 = s0, known late
    sd   a5, 8(t3)
    vle64.v v10, (s0)
#else
    # 3. vse64 that crosses a 16-byte block, with a late address, then a load of its second element
    sd   x0, 8(s0)
    sd   x0, 16(s0)
    li   a4, 0x1111111111111100
    add  a4, a4, s2
    li   a5, 0x2222222222222200
    add  a5, a5, s2
    sd   a4, 0(s1)
    sd   a5, 8(s1)
    fence
    vsetivli x0, 2, e64, m1, ta, ma
    vle64.v v8, (s1)
    fence
    li   t3, 0x7fffffffffffffff
    li   t2, 7
    .rept 4
    div  t3, t3, t2
    addi t3, t3, 77
    slli t3, t3, 20
    .endr
    sub  t3, t3, t3
    add  t3, t3, s0
    addi t3, t3, 8             # t3 = s0 + 8, known late
    vse64.v v8, (t3)
    ld   a1, 16(s0)
    ld   a0, 8(s0)
#endif
#if VARIANT != 3
    vsetivli x0, 2, e64, m1, ta, ma
    vse64.v v10, (s1)
    fence
    ld   a0, 0(s1)
    ld   a1, 8(s1)
#endif
    bne  a0, a4, bad
    bne  a1, a5, bad
    addi s1, s1, 16
    addi s2, s2, -1
    bnez s2, again
    li   a0, 0
    .balign 4
good: .word 0x0005006b         # good trap
    j    good
bad: li   a0, 1
    .balign 4
fail: .word 0x0005006b         # bad trap
    j    fail

    .balign 64
other: .dword 0xc7c6c5c4c3c2c1c0, 0xd7d6d5d4d3d2d1d0
       .dword 0xe7e6e5e4e3e2e1e0, 0xf7f6f5f4f3f2f1f0
