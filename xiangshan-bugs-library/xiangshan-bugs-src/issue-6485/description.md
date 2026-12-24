#5882 moved uncache CBO off the NC store FSM and onto the StoreQueue mmio state machine (`mmioIsCboZero`). However, StoreUnit never set `replenish.mmio` for NC/MMIO `cbo.zero`, so that FSM never started and the instruction hung in the ROB.

This commit sets `replenish.mmio` for uncache `cbo.zero` so the existing mmio path can complete it. 

Cacheable `cbo.zero` and flush/clean/inval are unchanged.
