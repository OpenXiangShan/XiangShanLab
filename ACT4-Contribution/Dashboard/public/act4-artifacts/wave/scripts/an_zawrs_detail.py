import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3])
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
w=ctx.load(ROB+".io_commits_isCommit"); last=B+int(w.clock[-1])
print("LAST",last)
print("COMMITS_LAST")
for r in commits(ctx,maxn=3000):
    if r['cyc']>=last-50:
        print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
print("TRAPS_LAST",[{k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()} for r in traps(ctx)[-3:]])
# xrf x9 values around last 50
for reg in [9]:
    w=ctx.load(f"TOP.SimTop.endpoint.xrf.io_bits_value_{reg}[63:0]")
    out=[]
    for i in range(len(w.value)):
        c=B+int(w.clock[i])
        if c>=last-50: out.append((c,hex(int(w.value[i]))))
    # compress
    comp=[]; prev=None
    for c,v in out:
        if v!=prev: comp.append((c,v)); prev=v
    print("x9_last",comp)
# STIP signals around last 50
for n in ["sstcIRGen.o_STIP","sstcIRGen.o_STIP_r","mip.regOut_STIP","sip.regOut_STIP","diffCSRState_csr_mip[63:0]","stimecmp.regOut_stimecmp[63:0]","sstcIRGen.i_stime_bits[63:0]","sstcIRGen.i_stimecmp_rdata[63:0]"]:
    w=ctx.load(CSR+"."+n); out=[]; prev=None
    for i in range(len(w.value)):
        c=B+int(w.clock[i]); v=int(w.value[i])
        if v!=prev: out.append((c,hex(v))); prev=v
    print(n,out[-10:])
ctx.close()
