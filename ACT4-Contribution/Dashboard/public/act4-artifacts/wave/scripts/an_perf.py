import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); target_pcs=[int(x,16) for x in sys.argv[4:]]
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
print_section("COMMITS target PCs")
for r in commits(ctx, pc_filter=target_pcs, maxn=100):
    print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
print_section("TRAPS")
for r in traps(ctx): print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
print_section("CSR Mhpmevent11 / hpmcounters_11")
csigs=[
 CSR+".Mhpmevent11.rdata[63:0]", CSR+".Mhpmevent11.regOut_EVENT0[9:0]", CSR+".Mhpmevent11.regOut_MINH", CSR+".Mhpmevent11.regOut_OF", CSR+".Mhpmevent11.ofFromPerfCnt", CSR+".Mhpmevent11.w_wen", CSR+".Mhpmevent11.w_wdata[63:0]",
 CSR+".hpmcounters_11.rdata[63:0]", CSR+".hpmcounters_11.reg_hpmcounter[63:0]", CSR+".hpmcounters_11.mHPM_hpmcounters_11[63:0]", CSR+".hpmcounters_11.unprivCountUpdate",
 CSR+".diffMhpmeventOverflowEvent_mhpmevent_overflow_valid", CSR+".diffMhpmeventOverflowEvent_mhpmevent_overflow_mhpmeventOverflow[63:0]",
 CSR+".diffCSRState_csr_mip[63:0]", CSR+".diffCSRState_csr_mcause[63:0]", CSR+".diffCSRState_csr_mepc[63:0]",
]
for s in csigs:
    try:
        out,total=ctx.changes(s,maxn=40)
        if out: print(s.split('csrMod.')[-1],"n=",total,[(c,hex(v)) for c,v in out][:30])
    except Exception as e: print("ABSENT",s.split('csrMod.')[-1],str(e)[:60])
print_section("perf event 55 / event selector")
for n in ["io_events_sets_55_value[5:0]","io_events_sets_54_value[5:0]","io_events_sets_44_value[5:0]"]:
    try:
        out,total=ctx.changes(BASE+".backend.inner_perfEvents_hpm."+n,maxn=40)
        print(n,"n=",total,[(c,v) for c,v in out][:30])
    except Exception as e: print("ABSENT",n,str(e)[:60])
print_section("mhpmevent11 event / perf pipeline")
# dump values at commit of lw / csrr cycles
for s in [CSR+".Mhpmevent11.rdata[63:0]",CSR+".Mhpmevent11.regOut_OF",CSR+".Mhpmevent11.ofFromPerfCnt",CSR+".hpmcounters_11.reg_hpmcounter[63:0]"]:
    try:
        w=ctx.load(s)
        print(s.split('csrMod.')[-1],"last",hex(int(w.value[-1])))
    except Exception: pass
ctx.close()
