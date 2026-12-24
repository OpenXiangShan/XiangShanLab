hs_begin:
    csrwi 0x10c, 0       # 1. HS-mode: initialize sstateen0.C = 0
    sret                 # 2. Enter VS-mode at vs_probe

vs_probe:
    csrsi 0x10c, 1       # 3. VS-mode: write to read-only-zero sstateen0.C (must be ignored)
    ecall                # 4. Trap to HS-mode at hs_read (mstateen0/hstateen0 untouched)

hs_read:
    csrr t0, 0x10c       # 5. HS-mode: read sstateen0 (e.g., hypervisor context save)
