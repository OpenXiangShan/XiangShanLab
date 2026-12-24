    li   s1, 0x01000002        # SDT (bit 24) | SIE (bit 1)
    li   s2, (1 << 59)         # DTE (bit 59) in menvcfg / henvcfg

    # R0: menvcfg.DTE=1, henvcfg.DTE=0 -> csrw vsstatus, (SDT|SIE) -> henvcfg.DTE=1
    csrw vsstatus, zero
    csrw menvcfg, s2
    csrw henvcfg, zero
    csrw vsstatus, s1          # DTE=0: vsstatus.SDT is read-only zero
    csrw henvcfg, s2           # enable henvcfg.DTE=1
    csrr t0, vsstatus
    and  t0, t0, s1            # Spike: 0x00000002 | XiangShan emu: 0x01000002 (SDT=1 && SIE=1!)
