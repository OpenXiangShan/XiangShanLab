vmv.v.i v0, 0x01       # each v0 byte becomes 0x01; mask bits 0 and 8 set
vmerge.vvm v3, v1, v2, v0
