import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3])
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
print("TRAPS", [{k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()} for r in traps(ctx)])
# all commits in last 120 cycles before end
w=ctx.load(ROB+".io_commits_isCommit"); last=B+int(w.clock[-1])
print("LAST_CYCLE",last)
print("COMMITS_LAST")
for r in commits(ctx,maxn=3000):
    if r['cyc']>=last-90:
        print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
# store events in last 120 cycles
SB=BASE+".memBlock.inner_sbuffer"
valid=ctx.load(SB+".difftestCommon_store_valid")
valid1=ctx.load(SB+".difftestCommon_store_1_valid")
pc0=ctx.load(SB+".difftestCommon_store_pc[63:0]"); addr0=ctx.load(SB+".difftestCommon_store_addr[63:0]")
data0=ctx.load(SB+".difftestCommon_store_data[63:0]"); mask0=ctx.load(SB+".difftestCommon_store_mask[15:0]")
pc1=ctx.load(SB+".difftestCommon_store_1_pc[63:0]"); addr1=ctx.load(SB+".difftestCommon_store_1_addr[63:0]")
data1=ctx.load(SB+".difftestCommon_store_1_data[63:0]"); mask1=ctx.load(SB+".difftestCommon_store_1_mask[15:0]")
print("STORE_EVENTS_LAST")
for i in range(len(valid.value)):
    c=B+int(valid.clock[i])
    if c<last-120: continue
    if int(valid.value[i]):
        print(" ev0",c,"pc",hex(int(pc0.value[i])),"addr",hex(int(addr0.value[i])),"data",hex(int(data0.value[i])),"mask",hex(int(mask0.value[i])))
    if int(valid1.value[i]):
        print(" ev1",c,"pc",hex(int(pc1.value[i])),"addr",hex(int(addr1.value[i])),"data",hex(int(data1.value[i])),"mask",hex(int(mask1.value[i])))
# sbuffer valid pulses last
for n in ["difftest_sbuffer_valid","sbuffer_out_s0_valid","sbuffer_out_s1_valid","io_in_0_valid","io_in_1_valid"]:
    w=ctx.load(SB+"."+n); idx=[i for i in range(len(w.value)) if int(w.value[i]) and B+int(w.clock[i])>=last-120]
    print(n,"last_pulses",[B+int(w.clock[i]) for i in idx])
# storequeue commit signals last
SQ=BASE+".memBlock.inner_lsq.storeQueue"
for n in ["commitCount[3:0]","io_sbuffer_0_valid","io_sbuffer_1_valid"]:
    try:
        w=ctx.load(SQ+"."+n); prev=None; out=[]
        for i in range(len(w.value)):
            v=int(w.value[i]); c=B+int(w.clock[i])
            if v!=prev and c>=last-120: out.append((c,v)); prev=v
            elif v!=prev: prev=v
        print("SQ",n,out[:20])
    except Exception: pass
ctx.close()
