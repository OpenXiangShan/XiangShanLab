import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); lo=int(sys.argv[4]); hi=int(sys.argv[5])
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
for pref in ["mhpmcounters","hpmcounters"]:
    for i in range(29):
        for suf in ["reg_hpmcounter[63:0]","rdata[63:0]"]:
            n=CSR+f".{pref}_{i}.{suf}"
            try:
                w=ctx.load(n); prev=None; out=[]
                for j in range(len(w.value)):
                    c=B+int(w.clock[j]); v=int(w.value[j])
                    if v!=prev:
                        if lo<=c<=hi or prev is not None:
                            out.append((c,hex(v)))
                        prev=v
                if out and any(c>=lo and c<=hi for c,_ in out):
                    print(pref,i,suf,out[:12])
            except Exception: pass
# print specific mhpmcounter matching CSR addr 0xb0b by checking which updates after lw
# print all signals under mhpmcounters_11
print("signals mhpmcounters_11", [x.split('csrMod.')[-1] for x in ctx.matched(CSR+".mhpmcounters_11./.*/")])
for n in ctx.matched(CSR+".mhpmcounters_11./.*/"):
    try:
        out,total=ctx.changes(n,maxn=20)
        if out: print(n.split('csrMod.')[-1],[(c,hex(v)) for c,v in out][:10])
    except Exception: pass
ctx.close()
