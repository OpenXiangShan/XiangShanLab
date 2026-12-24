csrrs  t0, misa, x0      # 0x301022f3  non-perf CSR read
csrrs  a7, minstret, x0  # 0xb02028f3  perf CSR read -> clobbers isPerfCnt to true!
csrrs  a6, minstret, x0  # 0xb0202873
