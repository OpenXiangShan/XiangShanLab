entries(enq_ptr).ppn := Mux(..., last_hptw_req_ppn, io.in.bits.ppn)     // :973   the cached pointer
hptw_req_arb.io.in(0).bits.ppn := hyper_arb1.io.out.bits.ppn            // :1249  first G-stage request
io.hptw.req.bits.gvpn := hptw_req_arb.io.out.bits.ppn                   // :1260  no range check
