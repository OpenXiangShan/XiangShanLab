Problem:

When the out-of-order window contains many loads/stores that cross a cache-line or page boundary, one memory operation is split into two requests. The current replay model requires both parts to be redone when either part cannot complete. With many split requests, the two parts repeatedly contend for the same DCache and TLB entries, causing replacement ping-pong and, in the worst case, a permanent deadlock.

Implementation:

- Track a ROB-head stuck condition with a 2048-cycle counter and release the mode only when the ROB head moves.
- Start counting from eligible S4 cross-16B requests carrying TLB miss, DCache replay, or DCache miss causes. Once started, count every cycle independent of later cause transitions.
- Enter special mode after the threshold and expose the registered mode to LoadUnits.
- In special mode, allow the ROB-head request to continue issuing TLB/DCache misses, while younger requests are killed before those accesses and re-enter LRQ with C_TM.
- Carry the special request marker through the LoadUnit pipeline so S4 and delayed LRQ enqueue paths preserve the non-blocking behavior without storing per-entry special state in LRQ.
- Ensure special-mode requests entering LRQ do not wait for normal TLB wakeup/blocking conditions.
- Keep special-mode entry observable through the replay_special_mode_enter performance counter.

This limits memory-side interference from younger split requests while preserving progress for the oldest request, breaking the cache/TLB replay ping-pong that can lead to cross-16B load/store deadlock.
