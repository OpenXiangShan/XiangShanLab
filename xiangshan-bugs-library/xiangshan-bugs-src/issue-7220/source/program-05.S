   trap_handler:
       csrr t0, mcause
       li t1, 3
       bne t0, t1, fail_cause
       csrw tdata1, x0
       la t0, readback_buf
       vs1r.v v24, (t0)       # reads v24 -> stalls forever on V3 BusyTable
       ...
