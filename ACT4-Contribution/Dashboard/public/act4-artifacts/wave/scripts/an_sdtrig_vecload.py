import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *

path=sys.argv[1]; B=int(sys.argv[2])
ctx=WaveCtx(path,B)
print("FILE",path,"B",B)
print_section("COMMITS target PCs")
for r in commits(ctx, pc_filter=[0x80001080,0x80001088,0x8000108c,0x80001090,0x80001094,0x80001098,0x8000109c,0x800010a0,0x800010a4,0x800010a8,0x800010ac,0x800010b0,0x800010b4,0x800010b8,0x800010bc,0x800010c0,0x800010c4], maxn=100):
    print(r)
print_section("TRAPS")
for r in traps(ctx): print(r)
print_section("VRF v8 changes")
for r in vrf_changes(ctx,8,maxn=30): print(r)
print_section("TRIGGER CSR tdata1")
print(ctx.changes(CSR+".diffTriggerCSRState_triggercsr_tdata1[63:0]",maxn=20))
print("tselect", ctx.changes(CSR+".diffTriggerCSRState_triggercsr_tselect[63:0]",maxn=10))
print_section("Load/Store/vSegment trigger signals")
for pat in [
  BASE+".memBlock.inner_LoadUnit_0.loadTrigger.tdataVec_io_toLoadStore_triggerAction[3:0]",
  BASE+".memBlock.inner_LoadUnit_1.loadTrigger.tdataVec_io_toLoadStore_triggerAction[3:0]",
  BASE+".memBlock.inner_LoadUnit_2.loadTrigger.tdataVec_io_toLoadStore_triggerAction[3:0]",
  BASE+".memBlock.inner_StoreUnit_0.storeTrigger.tdataVec_io_toLoadStore_triggerAction[3:0]",
  BASE+".memBlock.inner_StoreUnit_1.storeTrigger.tdataVec_io_toLoadStore_triggerAction[3:0]",
  BASE+".memBlock.inner_vSegmentUnit.segmentTrigger.tdataVec_io_toLoadStore_triggerAction[3:0]",
]:
    print(pat.split('core.')[-1], ctx.changes(pat,maxn=10))
print_section("LoadUnit0 vector trigger/vstart")
for n in ["io_vecldout_bits_trigger[3:0]","io_vecldout_bits_vstart[7:0]","s1_trigger_breakpoint","s1_trigger_debug_mode"]:
    print(n, ctx.changes(BASE+".memBlock.inner_LoadUnit_0."+n,maxn=20))
print_section("vSegmentUnit triggerBreakpoint/exception")
for n in ["triggerBreakpoint","triggerDebugMode","exception_va","exception_pa","io_uopwriteback_bits_uop_trigger[3:0]","io_uopwriteback_bits_uop_exceptionVec_3"]:
    try: print(n, ctx.changes(BASE+".memBlock.inner_vSegmentUnit."+n,maxn=20))
    except Exception as e: print("ERR",n,e)
print_section("VRF v8/v9 at end")
print("v8", hex(ctx.at(VRF+".io_bits_value_16[63:0]", B+1232)), hex(ctx.at(VRF+".io_bits_value_17[63:0]", B+1232)))
print("v9", hex(ctx.at(VRF+".io_bits_value_18[63:0]", B+1232)), hex(ctx.at(VRF+".io_bits_value_19[63:0]", B+1232)))
ctx.close()
