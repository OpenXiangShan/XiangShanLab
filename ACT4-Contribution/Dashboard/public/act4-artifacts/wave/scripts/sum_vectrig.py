import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); target_pc=int(sys.argv[4],16)
ctx=WaveCtx(path,B)
print("TAG",tag,"B",B)
tr=traps(ctx)
tr=[t for t in tr if t['pc']==target_pc or t['stval'] in (0x80008008,0x8000c008)]
print("TARGET_TRAPS", [{k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in t.items()} for t in tr])
# trigger actions
MB=BASE+".memBlock"
for unit,sub in [("LoadUnit_0","loadTrigger"),("LoadUnit_1","loadTrigger"),("LoadUnit_2","loadTrigger"),("StoreUnit_0","storeTrigger"),("StoreUnit_1","storeTrigger")]:
    try:
        w=ctx.load(MB+f".inner_{unit}."+sub+".tdataVec_io_toLoadStore_triggerAction[3:0]")
        idx=[i for i in range(len(w.value)) if int(w.value[i])==0]
        if idx:
            # group runs
            runs=[]; s=idx[0]; prev=idx[0]
            for i in idx[1:]:
                if i!=prev+1: runs.append((s,prev)); s=i
                prev=i
            runs.append((s,prev))
            print(unit,"triggerAction==0 runs",[(B+int(w.clock[a]),B+int(w.clock[b])) for a,b in runs[-5:]])
            for a,b in runs[-2:]:
                c=B+int(w.clock[a])
                va=ctx.at(MB+f".inner_{unit}."+sub+".tdataVec_io_toLoadStore_triggerVaddr[49:0]",c)
                ma=ctx.at(MB+f".inner_{unit}."+sub+".tdataVec_io_toLoadStore_triggerMask[15:0]",c)
                print("  at",c,"vaddr",hex(va),"mask",hex(ma))
    except Exception as e: pass
# vstart at trigger cycles for active LoadUnit_1/StoreUnit
for unit in ["LoadUnit_0","LoadUnit_1","LoadUnit_2"]:
    for n in ["io_vecldout_bits_vstart[7:0]","io_vecldout_bits_trigger[3:0]","s1_trigger_breakpoint"]:
        try:
            w=ctx.load(MB+f".inner_{unit}."+n); prev=None; out=[]
            for i in range(len(w.value)):
                v=int(w.value[i]); c=B+int(w.clock[i])
                if v!=prev: out.append((c,v)); prev=v
            if n.endswith("trigger[3:0]"):
                vals=[(c,v) for c,v in out if v==0]
                if vals: print(unit,n,"zero_cycles",vals[-6:])
            elif n.endswith("breakpoint"):
                vals=[(c,v) for c,v in out if v!=0]
                if vals: print(unit,n,"pulses",vals[-6:])
            else:
                # only print vstart changes near trigger last 10
                print(unit,n,"last_changes",out[-8:])
        except Exception: pass
for unit in ["StoreUnit_0","StoreUnit_1"]:
    for n in ["io_vecstout_bits_trigger[3:0]","io_vecstout_bits_vstart[7:0]"]:
        try:
            w=ctx.load(MB+f".inner_{unit}."+n); prev=None; out=[]
            for i in range(len(w.value)):
                v=int(w.value[i]); c=B+int(w.clock[i])
                if v!=prev: out.append((c,v)); prev=v
            print(unit,n,"last_changes",out[-8:])
        except Exception: pass
# VRF v8 changes around end
print("VRF_v8",[(c,hex(lo),hex(hi)) for c,lo,hi in vrf_changes(ctx,8,maxn=20)])
# merge buffer entries exception/trigger near end
for mb in ["inner_vlMergeBuffer","inner_vsMergeBuffer_0","inner_vsMergeBuffer_1"]:
    for ent in range(2):
        for n in [f"entries_{ent}_uop_trigger[3:0]",f"entries_{ent}_exceptionVec_3",f"entries_{ent}_uop_robIdx_value[7:0]"]:
            try:
                out,total=ctx.changes(MB+f".{mb}."+n,maxn=30)
                # print changes within last 100 cycles
                last=B+int(ctx.load(VRF+".io_bits_value_16[63:0]").clock[-1])
                vals=[(c,v) for c,v in out if c>=last-120]
                if vals: print(mb,n,vals[-8:])
            except Exception: pass
ctx.close()
