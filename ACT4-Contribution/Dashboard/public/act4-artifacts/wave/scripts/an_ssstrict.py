import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); target_pcs=[int(x,16) for x in sys.argv[4:]]
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
print_section("COMMITS target PCs +/- around")
# include all commits in window whose PC is in range 0x80001000..0x80001500 near targets? just filter target pcs
for r in commits(ctx, pc_filter=target_pcs, maxn=100):
    print({k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()})
print_section("TRAPS")
for r in traps(ctx):
    print({k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()})
# decode lanes
DEC=BASE+".backend.inner_ctrlBlock.decode"
print_section("DECODE matches")
# try valid signals
for lane in range(6):
    basep=DEC+f".io_out_{lane}_"
    try:
        pcs=ctx.load(basep+"bits_pc[49:0]"); ins=ctx.load(basep+"bits_instr[31:0]")
        ev2=ctx.load(basep+"bits_exceptionVec_2")
        ev3=ctx.load(basep+"bits_exceptionVec_3")
        try: val=ctx.load(basep+"valid")
        except Exception: val=None
        for i in range(len(pcs.value)):
            p=int(pcs.value[i])
            if p in target_pcs or any(abs(p-t)<=0x20 for t in target_pcs):
                if val is not None and int(val.value[i])==0: continue
                c=B+int(pcs.clock[i])
                print("DEC",lane,c,hex(p),hex(int(ins.value[i])),"excII=",int(ev2.value[i]),"excBP=",int(ev3.value[i]))
    except Exception as e:
        print("DECERR lane",lane,e)
# vecException fields where io_inst matches target instrs
print_section("VecException fields for target instrs")
ve=DEC+".decoderComp.vecException."
fields=["io_illegalInst","instIllegal","villIllegal","eewIllegal","emulIllegal","regNumIllegal","regOverlapIllegal","vstartIllegal","io_vtype_illegal","io_vstart[7:0]","io_inst[31:0]","io_decodedInst_vecWen","io_decodedInst_fuType[34:0]","isVArithMem","notDependVtypeInst","io_vtype_vlmul[2:0]","io_vtype_vsew[1:0]","LMUL[2:0]"]
try:
    w_inst=ctx.load(ve+"io_inst[31:0]")
    # find cycles where io_inst equals any target instr? we don't know instr; print changes of io_illegalInst when nonzero plus surrounding inst
    wi=ctx.load(ve+"io_illegalInst")
    # print first 40 cycles where illegalInst=1 with inst and fields
    idx=np.where(wi.value!=0)[0][:40]
    for i in idx:
        c=B+int(wi.clock[i])
        vals={f.split('[')[0]:ctx.at(ve+f,c) for f in fields if f!="io_illegalInst"}
        print("ILLEGAL_FLAG",c,"inst",hex(vals.get("io_inst",0)),"vstart",vals.get("io_vstart"),"vtype_ill",vals.get("io_vtype_illegal"),"instIll",vals.get("instIllegal"),"villIll",vals.get("villIllegal"),"eew",vals.get("eewIllegal"),"emul",vals.get("emulIllegal"),"regNum",vals.get("regNumIllegal"),"regOverlap",vals.get("regOverlapIllegal"),"vstartIll",vals.get("vstartIllegal"),"fuType",hex(vals.get("io_decodedInst_fuType",0)))
except Exception as e: print("VECERR",e)
# print decode vecException fields around target commit cycles found above? print changes of io_inst and illegalInst for target instruction bits from probes
# Also print xrf values at end for affected regs
print_section("CSR diff at end")
for n in ["diffCSRState_csr_sepc[63:0]","diffCSRState_csr_scause[63:0]","diffCSRState_csr_stval[63:0]","diffCSRState_csr_mstatus[63:0]","diffCSRState_csr_sstatus[63:0]"]:
    try:
        out,total=ctx.changes(CSR+"."+n,maxn=10)
        print(n,[(c,hex(v)) for c,v in out])
    except Exception as e: print("ERR",n,e)
ctx.close()
