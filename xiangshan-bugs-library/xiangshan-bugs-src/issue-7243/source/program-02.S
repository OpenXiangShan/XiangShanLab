main:
label_0:
    fcvt.lu.d a4, fs7, dyn      # a4 <- 0 (legal vtype: e8, m1, tu, mu)
    vse64.v v18, (a4)           # older vector store preceding vsetvl
    vsetvl s7, s7, s7           # 0x800011e4: older vsetvl (input s7 has reserved bits -> vill=1, vl=0)
    ...
label_2:
    ...
    vsetvl ra, t0, a4           # 0x80001210: younger vsetvl (a4=0 -> vill=0) executes OoO and overwrites vsetvlVType
