   .option norvc
   auipc t0, 0
   addi  t0, t0, 0x400
   li    t1, 0x35
   .irp off,0,8,16,24,32,40,48,56
     sd t1, \off(t0)
   .endr
   fence rw,rw
   .word 0x0022a00f    # cbo.flush (t0)
   fence rw,rw
   1: j 1b
