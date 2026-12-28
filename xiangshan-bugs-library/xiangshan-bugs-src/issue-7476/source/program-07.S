    addi  x6,  x0, -1       # 0xfff00313 : 64-bit MSB-set dividend
    addi  x7,  x0, 3        # 0x00300393 : divisor 3
    divu  x5,  x6, x7       # 0x027352b3 : ~35-cycle SRT divider latency
    divu  x5,  x5, x7       # 0x0272d2b3 : ~35-cycle chained latency (~70 cyc total)
    sd    x5,  0(sp)        # 0x00513023 : STA enters SQ immediately (addrValid=1, dataValid=0)
    addi  x28, sp, 0        # 0x00010e13 : 2-cycle base-addr delay so STA wins SQ lookup
    addi  x28, x28, 0       # 0x000e0e13
    .word 0x001e6013        # Variant A: ori x0, x28, 1 (PREFETCH.R) -> DEADLOCK on Nanhu-V2
                            # Variant B: 0x000e6013 (ori x0, x28, 0) -> DEADLOCK on Nanhu-V2
                            # Variant C: 0x00000013 (nop control)    -> HIT GOOD TRAP
