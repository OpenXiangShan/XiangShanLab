According to spec, when accessing a non-canonical virtual address (i.e. `bit[63..39]` differs from `bit[38]` in Sv39 mode), a (guest) page fault should be raised. This is not easy to be checked as frontend stores only VAddrBits of pc.

In https://github.com/OpenXiangShan/XiangShan/pull/3003, we checked this in backend, and captured any non-canonical address targeting by a jump/branch.

However, this fix does not account for the case where the PC increments sequentially until it overflows the boundary. E.g. fetching a fall-through block from `0x3f_ffff_fffe` to `0x40_0000_001c` should raise a page fault at non-canonical address `0x40_0000_0000`.

For current 50bit VAddrBits, violation of Sv39,39x4,48 can be captured simply by utilizing ITLB's `checkfullva` port, but for Sv48x4, we need an extra bit.

This PR adds an extra bit to the following producer -> ITLB datapath:

- IFU MMIO fetch resend_vaddr (`= pc + 2 (size of half RVI)`) -> ITLB
- IFU predChecker fixedTarget (`= pc + offset decoded from inst`) -> ifuWbRedirect target -> BPU pc -> FTQ pcMem -> IPrefetch -> ITLB
- BPU fallThrough (`= pc + 32 (size of fetch block)`) -> prediction target -> BPU pc -> ...
- RAS topAddr (`= pc of call instruction + (if isRVC 2 else 4)`) -> prediction target -> BPU pc -> ...
- SoftPrefetch nextLineStart (`= pc + 64 (size of cache line)`) -> IPrefetch -> ITLB

and to the the exception datapath for xepc/xtval generation:

- Ftq -> pcMem -> CtrlBlock (robFlushPc) -> csrio.exception -> TrapEvent genTrapVA

Fixes https://github.com/OpenXiangShan/XiangShan/issues/6264

Also:
- add necessary SignExt to the unchanged datapath. E.g. backend load-replay redirect target, bpu predictor results.
- enable TLB high address truncation checking logic for instr.
- fix TLB Sv48x4 checking for frontend fullva (SignExt-ed from 50bit to 64bit), use bit[49] to distinguish between a signed extension and an overflow.
- fix CSR trapVA generation, use the guard bit as sign bit to do SignExt, to distinguish between a canonical singed extension and a non-canonical one.
- fix BranchUnit target generation, to prevent an overflowed Sv48x4 va to be signed-extended.

Tested with OpenXiangShan/nexus-am#79 and OpenXiangShan/nexus-am#80, Sv39/48/39x4/48x4 passed, Sv57 not supported by XiangShan. ([stdout.log](https://github.com/user-attachments/files/30406403/stdout.log))
