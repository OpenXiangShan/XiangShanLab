import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3])
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
csr=CSR
# find relevant internal names
for pat in [csr+".Mhpmevent11./.*/", csr+".hpmcounters_11./.*/", csr+".mcountinhibit./.*/"]:
    names=ctx.matched(pat)
    for nm in names:
        if any(k in nm for k in ["regOut_EVENT","regOut_MINH","regOut_OF","ofFromPerfCnt","countingEn","perf_","mcountinhibit","reg_hpmcounter","mHPM","rdata","reg_EVENT","reg_MINH","reg_OF"]):
            try:
                out,total=ctx.changes(nm,maxn=20)
                if out:
                    print(nm.split('csrMod.')[-1],[(c,hex(v) if v>15 else v) for c,v in out][:15])
            except Exception: pass
# find all signals matching countingEn / toMhpmeventOF / perf_ under hpmcounters_11
for pat in [csr+".hpmcounters_11./.*/", csr+".Mhpmevent11./.*/"]:
    for nm in ctx.matched(pat):
        if any(k in nm for k in ["perf","counting","toMhpmevent","ofFromPerfCnt","w_wen","w_wdata","rdata"]):
            try:
                out,total=ctx.changes(nm,maxn=20)
                if out: print("X",nm.split('csrMod.')[-1],[(c,hex(v) if v>15 else v) for c,v in out][:12])
            except Exception: pass
ctx.close()
