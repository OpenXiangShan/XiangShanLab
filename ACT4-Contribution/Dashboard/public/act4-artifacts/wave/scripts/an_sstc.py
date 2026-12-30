import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); target_pcs=[int(x,16) for x in sys.argv[4:]]
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
print_section("COMMITS CSR-related and target")
allc=commits(ctx,maxn=2000)
for r in allc:
    if r['pc'] in target_pcs or (0x80001000 <= r['pc'] < 0x80001200 and (r['inst'] & 0x7f)==0x73):
        print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
print_section("TRAPS last 8")
for r in traps(ctx)[-8:]: print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
print_section("CSR env/counter state changes")
csigs=[
 CSR+".menvcfg.rdata[63:0]", CSR+".menvcfg.regOut_STCE", CSR+".henvcfg.rdata[63:0]", CSR+".henvcfg.regOut_STCE",
 CSR+".vstimecmp.regOut_vstimecmp[63:0]", CSR+".vstimecmp.reg_vstimecmp[63:0]",
 CSR+".stimecmp.regOut_stimecmp[63:0]",
 CSR+".sstcIRGen.i_vstimecmp_wen", CSR+".sstcIRGen.i_vstimecmp_rdata[63:0]",
 CSR+".sstcIRGen.i_menvcfg_STCE", CSR+".sstcIRGen.i_henvcfg_STCE",
 CSR+".diffCSRState_csr_scause[63:0]", CSR+".diffCSRState_csr_sepc[63:0]", CSR+".diffCSRState_csr_stval[63:0]",
 CSR+".diffCSRState_csr_mcause[63:0]", CSR+".diffCSRState_csr_mepc[63:0]", CSR+".diffCSRState_csr_privilegeMode[63:0]",
]
for s in csigs:
    try:
        out,total=ctx.changes(s,maxn=30)
        if out: print(s.split('csrMod.')[-1],"n=",total,[(c,hex(v)) for c,v in out][:20])
    except Exception as e: print("ABSENT",s.split('csrMod.')[-1],str(e)[:60])
print_section("mcounteren/hcounteren scopes signals")
for pat in [CSR+".mcounteren./.*/",CSR+".hcounteren./.*/"]:
    try:
        for nm in ctx.matched(pat):
            if any(k in nm for k in ["TM","rdata","regOut"]):
                out,total=ctx.changes(nm,maxn=10)
                if out: print(nm.split('csrMod.')[-1],[(c,hex(v)) for c,v in out][:8])
    except Exception as e: print("ERR",pat,e)
print_section("permitMod at vstimecmp access (addr 0x24d)")
try:
    addr=ctx.load(CSR+".permitMod.io_in_csrAccess_addr[11:0]")
    ren=ctx.load(CSR+".permitMod.io_in_csrAccess_ren")
    idx=np.where((addr.value==0x24d) & (ren.value!=0))[0]
    print("access cycles",[(B+int(addr.clock[i])) for i in idx[:10]])
    for i in idx[:5]:
        c=B+int(addr.clock[i])
        vals={}
        for n in ["io_in_csrAccess_addr[11:0]","io_in_csrAccess_ren","io_in_csrAccess_wen","io_in_privState_PRVM[1:0]","io_in_xenvcfg_menvcfg[63:0]","io_in_xenvcfg_henvcfg[63:0]","io_in_xcounteren_mcounteren[31:0]","io_in_xcounteren_hcounteren[31:0]","io_out_EX_II","io_out_EX_VI","csrAccess","directPermit_illegal"]:
            try: vals[n]=hex(ctx.at(CSR+".permitMod."+n,c))
            except Exception: pass
        print("cycle",c,vals)
        print("  +1", {n:hex(ctx.at(CSR+".permitMod."+n,c+1)) for n in ["io_out_EX_II","io_out_EX_VI","directPermit_illegal"]})
except Exception as e: print("PERR",e)
ctx.close()
