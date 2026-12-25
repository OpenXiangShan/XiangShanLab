_umode_body:
    sd    t0, 0(x29)          # 0x005eb023 : 1st Svpbmt=NC store (enters UncacheBuffer)
    sd    t1, 8(x29)          # 0x006eb423 : 2nd Svpbmt=NC store (queued in NewStoreQueue)
    fence iorw, iorw          # 0x0ff0000f : enters Fence.s_wait -> permanent [CROB-STUCK] deadlock!
    ecall                     # exit via M-mode trap handler -> HIT GOOD TRAP (never reached on V3)
