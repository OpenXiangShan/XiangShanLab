csrrci x0, frm, 4        # 0x00227073  serialize/align issue window
csrrs  t0, mcycle, x0    # 0xb00022f3  1st mcycle read -> gets (S)
aes64es    s2, sp, gp    # 0x32310933  \
aes64ks1i  t0, t1, 7     # 0x31731293   |
sha256sum0 t2, s0        # 0x10041393   | 6 multi-cycle crypto ops
sha512sig1 s1, a0        # 0x10751493   |
aes64ks2   t2, s0, s1    # 0x7e9403b3   |
aes64esm   s2, sp, gp    # 0x36310933  /
csrrs  t0, mcycle, x0    # 0xb00022f3  2nd mcycle read -> enters 3-cycle delay
csrrs  a7, mcycle, x0    # 0xb00028f3  3rd mcycle read
csrrci x0, frm, 0        # 0x00207073  pipelined non-perf CSR read -> clobbers isPerfCnt to false!
nop                      # 0x00000013
nop                      # 0x00000013
