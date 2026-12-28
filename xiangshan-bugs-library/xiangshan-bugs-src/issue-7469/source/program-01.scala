val is_match = pmp.is_match(addr, size, lgMaxSize, last_pmp) &&
               Mux(addr >= debugStart.U && addr <= debugEnd.U, debug, true.B)
