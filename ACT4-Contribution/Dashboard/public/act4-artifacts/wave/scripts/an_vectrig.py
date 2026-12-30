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
for r in traps(ctx):
    print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
print_section("VRF v8 low/high changes")
for r in vrf_changes(ctx,8,maxn=30): print(r[0], hex(r[1]), hex(r[2]))
print("VRF v8 end", hex(ctx.at(VRF+".io_bits_value_16[63:0]", B+ (len(ctx.load(VRF+".io_bits_value_16[63:0]").value)-1))), hex(ctx.at(VRF+".io_bits_value_17[63:0]", B+(len(ctx.load(VRF+".io_bits_value_16[63:0]").value)-1))))
print_section("Trigger CSR")
for n in ["diffTriggerCSRState_triggercsr_tdata1[63:0]","diffTriggerCSRState_triggercsr_tselect[63:0]","diffTriggerCSRState_triggercsr_tinfo[63:0]"]:
    try: print(n, [(c,hex(v)) for c,v in ctx.changes(CSR+"."+n,maxn=10)[0]])
    except Exception as e: print("ERR",n,e)
# tdata2 maybe in debugMod
for pat in [CSR+".debugMod./.*tdata2.*/"]:
    try:
        for nm in ctx.matched(pat)[:10]:
            out,total=ctx.changes(nm,maxn=10)
            if out: print("EXTRA",nm.split('csrMod.')[-1],[(c,hex(v)) for c,v in out])
    except Exception as e: print("PATERR",e)
print_section("Trigger action/vaddr/mask")
MB=BASE+".memBlock"
for unit,sub in [("LoadUnit_0","loadTrigger"),("LoadUnit_1","loadTrigger"),("LoadUnit_2","loadTrigger"),("StoreUnit_0","storeTrigger"),("StoreUnit_1","storeTrigger"),("vSegmentUnit","segmentTrigger")]:
    base=MB+f".inner_{unit}."+sub+".tdataVec_io_toLoadStore_"
    for suffix in ["triggerAction[3:0]","triggerVaddr[49:0]","triggerMask[15:0]"]:
        try:
            out,total=ctx.changes(base+suffix,maxn=20)
            # filter for action only if non-15; others print if changes
            if suffix.startswith("triggerAction"):
                vals=[(c,v) for c,v in out]
                if len(vals)>1 or (vals and vals[0][1]!=15): print(unit,suffix,vals)
            else:
                # print values around event: only if changes and nonzero
                vals=[(c,hex(v)) for c,v in out if v!=0]
                if vals: print(unit,suffix,vals[:10])
        except Exception as e: print("ERR",unit,suffix,e)
print_section("Unit trigger/vec signals")
for unit in ["LoadUnit_0","LoadUnit_1","LoadUnit_2"]:
    for n in ["io_vecldout_bits_trigger[3:0]","io_vecldout_bits_vstart[7:0]","io_vecldout_bits_vl[7:0]","s1_trigger_breakpoint","s1_trigger_debug_mode","io_tlb_resp_bits_triggerVa[63:0]"]:
        try:
            out,total=ctx.changes(MB+f".inner_{unit}."+n,maxn=20)
            if n.endswith("trigger[3:0]") or "vstart" in n or "vl" in n or "breakpoint" in n:
                print(unit,n,[(c,v) for c,v in out])
            else:
                vals=[(c,hex(v)) for c,v in out if v!=0]
                if vals: print(unit,n,vals[:10])
        except Exception as e: pass
for unit in ["StoreUnit_0","StoreUnit_1"]:
    for n in ["io_vecstin_bits_uop_trigger[3:0]","io_vecstin_bits_vstart[7:0]","io_vecstout_bits_trigger[3:0]","io_vecstout_bits_vstart[7:0]","s1_trigger_breakpoint"]:
        try:
            out,total=ctx.changes(MB+f".inner_{unit}."+n,maxn=20)
            print(unit,n,[(c,v) for c,v in out])
        except Exception as e: pass
print_section("vSegmentUnit trigger/exception")
for n in ["triggerBreakpoint","triggerDebugMode","io_uopwriteback_bits_uop_trigger[3:0]","io_uopwriteback_bits_uop_exceptionVec_3","exception_va","exception_pa","io_exceptionInfo_valid"]:
    try:
        out,total=ctx.changes(MB+".inner_vSegmentUnit."+n,maxn=20)
        if n in ("triggerBreakpoint","triggerDebugMode"):
            print(n,[(c,v) for c,v in out])
        else:
            print(n,[(c,hex(v)) for c,v in out][:10])
    except Exception as e: pass
print_section("Merge buffers")
for mb in ["inner_vlMergeBuffer","inner_vsMergeBuffer_0","inner_vsMergeBuffer_1"]:
    for ent in range(2):
        for n in [f"entries_{ent}_uop_trigger[3:0]",f"entries_{ent}_exceptionVec_3",f"entries_{ent}_uop_robIdx_value[7:0]",f"entries_{ent}_uop_vpu_vstart[7:0]"]:
            try:
                out,total=ctx.changes(MB+f".{mb}."+n,maxn=20)
                if any(v!=0 for c,v in out) or (n.startswith("entries_0_uop_trigger") and len(out)>1):
                    print(mb,n,[(c,v) for c,v in out][:12])
            except Exception as e: pass
print_section("SBuffer difftest store events / valid")
SB=MB+".inner_sbuffer"
for n in ["difftestCommon_store_valid","difftestCommon_store_1_valid","difftest_sbuffer_valid","io_in_0_valid","io_in_1_valid","sbuffer_out_s0_valid","sbuffer_out_s1_valid","io_flush_valid"]:
    try:
        w=ctx.load(SB+"."+n); idx=np.where(w.value!=0)[0]
        if len(idx): print(n,"pulses",[(B+int(w.clock[i]),int(w.value[i])) for i in idx[:20]])
    except Exception as e: pass
for n in ["difftestCommon_store_pc[63:0]","difftestCommon_store_addr[63:0]","difftestCommon_store_data[63:0]","difftestCommon_store_mask[15:0]","difftestCommon_store_1_pc[63:0]","difftestCommon_store_1_addr[63:0]","difftestCommon_store_1_data[63:0]","difftestCommon_store_1_mask[15:0]"]:
    try:
        w=ctx.load(SB+"."+n); prev=None; out=[]
        for i in range(len(w.value)):
            v=int(w.value[i])
            if v!=prev:
                out.append((B+int(w.clock[i]),hex(v))); prev=v
        if out: print(n,out[:15])
    except Exception as e: pass
# store queue vector commit signals
print_section("StoreQueue signals")
SQ=MB+".inner_lsq.storeQueue"
for n in ["commitCount[3:0]","io_sbuffer_0_valid","io_sbuffer_1_valid"]:
    try:
        out,total=ctx.changes(SQ+"."+n,maxn=20)
        print(n,[(c,v) for c,v in out][:15])
    except Exception as e: pass
ctx.close()
