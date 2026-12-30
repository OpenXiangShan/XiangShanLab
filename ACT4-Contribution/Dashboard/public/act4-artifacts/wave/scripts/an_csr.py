import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); pcs=[int(x,16) for x in sys.argv[4:]]
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
print_section("COMMITS matching target PCs")
for r in commits(ctx, pc_filter=pcs, maxn=100):
    print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
print_section("TRAPS")
for r in traps(ctx):
    print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
print_section("CSR changes")
sigs=[
 CSR+".menvcfg.rdata[63:0]", CSR+".menvcfg.w_wen", CSR+".menvcfg.w_wdata[63:0]",
 CSR+".menvcfg.regOut_DTE", CSR+".menvcfg.regOut_STCE", CSR+".menvcfg.regOut_PBMTE", CSR+".menvcfg.regOut_PMM[1:0]",
 CSR+".henvcfg.rdata[63:0]", CSR+".henvcfg.w_wen", CSR+".henvcfg.w_wdata[63:0]",
 CSR+".henvcfg.regOut_DTE", CSR+".henvcfg.regOut_STCE", CSR+".henvcfg.regOut_PBMTE", CSR+".henvcfg.regOut_PMM[1:0]",
 CSR+".senvcfg.rdata[63:0]", CSR+".senvcfg.w_wen", CSR+".senvcfg.w_wdata[63:0]",
 CSR+".senvcfg.regOut_PMM[1:0]",
 CSR+".mstatus.rdata[63:0]", CSR+".mstatus.w_wen", CSR+".mstatus.w_wdata[63:0]",
 CSR+".mstatus.regOut_SDT", CSR+".mstatus.sstatus_SDT", CSR+".mstatus.regOut_SIE", CSR+".mstatus.sstatus_SIE",
 CSR+".mstatus.regOut_MDT", CSR+".mstatus.regOut_MIE",
 CSR+".diffCSRState_csr_mstatus[63:0]", CSR+".diffCSRState_csr_sstatus[63:0]",
]
for s in sigs:
    try:
        out,total=ctx.changes(s,maxn=30)
        if out: print(s.split('csrMod.')[-1], "n=",total, [(c,hex(v)) for c,v in out])
    except Exception as e:
        print("ABSENT",s.split('csrMod.')[-1],str(e)[:60])
# try wAlias/w signals patterns
for pat in [CSR+".mstatus./w.*/", CSR+".mstatus./.*Alias.*/"]:
    try:
        names=ctx.matched(pat)
        for n in names:
            out,total=ctx.changes(n,maxn=20)
            if out and any(v!=0 for _,v in out):
                print("EXTRA",n.split('csrMod.')[-1], "n=",total, [(c,hex(v)) for c,v in out])
    except Exception as e: print("PATERR",pat,e)
ctx.close()
