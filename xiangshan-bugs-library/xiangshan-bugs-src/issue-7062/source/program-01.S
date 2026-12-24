_start:
  li      x5, 0x200            # mstatus.VS = 1  (vector state enabled)
  csrw    0x300, x5
  li      x5, -1
  vsetvli x0, x5, e8, m1, tu, mu    # vl = 16, vtype = e8/m1     (commits, 0x8000000a)
  vmv.v.x v8, x0                    # <<< never commits           (0x8000000e)
  .4byte  0x0000006b                # good-trap, never reached
