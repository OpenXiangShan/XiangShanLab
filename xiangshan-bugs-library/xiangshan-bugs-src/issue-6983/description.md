When a vsetvli with nonzero vstart commits, it resets vstart through the ROB
commit path (io.csr.vstart -> CSR robCommit -> vstart.reg).  That reset becomes
visible to Decode two cycles after the flush, one cycle later than vtype.  The
vsetvl flushPipe currently stalls Decode for only one cycle, so a younger
vector instruction re-fetched in the flush shadow can capture the old vstart
value and raise a spurious illegal-instruction exception (e.g. vid.v executed
with a stale vstart != 0).

Extend the post-vsetvl Decode resume stall by one cycle so the committed
vector-state CSRs are visible before Decode restarts.

Reproducer: Sting case0029454
  Unexpected Trap Exception: MCAUSE = 0x2 MEPC = 0xe0000055e0c MTVAL = 0x5208aa57

Reviewed-by: Xuan Hu <huxuan@bosc.ac.cn>
