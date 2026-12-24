An LDU0 hardware prefetch can still be in S1 when atomics take over its TLB port. Switching the shared address signals can then corrupt the physical address consumed by the outstanding cache request.

Detect entry into atomic mode and assert DCache load0 S1 kill for one cycle, mirroring the segment takeover protection. Keep the existing suppression of new prefetches and leave older S2 requests unaffected.
