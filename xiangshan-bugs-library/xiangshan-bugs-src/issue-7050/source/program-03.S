  li   s0, 0x1122334455667788
  li   s1, 0x99aabbccddeeff00
  li   a4, 0x40001000
  li   a5, 0x40003000
  sd   s0, -4(a4)        # 0x80020ffc..0x80020fff + 0x80024000..0x80024003
  sd   s1, -4(a5)        # 0x80022ffc..0x80022fff + 0x80026000..0x80026003
  fence rw, rw
