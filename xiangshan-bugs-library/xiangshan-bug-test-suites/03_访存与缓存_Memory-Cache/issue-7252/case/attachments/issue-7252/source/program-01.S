    ld t0, 0(a4)          # a4 = 0x80090040
victim_ld:
    ld t1, 0(a5)          # a5 = 0x80090000 (!= tdata2)
younger_ld:
    ld t2, 0(a6)          # a6 = 0x80091000 (== tdata2)
    ld t3, 0(a6)
    ld t4, 0(a6)
    ld t5, 0(a6)
