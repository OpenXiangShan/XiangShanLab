import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); target_pcs=[int(x,16) for x in sys.argv[4:]]
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
print_section("COMMITS target PCs")
for r in commits(ctx, pc_filter=target_pcs, maxn=100):
    print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
print_section("TRAPS")
for r in traps(ctx):
    print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
print_section("Trigger CSR")
for n in ["diffTriggerCSRState_triggercsr_tdata1[63:0]","diffTriggerCSRState_triggercsr_tselect[63:0]","diffTriggerCSRState_triggercsr_tinfo[63:0]"]:
    try: print(n,[(c,hex(v)) for c,v in ctx.changes(CSR+"."+n,maxn=10)[0]])
    except Exception as e: print("ERR",n,e)
for nm in ctx.matched(CSR+".debugMod./.*tdata2.*/")[:5]:
    out,total=ctx.changes(nm,maxn=10)
    if out: print(nm.split('csrMod.')[-1],[(c,hex(v)) for c,v in out])
print_section("Trigger actions/vaddr/mask")
MB=BASE+".memBlock"
for unit,sub in [("LoadUnit_0","loadTrigger"),("LoadUnit_1","loadTrigger"),("LoadUnit_2","loadTrigger"),("StoreUnit_0","storeTrigger"),("StoreUnit_1","storeTrigger"),("vSegmentUnit","segmentTrigger")]:
    base=MB+f".inner_{unit}."+sub+".tdataVec_io_toLoadStore_"
    for suffix in ["triggerAction[3:0]","triggerVaddr[49:0]","triggerMask[15:0]"]:
        try:
            out,total=ctx.changes(base+suffix,maxn=30)
            if suffix.startswith("triggerAction"):
                vals=[(c,v) for c,v in out]
                if len(vals)>1 or (vals and vals[0][1]!=15): print(unit,suffix,vals)
            else:
                vals=[(c,hex(v)) for c,v in out if v!=0]
                if vals: print(unit,suffix,vals[:15])
        except Exception as e: pass
print_section("StoreUnit/loadunit trigger signals")
for unit in ["LoadUnit_0","LoadUnit_1","LoadUnit_2"]:
    for n in ["s1_trigger_breakpoint","io_tlb_resp_bits_triggerVa[63:0]"]:
        try:
            out,total=ctx.changes(MB+f".inner_{unit}."+n,maxn=20)
            if n.endswith("breakpoint"):
                print(unit,n,[(c,v) for c,v in out if v!=0])
            else:
                vals=[(c,hex(v)) for c,v in out if v!=0][-5:]
                if vals: print(unit,n,vals)
        except Exception: pass
for unit in ["StoreUnit_0","StoreUnit_1"]:
    for n in ["io_stout_bits_uop_trigger[3:0]","s1_in_uop_trigger[3:0]","io_tlb_resp_bits_triggerVa[63:0]"]:
        try:
            out,total=ctx.changes(MB+f".inner_{unit}."+n,maxn=20)
            vals=[(c,hex(v)) for c,v in out]
            if len(vals)>1 or (vals and vals[0][1] not in (0,15,'0x0','0xf')): print(unit,n,vals[:15])
        except Exception: pass
print_section("CSR state near trap")
for n in ["diffCSRState_csr_scause[63:0]","diffCSRState_csr_sepc[63:0]","diffCSRState_csr_stval[63:0]","diffCSRState_csr_mcause[63:0]","diffCSRState_csr_mepc[63:0]","diffCSRState_csr_mtval[63:0]","diffCSRState_csr_sstatus[63:0]","diffCSRState_csr_mstatus[63:0]"]:
    try:
        out,total=ctx.changes(CSR+"."+n,maxn=10)
        print(n,[(c,hex(v)) for c,v in out])
    except Exception as e: print("ERR",n,e)
ctx.close()
