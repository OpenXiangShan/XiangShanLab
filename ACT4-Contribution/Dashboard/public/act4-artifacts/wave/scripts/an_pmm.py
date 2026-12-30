import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); target_pcs=[int(x,16) for x in sys.argv[4:]]
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
print_section("COMMITS target PCs and nearby")
for r in commits(ctx, pc_filter=target_pcs, maxn=100):
    print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
print_section("TRAPS (last 8)")
tr=traps(ctx)
for r in tr[-8:]:
    print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
print_section("AtomicsUnit signals")
AU=BASE+".memBlock.inner_atomicsUnit"
sigs=["io_in_bits_valid","io_in_bits_uop_robIdx_value[7:0]","io_in_bits_uop_pc[49:0]","io_in_bits_uop_fuOpType[8:0]",
 "io_in_bits_vaddr[49:0]","io_dtlb_req_valid","io_dtlb_req_bits_vaddr[49:0]","io_dtlb_req_bits_fullva[63:0]",
 "io_dtlb_resp_valid","io_dtlb_resp_bits_paddr_0[47:0]","io_dtlb_resp_bits_fullva[63:0]","io_dtlb_resp_bits_miss",
 "paddr[47:0]","gpaddr[63:0]","addrAligned","difftest_atomic_valid","difftest_atomic_addr[63:0]",
 "difftest_atomic_data_0[63:0]","difftest_atomic_out_0[63:0]","difftest_atomic_mask[15:0]","difftest_atomic_fuop[7:0]",
 "exceptionVec_7","io_out_bits_uop_exceptionVec_7","triggerAction[3:0]"]
for s in sigs:
    try:
        out,total=ctx.changes(AU+"."+s,maxn=30)
        if out:
            print(s,"n=",total,[(c,hex(v)) for c,v in out][:20])
    except Exception as e: print("ABSENT",s,str(e)[:50])
print_section("PMM/CSR state")
for n in ["mseccfg.rdata[63:0]","mseccfg.regOut_PMM[1:0]","mseccfg.regOut_MML","menvcfg.rdata[63:0]","menvcfg.regOut_PMM[1:0]","senvcfg.rdata[63:0]","senvcfg.regOut_PMM[1:0]","diffCSRState_csr_mtval[63:0]","diffCSRState_csr_stval[63:0]","diffCSRState_csr_mepc[63:0]","diffCSRState_csr_sepc[63:0]","diffCSRState_csr_mcause[63:0]","diffCSRState_csr_scause[63:0]","diffCSRState_csr_privilegeMode[63:0]"]:
    try:
        out,total=ctx.changes(CSR+"."+n,maxn=15)
        if out: print(n,[(c,hex(v)) for c,v in out])
    except Exception as e: print("ABSENT",n)
# TLB signals pmm
print_section("TLB/PMM signals near end")
# print values at last 100 cycles changes of dtlb resp
for pat in [BASE+".memBlock.inner_dtlb_st_tlb_st./.*pmm.*/", BASE+".memBlock.inner_dtlb_ld_tlb_ld./.*pmm.*/"]:
    try:
        for nm in ctx.matched(pat)[:10]:
            out,total=ctx.changes(nm,maxn=10)
            if out: print(nm.split('core.')[-1],[(c,hex(v)) for c,v in out])
    except Exception as e: pass
ctx.close()
