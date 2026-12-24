These .size seems not used before in frontend itlb/pmp, and the original 3.U assignment seems not considered well, actually in iprefetch we don't know exactly the size we need (even we knew, it might not be a power of 2). So we don't want itlb/pmp to use these values.

In #6558, TLB adds a lastVa check for misalign-buffer, after that, if we still set .size to 3.U, an unexpected exception might be returned, e.g. a fetch block starts at `0x3f...fc`, with a single 4B RV-I instruction inside, as `0x3f...fc + 8 - 1 = 0x40...03` which exceed the canonical range, a page fault exception will be raised.

This commit sets .size to 1.U, meaning that we want to check only the first 2B (the minimal size of an instruction with C extension), the IFU is responsible to check if there's a cross-page 4B instruction with exception, and selects from the 2 itlb/pmp results.

The IFU MMIO path is unchanged as it does 8B-aligned access.
