vsetvli  t0, zero, e8, m1, tu, mu
vmv.v.i  v3, 0x0e     # old vd
vmv.v.i  v1, 0x03     # vs2
vmv.v.i  v2, 0x0f     # vs1
vmv.v.i  v0, 0        # all-zero mask
vmerge.vvm v3, v1, v2, v0
