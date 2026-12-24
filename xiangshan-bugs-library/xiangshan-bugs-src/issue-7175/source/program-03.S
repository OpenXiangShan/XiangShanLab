# hlv_w.S — execute hlv.w in M-mode with both satp modes Bare
    li   x9, 0x8ffffff8
    li   x10, 42
    sd   x10, 0(x9)
    hlv.w x12, 0(x9)
