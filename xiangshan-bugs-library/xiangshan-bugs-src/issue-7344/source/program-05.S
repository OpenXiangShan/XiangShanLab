0x80002000: 305493f3  csrrw  x7, 0x305, x9   # mtvec := 0xffff_ffff_ffff_ffff
0x80002004: f00ff773  csrrci x14, 0xf00, 31  # write read-only mvendorid -> illegal-instruction trap
