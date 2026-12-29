// PageTableWalker.scala:218, 275 (kunminghu-v3 @ b16357d26a84)
val hptw_resp = Reg(new HptwResp)                                // unreset, never cleared on S1-only req
...
io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)     // not gated by s2xlate!
