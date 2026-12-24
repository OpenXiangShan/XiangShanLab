* Vector store instructions can be expanded into helper i2v uops that move the base address or stride into internal temporary vector registers. These uops inherit the original instruction's vector load/store metadata, but their fuType is i2v instead of vstu or vsegstu.

* The existing dirtyVs calculation only identifies vector stores through FuType.isVStore. As a result, helper i2v uops from instructions such as vsseg4e32.v are incorrectly treated as vector-state-modifying uops, causing mstatus.VS and mstatus.SD to become Dirty even though no architectural vector state is changed.

* Identify vector stores using both the uop type and the original instruction metadata:

- use FuType.isVStore for actual vstu and vsegstu uops
- use vlsInstr together with CommitType.STORE for helper uops
- suppress dirtyVs for vector stores when vstart is zero
- preserve dirtyVs when vstart is nonzero so the ROB still resets vstart after successful completion
- retain the existing exclusions for vector-state read-only instructions

* This keeps vector loads and vector arithmetic instructions unchanged while preventing vector store helper uops from spuriously dirtying the architectural vector state.
