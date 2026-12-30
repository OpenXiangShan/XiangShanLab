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
print_section("TRAPS last 6")
for r in traps(ctx)[-6:]: print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
print_section("CSR/STIP/stimecmp changes")
csigs=[
 CSR+".stimecmp.regOut_stimecmp[63:0]", CSR+".stimecmp.reg_stimecmp[63:0]", CSR+".sstcIRGen.i_stimecmp_wen", CSR+".sstcIRGen.i_stimecmp_rdata[63:0]",
 CSR+".sstcIRGen.i_stime_bits[63:0]", CSR+".sstcIRGen.o_STIP", CSR+".sstcIRGen.o_STIP_r",
 CSR+".mip.regOut_STIP", CSR+".mip.rdataFields_STIP", CSR+".sip.regOut_STIP", CSR+".sip.rdata[63:0]",
 CSR+".diffCSRState_csr_mip[63:0]", CSR+".diffCSRState_csr_mstatus[63:0]", CSR+".diffCSRState_csr_sstatus[63:0]",
 CSR+".mstatus.regOut_TW", CSR+".mstatus.regOut_SIE", CSR+".mstatus.regOut_MIE", CSR+".diffCSRState_csr_privilegeMode[63:0]",
]
for s in csigs:
    try:
        out,total=ctx.changes(s,maxn=30)
        if out: print(s.split('csrMod.')[-1],"n=",total,[(c,hex(v)) for c,v in out][:20])
    except Exception as e: print("ABSENT",s.split('csrMod.')[-1],str(e)[:60])
print_section("xrf s1(x9), a4(x14), x13/x6 changes")
for reg in [9,14,13,6]:
    try:
        out,total=ctx.changes(f"TOP.SimTop.endpoint.xrf.io_bits_value_{reg}[63:0]",maxn=20)
        print("x"+str(reg),[(c,hex(v)) for c,v in out][:10])
    except Exception as e: print("ERR",reg,e)
print_section("Commits around last 80 cycles")
# print all commits with cyc >= B+len-100
w=ctx.load(ROB+".io_commits_isCommit")
last=B+int(w.clock[-1])
allc=commits(ctx,maxn=2000)
for r in allc:
    if r['cyc']>=last-100:
        print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
ctx.close()
