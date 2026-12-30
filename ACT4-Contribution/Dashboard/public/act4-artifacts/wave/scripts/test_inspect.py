import sys
from wavekit import FstReader
import numpy as np

p=sys.argv[1]; B=int(sys.argv[2])
BASE="TOP.SimTop.cpu.l_soc.core_with_l2.core"
ROB=BASE+".backend.inner_ctrlBlock.rob"
CSR=BASE+".backend.inner_intExuBlock.exus_7.csr.csrMod"
with FstReader(p) as r:
    def load(n, **kw):
        return r.load_waveform(n, clock="TOP.clock", sample_on_posedge=True, **kw)
    def show_changes(w, name, filt=None):
        v=w.value; c=w.clock
        prev=None; out=[]
        for i in range(len(v)):
            val=int(v[i])
            if val!=prev:
                out.append((B+int(c[i]), val))
                prev=val
        print("CHG",name,out[:50], "total", len(out))
        return out
    # commits
    isc=load(ROB+".io_commits_isCommit")
    print("isCommit nonzero samples", int(np.sum(isc.value!=0)))
    for lane in range(8):
        cv=load(ROB+f".io_commits_commitValid_{lane}")
        pc=load(ROB+f".io_commits_info_{lane}_debug_pc[49:0]")
        ins=load(ROB+f".io_commits_info_{lane}_debug_instr[31:0]")
        rf=load(ROB+f".io_commits_info_{lane}_rfWen")
        vec=load(ROB+f".io_commits_info_{lane}_basicDebug_vecWen")
        ld=load(ROB+f".io_commits_info_{lane}_basicDebug_ldest[5:0]")
        # find valid events
        idx=np.where(cv.value!=0)[0]
        if len(idx):
            print(f"LANE{lane} commits {len(idx)}")
            for i in idx[:40]:
                print(f"  cyc={B+int(cv.clock[i])} pc={int(pc.value[i]):#x} inst={int(ins.value[i]):#x} rf={int(rf.value[i])} vec={int(vec.value[i])} dst={int(ld.value[i])}")
    # exceptions
    for nm in ["io_exception_valid","io_flushOut_valid"]:
        try:
            w=load(ROB+"."+nm); show_changes(w, "ROB."+nm)
        except Exception as e: print("ERR",nm,e)
    for nm in ["io_fromRob_trap_valid","io_fromRob_trap_bits_trapVec[63:0]","io_fromRob_trap_bits_pc[50:0]","io_fromRob_trap_bits_instr[31:0]","io_fromRob_trap_bits_trigger[3:0]"]:
        try:
            w=load(CSR+"."+nm)
            if nm.endswith("valid"):
                idx=np.where(w.value!=0)[0]
                print("TRAP",nm,[(B+int(w.clock[i]), int(w.value[i])) for i in idx[:20]])
            else:
                # print value at trap valid cycles
                pass
        except Exception as e: print("ERR",nm,e)
