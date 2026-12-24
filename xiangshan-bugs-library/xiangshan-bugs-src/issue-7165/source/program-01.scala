private val trapPCGPA = in.trapPcGPA
private val trapPCGPAFromSatpFlush = genTrapVA(iMode, oldSatp, oldVsatp, hgatp, in.trapPcGPA)
...
out.mtval2.bits.ALL := Mux(isDTExcp, precause, Mux(satpFlushFirstFetchFault, tval2FromSatpFlush >> 2, tval2 >> 2))
