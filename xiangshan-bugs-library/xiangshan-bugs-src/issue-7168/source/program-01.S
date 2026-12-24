80000000:  li    t0, 0x31907724fc10638f
           csrw  mscratch, t0
           li    a1, 0x87ffb188
           la    a4, 0x80000c18          # T
           j     0x800008c0
800008c0:  li    t4, 0x3405
           sh    t4, 10(a4)              # 0x80000c22 = 0x3405
           li    t4, 0x95f3
           sh    t4, 8(a4)               # 0x80000c20 = 0x95f3
           addi  t4, t4, 1               # x10
           c.nop                         # ... up to 0x80000932
80000932:  fence.i
80000936:  c.j   0x80000c18
80000c18:  nop                           # T
80000c1c:  nop
80000c20:  .word 0x00010001              # old: c.nop; c.nop  ->  new: csrrw a1, mscratch, a1
80000c24:  li    t0, 0x31907724fc10638f
           li    a0, 0
           beq   a1, t0, 1f
           li    a0, 1
1:         .word 0x0000006b
