Fixes #7082.

With `slvpredctl.NO_SPEC_LOAD` set, `LFST` answers `shouldWait` for a store-set load even when no entry of its store set is valid, and the wait target stays at `sqIdxVec(ssid)(allocPtr - 1)`. That entry is not valid, so its pointer may belong to a store that has issued or was flushed, or may never have been written. The load can then wait in `LoadQueueReplay` (`C_MA`) for a pointer that no older store holds, and commit stops.

With `NO_SPEC_LOAD` set, the target is now always the youngest older store, `sqIdx - 1`, which is also the target of the strict wait in `NewStoreQueue`. That store is older than the load, so it has either left the store queue (`s2MdpTargetRetired`) or will produce its address. A valid entry or an older store of the same store set in the dispatch bundle no longer replaces it. Without `NO_SPEC_LOAD` the target does not change: it is the newest valid entry or such a store, and without them `shouldWait` is false.

Tested on d2bf6e048 with this change (DefaultConfig, emu, NEMU difftest):
- The program from #7082 reaches the good trap. Without the change it stops at the load in the fourth iteration. The same program without the `csrs` passes with and without the change.
- 20 variants of that program that move the store and the load to other PCs (so other SSIDs), with `slvpredctl` set to `0x2` or `0x1af`, stop without the change and reach the good trap with it. 12 variants whose store set was trained before `NO_SPEC_LOAD` was set, with the store already out of the store queue, pass with and without the change.
- 11 randomly generated load/store programs that write `slvpredctl` (4 programs and 7 variants of them) stop without the change and reach the good trap with it.
- 107 further directed `slvpredctl` programs reach the good trap with the change.
- 619 other programs reach the good trap with and without the change: 108 directed `slvpredctl` programs, 13 further variants of the 4 programs above (some with `NO_SPEC_LOAD` cleared), 496 randomly generated load/store programs, `coremark-2-iteration.bin` and `microbench.bin`.
