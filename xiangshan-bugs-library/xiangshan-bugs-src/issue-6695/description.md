A V=0 PTE may still carry G=1, because that bit is a software don't-care. XiangShan copies it into the TLB and page-table cache and treats the cached page fault as a global mapping. An SFENCE.VMA with rs2 set to an ASID therefore leaves the fault in place, and a later access to the repaired page still faults. The same entry can also match a different ASID before any fence.

Gate the cached global attribute with PTE.V. getPerm() now reports G only when V=1, and both leaf refill paths use that result. The L0 and superpage line-global bits use the same predicate. Valid PTEs, including V=1 illegal encodings whose G bit is architectural, are unchanged. G-stage entries still force G to 0.

A valid non-leaf G bit is not OR-ed into a V=0 leaf. An ASID-qualified fence may therefore flush such a leaf fault. That is a legal extra invalidation.

This bug is reported by issue#6661.

https://github.com/OpenXiangShan/XiangShan/issues/6661
