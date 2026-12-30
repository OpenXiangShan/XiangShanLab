from wavekit import FstReader
import numpy as np, re, sys

BASE="TOP.SimTop.cpu.l_soc.core_with_l2.core"
ROB=BASE+".backend.inner_ctrlBlock.rob"
CSR=BASE+".backend.inner_intExuBlock.exus_7.csr.csrMod"
VRF="TOP.SimTop.endpoint.vrf"
EPC="TOP.SimTop.endpoint.commit"

class WaveCtx:
    def __init__(self, path, B):
        self.path=path; self.B=B
        self.r=FstReader(path)
        self.cache={}
    def close(self):
        self.r.close()
    def load(self, name, signed=False):
        key=(name,signed)
        if key not in self.cache:
            self.cache[key]=self.r.load_waveform(name, clock="TOP.clock", sample_on_posedge=True, signed=signed)
        return self.cache[key]
    def at(self, name, cyc):
        w=self.load(name)
        i=int(np.searchsorted(w.clock, cyc-self.B))
        if i < 0: i=0
        if i >= len(w.value): i=len(w.value)-1
        return int(w.value[i])
    def changes(self, name, maxn=80, nonzero_only=False, limit_range=None):
        w=self.load(name)
        prev=None; out=[]
        for i in range(len(w.value)):
            c=self.B+int(w.clock[i])
            if limit_range and not (limit_range[0] <= c <= limit_range[1]):
                continue
            v=int(w.value[i])
            if v!=prev:
                if not (nonzero_only and v==0):
                    out.append((c,v))
                prev=v
        return out[:maxn], len(out)
    def pulses(self, name, maxn=40):
        w=self.load(name)
        return [(self.B+int(w.clock[i]), int(w.value[i])) for i in np.where(w.value!=0)[0][:maxn]]
    def matched(self, pat):
        return sorted(v.full_name for v in self.r.get_matched_signals(pat).values())

def fmt_hex(v):
    return hex(int(v))

def commits(ctx, pc_filter=None, maxn=200):
    isc=ctx.load(ROB+".io_commits_isCommit")
    lanes=[]
    for lane in range(8):
        cv=ctx.load(ROB+f".io_commits_commitValid_{lane}")
        pc=ctx.load(ROB+f".io_commits_info_{lane}_debug_pc[49:0]")
        ins=ctx.load(ROB+f".io_commits_info_{lane}_debug_instr[31:0]")
        rf=ctx.load(ROB+f".io_commits_info_{lane}_rfWen")
        fp=ctx.load(ROB+f".io_commits_info_{lane}_fpWen")
        vec=ctx.load(ROB+f".io_commits_info_{lane}_basicDebug_vecWen")
        ld=ctx.load(ROB+f".io_commits_info_{lane}_basicDebug_ldest[5:0]")
        cw=ctx.load(ROB+f".io_commits_info_{lane}_commit_w")
        isvls=ctx.load(ROB+f".io_commits_info_{lane}_isVls")
        lanes.append((cv,pc,ins,rf,fp,vec,ld,cw,isvls))
    out=[]
    for i in range(len(isc.value)):
        if int(isc.value[i])==0: continue
        c=ctx.B+int(isc.clock[i])
        for lane,(cv,pc,ins,rf,fp,vec,ld,cw,isvls) in enumerate(lanes):
            if int(cv.value[i])!=0:
                p=int(pc.value[i]); inst=int(ins.value[i])
                if pc_filter and not any((p & ~1) == (x & ~1) for x in pc_filter):
                    continue
                out.append(dict(cyc=c, lane=lane, pc=p, inst=inst,
                                rf=int(rf.value[i]), fp=int(fp.value[i]), vec=int(vec.value[i]),
                                dst=int(ld.value[i]), cw=int(cw.value[i]), isVls=int(isvls.value[i])))
                if len(out)>=maxn: return out
    return out

def traps(ctx):
    tv=ctx.load(CSR+".io_fromRob_trap_valid")
    tvec=ctx.load(CSR+".io_fromRob_trap_bits_trapVec[63:0]")
    pc=ctx.load(CSR+".io_fromRob_trap_bits_pc[50:0]")
    ins=ctx.load(CSR+".io_fromRob_trap_bits_instr[31:0]")
    trig=ctx.load(CSR+".io_fromRob_trap_bits_trigger[3:0]")
    out=[]
    idx=np.where(tv.value!=0)[0]
    for i in idx:
        c=ctx.B+int(tv.clock[i])
        # sample csr diffs at cycle+2 if available
        rec=dict(cyc=c, trapVec=int(tvec.value[i]), pc=int(pc.value[i]), inst=int(ins.value[i]), trigger=int(trig.value[i]))
        for k,nm in [("scause","diffCSRState_csr_scause[63:0]"),("sepc","diffCSRState_csr_sepc[63:0]"),
                     ("stval","diffCSRState_csr_stval[63:0]"),("mcause","diffCSRState_csr_mcause[63:0]"),
                     ("mepc","diffCSRState_csr_mepc[63:0]"),("mtval","diffCSRState_csr_mtval[63:0]"),
                     ("priv","diffCSRState_csr_privilegeMode[63:0]"),("mstatus","diffCSRState_csr_mstatus[63:0]"),
                     ("sstatus","diffCSRState_csr_sstatus[63:0]")]:
            try:
                rec[k]=ctx.at(CSR+"."+nm, c+2)
            except Exception:
                rec[k]=None
        out.append(rec)
    return out

def vrf_changes(ctx, vreg, maxn=40):
    lo=ctx.load(VRF+f".io_bits_value_{2*vreg}[63:0]")
    hi=ctx.load(VRF+f".io_bits_value_{2*vreg+1}[63:0]")
    out=[]
    prev=(None,None)
    for i in range(len(lo.value)):
        c=ctx.B+int(lo.clock[i])
        cur=(int(lo.value[i]), int(hi.value[i]))
        if cur!=prev:
            out.append((c, cur[0], cur[1]))
            prev=cur
            if len(out)>=maxn: break
    return out

def changes_range(ctx, name, maxn=60):
    return ctx.changes(name, maxn=maxn)

def print_section(title):
    print("\n=== "+title+" ===")
