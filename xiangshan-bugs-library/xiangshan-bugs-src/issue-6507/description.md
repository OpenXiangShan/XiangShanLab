Previously:

A scalar cross-16B store with `s2_misalignNeedReplay` could still satisfy `s2_misalign_cango`, because NC/MMIO stores do not set `s2_mis_align`. The same issued request was rejected by `feedback_slow` for replay, while also entering `s3` and later writing back through `io.stout`.

The request could also assert `io.lsq_replenish.updateAddrValid` while `s2_misalignNeedReplay` was set. StoreQueue then updated `hasException` and cleared `waitStoreS2` before the replay completed.

An unaligned NC store with a store page fault could leave `nc`, `hasException`, `completed`, `unaligned`, and `cross16Byte` set in the same SQ entry. When its split high beat asserted `sqNeedDeq`, `readyReadGoVec` counted both the completed-NC path and the DataBuffer path, even though both events referred to the same `sqPtr`. This advanced `rdataPtr` by two and skipped the following SQ entry.

Currently:

For scalar stores, `s2_misalignNeedReplay` blocks both `s2_misalign_cango` and `io.lsq_replenish.updateAddrValid`. A replayed request can update ROB and StoreQueue only after it reaches the SQ commit head and is issued successfully.

StoreQueue maps each fired `sqNeedDeq` event to the matching `rdataPtrExt` entry using the full `sqPtr` before constructing `readyReadGoVec`. The NC completion and split DataBuffer completion of the same SQ entry are therefore counted once.

A normal split store still advances `rdataPtr` by one. Two independent stores with different `sqPtr` values can still advance it by two. Vector store replay behavior is unchanged.
