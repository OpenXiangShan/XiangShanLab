import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
import numpy as np
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); target_pcs=[int(x,16) for x in sys.argv[4:]]
ctx=WaveCtx(path,B)
print("FILE",path,"B",B,"TAG",tag)
DEC=BASE+".backend.inner_ctrlBlock.decode"
# collect decode outputs where pc in target pcs, first occurrence around commit cycle (use commits to find cycle)
cs=commits(ctx,pc_filter=target_pcs,maxn=20)
print("COMMITS", [{k:(hex(v) if k in ('pc','inst') else v) for k,v in r.items()} for r in cs])
# traps last 3
print("TRAPS_LAST", [{k:(hex(v) if isinstance(v,int) and v is not None else v) for k,v in r.items()} for r in traps(ctx)[-3:]])
# find decode lane0 output matching target pcs around commit cycles
ve=DEC+".decoderComp.vecException."
fields=["io_inst[31:0]","io_illegalInst","instIllegal","villIllegal","eewIllegal","emulIllegal","regNumIllegal","regOverlapIllegal","vstartIllegal","io_vtype_illegal","io_vstart[7:0]","io_vtype_vlmul[2:0]","io_vtype_vsew[1:0]","io_decodedInst_vecWen","io_decodedInst_fuType[34:0]","isVArithMem","vdWideningInst","vs2WideningInst","vs1IsMask","vs2IsMask","vdIsMask","vdIsSingleElem","vs1vdOverlap","vs2vdOverlap","v0Overlap","vs1RegLo[7:0]","vs1RegHi[7:0]","vs2RegLo[7:0]","vs2RegHi[7:0]","vdRegLo[7:0]","vdRegHi[7:0]","vdEew[1:0]","vs2Eew[1:0]","vdEmul[3:0]","vs2Emul[3:0]","LMUL[2:0]"]
for r in cs:
    pc=r['pc']; target_cyc=r['cyc']
    # find decode lane0 cycle in [target_cyc-30,target_cyc] where io_out_0 pc == pc
    try:
        w=ctx.load(DEC+".io_out_0_bits_pc[49:0]")
        ins=ctx.load(DEC+".io_out_0_bits_instr[31:0]")
        ev2=ctx.load(DEC+".io_out_0_bits_exceptionVec_2")
        fu=ctx.load(DEC+".io_out_0_bits_fuType[34:0]")
        ldest=ctx.load(DEC+".io_out_0_bits_ldest[5:0]")
        vecwen=ctx.load(DEC+".io_out_0_bits_v0Wen")
        idx=[i for i in range(len(w.value)) if B+int(w.clock[i])<=target_cyc and B+int(w.clock[i])>=target_cyc-40 and int(w.value[i])==pc]
        if idx:
            i=idx[-1]; c=B+int(w.clock[i])
            print("DECODE",hex(pc),"cyc",c,"inst",hex(int(ins.value[i])),"excII",int(ev2.value[i]),"fuType",hex(int(fu.value[i])),"ldest",int(ldest.value[i]))
            vals={}
            for f in fields:
                try: vals[f.split('[')[0]]=ctx.at(ve+f,c)
                except Exception: vals[f.split('[')[0]]=None
            print("  VECE", {k:(hex(v) if isinstance(v,int) and (k in ('io_inst','io_decodedInst_fuType','vs1RegLo','vs1RegHi','vs2RegLo','vs2RegHi','vdRegLo','vdRegHi')) else v) for k,v in vals.items()})
            # also at c-1 maybe decoderComp different? print io_inst changes
        else:
            print("DECODE not found",hex(pc))
    except Exception as e: print("ERR",e)
# print illegal flag changes around event
try:
    wi=ctx.load(ve+"io_illegalInst"); wi_inst=ctx.load(ve+"io_inst[31:0]")
    print("ILLEGAL_FLAG timeline:")
    prev=None
    for i in range(len(wi.value)):
        c=B+int(wi.clock[i]); v=int(wi.value[i])
        if c>=min([r['cyc'] for r in cs])-30 and c<=max([r['cyc'] for r in cs])+10:
            inst=int(wi_inst.value[i])
            if inst in [r['inst'] for r in cs]:
                print(" cyc",c,"inst",hex(inst),"illegal",v,
                  "instIll",ctx.at(ve+"instIllegal",c),"vill",ctx.at(ve+"villIllegal",c),
                  "eew",ctx.at(ve+"eewIllegal",c),"emul",ctx.at(ve+"emulIllegal",c),
                  "regNum",ctx.at(ve+"regNumIllegal",c),"regOv",ctx.at(ve+"regOverlapIllegal",c),
                  "vstartIll",ctx.at(ve+"vstartIllegal",c),
                  "vstart",ctx.at(ve+"io_vstart[7:0]",c),"vtype_ill",ctx.at(ve+"io_vtype_illegal",c),
                  "vdEmul",ctx.at(ve+"vdEmul[3:0]",c),"vs2Emul",ctx.at(ve+"vs2Emul[3:0]",c),
                  "LMUL",ctx.at(ve+"LMUL[2:0]",c),"vdHi",ctx.at(ve+"vdRegHi[7:0]",c),"vs2Lo",ctx.at(ve+"vs2RegLo[7:0]",c),"vs2Hi",ctx.at(ve+"vs2RegHi[7:0]",c))
except Exception as e: print("ERR2",e)
ctx.close()
